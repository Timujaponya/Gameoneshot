class_name FighterStep
extends RefCounted
## Tek bir savaşçıyı girdisiyle bir adım ilerletir: eylem, stamina, dönüş ve hareket.
## Başka savaşçılara bakmaz; istemci kendi karakterini bununla tahmin edebilir.

const Action := FighterState.Action
const Press := CombatInput.Press
## Aynı adımda birden çok tuşa basılırsa savunma önce gelir.
const BUFFERED: Array[CombatInput.Press] = [Press.SKILL_5, Press.DODGE, Press.PARRY, Press.BLOCK, Press.SPECIAL,
		Press.SKILL_1, Press.SKILL_2, Press.SKILL_3, Press.SKILL_4, Press.GRAPPLE, Press.THROW, Press.KICK, Press.HEAVY, Press.LIGHT, Press.SWAP, Press.JUMP]
const DEFENCES := Press.DODGE | Press.PARRY | Press.BLOCK
## Bir bedeni sürüklerken eller doludur: vurulmaz, atılınmaz, koşulmaz. Savunma açıktır.
const BUSY_HANDS := Press.LIGHT | Press.HEAVY | Press.DODGE | Press.SPRINT | Press.JUMP | Press.SKILL_1 | Press.SKILL_2 \
		| Press.SKILL_3 | Press.SKILL_4 | Press.SKILL_5 | Press.SWAP | Press.KICK | Press.GRAPPLE | Press.THROW

const GROUND_SNAP := 0.12


static func step(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		arena: CombatArena) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	if s.crew != 0:
		# Yürüyüş girdisi namluyu kaldırır (Engines), karakteri değil.
		var aim := input.aim_yaw
		input = CombatInput.new()
		input.aim_yaw = aim
	elif is_dragging(s):
		var held := CombatInput.new()
		held.move = input.move
		held.aim_yaw = input.aim_yaw
		held.buttons = input.buttons & ~BUSY_HANDS
		input = held
		s.mount = 0
	_count_down(s, rules)
	if s.mount != 0:
		_ride(s, input)
	_buffer_buttons(s, input, rules)
	_advance_action(s, input, def, rules, events)
	if s.buffered_button != 0:
		_try_buffered(s, input, def, rules, events)
	_hold_block(s, input)
	s.focusing = def.essence > 0.0 and s.action == Action.FREE and s.grounded and input.holds(Press.FOCUS)
	if s.in_combat():
		# Dövüşen izini düşünmez (10.8).
		s.gait = 0
	_turn(s, input, def, rules)
	if s.action == Action.FREE and not s.grounded and input.holds(Press.JUMP):
		_grab_wall(s, def, rules, arena)
	if s.action == Action.CLIMB:
		_climb(s, input, def, rules, arena)
	else:
		_move(s, input, def, rules, arena)
	_regenerate(s, def, rules)
	return events


static func spend_stamina(s: FighterState, amount: float, rules: CombatRules) -> void:
	s.stamina = maxf(0.0, s.stamina - amount)
	s.regen_delay = rules.regen_delay_ticks
	if s.stamina <= 0.0:
		s.exhausted = true


static func dodge_cost(s: FighterState, def: FighterDef, rules: CombatRules) -> float:
	var burden := rules.dodge_weight_cost * def.armor_weight + rules.load_dodge_cost * s.load
	return def.stamina * rules.dodge_cost_fraction * (1.0 + burden) * Edges.cost(s, Edges.Kind.DODGE)


## Yükün, içilen iksirin ve zeminin yürüyüşe etkisi; kapasitenin üstü yavaşlatır (9.17, 9.18, B19).
static func pace(s: FighterState, rules: CombatRules) -> float:
	var over := maxf(0.0, s.load - 1.0)
	return maxf(rules.load_min_speed, 1.0 - rules.load_over_speed * over) * rules.drink_speed[clampi(s.drinking, 0, 2)] \
			* (rules.gait_speed if s.gait != 0 else 1.0) * s.footing * (rules.drag_speed if is_dragging(s) else 1.0)


