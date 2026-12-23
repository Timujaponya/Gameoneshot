class_name Caster
extends RefCounted
## Yeteneklerin dünyadaki etkisi (B3 Cast tipleri): alan, ışın, mermi, kurulan alan, çağrı. Süreyi ve bedeli
## FighterStep yürütür; burası etki anında ne olduğuna karar verir. Durum tutmaz, hepsi CombatWorld'dedir.

const Type := CombatEvent.Type
const Status := Effects.Status
## Merminin elden çıktığı yükseklik ve uzaklık.
const HAND := Vector3(0, 1.35, -0.5)
const TRAP_HIT_RANGE := 1.9


## Bu adımda etki eden bütün yetenekler. sight: savaşçının gördüğü rakipler (gecikme telafisi).
static func release(world: CombatWorld, sight: Callable, events: Array[CombatEvent]) -> Array[Strike]:
	var strikes: Array[Strike] = []
	for s: FighterState in world.fighters.values():
		var ability := FighterStep.casting(s, world.rules)
		if ability == null or s.cast_hold > 0 or ability.phase_at(s.action_tick) != AttackDef.Phase.ACTIVE:
			continue
		var into := s.action_tick - ability.windup
		if ability.is_channel():
			# Çağrı kanalizenin sonunda gelir; ötekiler her vuruş aralığında yeniden isabet eder.
			if ability.shape == AbilityDef.Shape.SUMMON:
				if into == ability.active - 1:
					_summon(world, s, ability)
				continue
			if into % ability.every != 0:
				continue
			s.hit_ids.clear()
		elif into > 0 and (ability.dash <= 0.0 or ability.hit == null):
			continue
		match ability.shape:
			AbilityDef.Shape.SELF:
				_affect_self(world, s, ability)
			AbilityDef.Shape.AREA:
				_strike_area(world, s, ability, sight.call(s), into == 0, strikes, events)
			AbilityDef.Shape.BEAM:
				_strike_beam(world, s, ability, sight.call(s), strikes, events)
			AbilityDef.Shape.BOLT:
				_throw(world, s, ability)
			AbilityDef.Shape.FIELD:
				_place(world, s, ability)
			AbilityDef.Shape.SUMMON:
				_summon(world, s, ability)
	return strikes


## Yaydan çıkan ok (9.30). Hasar çekişle büyür, hız da öyle.
static func shoot(world: CombatWorld, s: FighterState, yaw: float, draw: float) -> void:
	var def := world.defs[s.id]
	var arrow := world.arrow_of(s.ammo if s.ammo_left > 0 else 0)
	var shot := Projectile.new()
	shot.attack = arrow.tip(def.shot)
	shot.arrow = arrow.item
	shot.gravity = def.shot_gravity
	shot.radius = def.shot_radius
	shot.left = def.shot_life
	shot.power = lerpf(world.rules.weak_draw, 1.0, draw) * Edges.gain(s, Edges.Kind.WEAPON)
	if arrow.item != 0:
		s.ammo_left -= 1
		world.spent_arrows.append(Vector2i(s.id, arrow.item))
	_launch(world, s, shot, yaw, world.rules.shot_rise, lerpf(def.shot_speed.x, def.shot_speed.y, draw))


## Uçan mermileri ilerletir; çarptıkları vuruş olur.
static func fly(world: CombatWorld, events: Array[CombatEvent]) -> Array[Strike]:
	var strikes: Array[Strike] = []
	for id: int in world.projectiles.keys():
		var shot := world.projectiles[id]
		var from := shot.fly()
		var wall: Variant = world.arena.first_hit(from, shot.position, true)
		if wall == null and shot.position.y <= world.arena.base_height(shot.position.x, shot.position.z):
			wall = shot.position
		var to: Vector3 = shot.position if wall == null else wall
		var contact := _first_touch(world, shot, from, to, events)
		if contact:
			world.projectiles.erase(id)
			_land(world, shot, contact.point)
			if shot.burst > 0.0:
				_burst(world, shot.source, contact.point, shot.burst, shot.attack, shot.power, shot.code(), strikes, events)
			else:
				strikes.append(_direct(shot, contact))
		elif wall != null:
			world.projectiles.erase(id)
			_land(world, shot, wall)
			if shot.burst > 0.0:
				_burst(world, shot.source, wall, shot.burst, shot.attack, shot.power, shot.code(), strikes, events)
				continue
			var event := CombatEvent.create(Type.HIT_WALL, shot.source, wall)
			event.ability = shot.code()
			events.append(event)
			var on_ground := (wall as Vector3).y <= world.arena.ground_height(wall + Vector3.UP * 0.1) + 0.15
			world.land_arrow(shot, wall, "ground" if on_ground else "wall")
		elif shot.left <= 0:
			world.projectiles.erase(id)
	return strikes


