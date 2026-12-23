class_name CombatWorld
extends RefCounted
## Savaşçıların ve alanın bütün durumu. step() bir 60 Hz adımdır ve isabete burada karar verilir.
##
## Sonuç savaşçıların sırasına bağlı değildir: önce herkes hareket eder, sonra bütün temaslar
## toplanır, en son uygulanır. Bu yüzden karşılıklı isabet mümkündür (9.11).

const Action := FighterState.Action

var rules: CombatRules
var arena: CombatArena
var tick := 0
var fighters: Dictionary[int, FighterState] = {}
var defs: Dictionary[int, FighterDef] = {}
## Savaşçının partisi; 0 partisiz, eksi sayılar birbirine hiç vurmayan yaratık türleri. Aynı partidekilere hasar dost ateşi çarpanıyla işler (B4).
var parties: Dictionary[int, int] = {}
## Savaşçının bölgelerine şimdiye dek verilen can hasarı (B10 Bölgesel hasar); BodyZones.Zone sırasıyla.
var zone_damage: Dictionary[int, PackedFloat32Array] = {}
## Dost ateşi çarpanı (B4). risk verilirse çarpan hedefin bulunduğu bölgeden okunur (B17).
var friendly_fire := 1.0
var risk: RiskZones
## Gecikme telafisi için geçmiş; yalnızca sunucuda vardır.
var history: CombatHistory


func _init(combat_rules: CombatRules, combat_arena: CombatArena) -> void:
	rules = combat_rules
	arena = combat_arena


func add_fighter(id: int, def: FighterDef, position: Vector3, yaw: float = 0.0) -> FighterState:
	defs[id] = def
	fighters[id] = FighterState.new()
	reset_fighter(id, position, yaw)
	return fighters[id]


func remove_fighter(id: int) -> void:
	fighters.erase(id)
	defs.erase(id)
	parties.erase(id)
	zone_damage.erase(id)
	if history:
		history.forget(id)


func reset_fighter(id: int, position: Vector3, yaw: float) -> void:
	var fresh := FighterState.new()
	fresh.id = id
	fresh.position = position
	fresh.yaw = yaw
	fresh.health = defs[id].health
	fresh.stamina = defs[id].stamina
	fresh.kind = defs[id].kind
	fresh.gear = defs[id].gear.duplicate()
	fighters[id].apply_array(fresh.to_array())
	zone_damage[id] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if history:
		history.forget(id)


## Kuşanılan değişince: can ve durum korunur, zırh ve silah değerleri değişir.
func change_def(id: int, def: FighterDef) -> void:
	defs[id] = def
	fighters[id].gear = def.gear.duplicate()


## Yerdeki savaşçıyı ayağa kaldırır; yaraları kalır (B9 Sonraki etkiler).
func revive(id: int, helper: int) -> CombatEvent:
	var s := fighters[id]
	s.start(Action.FREE, 0)
	s.blood_ticks = 0
	s.poise_taken = 0.0
	s.health = defs[id].health * rules.revive_health
	return CombatEvent.create(CombatEvent.Type.REVIVED, helper, s.position, id)


## Kanı bitirir: bitirme darbesi, vazgeçme ya da kan kaybı (B9).
func kill(id: int, killer: int) -> CombatEvent:
	var s := fighters[id]
	s.blood_ticks = 0
	return CombatEvent.create(CombatEvent.Type.DIED, killer, s.position, id)