static func is_dragging(s: FighterState) -> bool:
	return s.tow != 0 or s.haul != 0


## Kol yarası saldırıyı pahalılaştırır (B3 Stamina, B9 Sonraki etkiler).
static func attack_cost(s: FighterState, attack: AttackDef, rules: CombatRules) -> float:
	return attack.stamina_cost * (1.0 + rules.wound_attack_cost * wound_effect(s, BodyZones.Zone.ARMS, rules))


## Yaranın 0..1 etkisi: küçük yaralar hissedilmez.
static func wound_effect(s: FighterState, zone: BodyZones.Zone, rules: CombatRules) -> float:
	return clampf(inverse_lerp(rules.wound_effect_from, 1.0, s.wounds[zone]), 0.0, 1.0)


## Savaş dışında bölgesel yaralar ve öz yorgunluğu yavaşça geçer (B9, 11.2). Dinlenme yeri bunu ek
## çağrılarla hızlandırır.
static func recover(s: FighterState, wound_ticks: float, fatigue_ticks: int, rules: CombatRules) -> void:
	for zone in s.wounds.size():
		s.wounds[zone] = maxf(0.0, s.wounds[zone] - rules.wound_heal * CombatRules.DT * wound_ticks)
	s.fatigue_ticks = maxi(0, s.fatigue_ticks - fatigue_ticks)


static func max_health(s: FighterState, def: FighterDef, rules: CombatRules) -> float:
	return def.health * (1.0 - rules.fatigue_health if s.fatigue_ticks > 0 else 1.0)


static func parry_length(rules: CombatRules) -> int:
	return rules.parry_startup_ticks + rules.parry_window_ticks + rules.parry_recovery_ticks


## Kullanılan yetenek; kullanmıyorsa null.
static func casting(s: FighterState, rules: CombatRules) -> AbilityDef:
	return rules.book.by_id(s.cast_id) if s.action == Action.CAST else null


## Yeteneği yarıda keser. Hazırlıkta kesilenin beklemesi kısalır, harcanan geri gelmez (9.6).
static func break_cast(s: FighterState, def: FighterDef, rules: CombatRules, events: Array[CombatEvent]) -> void:
	var ability := casting(s, rules)
	if ability.is_breakable_at(s.action_tick):
		var slot := rules.book.slot_of(s, def, ability)
		if slot >= 0:
			s.cooldowns[slot] = mini(s.cooldowns[slot], roundi(ability.cooldown * rules.interrupted_cooldown))
	var event := CombatEvent.create(CombatEvent.Type.INTERRUPTED, s.id, s.position)
	event.ability = ability.id
	events.append(event)
	s.start(Action.FREE, 0)


static func _count_down(s: FighterState, rules: CombatRules) -> void:
	s.combat_ticks = maxi(0, s.combat_ticks - 1)
	for slot in s.cooldowns.size():
		s.cooldowns[slot] = maxi(0, s.cooldowns[slot] - 1)
	Effects.count_down(s)
	s.pushed_ticks = maxi(0, s.pushed_ticks - 1)
	s.grip_wait = maxi(0, s.grip_wait - 1)
	s.stagger_grace = maxi(0, s.stagger_grace - 1)
	s.buffered_ticks = maxi(0, s.buffered_ticks - 1)
	if s.buffered_ticks == 0:
		s.buffered_button = 0
	s.dodge_chain_ticks = maxi(0, s.dodge_chain_ticks - 1)
	if s.dodge_chain_ticks == 0:
		s.dodge_chain = 0
	if s.poise_decay_delay > 0:
		s.poise_decay_delay -= 1
	else:
		s.poise_taken = maxf(0.0, s.poise_taken - rules.poise_decay * CombatRules.DT)