## Kuşatma mermisinin çarptığı yeri yapıların hesabına bırakır (Buildings.step).
static func _land(world: CombatWorld, shot: Projectile, at: Vector3) -> void:
	if shot.siege > 0.0:
		shot.position = at
		world.impacts.append(shot)


## Yerdeki alanlar: tuzak kurulur, basılınca çalışır ya da vurularak kırılır; kutsal alan aralıklarla işler.
static func tend_fields(world: CombatWorld, events: Array[CombatEvent]) -> Array[Strike]:
	var strikes: Array[Strike] = []
	for id: int in world.fields.keys():
		var field := world.fields[id]
		var ability := field.ability
		field.left -= 1
		if field.left <= 0:
			world.fields.erase(id)
			continue
		if ability.breaks and _is_struck(world, field):
			world.fields.erase(id)
			events.append(_field_event(Type.DISPELLED, field))
			continue
		if field.arm_left > 0:
			field.arm_left -= 1
			continue
		if ability.triggers:
			var victim := _stepped_on(world, field)
			if victim == null:
				continue
			world.fields.erase(id)
			if ability.burst > 0.0:
				_burst(world, field.source, field.position, ability.burst, ability.hit, field.power, ability.id, strikes, events)
			else:
				events.append(_field_event(Type.BURST, field))
				var strike := _strike(field.source, field.position, ability, victim, BodyZones.Zone.LEGS, victim.position + Vector3.UP * 0.2, field.power)
				strike.can_crit = false
				strikes.append(strike)
		elif not ability.hides and field.left % ability.every == 0:
			for s: FighterState in world.fighters.values():
				if s.is_down() or not field.covers(s):
					continue
				if world.is_ally(field.source, s.id):
					world.heal(s.id, ability.heal * field.power, field.source, ability.id, events)
				elif ability.hit:
					world.afflict(s, ability.hit.effects, field.source, events)
	return strikes


static func _affect_self(world: CombatWorld, s: FighterState, ability: AbilityDef) -> void:
	if ability.frees:
		# Yürüyen eylem korunur: silkinen yeteneğini sürdürür.
		for status in Effects.HARD:
			s.effects[status] = 0
	for status in ability.own_effects:
		Effects.apply(s, status as Status, ability.own_effects[status], world.defs[s.id], world.rules)


static func _strike_area(world: CombatWorld, s: FighterState, ability: AbilityDef, seen: Array[FighterState], is_first: bool,
		strikes: Array[Strike], events: Array[CombatEvent]) -> void:
	var center := s.position + s.forward() * ability.offset
	var power := world.ability_power(s, ability)
	if ability.self_heal > 0.0:
		world.heal(s.id, ability.self_heal * power, s.id, ability.id, events)
	for contact in world.area_contacts(s, center, ability.radius, ability.half_arc, ability.remote, seen):
		var target := world.fighters[contact.target.id]
		if ability.heal > 0.0 and world.is_ally(s.id, target.id):
			if is_first:
				world.heal(target.id, ability.heal * power, s.id, ability.id, events)
			continue
		if s.hit_ids.has(target.id):
			continue
		var is_dodging := not ability.is_channel() and world.is_invulnerable(contact.target)
		if is_dodging:
			world.note_evasion(target, s.id, events)
			continue
		s.hit_ids.append(target.id)
		var strike := _strike(s.id, center if ability.remote else s.position, ability, target, contact.zone, contact.point, power)
		strike.can_evade = not ability.is_channel()
		strike.can_crit = not ability.remote and not ability.is_channel()
		strikes.append(strike)