## Girdisi olmayan savaşçı yerinde durur ve baktığı yöne bakmayı sürdürür.
## seen_ticks: saldıranın ekranında rakiplerin gösterildiği adım. Verilirse hedeflerin yeri o andan
## alınır; block ve parry her zaman şimdiki durumdan okunur (TECH.md, Gecikme telafisi).
func step(inputs: Dictionary[int, CombatInput], seen_ticks: Dictionary[int, float] = {}) -> Array[CombatEvent]:
	tick += 1
	var events: Array[CombatEvent] = []
	var ids := fighters.keys()
	ids.sort()
	var old_position: Dictionary[int, Vector3] = {}
	var old_yaw: Dictionary[int, float] = {}
	for id: int in ids:
		var s := fighters[id]
		old_position[id] = s.position
		old_yaw[id] = s.yaw
		var input: CombatInput = inputs.get(id)
		if input == null:
			input = CombatInput.new()
			input.aim_yaw = s.yaw
		events.append_array(FighterStep.step(s, input, defs[id], rules, arena))
	_separate(ids, old_position)

	var hits: Array[Array] = []
	var targets: Array[FighterState] = []
	targets.assign(ids.map(func(id: int) -> FighterState: return fighters[id]))
	for attacker in targets:
		if attacker.action != Action.ATTACK:
			continue
		var attack := defs[attacker.id].attacks[attacker.attack_index]
		if attack.phase_at(attacker.action_tick) != AttackDef.Phase.ACTIVE:
			continue
		var seen := targets
		if history and seen_ticks.has(attacker.id):
			seen = _seen_by(attacker, seen_ticks[attacker.id], targets)
		if attack.is_area() and attacker.action_tick != attack.windup:
			continue
		var swept := _strike_area(attacker, attack, seen) if attack.is_area() \
				else _sweep(attacker, old_position[attacker.id], old_yaw[attacker.id], seen)
		for contact in swept.contacts:
			# Kaçış iki tarafın gözünden de geçerlidir: ne kaçan ne de vuran haksız sonuç görür.
			var shown_dodging := is_invulnerable(contact.target)
			contact.target = fighters[contact.target.id]
			if not shown_dodging and not is_invulnerable(contact.target) \
					and damage_share(attacker.id, contact.target.id) > 0.0:
				hits.append([attacker, attack, contact])
		if swept.wall_point != null:
			_end_swing(attacker, attack)
			events.append(CombatEvent.create(CombatEvent.Type.HIT_WALL, attacker.id, swept.wall_point))
	# Savunma, temas anındaki duruma göre okunur: aynı adımdaki başka bir vuruş onu bozmaz.
	var defences := hits.map(func(hit: Array) -> Action:
		var defence := _defence_against(hit[2].target, hit[0])
		# Yer sarsıntısı savuşturulacak bir silah değildir; block veya kaçış gerekir.
		return Action.FREE if hit[1].is_area() and defence == Action.PARRY else defence)
	for i in hits.size():
		_apply_hit(hits[i][0], hits[i][1], hits[i][2], defences[i], events)
	for s in targets:
		if s.is_down() and s.blood_ticks > 0:
			s.blood_ticks -= 1
			if s.blood_ticks == 0:
				events.append(kill(s.id, -1))
	if history:
		history.record(tick, targets)
	return events


## İstemci tahmini: yalnızca bir savaşçıyı ilerletir. Diğerleri engel sayılır, yerleri değişmez;
## isabete karar verilmez. Duvara çarpan saldırı burada da durur.
func predict(id: int, input: CombatInput, others: Array[FighterState]) -> Array[CombatEvent]:
	var s := fighters[id]
	var from := s.position
	var from_yaw := s.yaw
	var events := FighterStep.step(s, input, defs[id], rules, arena)
	for other in others:
		var moved := Vector2(other.velocity.x, other.velocity.z) * CombatRules.DT
		_shift(s, _separation(s, other, _flat(s.position - from), moved, defs[id].mass, defs[id].mass)[0])
	if s.action == Action.ATTACK:
		var attack := defs[id].attacks[s.attack_index]
		if attack.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE:
			var swept := _sweep(s, from, from_yaw, [])
			if swept.wall_point != null:
				_end_swing(s, attack)
				events.append(CombatEvent.create(CombatEvent.Type.HIT_WALL, id, swept.wall_point))
	return events


## Saldıranın hasarının hedefe işleyen payı: Inner Domain'de 0 (B7), parti dışına 1, partidekine bölgenin çarpanı (B4 Dost ateşi).
func damage_share(attacker_id: int, target_id: int) -> float:
	if arena.is_in_room(fighters[target_id].position):
		return 0.0
	var party: int = parties.get(attacker_id, 0)
	if party < 0 and party == parties.get(target_id, 0):
		return 0.0
	if party == 0 or party != parties.get(target_id, 0):
		return 1.0
	return risk.friendly_fire_at(fighters[target_id].position) if risk else friendly_fire


## Kaçışın dokunulmazlık penceresi: yalnızca anlık vuruş ve mermilere karşı (B3 Kaçış).
func is_invulnerable(s: FighterState) -> bool:
	return s.action == Action.DODGE and s.action_tick < rules.dodge_iframe_ticks


## Alanda duran sürekli hasar. Dokunulmazlık, block ve parry bunu engellemez (B3 Kaçış).
func apply_sustained_damage(target_id: int, amount: float) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	var target := fighters[target_id]
	if not target.is_down():
		target.combat_ticks = rules.in_combat_ticks
		_lose_health(target, amount, -1, events)
	return events