## Binek sırtında saldırı ve savunma yoktur: çatışma başlayınca ya da savaş tuşuna basılınca inilir (B17). Tuş yalnızca
## indirir, inerken vurulmaz.
static func _ride(s: FighterState, input: CombatInput) -> void:
	var pressed := input.buttons & ~s.held_buttons & ~(Press.SPRINT | Press.JUMP)
	if s.in_combat() or pressed != 0 or s.action != Action.FREE:
		s.mount = 0
		s.footing = minf(s.footing, 1.0)
		s.held_buttons = input.buttons


static func _buffer_buttons(s: FighterState, input: CombatInput, rules: CombatRules) -> void:
	var pressed := input.buttons & ~s.held_buttons
	s.held_buttons = input.buttons
	for button in BUFFERED:
		if pressed & button:
			s.buffered_button = button
			s.buffered_ticks = rules.buffer_ticks
			return


static func _advance_action(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		events: Array[CombatEvent]) -> void:
	if s.action == Action.FREE or s.action == Action.CLIMB:
		return
	if s.cast_hold > 0:
		s.cast_hold -= 1
		if s.cast_hold > 0:
			return
	s.action_tick += 1
	if s.action == Action.DRAW:
		_hold_draw(s, input, def, rules, events)
		return
	if s.action == Action.CAST:
		var ability := casting(s, rules)
		if ability.still and ability.is_breakable_at(s.action_tick) and s.action_tick > rules.cast_grace_ticks \
				and input.move.length() > 0.3:
			break_cast(s, def, rules, events)
			return
		if s.action_tick == ability.windup:
			events.append(_cast_event(CombatEvent.Type.CAST, s, ability))
	if s.action == Action.RELOAD:
		_advance_load(s, input, def, events)
		return
	if s.action == Action.SWAP and s.action_tick >= s.action_length:
		var other := s.loaded
		s.loaded = s.spare_loaded
		s.spare_loaded = other
		# 9.14: değişim beklemeyi sıfırlamaz; her silahın yeteneği kendi süresini taşır.
		var waiting := s.cooldowns[AbilityBook.Slot.WEAPON]
		s.cooldowns[AbilityBook.Slot.WEAPON] = s.cooldowns[AbilityBook.SPARE_COOLDOWN]
		s.cooldowns[AbilityBook.SPARE_COOLDOWN] = waiting
		events.append(CombatEvent.create(CombatEvent.Type.SWAPPED, s.id, s.position))
	if s.action == Action.THROW and s.action_tick == rules.throw_release_ticks:
		var event := CombatEvent.create(CombatEvent.Type.THROWN, s.id, s.position)
		event.item = Item.id_in(def.gear[ItemDef.Slot.WEAPON])
		events.append(event)
	if s.action == Action.ATTACK and s.action_tick == def.attacks[s.attack_index].windup:
		events.append(CombatEvent.create(CombatEvent.Type.SWING, s.id, s.position))
	if s.action != Action.BLOCK and s.action != Action.DOWN and s.action_tick >= s.action_length:
		s.start(Action.FREE, 0)


static func _cast_event(type: CombatEvent.Type, s: FighterState, ability: AbilityDef) -> CombatEvent:
	var event := CombatEvent.create(type, s.id, s.position)
	event.ability = ability.id
	return event


static func _denied(s: FighterState, lack: CombatEvent.Lack) -> CombatEvent:
	var event := CombatEvent.create(CombatEvent.Type.DENIED, s.id, s.position)
	event.zone = lack
	return event


