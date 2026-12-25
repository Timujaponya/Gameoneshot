class_name Grapple
extends RefCounted
## Boğuşma (9.40-9.44): kapma, tutarken vurma ve fırlatma, çırpınma, tersine çevirme. Kapmayı ve bedelini
## FighterStep başlatır; iki savaşçıyı birden ilgilendiren her karar buradadır. Durum FighterState'tedir.

const Action := FighterState.Action
const Press := CombatInput.Press
const Type := CombatEvent.Type


## Yeni kapmalar ve süren boğuşmalar. Dönen vuruşlar ötekilerle birlikte uygulanır.
static func step(world: CombatWorld, sight: Callable, events: Array[CombatEvent]) -> Array[Strike]:
	var strikes: Array[Strike] = []
	_seize(world, sight, events)
	for s: FighterState in world.fighters.values():
		if s.action != Action.HOLD and s.action != Action.HELD:
			continue
		var other: FighterState = world.fighters.get(s.grip)
		var is_whole := other != null and other.grip == s.id and other.action == (Action.HELD if s.action == Action.HOLD else Action.HOLD)
		if not is_whole:
			s.start(Action.FREE, 0)
		elif s.action == Action.HOLD:
			_wrestle(world, s, other, strikes, events)
	return strikes


## Boğuşmayı bitirir: ikisi de serbest kalır.
static func release(world: CombatWorld, s: FighterState, events: Array[CombatEvent]) -> void:
	var other: FighterState = world.fighters.get(s.grip)
	if other and other.grip == s.id and other.action in [Action.HOLD, Action.HELD]:
		other.start(Action.FREE, 0)
	s.start(Action.FREE, 0)
	events.append(CombatEvent.create(Type.RELEASED, s.id, s.position, other.id if other else -1))


## Becerinin 0..1 payı.
static func craft(s: FighterState, rules: CombatRules) -> float:
	return clampf(float(s.brawl) / rules.brawl_master, 0.0, 1.0)


## Yorulanın eli gevşer; becerisi üstün olan daha erken alır (9.45). Şansa bağlı değildir.
static func can_disarm(world: CombatWorld, s: FighterState, target: FighterState) -> bool:
	var rules := world.rules
	var def := world.defs[target.id]
	var limit := rules.disarm_stamina + rules.disarm_craft * (craft(s, rules) - craft(target, rules))
	return def.can_be_disarmed() and target.stamina <= def.stamina * limit


static func _seize(world: CombatWorld, sight: Callable, events: Array[CombatEvent]) -> void:
	var rules := world.rules
	# Önce herkesin tuttuğu bulunur: sonuç savaşçıların sırasına bağlı kalmaz.
	var grabs: Dictionary[int, int] = {}
	for s: FighterState in world.fighters.values():
		if s.action != Action.GRAB or s.action_tick != rules.grab_windup_ticks:
			continue
		var nearest := INF
		for seen: FighterState in sight.call(s):
			var target := world.fighters[seen.id]
			var away := s.position.distance_to(BodyShape.nearest(seen, s.position))
			if seen.id == s.id or away > rules.grab_range + world.defs[seen.id].radius() - BodyZones.RADIUS or away >= nearest \
					or s.angle_to_point(seen.position) > rules.grab_half_arc or not _may_hold(world, s, target) \
					or world.arena.first_hit(s.position + Vector3.UP, seen.position + Vector3.UP) != null:
				continue
			if world.is_invulnerable(seen) or world.is_invulnerable(target):
				world.note_evasion(target, s.id, events)
				continue
			nearest = away
			grabs[s.id] = target.id
	for id in grabs:
		var s := world.fighters[id]
		var target := world.fighters[grabs[id]]
		if grabs.get(target.id, 0) == id or target.action in [Action.HOLD, Action.HELD]:
			# İkisi de aynı anda uzandı ya da hedef başkasının elinde: kimse tutamaz.
			continue
		if target.action == Action.PARRY and target.angle_to_point(s.position) <= rules.parry_half_arc \
				and target.action_tick >= rules.parry_startup_ticks and target.action_tick < rules.parry_startup_ticks + rules.parry_window_ticks:
			target.start(Action.FREE, 0)
			events.append(CombatEvent.create(Type.PARRIED, target.id, s.position, id))
			world._stagger(s, rules.parry_stagger_ticks, target.id, events)
			continue
		if target.action == Action.CAST:
			FighterStep.break_cast(target, world.defs[target.id], rules, events)
		_clinch(world, s, target)
		events.append(CombatEvent.create(Type.GRABBED, id, target.position, target.id))


static func _may_hold(world: CombatWorld, s: FighterState, target: FighterState) -> bool:
	var def := world.defs[target.id]
	return not target.is_down() and not def.is_fixed and def.mass <= world.rules.grab_max_mass \
			and world.damage_share(s.id, target.id) > 0.0


static func _clinch(world: CombatWorld, holder: FighterState, held: FighterState) -> void:
	# İki eli dolu olan sıkı tutamaz (9.44).
	var length := world.rules.hold_ticks if world.defs[holder.id].has_free_hand else roundi(world.rules.hold_ticks * world.rules.hold_full_hands)
	holder.start(Action.HOLD, length)
	held.start(Action.HELD, length)
	holder.grip = held.id
	held.grip = holder.id
	held.focusing = false
	for s: FighterState in [holder, held]:
		s.buffered_button = 0
		s.combat_ticks = world.rules.in_combat_ticks