## Işın ilk canlıda ya da engelde durur.
static func _strike_beam(world: CombatWorld, s: FighterState, ability: AbilityDef, seen: Array[FighterState],
		strikes: Array[Strike], events: Array[CombatEvent]) -> void:
	var from := s.position + Vector3.UP * 1.2
	var to := from + (s.forward() * ability.length).rotated(s.forward().cross(Vector3.UP).normalized(), Archery.slope(s, world.arena, world.rules))
	var wall: Variant = world.arena.first_hit(from, to, true)
	if wall != null:
		to = wall
	var best: BladeSweep.Contact = null
	for target in seen:
		if target.id == s.id or target.is_down():
			continue
		var contact := Projectile.touch(from, to, ability.radius, target, world.defs[target.id].scale)
		if contact and (best == null or from.distance_to(contact.point) < from.distance_to(best.point)):
			best = contact
	if best == null:
		return
	var power := world.ability_power(s, ability)
	if world.is_ally(s.id, best.target.id):
		world.heal(best.target.id, ability.heal * power, s.id, ability.id, events)
		return
	var strike := _strike(s.id, s.position, ability, world.fighters[best.target.id], BodyZones.Zone.TORSO, best.point, power)
	strike.can_evade = false
	strike.can_crit = false
	strike.drain = ability.drain
	strikes.append(strike)


static func _throw(world: CombatWorld, s: FighterState, ability: AbilityDef) -> void:
	for i in ability.count:
		var shot := Projectile.new()
		shot.ability = ability.id
		shot.attack = ability.hit
		shot.gravity = ability.gravity
		shot.radius = ability.radius
		shot.burst = ability.burst
		shot.left = ability.life
		shot.power = world.ability_power(s, ability)
		_launch(world, s, shot, s.yaw + ability.spread * (i - (ability.count - 1) * 0.5), ability.rise, ability.speed)


static func _launch(world: CombatWorld, s: FighterState, shot: Projectile, yaw: float, rise: float, speed: float) -> void:
	var hand := s.position + HAND.rotated(Vector3.UP, yaw) * world.defs[s.id].scale
	# Duvarın dibinden atılan duvarın arkasında doğmaz.
	var blocked: Variant = world.arena.first_hit(Vector3(s.position.x, hand.y, s.position.z), hand)
	shot.source = s.id
	shot.position = hand if blocked == null else Vector3(s.position.x, hand.y, s.position.z)
	var angle := rise + Archery.slope(s, world.arena, world.rules)
	shot.velocity = Vector3(-sin(yaw) * cos(angle), sin(angle), -cos(yaw) * cos(angle)) * speed
	world.launch(shot)


static func _place(world: CombatWorld, s: FighterState, ability: AbilityDef) -> void:
	var mine: Array[int] = []
	for id: int in world.fields:
		if world.fields[id].source == s.id and world.fields[id].ability == ability:
			mine.append(id)
	if mine.size() >= ability.limit:
		world.fields.erase(mine.min())
	var field := Field.new()
	field.source = s.id
	field.ability = ability
	field.position = spot_ahead(world, s, ability.offset)
	field.left = ability.life
	field.arm_left = ability.arm
	field.power = world.ability_power(s, ability)
	world.add_field(field)


static func _summon(world: CombatWorld, s: FighterState, ability: AbilityDef) -> void:
	var call := CombatWorld.Summons.new()
	call.source = s.id
	call.ability = ability
	call.position = spot_ahead(world, s, ability.offset)
	call.yaw = s.yaw
	if ability.needs_body > 0.0:
		var body := world.body_near(s.position, ability.needs_body)
		if body == null:
			return
		# Kaldırılan beden bir daha kaldırılamaz.
		body.blood_ticks = -1
		call.position = body.position
	world.summons.append(call)


## Önündeki boş yer; arada engel varsa ayağının dibi.
static func spot_ahead(world: CombatWorld, s: FighterState, offset: float) -> Vector3:
	var at := s.position + s.forward() * offset
	if world.arena.first_hit(s.position + Vector3.UP, at + Vector3.UP) != null:
		at = s.position
	at = world.arena.push_out(at, 0.3, 1.0)
	at.y = world.arena.ground_height(at + Vector3.UP * 0.5)
	return at