## Aşamalı kurma: biten aşama kesintide korunur, kalan yerden sürer. Ağır arbalet yürürken kurulmaz (9.35, 9.36).
static func _advance_load(s: FighterState, input: CombatInput, def: FighterDef, events: Array[CombatEvent]) -> void:
	if Archery.is_loaded(s, def) or not def.loads_moving and input.move.length() > 0.3:
		s.start(Action.FREE, 0)
		return
	if s.action_tick < s.action_length:
		return
	s.loaded += 1
	var event := CombatEvent.create(CombatEvent.Type.LOADED, s.id, s.position)
	event.zone = s.loaded
	events.append(event)
	if Archery.is_loaded(s, def):
		s.start(Action.FREE, 0)
	else:
		s.start(Action.RELOAD, def.load_ticks[s.loaded])


## Yay: tuş bırakılınca ok çıkar. Uzun bekletmek stamina yer; tükenince yay iner (9.33, 9.34).
static func _hold_draw(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		events: Array[CombatEvent]) -> void:
	if def.load_ticks.is_empty() and s.action_tick > rules.draw_full_ticks + rules.draw_steady_ticks:
		spend_stamina(s, rules.draw_hold_cost * CombatRules.DT, rules)
		if s.exhausted:
			s.start(Action.FREE, 0)
			return
	if input.holds(Press.LIGHT) or not Archery.is_ready(s, rules):
		return
	var event := CombatEvent.create(CombatEvent.Type.SHOT, s.id, s.position)
	event.power = Archery.power_of(s, def, rules)
	s.loaded = 0
	event.yaw = s.yaw + Archery.sway(s, def, rules)
	events.append(event)
	s.start(Action.LOOSE, rules.loose_ticks)