## Alan saldırısı: dairedekilere aynı anda vurur, arkasına saklanılan engel korur (9.23, B2 Fiziksel isabet).
func _strike_area(s: FighterState, attack: AttackDef, targets: Array[FighterState]) -> BladeSweep.Result:
	var result := BladeSweep.Result.new()
	var center := attack.area_center(s)
	for target in targets:
		if target.id == s.id or target.is_down() or _flat(target.position - center).length() > attack.area_radius \
				or absf(target.position.y - center.y) > BodyZones.HEIGHT:
			continue
		var chest := target.position + Vector3.UP
		if arena.first_hit(s.position + Vector3.UP, chest) != null:
			continue
		var contact := BladeSweep.Contact.new()
		contact.target = target
		contact.zone = BodyZones.Zone.TORSO
		contact.point = chest
		contact.facing_cos = 1.0
		result.contacts.append(contact)
	return result


func _sweep(s: FighterState, from: Vector3, from_yaw: float, targets: Array[FighterState]) -> BladeSweep.Result:
	var attack := defs[s.id].attacks[s.attack_index]
	var t0 := float(s.action_tick - attack.windup) / attack.active
	return BladeSweep.sweep(s, from, from_yaw, defs[s.id], t0, t0 + 1.0 / attack.active, targets, arena, _scales())


func _scales() -> Dictionary[int, float]:
	var scales: Dictionary[int, float] = {}
	for id in defs:
		if defs[id].scale != 1.0:
			scales[id] = defs[id].scale
	return scales


func _seen_by(attacker: FighterState, at: float, live: Array[FighterState]) -> Array[FighterState]:
	var oldest := float(tick - history.keep_ticks)
	var seen: Array[FighterState] = []
	for s in live:
		var past := history.sample(s.id, clampf(at, oldest, tick)) if s.id != attacker.id else null
		seen.append(past if past else s)
	return seen


## Savaşçılar iç içe geçmez (9.12). Yürüyen taraf geri itilir; duran taraf az itilir.
func _separate(ids: Array, old_position: Dictionary[int, Vector3]) -> void:
	for i in ids.size():
		var a := fighters[ids[i]]
		for j in range(i + 1, ids.size()):
			var b := fighters[ids[j]]
			# Birbirine uzak çiftler hesaba girmez; geniş haritada çoğu böyledir.
			if absf(a.position.x - b.position.x) > 2.0 or absf(a.position.z - b.position.z) > 2.0:
				continue
			var shifts := _separation(a, b, _flat(a.position - old_position[a.id]),
					_flat(b.position - old_position[b.id]), defs[a.id].mass, defs[b.id].mass)
			_shift(a, shifts[0])
			_shift(b, shifts[1])


## Çakışan iki savaşçının ayrılmak için kayması: [a, b].
func _separation(a: FighterState, b: FighterState, moved_a: Vector2, moved_b: Vector2, mass_a: float,
		mass_b: float) -> PackedVector2Array:
	var offset := _flat(b.position - a.position)
	var overlap := _radius(a.id) + _radius(b.id) - offset.length()
	if overlap <= 0.0 or a.is_down() or b.is_down() or absf(a.position.y - b.position.y) >= BodyZones.HEIGHT:
		return [Vector2.ZERO, Vector2.ZERO]
	var normal := offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
	var toward_b := moved_a.dot(normal)
	var toward_a := -moved_b.dot(normal)
	var share_b := 0.5
	if toward_b > toward_a + 0.001:
		share_b = rules.push_share
	elif toward_a > toward_b + 0.001:
		share_b = 1.0 - rules.push_share
	var weight_a := (1.0 - share_b) / mass_a
	var weight_b := share_b / mass_b
	share_b = weight_b / (weight_a + weight_b)
	return [-normal * overlap * (1.0 - share_b), normal * overlap * share_b]