static func _first_touch(world: CombatWorld, shot: Projectile, from: Vector3, to: Vector3,
		events: Array[CombatEvent]) -> BladeSweep.Contact:
	var best: BladeSweep.Contact = null
	for target: FighterState in world.fighters.values():
		if target.is_down() or absf(target.position.x - to.x) > 3.0 or absf(target.position.z - to.z) > 3.0 \
				or world.damage_share(shot.source, target.id) <= 0.0:
			continue
		var contact := Projectile.touch(from, to, shot.radius, target, world.defs[target.id].scale)
		if contact == null:
			contact = _on_shield(world, shot, from, to, target)
		if contact == null:
			continue
		if world.is_invulnerable(target):
			world.note_evasion(target, shot.source, events)
			continue
		if best == null or from.distance_to(contact.point) < from.distance_to(best.point):
			best = contact
	return best


## Pasif taşınan kalkan bedenden biraz taşar; oraya gelen mermiyi de tutar (9.28).
static func _on_shield(world: CombatWorld, shot: Projectile, from: Vector3, to: Vector3, target: FighterState) -> BladeSweep.Contact:
	var center: Variant = world.shield_center(target)
	if center == null:
		return null
	var near := Geometry3D.get_closest_point_to_segment(center, from, to)
	if near.distance_to(center) > world.defs[target.id].shield_radius + shot.radius:
		return null
	var contact := BladeSweep.Contact.new()
	contact.target = target
	contact.zone = BodyZones.Zone.ARMS
	contact.point = near
	contact.facing_cos = 1.0
	return contact


static func _direct(shot: Projectile, contact: BladeSweep.Contact) -> Strike:
	var strike := Strike.new()
	strike.source = shot.source
	strike.origin = contact.target.position - Vector3(shot.velocity.x, 0, shot.velocity.z).normalized() * 3.0
	strike.attack = shot.attack
	strike.contact = contact
	strike.power = shot.power
	strike.ability = shot.code()
	strike.projectile = shot
	return strike


static func _strike(source: int, origin: Vector3, ability: AbilityDef, target: FighterState, zone: int, point: Vector3,
		power: float) -> Strike:
	var strike := Strike.new()
	strike.source = source
	strike.origin = origin
	strike.attack = ability.hit if ability else null
	strike.power = power
	strike.ability = ability.id if ability else CombatEvent.SIEGE
	strike.contact = BladeSweep.Contact.new()
	strike.contact.target = target
	strike.contact.zone = zone
	strike.contact.point = point
	strike.contact.facing_cos = 1.0
	return strike


## Patlama: arkasına saklanılan engel korur (9.23).
static func _burst(world: CombatWorld, source: int, center: Vector3, radius: float, attack: AttackDef, power: float,
		ability: int, strikes: Array[Strike], events: Array[CombatEvent]) -> void:
	var event := CombatEvent.create(Type.BURST, source, center)
	event.ability = ability
	event.power = radius
	events.append(event)
	var eye := center + Vector3.UP * 0.4
	for target: FighterState in world.fighters.values():
		var chest := target.position + Vector3.UP
		if target.is_down() or Vector2(chest.x - center.x, chest.z - center.z).length() > radius \
				or absf(chest.y - center.y) > radius + 1.0 or world.damage_share(source, target.id) <= 0.0 \
				or world.arena.first_hit(eye, chest) != null:
			continue
		if world.is_invulnerable(target):
			world.note_evasion(target, source, events)
			continue
		var strike := _strike(source, center, world.rules.book.by_id(ability), target, BodyZones.Zone.TORSO, chest, power)
		strike.attack = attack
		strike.can_crit = false
		strikes.append(strike)


static func _stepped_on(world: CombatWorld, field: Field) -> FighterState:
	for s: FighterState in world.fighters.values():
		if not s.is_down() and field.covers(s) and not world.is_ally(field.source, s.id) \
				and world.damage_share(field.source, s.id) > 0.0:
			return s
	return null


## Kurulan şey kırılabilir (B3 Kurulumlu): yakınında ona dönük bir vuruş yeter.
static func _is_struck(world: CombatWorld, field: Field) -> bool:
	for s: FighterState in world.fighters.values():
		if s.action != FighterState.Action.ATTACK or world.is_ally(field.source, s.id):
			continue
		var attack := world.defs[s.id].attacks[s.attack_index]
		if attack.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE and s.position.distance_to(field.position) < TRAP_HIT_RANGE \
				and s.angle_to_point(field.position) < deg_to_rad(50.0):
			return true
	return false


static func _field_event(type: CombatEvent.Type, field: Field) -> CombatEvent:
	var event := CombatEvent.create(type, field.source, field.position)
	event.ability = field.ability.id
	event.power = field.ability.radius
	return event