static func _wrestle(world: CombatWorld, s: FighterState, held: FighterState, strikes: Array[Strike], events: Array[CombatEvent]) -> void:
	var rules := world.rules
	var wanted := s.buffered_button
	var answer := held.buffered_button
	s.buffered_button = 0
	held.buffered_button = 0
	FighterStep.spend_stamina(s, rules.hold_cost * CombatRules.DT, rules)
	if s.exhausted or not _keep_close(world, s, held):
		release(world, s, events)
		return
	if _struggle(world, s, held, answer, events):
		return
	match wanted:
		Press.LIGHT when s.grip_wait == 0:
			# Kısa silah bu mesafede işler; uzun silahla ancak diz atılır (9.44).
			var def := world.defs[s.id]
			var attack := def.clinch if def.clinch else rules.knee
			s.grip_wait = rules.knee_ticks
			FighterStep.spend_stamina(s, attack.stamina_cost, rules)
			strikes.append(_strike(world, s, held, attack, 0 if def.clinch else CombatEvent.BRAWL))
		Press.HEAVY, Press.KICK:
			release(world, s, events)
			var attack := rules.slam if s.brawl >= rules.brawl_expert else rules.toss
			FighterStep.spend_stamina(s, attack.stamina_cost, rules)
			strikes.append(_strike(world, s, held, attack, CombatEvent.BRAWL))
		Press.PARRY when s.grip_wait == 0 and world.defs[held.id].can_be_disarmed():
			s.grip_wait = rules.knee_ticks
			FighterStep.spend_stamina(s, rules.disarm_cost, rules)
			if can_disarm(world, s, held):
				events.append(CombatEvent.create(Type.DISARMED, s.id, held.position, held.id))
			else:
				var event := CombatEvent.create(Type.DENIED, s.id, s.position)
				event.zone = CombatEvent.Lack.STILL_STRONG
				events.append(event)
		Press.GRAPPLE, Press.BLOCK, Press.DODGE:
			release(world, s, events)


## Tutulanın çabası (9.42): soluğu, becerisi ve zamanlaması. Bittiyse true.
static func _struggle(world: CombatWorld, s: FighterState, held: FighterState, button: int, events: Array[CombatEvent]) -> bool:
	var rules := world.rules
	var def := world.defs[held.id]
	var edge := craft(held, rules) - craft(s, rules)
	if button == Press.GRAPPLE:
		if held.action_tick <= rules.reverse_ticks * (1.0 + rules.reverse_craft * edge) and not held.exhausted:
			FighterStep.spend_stamina(held, rules.grab_cost, rules)
			_clinch(world, held, s)
			events.append(CombatEvent.create(Type.GRABBED, held.id, s.position, s.id))
			return true
		FighterStep.spend_stamina(held, rules.struggle_cost, rules)
	elif button == Press.DODGE:
		held.struggle += rules.struggle_step * lerpf(rules.struggle_tired, 1.0, held.stamina / def.stamina) * (1.0 + rules.struggle_craft * edge)
		FighterStep.spend_stamina(held, rules.struggle_cost, rules)
	if def.essence <= 0.0:
		# Yaratık tuşa basmaz, gücüyle çırpınır; ağır olan çabuk kurtulur.
		held.struggle += rules.struggle_beast * def.mass * CombatRules.DT
	if held.struggle < 1.0:
		return false
	release(world, s, events)
	world._stagger(s, rules.escape_stagger_ticks, held.id, events)
	return true


## Tutulan, tutanın önünde sürüklenir. Araya engel girdiyse false.
static func _keep_close(world: CombatWorld, s: FighterState, held: FighterState) -> bool:
	var def := world.defs[held.id]
	var wanted := s.position + s.forward() * (world.rules.hold_distance + def.front() - BodyZones.RADIUS)
	var at := world.arena.push_out(wanted, def.radius(), def.height())
	if absf(held.position.y - s.position.y) > 0.8 or Vector2(at.x - wanted.x, at.z - wanted.z).length() > 0.5:
		return false
	held.position = held.position.move_toward(Vector3(at.x, held.position.y, at.z), world.rules.hold_pull * CombatRules.DT)
	held.velocity = Vector3(s.velocity.x, held.velocity.y, s.velocity.z)
	held.yaw = wrapf(s.yaw + PI, -PI, PI)
	return true


static func _strike(world: CombatWorld, s: FighterState, held: FighterState, attack: AttackDef, code: int) -> Strike:
	var strike := Strike.new()
	strike.source = s.id
	strike.origin = s.position
	strike.attack = attack
	strike.ability = code
	strike.power = world.brawl_power(s) if code == CombatEvent.BRAWL else Edges.gain(s, Edges.Kind.WEAPON)
	strike.can_evade = false
	strike.can_crit = false
	strike.contact = BladeSweep.Contact.new()
	strike.contact.target = held
	strike.contact.zone = BodyZones.Zone.TORSO
	strike.contact.point = held.position + Vector3.UP
	strike.contact.facing_cos = 1.0
	return strike