static func _try_buffered(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		events: Array[CombatEvent]) -> void:
	var button := s.buffered_button
	var is_defence := button & DEFENCES != 0
	var skill := CombatInput.SKILLS.find(button)
	var is_rooted := s.effects[Effects.Status.ROOT] > 0
	var extra := 0.0
	match s.action:
		Action.FREE:
			pass
		Action.BLOCK:
			if button == Press.BLOCK:
				return
		Action.ATTACK:
			var attack := def.attacks[s.attack_index]
			if s.action_tick < attack.cancel_windup_ticks and is_defence:
				extra = def.cancel_cost
			elif s.action_tick < attack.cancel_recovery_tick:
				return
		Action.CAST:
			var current := casting(s, rules)
			if s.action_tick < current.windup + current.active + current.recovery / 2 \
					and not (is_defence and current.is_breakable_at(s.action_tick)):
				return
		Action.DRAW:
			if not is_defence:
				return
		Action.RELOAD:
			if button == Press.LIGHT:
				return
		Action.LOOSE:
			if not is_defence and skill < 0:
				return
		Action.STAGGER:
			# 9.3: yalnızca kontrol bozma, o da sersemletmede.
			if skill != AbilityBook.Slot.BREAK or s.effects[Effects.Status.STUN] == 0:
				return
		Action.HELD:
			# Öteki tuşları Grapple okur.
			if skill != AbilityBook.Slot.BREAK:
				return
		_:
			return

	if skill >= 0:
		_try_skill(s, skill, def, rules, events)
		return
	if button == Press.SWAP:
		s.buffered_button = 0
		# Yedek yeri boşsa eldeki saklanır (9.47); iki yer de boşsa yapacak iş yoktur.
		if def.gear[Inventory.SPARE] == 0 and def.gear[ItemDef.Slot.WEAPON] == 0:
			events.append(_denied(s, CombatEvent.Lack.NOTHING_THERE))
			return
		s.start(Action.SWAP, roundi(rules.swap_ticks * (rules.stow_small if def.is_small else 1.0) \
				* (rules.stow_large if def.gear[Inventory.SPARE] == 0 and not def.is_small else 1.0)))
		return
	if button == Press.THROW and def.throw == null:
		s.buffered_button = 0
		events.append(_denied(s, CombatEvent.Lack.NOTHING_THERE))
		return
	if def.attacks.is_empty() and (button == Press.LIGHT or button == Press.HEAVY):
		s.buffered_button = 0
		events.append(_denied(s, CombatEvent.Lack.NOTHING_THERE))
		return
	var is_draw := button == Press.LIGHT and def.shot != null
	if is_draw and not Archery.is_loaded(s, def):
		s.buffered_button = 0
		s.start(Action.RELOAD, def.load_ticks[s.loaded])
		return
	var attack_index := -1
	var cost := extra
	match button:
		Press.LIGHT:
			if is_draw:
				cost += rules.draw_cost if def.load_ticks.is_empty() else 0.0
			else:
				attack_index = _next_light(s, def, rules)
		Press.HEAVY:
			attack_index = def.heavy_index
		Press.SPECIAL:
			attack_index = input.choice if input.choice >= 0 else def.special_index
			if attack_index < 0:
				s.buffered_button = 0
				return
		Press.KICK:
			# Block'tayken tekme yerine iter.
			attack_index = def.shove_index if s.action == Action.BLOCK else def.kick_index
			if attack_index < 0 or not s.grounded:
				return
		Press.THROW:
			cost += def.throw.stamina_cost
		Press.GRAPPLE:
			cost += rules.grab_cost
			if def.kick_index < 0 or not s.grounded:
				return
		Press.DODGE:
			cost += dodge_cost(s, def, rules)
			if not s.grounded or s.dodge_chain >= rules.dodge_max_chain or is_rooted:
				return
		Press.PARRY:
			cost += rules.parry_cost * Edges.cost(s, Edges.Kind.GUARD)
		Press.JUMP:
			cost += rules.jump_cost
			if not s.grounded or s.action != Action.FREE or is_rooted:
				return
	if attack_index >= 0:
		cost += attack_cost(s, def.attacks[attack_index], rules)
	s.buffered_button = 0
	if s.exhausted or s.stamina < cost:
		events.append(_denied(s, CombatEvent.Lack.STAMINA))
		return
	if s.action == Action.CAST and casting(s, rules).is_breakable_at(s.action_tick):
		break_cast(s, def, rules, events)
	if cost > 0.0:
		spend_stamina(s, cost, rules)

	match button:
		Press.LIGHT when is_draw:
			s.start(Action.DRAW, 0)
		Press.THROW:
			s.start(Action.THROW, rules.throw_ticks)
		Press.GRAPPLE:
			s.start(Action.GRAB, rules.grab_ticks)
		Press.LIGHT, Press.HEAVY, Press.SPECIAL, Press.KICK:
			s.start(Action.ATTACK, def.attacks[attack_index].total())
			s.attack_index = attack_index
			events.append(CombatEvent.create(CombatEvent.Type.ATTACK_STARTED, s.id, s.position))
		Press.DODGE:
			s.start(Action.DODGE, rules.dodge_iframe_ticks + rules.dodge_recovery_ticks)
			s.dodge_chain += 1
			s.dodge_chain_ticks = s.action_length + rules.dodge_chain_reset_ticks
			var back := -s.forward()
			s.dodge_direction = input.move.normalized() if not input.move.is_zero_approx() else Vector2(back.x, back.z)
			events.append(CombatEvent.create(CombatEvent.Type.DODGED, s.id, s.position))
		Press.PARRY:
			s.start(Action.PARRY, parry_length(rules))
		Press.BLOCK:
			s.start(Action.BLOCK, 0)
		Press.JUMP:
			s.velocity.y = rules.jump_speed
			s.grounded = false
			events.append(CombatEvent.create(CombatEvent.Type.JUMPED, s.id, s.position))


