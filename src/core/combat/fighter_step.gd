class_name FighterStep
extends RefCounted
## Tek bir savaşçıyı girdisiyle bir adım ilerletir: eylem, stamina, dönüş ve hareket.
## Başka savaşçılara bakmaz; istemci kendi karakterini bununla tahmin edebilir.

const Action := FighterState.Action
const Press := CombatInput.Press
## Aynı adımda birden çok tuşa basılırsa savunma önce gelir.
const BUFFERED: Array[CombatInput.Press] = [Press.DODGE, Press.PARRY, Press.BLOCK, Press.SPECIAL, Press.HEAVY,
		Press.LIGHT, Press.JUMP]

const GROUND_SNAP := 0.12


static func step(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		arena: CombatArena) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	_count_down(s, rules)
	_buffer_buttons(s, input, rules)
	_advance_action(s, def, events)
	if s.buffered_button != 0:
		_try_buffered(s, input, def, rules, events)
	_hold_block(s, input)
	_turn(s, input, def, rules)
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
	return def.stamina * rules.dodge_cost_fraction * (1.0 + burden)


## Yükün ve içilen iksirin yürüyüşe etkisi; kapasitenin üstü yavaşlatır (9.17, 9.18, B19).
static func pace(s: FighterState, rules: CombatRules) -> float:
	var over := maxf(0.0, s.load - 1.0)
	return maxf(rules.load_min_speed, 1.0 - rules.load_over_speed * over) * rules.drink_speed[clampi(s.drinking, 0, 2)]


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


static func _count_down(s: FighterState, rules: CombatRules) -> void:
	s.combat_ticks = maxi(0, s.combat_ticks - 1)
	s.pushed_ticks = maxi(0, s.pushed_ticks - 1)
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


static func _buffer_buttons(s: FighterState, input: CombatInput, rules: CombatRules) -> void:
	var pressed := input.buttons & ~s.held_buttons
	s.held_buttons = input.buttons
	for button in BUFFERED:
		if pressed & button:
			s.buffered_button = button
			s.buffered_ticks = rules.buffer_ticks
			return


static func _advance_action(s: FighterState, def: FighterDef, events: Array[CombatEvent]) -> void:
	if s.action == Action.FREE:
		return
	s.action_tick += 1
	if s.action == Action.ATTACK and s.action_tick == def.attacks[s.attack_index].windup:
		events.append(CombatEvent.create(CombatEvent.Type.SWING, s.id, s.position))
	if s.action != Action.BLOCK and s.action != Action.DOWN and s.action_tick >= s.action_length:
		s.start(Action.FREE, 0)


static func _try_buffered(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules,
		events: Array[CombatEvent]) -> void:
	var button := s.buffered_button
	var is_defence := button == Press.DODGE or button == Press.PARRY or button == Press.BLOCK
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
		_:
			return

	if def.attacks.is_empty() and (button == Press.LIGHT or button == Press.HEAVY):
		s.buffered_button = 0
		events.append(CombatEvent.create(CombatEvent.Type.DENIED, s.id, s.position))
		return
	var attack_index := -1
	var cost := extra
	match button:
		Press.LIGHT:
			attack_index = _next_light(s, def)
		Press.HEAVY:
			attack_index = def.heavy_index
		Press.SPECIAL:
			attack_index = def.special_index
			if attack_index < 0:
				s.buffered_button = 0
				return
		Press.DODGE:
			cost += dodge_cost(s, def, rules)
			if not s.grounded or s.dodge_chain >= rules.dodge_max_chain:
				return
		Press.PARRY:
			cost += rules.parry_cost
		Press.JUMP:
			cost += rules.jump_cost
			if not s.grounded or s.action != Action.FREE:
				return
	if attack_index >= 0:
		cost += attack_cost(s, def.attacks[attack_index], rules)
	s.buffered_button = 0
	if s.exhausted or s.stamina < cost:
		events.append(CombatEvent.create(CombatEvent.Type.DENIED, s.id, s.position))
		return
	if cost > 0.0:
		spend_stamina(s, cost, rules)

	match button:
		Press.LIGHT, Press.HEAVY, Press.SPECIAL:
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


static func _next_light(s: FighterState, def: FighterDef) -> int:
	var place := def.light_chain.find(s.attack_index) if s.action == Action.ATTACK else -1
	return def.light_chain[(place + 1) % def.light_chain.size()]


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
		Action.DODGE, Action.STAGGER, Action.DOWN:
			return
	s.yaw = wrapf(rotate_toward(s.yaw, input.aim_yaw, rate * CombatRules.DT), -PI, PI)


static func _move(s: FighterState, input: CombatInput, def: FighterDef, rules: CombatRules, arena: CombatArena) -> void:
	var wish := input.move.limit_length(1.0)
	var forward := Vector2(s.forward().x, s.forward().z)
	var target := Vector2.ZERO
	var acceleration := rules.acceleration if s.grounded else rules.air_acceleration
	s.sprinting = false
	match s.action:
		Action.FREE:
			s.sprinting = input.holds(Press.SPRINT) and not s.exhausted and s.grounded \
					and s.load <= 1.0 and s.drinking == 0 \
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
		target *= def.speed * pace(s, rules)
	if s.pushed_ticks > 0 and not is_inf(acceleration):
		target = Vector2.ZERO
		acceleration = rules.stagger_friction
	var flat := Vector2(s.velocity.x, s.velocity.z)
	flat = target if is_inf(acceleration) else flat.move_toward(target, acceleration * CombatRules.DT)
	if s.sprinting:
		spend_stamina(s, rules.sprint_cost * (1.0 + rules.load_sprint_cost * s.load) * CombatRules.DT, rules)

	s.velocity = Vector3(flat.x, s.velocity.y - rules.gravity * CombatRules.DT, flat.y)
	s.position += s.velocity * CombatRules.DT
	s.position = arena.push_out(s.position, def.radius(), def.height())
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
		rate *= 1.0 - rules.wound_stamina_regen * wound_effect(s, BodyZones.Zone.HEAD, rules)
		if s.fatigue_ticks > 0:
			rate *= 1.0 - rules.fatigue_stamina_regen
		rate *= 1.0 - rules.chill_stamina_regen * s.chill
		s.stamina = minf(def.stamina, s.stamina + rate * CombatRules.DT)
	if s.stamina >= def.stamina * rules.exhausted_until:
		s.exhausted = false
	if not s.in_combat():
		# 9.21: yara doğal iyileşmeyi engeller.
		var healing := def.health * rules.rest_health_fraction * CombatRules.DT
		healing *= 1.0 - rules.wound_health_regen * wound_effect(s, BodyZones.Zone.TORSO, rules)
		healing *= 1.0 - rules.chill_health_regen * s.chill
		s.health = maxf(s.health, minf(max_health(s, def, rules), s.health + healing))
		recover(s, 1.0, 1, rules)