func _radius(id: int) -> float:
	return defs[id].radius() if defs.has(id) else BodyZones.RADIUS


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _shift(s: FighterState, offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	s.position = arena.push_out(s.position + Vector3(offset.x, 0, offset.y), _radius(s.id), defs[s.id].height())


func _defence_against(target: FighterState, attacker: FighterState) -> Action:
	var angle := target.angle_to_point(attacker.position)
	if target.action == Action.PARRY and angle <= rules.parry_half_arc:
		var into := target.action_tick - rules.parry_startup_ticks
		if into >= 0 and into < rules.parry_window_ticks:
			return Action.PARRY
	if target.action == Action.BLOCK and target.action_tick >= rules.block_raise_ticks \
			and angle <= rules.block_half_arc:
		return Action.BLOCK
	return Action.FREE


func _apply_hit(attacker: FighterState, attack: AttackDef, contact: BladeSweep.Contact, defence: Action,
		events: Array[CombatEvent]) -> void:
	var target := contact.target
	if target.is_down():
		return
	attacker.hit_ids.append(target.id)
	attacker.combat_ticks = rules.in_combat_ticks
	target.combat_ticks = rules.in_combat_ticks
	if defence == Action.PARRY:
		target.start(Action.FREE, 0)
		events.append(CombatEvent.create(CombatEvent.Type.PARRIED, target.id, contact.point, attacker.id))
		_stagger(attacker, rules.parry_stagger_ticks, target.id, events)
		return

	var def := defs[target.id]
	var share := damage_share(attacker.id, target.id)
	var event := CombatEvent.create(CombatEvent.Type.HIT, attacker.id, contact.point, target.id)
	event.zone = contact.zone
	event.band = DamageRules.band_of(contact.facing_cos, rules)
	event.power = clampf(attack.poise_damage * share / 50.0, 0.0, 1.0)
	var behind := PI - target.angle_to_point(attacker.position) <= rules.back_half_arc
	var critical := DamageRules.critical_factor(contact.zone, behind, rules)
	var poise := attack.poise_damage * share
	var push := attack.knockback * share
	var guard_broken := false
	if defence == Action.BLOCK:
		var strength := DamageRules.block_strength(target.stamina / def.stamina, rules)
		event.type = CombatEvent.Type.BLOCKED
		# Kılıç karşılayan silahta durur; zayıf nokta ve açı avantajı kalmaz (9.11, 9.28).
		event.damage = DamageRules.health_damage(attack, def, BodyZones.Zone.ARMS, DamageRules.Band.SQUARE, 1.0, rules) \
				* (1.0 - rules.block_reduction * strength)
		poise *= lerpf(1.0, rules.block_poise_factor, strength)
		push *= 0.5
		FighterStep.spend_stamina(target, attack.block_cost * share, rules)
		guard_broken = target.stamina <= 0.0
		_end_swing(attacker, attack)
	else:
		event.damage = DamageRules.health_damage(attack, def, contact.zone, event.band, critical, rules)
		event.critical = critical > 1.0
	event.damage *= share
	if defence != Action.BLOCK:
		zone_damage[target.id][contact.zone] += event.damage
	events.append(event)

	var away := target.position - attacker.position
	away.y = 0.0
	if not away.is_zero_approx():
		target.velocity += away.normalized() * push / def.mass
		target.pushed_ticks = rules.push_ticks
	if def.bleeds:
		# Yara ağırlığı: hasar, bölge, tür ve önceki yaralar birlikte (B9).
		var wound: float = event.damage / def.health * rules.wound_zone[contact.zone] * rules.wound_type[attack.damage_type]
		target.wounds[contact.zone] = minf(1.0, target.wounds[contact.zone] + wound)
	_lose_health(target, event.damage, attacker.id, events)
	if target.is_down():
		return
	if guard_broken:
		events.append(CombatEvent.create(CombatEvent.Type.GUARD_BROKEN, attacker.id, contact.point, target.id))
		_stagger(target, rules.block_break_ticks, attacker.id, events)
	else:
		_take_poise(target, poise, defence == Action.BLOCK, attacker.id, events)


## Poise birikir; dolunca ya da tek ağır darbeyle sendeletir (9.7). Evre çarpanı 9.24'tür.
func _take_poise(target: FighterState, amount: float, blocked: bool, source: int, events: Array[CombatEvent]) -> void:
	if target.stagger_grace > 0:
		return
	if target.action == Action.ATTACK:
		var attack := defs[target.id].attacks[target.attack_index]
		amount *= rules.poise_phase_factor[attack.phase_at(target.action_tick)]
	target.poise_taken += amount
	target.poise_decay_delay = rules.poise_decay_delay_ticks
	if target.poise_taken >= defs[target.id].poise or (not blocked and amount >= rules.poise_instant):
		_stagger(target, rules.stagger_ticks, source, events)


func _stagger(s: FighterState, ticks: int, source: int, events: Array[CombatEvent]) -> void:
	if s.is_down():
		return
	s.start(Action.STAGGER, ticks)
	s.poise_taken = 0.0
	s.stagger_grace = ticks + rules.stagger_grace_ticks
	s.buffered_button = 0
	events.append(CombatEvent.create(CombatEvent.Type.STAGGERED, source, s.position, s.id))


func _lose_health(s: FighterState, amount: float, source: int, events: Array[CombatEvent]) -> void:
	s.health = maxf(0.0, s.health - amount)
	if s.health <= 0.0:
		s.start(Action.DOWN, 0)
		events.append(CombatEvent.create(CombatEvent.Type.DOWNED, source, s.position, s.id))
		s.blood_ticks = defs[s.id].bleed_ticks if defs[s.id].bleeds else 0
		if s.blood_ticks == 0:
			events.append(kill(s.id, source))


## Duran kılıç doğrudan toparlanmaya geçer.
func _end_swing(s: FighterState, attack: AttackDef) -> void:
	if s.action == Action.ATTACK:
		s.action_tick = attack.windup + attack.active