static func _try_skill(s: FighterState, slot: int, def: FighterDef, rules: CombatRules, events: Array[CombatEvent]) -> void:
	s.buffered_button = 0
	var ability := rules.book.in_slot(s, def, slot)
	if ability == null:
		events.append(_denied(s, CombatEvent.Lack.NOTHING_THERE))
	elif s.effects[Effects.Status.SILENCE] > 0 and slot != AbilityBook.Slot.BREAK:
		events.append(_denied(s, CombatEvent.Lack.SILENCED))
	elif s.cooldowns[slot] > 0:
		events.append(_denied(s, CombatEvent.Lack.COOLDOWN))
	elif s.essence < ability.essence:
		events.append(_denied(s, CombatEvent.Lack.ESSENCE))
	elif ability.stamina > 0.0 and (s.exhausted or s.stamina < ability.stamina):
		events.append(_denied(s, CombatEvent.Lack.STAMINA))
	elif ability.blood > 0.0 and s.health <= ability.blood:
		events.append(_denied(s, CombatEvent.Lack.HEALTH))
	else:
		s.health -= ability.blood
		if ability.stamina > 0.0:
			spend_stamina(s, ability.stamina, rules)
		if ability.essence > 0.0:
			s.essence -= ability.essence
			s.essence_delay = rules.essence_delay_ticks
		s.cooldowns[slot] = ability.cooldown
		s.start(Action.CAST, ability.total())
		s.cast_id = ability.id
		events.append(_cast_event(CombatEvent.Type.CAST_STARTED, s, ability))
		if ability.windup == 0:
			events.append(_cast_event(CombatEvent.Type.CAST, s, ability))


static func _next_light(s: FighterState, def: FighterDef, rules: CombatRules) -> int:
	var place := def.light_chain.find(s.attack_index) if s.action == Action.ATTACK else -1
	var length := def.light_chain.size() - int(def.has_expert_blow and s.brawl < rules.brawl_expert)
	return def.light_chain[(place + 1) % length]


## Block basılı tutuldukça sürer; başka eylem bitince tuş hâlâ basılıysa geri gelir.
static func _hold_block(s: FighterState, input: CombatInput) -> void:
	var wants := input.holds(Press.BLOCK) and not s.exhausted
	if s.action == Action.BLOCK and not wants:
		s.start(Action.FREE, 0)
	elif s.action == Action.FREE and wants:
		s.start(Action.BLOCK, 0)


static func _turn(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules) -> void:
	var rate := rules.turn_rate
	match s.action:
		Action.ATTACK:
			rate = def.attacks[s.attack_index].turn_rate_at(s.action_tick)
		Action.CAST:
			rate = minf(rate, casting(s, rules).turn)
		Action.GRAB, Action.HOLD:
			rate = minf(rate, rules.hold_turn)
		Action.DODGE, Action.STAGGER, Action.DOWN, Action.HELD, Action.CLIMB:
			return
	s.yaw = wrapf(rotate_toward(s.yaw, input.aim_yaw, rate * CombatRules.DT), -PI, PI)


## Zıplama tuşunu bırakmayan, önündeki uygun yüzeye tutunur (10.10).
static func _grab_wall(s: FighterState, def: FighterDef, rules: CombatRules, arena: CombatArena) -> void:
	if s.exhausted or def.is_fixed or s.load > 1.0 or s.mount != 0 or s.effects[Effects.Status.ROOT] > 0:
		return
	var wall := arena.wall_ahead(s.position, s.forward(), def.radius() + rules.climb_reach)
	if wall and wall.top() - s.position.y > rules.climb_least and arena.may_climb(wall, s.position, rules.climb_free):
		s.start(Action.CLIMB, 0)


## İleri basınca çıkar, geri basınca iner, hiçbiri asılı durur. Tuş bırakılınca, soluk bitince ya da vurulup sendeleyince düşer.
static func _climb(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules, arena: CombatArena) -> void:
	s.sprinting = false
	var wall := arena.wall_ahead(s.position, s.forward(), def.radius() + rules.climb_reach)
	if not input.holds(Press.JUMP) or s.exhausted or wall == null or not arena.may_climb(wall, s.position, rules.climb_free):
		s.velocity = Vector3.ZERO
		s.start(Action.FREE, 0)
		return
	var has_rope := arena.has_rope(s.position, wall.top())
	var along := input.move.dot(Vector2(s.forward().x, s.forward().z))
	var way := signf(along) if absf(along) > 0.3 else 0.0
	s.velocity = Vector3(0, way * rules.climb_speed * (1.0 / rules.climb_rope if has_rope else 1.0), 0)
	s.position += s.velocity * CombatRules.DT
	spend_stamina(s, rules.climb_cost * (1.0 if way > 0.0 else rules.climb_hang) * (rules.climb_rope if has_rope else 1.0)
			* (1.0 + s.load) * CombatRules.DT, rules)
	var ground := arena.ground_height(s.position)
	if way > 0.0 and s.position.y >= wall.top() - CombatArena.STEP_HEIGHT:
		# Tepeye çekilir.
		s.position += s.forward() * (def.radius() + rules.climb_reach + 0.2)
		s.position.y = maxf(wall.top(), arena.ground_height(Vector3(s.position.x, wall.top(), s.position.z)))
		s.velocity = Vector3.ZERO
		s.grounded = true
		s.start(Action.FREE, 0)
	elif way < 0.0 and s.position.y <= ground:
		s.position.y = ground
		s.velocity = Vector3.ZERO
		s.grounded = true
		s.start(Action.FREE, 0)
	else:
		s.grounded = false


static func _move(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules, arena: CombatArena) -> void:
	var wish := input.move.limit_length(1.0)
	var forward := Vector2(s.forward().x, s.forward().z)
	var target := Vector2.ZERO
	var acceleration := rules.acceleration if s.grounded else rules.air_acceleration
	var is_rooted := s.effects[Effects.Status.ROOT] > 0 or def.is_fixed
	s.sprinting = false
	match s.action:
		Action.FREE:
			if s.focusing:
				wish = Vector2.ZERO
			s.sprinting = input.holds(Press.SPRINT) and not s.exhausted and s.grounded and not is_rooted \
					and s.load <= 1.0 and s.drinking == 0 and s.gait == 0 \
					and wish.length() > 0.5 and wish.normalized().dot(forward) > 0.5
			target = wish * (rules.sprint_speed if s.sprinting else rules.walk_speed)
			target *= 1.0 - rules.wound_speed * wound_effect(s, BodyZones.Zone.LEGS, rules)
			if wish.dot(forward) < 0.0:
				target *= rules.backward_factor
		Action.BLOCK:
			target = wish * rules.block_speed
		Action.PARRY:
			target = wish * rules.block_speed * 0.5
		Action.ATTACK:
			var attack := def.attacks[s.attack_index]
			match attack.phase_at(s.action_tick):
				AttackDef.Phase.ACTIVE:
					target = forward * attack.lunge / (attack.active * CombatRules.DT)
					acceleration = INF
				_:
					target = wish * rules.walk_speed * 0.3
		Action.CAST:
			var ability := casting(s, rules)
			target = wish * rules.walk_speed * ability.move
			if ability.dash != 0.0 and ability.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE:
				target = forward * ability.dash / (ability.active * CombatRules.DT)
				acceleration = INF
		Action.DRAW:
			target = wish * rules.walk_speed * rules.draw_move
		Action.GRAB, Action.HOLD:
			target = wish * rules.walk_speed * rules.hold_move
		Action.RELOAD:
			target = wish * rules.walk_speed * (rules.load_move if def.loads_moving else 0.0)
		Action.LOOSE, Action.SWAP, Action.THROW:
			target = wish * rules.walk_speed * 0.6
		Action.DODGE:
			var travel := maxf(0.4, 1.0 - rules.dodge_weight_distance * def.armor_weight - rules.load_dodge_distance * s.load)
			var fast := s.action_tick < rules.dodge_iframe_ticks
			var distance := rules.dodge_distance if fast else rules.dodge_recovery_distance
			var ticks := rules.dodge_iframe_ticks if fast else rules.dodge_recovery_ticks
			target = s.dodge_direction * distance * travel / (ticks * CombatRules.DT)
			acceleration = INF
		Action.STAGGER, Action.DOWN:
			acceleration = rules.stagger_friction
	if not is_inf(acceleration):
		target *= def.speed * pace(s, rules) * Effects.pace(s, rules)
	if s.pushed_ticks > 0 and not is_inf(acceleration):
		target = Vector2.ZERO
		acceleration = rules.stagger_friction
	if is_rooted:
		target = Vector2.ZERO
	var flat := Vector2(s.velocity.x, s.velocity.z)
	flat = target if is_inf(acceleration) else flat.move_toward(target, acceleration * CombatRules.DT)
	if s.sprinting:
		spend_stamina(s, rules.sprint_cost * (1.0 + rules.load_sprint_cost * s.load) * Edges.cost(s, Edges.Kind.RUN)
				* (rules.gallop_cost if s.mount != 0 else 1.0) * CombatRules.DT, rules)

	s.velocity = Vector3(flat.x, s.velocity.y - rules.gravity * CombatRules.DT, flat.y)
	s.position += s.velocity * CombatRules.DT
	if s.velocity.y > 0.0:
		var room := arena.ceiling(s.position) - def.height()
		if s.position.y > room:
			s.position.y = room
			s.velocity.y = 0.0
	var feet := s.position.y
	if s.grounded:
		s.position.y = arena.foothold(s.position, def.radius())
	s.position = arena.push_out(s.position, def.radius(), def.height())
	s.position.y = feet
	var ground := arena.ground_height(s.position)
	# Yokuş aşağı yürürken ayak yerden kesilmez.
	var snap := GROUND_SNAP if s.grounded and s.velocity.y <= 0.0 else 0.0
	s.grounded = s.position.y <= ground + snap
	if s.grounded:
		s.position.y = ground
		s.velocity.y = 0.0


static func _regenerate(s: FighterState, def: FighterDef, rules: CombatRules) -> void:
	if s.is_down():
		return
	if s.regen_delay > 0:
		s.regen_delay -= 1
	else:
		var rate := rules.regen_combat if s.in_combat() else rules.regen_rest
		if s.action == Action.BLOCK:
			rate *= rules.block_regen_factor
		if s.focusing:
			rate *= rules.focus_stamina_factor
		rate *= 1.0 - rules.wound_stamina_regen * wound_effect(s, BodyZones.Zone.HEAD, rules)
		if s.fatigue_ticks > 0:
			rate *= 1.0 - rules.fatigue_stamina_regen
		rate *= (1.0 - rules.chill_stamina_regen * s.chill) * (1.0 - rules.heat_stamina_regen * s.heat)
		s.stamina = minf(def.stamina, s.stamina + rate * CombatRules.DT)
	if s.essence_delay > 0:
		s.essence_delay -= 1
	elif def.essence > 0.0:
		var flow := (rules.essence_combat if s.in_combat() else rules.essence_rest) * Edges.gain(s, Edges.Kind.ESSENCE)
		if s.focusing:
			flow *= rules.focus_factor
		s.essence = minf(def.essence, s.essence + flow * CombatRules.DT)
	if s.stamina >= def.stamina * rules.exhausted_until:
		s.exhausted = false
	if not s.in_combat():
		# 9.21: yara doğal iyileşmeyi engeller.
		var healing := def.health * rules.rest_health_fraction * CombatRules.DT * Effects.healing(s, rules)
		healing *= 1.0 - rules.wound_health_regen * wound_effect(s, BodyZones.Zone.TORSO, rules)
		healing *= (1.0 - rules.chill_health_regen * s.chill) * (1.0 - rules.heat_health_regen * s.heat)
		s.health = maxf(s.health, minf(max_health(s, def, rules), s.health + healing))
		recover(s, 1.0, 1, rules)
