class_name CombatWorld
extends RefCounted
## Savaşçıların ve alanın bütün durumu. step() bir 60 Hz adımdır ve isabete burada karar verilir.
##
## Sonuç savaşçıların sırasına bağlı değildir: önce herkes hareket eder, sonra bütün temaslar
## toplanır, en son uygulanır. Bu yüzden karşılıklı isabet mümkündür (9.11).

const Action := FighterState.Action
const Status := Effects.Status
## Kalkanın pasif durduğu yer.
const SHIELD_AT := Vector3(-0.3, 1.15, -0.35)
const SHIELD_HALF_ARC := 1.2
## Yeteneğin geçmişte arayacağı en uzak hedef; istemci zaten bundan ötesini görmez.
## REWIND_ROOM: hedefin geri alınan sürede gidebileceği en uzak yolun üstü.
const REWIND_ROOM := 16.0
const FAR_SIGHT := 60.0
## İtişmede bakılan karenin kenarı ve bir savaşçının bu adımda uzanabileceği yarıçap: çift eşiğinin yarısı, artı kayma payı.
const TOUCH_CELL := 8.0
const TOUCH := 1.5
## Yeniden doğan savaşçıda da kalanlar.
const LASTING: Array[StringName] = [&"party", &"master", &"path", &"mastery", &"edges", &"ammo", &"ammo_left", &"mark", &"brawl"]

class Summons:
	## Çağrılıp henüz dünyaya gelmemiş varlık; Servants yerine getirir.
	var source := 0
	var ability: AbilityDef
	## Her birinin geleceği yer.
	var spots: Array[Vector3] = []
	var yaw := 0.0


class Landed:
	## Yere, duvara ya da bedene saplanıp sağlam kalan ok (9.31).
	var item := 0
	var position := Vector3.ZERO


var rules: CombatRules
var arena: CombatArena
var tick := 0
var fighters: Dictionary[int, FighterState] = {}
var defs: Dictionary[int, FighterDef] = {}
## Savaşçının bölgelerine şimdiye dek verilen can hasarı (B10 Bölgesel hasar); BodyZones.Zone sırasıyla.
var zone_damage: Dictionary[int, PackedFloat32Array] = {}
## Dost ateşi çarpanı (B4). risk verilirse çarpan hedefin bulunduğu bölgeden okunur (B17).
var friendly_fire := 1.0
var risk: RiskZones
## Yerin rüzgârı: func(at: Vector3) -> Vector2, m/sn. Verilmezse hava durgundur.
var wind_at: Callable
## Gecikme telafisi için geçmiş; yalnızca sunucuda vardır.
var history: CombatHistory
var projectiles: Dictionary[int, Projectile] = {}
## Bu adımda çarpan kuşatma mermileri; position çarptığı yerdir.
var impacts: Array[Projectile] = []
## Bu adımda dünyaya değen elementler (Fires).
var scorches: Array[Scorch] = []
var fields: Dictionary[int, Field] = {}
var summons: Array[Summons] = []
var landed_arrows: Array[Landed] = []
## Bu adımda çantadan eksilecek oklar: (savaşçı, eşya numarası).
var spent_arrows: Array[Vector2i] = []
## Eşya numarası -> ok ucu; verilmezse yalnızca hasarsız uç farkı olan kaba ok bilinir.
var arrows: Dictionary[int, ArrowTip] = {}

var _next_id := 1
## Bu adımdaki en iri savaşçının ölçeği.
var _biggest := 1.0
## Savaşçı -> yanmayı ve zehri başlatan.
var _burners: Dictionary[int, int] = {}
var _poisoners: Dictionary[int, int] = {}
## Savaşçı -> son sayılan kaçışının başladığı adım.
var _evaded: Dictionary[int, int] = {}
## Muhafız -> vurabileceği savaşçılar; nezarettekiler. Society doldurur.
var sworn: Dictionary[int, Dictionary] = {}
var held: Dictionary[int, bool] = {}
## Darbe alır ama canı eksilmez; yalnızca test dünyasında (Admin).
var undying: Dictionary[int, bool] = {}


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
	sworn.erase(id)
	held.erase(id)
	undying.erase(id)
	zone_damage.erase(id)
	_burners.erase(id)
	_poisoners.erase(id)
	_evaded.erase(id)
	for shot in projectiles.keys():
		if projectiles[shot].source == id:
			projectiles.erase(shot)
	for field in fields.keys():
		if fields[field].source == id:
			fields.erase(field)
	if history:
		history.forget(id)


func reset_fighter(id: int, position: Vector3, yaw: float) -> void:
	var fresh := FighterState.new()
	fresh.id = id
	fresh.position = position
	fresh.yaw = yaw
	fresh.health = defs[id].health
	fresh.stamina = defs[id].stamina
	fresh.essence = defs[id].essence
	fresh.kind = defs[id].kind
	fresh.gear = defs[id].gear.duplicate()
	for field in LASTING:
		fresh.set(field, fighters[id].get(field))
	fighters[id].apply_array(fresh.to_array())
	zone_damage[id] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if history:
		history.forget(id)


## Kuşanılan değişince: can ve durum korunur, zırh ve silah değerleri değişir.
## Eldeki arbalet başka bir silahla değişince kurulu hâli kalkar; iki silahın yer değiştirmesi korur (9.35).
func change_def(id: int, def: FighterDef) -> void:
	var s := fighters[id]
	var hand := Item.id_in(def.gear[ItemDef.Slot.WEAPON])
	var spare := Item.id_in(def.gear[Inventory.SPARE])
	var old_hand := Item.id_in(defs[id].gear[ItemDef.Slot.WEAPON])
	var old_spare := Item.id_in(defs[id].gear[Inventory.SPARE])
	if hand != old_spare or spare != old_hand:
		s.loaded = s.loaded if hand == old_hand else 0
		s.spare_loaded = s.spare_loaded if spare == old_spare else 0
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
	scorches.clear()
	var events: Array[CombatEvent] = []
	var scales := _scales()
	_biggest = 1.0
	for scale: float in scales.values():
		_biggest = maxf(_biggest, scale)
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
		for event in FighterStep.step(s, input, defs[id], rules, arena):
			_begin(s, event, events)
	_separate(ids, old_position)

	var strikes: Array[Strike] = []
	var targets: Array[FighterState] = []
	targets.assign(ids.map(func(id: int) -> FighterState: return fighters[id]))
	for attacker in targets:
		if attacker.action != Action.ATTACK:
			continue
		var attack := defs[attacker.id].attacks[attacker.attack_index]
		if attack.phase_at(attacker.action_tick) != AttackDef.Phase.ACTIVE:
			continue
		if attacker.action_tick == attack.windup:
			for key in attack.casts:
				Caster.unleash(self, attacker, rules.book.by_key(key), events)
		if attack.is_gesture() or (attack.is_area() and attacker.action_tick != attack.windup):
			continue
		var seen := _sight(attacker, seen_ticks, targets, _strike_reach(attacker, attack))
		var swept := _strike_area(attacker, attack, seen) if attack.is_area() \
				else _sweep(attacker, old_position[attacker.id], old_yaw[attacker.id], seen, scales)
		for contact in swept.contacts:
			# Kaçış iki tarafın gözünden de geçerlidir: ne kaçan ne de vuran haksız sonuç görür.
			var shown_dodging := is_invulnerable(contact.target)
			contact.target = fighters[contact.target.id]
			if damage_share(attacker.id, contact.target.id) <= 0.0:
				continue
			if shown_dodging or is_invulnerable(contact.target):
				note_evasion(contact.target, attacker.id, events)
				continue
			var strike := Strike.new()
			strike.source = attacker.id
			strike.origin = attacker.position
			strike.attack = attack
			strike.contact = contact
			strike.swing = attacker
			strike.power = Edges.gain(attacker, Edges.Kind.WEAPON)
			if defs[attacker.id].is_brawl(attacker.attack_index):
				strike.power = brawl_power(attacker)
				strike.ability = CombatEvent.BRAWL
			strikes.append(strike)
		if swept.wall_point != null:
			_end_swing(attacker, attack)
			events.append(CombatEvent.create(CombatEvent.Type.HIT_WALL, attacker.id, swept.wall_point))
			if attack.crash > 0:
				_stagger(attacker, attack.crash, attacker.id, events)
	var sight := func(s: FighterState) -> Array[FighterState]: return _sight(s, seen_ticks, targets, FAR_SIGHT)
	strikes.append_array(Caster.release(self, sight, events))
	strikes.append_array(Grapple.step(self, sight, events))
	strikes.append_array(Caster.fly(self, events))
	strikes.append_array(Caster.tend_fields(self, events))
	# Savunma, temas anındaki duruma göre okunur: aynı adımdaki başka bir vuruş onu bozmaz.
	var defences := strikes.map(_defence_against)
	for i in strikes.size():
		if damage_share(strikes[i].source, strikes[i].contact.target.id) > 0.0:
			_apply(strikes[i], defences[i], events)
	if tick % Effects.HURT_EVERY == 0:
		_suffer(targets, events)
	for s in targets:
		# Bağlanan esirin kanaması durdurulmuştur (B9 canlı yakalama).
		if s.is_down() and s.blood_ticks > 0 and s.mark & FighterState.Mark.BOUND == 0:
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
		if _is_ghost(s) or _is_ghost(other):
			continue
		var moved := Vector2(other.velocity.x, other.velocity.z) * CombatRules.DT
		_shift(s, _separation(s, other, _flat(s.position - from), moved, defs[id].mass, defs[id].mass)[0])
	if s.action == Action.ATTACK:
		var attack := defs[id].attacks[s.attack_index]
		if attack.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE:
			var swept := _sweep(s, from, from_yaw, [], {})
			if swept.wall_point != null:
				_end_swing(s, attack)
				events.append(CombatEvent.create(CombatEvent.Type.HIT_WALL, id, swept.wall_point))
	return events


## Saldıranın hasarının hedefe işleyen payı: Inner Domain'de 0 (B7), kendine ve kendi çağrılarına 0,
## parti dışına 1, partidekine bölgenin çarpanı (B4 Dost ateşi).
func damage_share(attacker_id: int, target_id: int) -> float:
	if arena.is_haven(fighters[target_id].position) or lord_of(attacker_id) == lord_of(target_id):
		return 0.0
	# Nezarettekine vurulmaz, o da vuramaz; muhafız yalnızca peşinde olduğuna vurur (B14).
	if held.has(lord_of(attacker_id)) or held.has(lord_of(target_id)) \
			or (sworn.has(attacker_id) and not sworn[attacker_id].has(lord_of(target_id))):
		return 0.0
	var party := fighters[attacker_id].party if fighters.has(attacker_id) else 0
	if party < 0 and party == fighters[target_id].party:
		return 0.0
	if party == 0 or party != fighters[target_id].party:
		return 1.0
	return risk.friendly_fire_at(fighters[target_id].position) if risk else friendly_fire


## Çağrının sahibi; çağrı değilse kendisi.
func lord_of(id: int) -> int:
	return Relations.lord_of(fighters[id]) if fighters.has(id) else id


## İyileştirmenin işlediği: kendisi, çağrıları ve partisi. Düşman yaratıklar kendi aralarında da dosttur.
func is_ally(id: int, other: int) -> bool:
	return fighters.has(id) and Relations.is_friend(fighters[id], fighters[other])


## Kaçışın dokunulmazlık penceresi: yalnızca anlık vuruş ve mermilere karşı (B3 Kaçış).
func is_invulnerable(s: FighterState) -> bool:
	if s.action == Action.CAST:
		var ability := FighterStep.casting(s, rules)
		return ability.evades and ability.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE
	return s.action == Action.DODGE and s.action_tick < rules.dodge_iframe_ticks


## Dumanın içindeki, dışarıdaki yaratıklara görünmez.
func is_hidden(s: FighterState) -> bool:
	return fields.values().any(func(field: Field) -> bool: return field.ability.hides and field.covers(s))


## Kaçılan vuruş; bir kaçış bir kez sayılır.
func note_evasion(s: FighterState, attacker_id: int, events: Array[CombatEvent]) -> void:
	var began := tick - s.action_tick
	if _evaded.get(s.id, -1) == began:
		return
	_evaded[s.id] = began
	events.append(CombatEvent.create(CombatEvent.Type.EVADED, s.id, s.position, attacker_id))


## Rüzgâr kuşatma mermisini hemen, ok ve fırlatılan silahı uzun yoldan sonra sürükler; büyüyü etkilemez (9.30).
func launch(shot: Projectile) -> void:
	var is_solid := shot.ability == 0 or rules.book.by_id(shot.ability).with_weapon
	if wind_at.is_valid() and is_solid:
		var wind: Vector2 = wind_at.call(shot.position)
		shot.drift = Vector3(wind.x, 0, wind.y) * (rules.siege_windage if shot.siege > 0.0 else rules.shot_windage)
		shot.drift_from = 0.0 if shot.siege > 0.0 else rules.shot_windage_from
	shot.id = _take_id()
	projectiles[shot.id] = shot


func add_field(field: Field) -> void:
	field.id = _take_id()
	fields[field.id] = field


func arrow_of(item: int) -> ArrowTip:
	if not arrows.has(item):
		arrows[item] = ArrowTip.new()
	return arrows[item]


## Sağlam kalan ok geri alınabilir (9.31).
func land_arrow(shot: Projectile, at: Vector3, surface: String) -> void:
	if shot.arrow == 0 or not arrow_of(shot.arrow).keeps.has(surface):
		return
	var landed := Landed.new()
	landed.item = shot.arrow
	landed.position = at
	landed_arrows.append(landed)


## Kaldırılabilecek en yakın yaratık ölüsü; yoksa null.
func body_near(point: Vector3, reach: float) -> FighterState:
	var best: FighterState = null
	for s: FighterState in fighters.values():
		if s.party < 0 and s.master == 0 and s.is_down() and s.blood_ticks == 0 and s.position.distance_to(point) <= reach \
				and (best == null or s.position.distance_to(point) < best.position.distance_to(point)):
			best = s
	return best


func ability_power(s: FighterState, ability: AbilityDef) -> float:
	return Edges.gain(s, Edges.Kind.ABILITY) * (defs[s.id].weapon_power if ability.with_weapon else 1.0)


func brawl_power(s: FighterState) -> float:
	return defs[s.id].fist_power * (1.0 + rules.brawl_damage * s.brawl)


## Kalkan kaldırılmadan da öndeki mermiyi tutar; elindeki işle meşgulken tutmaz (9.28). Yoksa null.
func shield_center(s: FighterState) -> Variant:
	if defs[s.id].shield_radius <= 0.0 or s.action in [Action.ATTACK, Action.DODGE, Action.STAGGER, Action.DOWN, Action.SWAP,
			Action.GRAB, Action.HOLD, Action.HELD]:
		return null
	return s.to_world(SHIELD_AT)


func heal(id: int, amount: float, source: int, ability: int, events: Array[CombatEvent]) -> void:
	var s := fighters[id]
	var limit := FighterStep.max_health(s, defs[id], rules)
	var spell := rules.book.by_id(ability)
	if spell and spell.cleanses and not s.is_down():
		for status in Effects.FOUL:
			s.effects[status] = 0
	var healed := minf(amount * Effects.healing(s, rules), limit - s.health)
	if s.is_down() or healed <= 0.0:
		return
	s.health += healed
	var event := CombatEvent.create(CombatEvent.Type.HEALED, source, s.position, id)
	event.damage = healed
	event.ability = ability
	events.append(event)


## Süreli etkileri işler (9.1, 9.5). share: dost ateşinde süre de azalır.
func afflict(s: FighterState, effects: Dictionary[int, int], source: int, events: Array[CombatEvent]) -> void:
	var share := damage_share(source, s.id)
	if share <= 0.0:
		return
	s.combat_ticks = rules.in_combat_ticks
	for status in effects:
		var was_free := s.effects[status] == 0
		var ticks := Effects.apply(s, status as Status, roundi(effects[status] * share), defs[s.id], rules)
		if ticks <= 0:
			continue
		if status == Status.BURN:
			_burners[s.id] = source
		elif status == Status.POISON:
			_poisoners[s.id] = source
		elif status == Status.STUN and (s.action != Action.STAGGER or s.action_length - s.action_tick < ticks):
			_stagger(s, ticks, source, events)
		if was_free:
			var event := CombatEvent.create(CombatEvent.Type.AFFLICTED, source, s.position, s.id)
			event.zone = status
			events.append(event)


## Alanda duran sürekli hasar. Dokunulmazlık, block ve parry bunu engellemez (B3 Kaçış).
func apply_sustained_damage(target_id: int, amount: float) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	var target := fighters[target_id]
	if not target.is_down():
		target.combat_ticks = rules.in_combat_ticks
		_lose_health(target, amount, -1, events)
	return events


func _strike_area(s: FighterState, attack: AttackDef, targets: Array[FighterState]) -> BladeSweep.Result:
	var result := BladeSweep.Result.new()
	result.contacts = area_contacts(s, attack.area_center(s), attack.area_radius, PI, false, targets)
	return result


## Alandakiler: arkasına saklanılan engel korur (9.23, B2 Fiziksel isabet). is_remote: etki gökten iner, engel aranmaz.
func area_contacts(s: FighterState, center: Vector3, radius: float, half_arc: float, is_remote: bool,
		targets: Array[FighterState]) -> Array[BladeSweep.Contact]:
	var contacts: Array[BladeSweep.Contact] = []
	for target in targets:
		if target.id == s.id or target.is_down():
			continue
		var near := BodyShape.nearest(target, center)
		if _flat(near - center).length() > radius or absf(near.y - center.y) > BodyZones.HEIGHT:
			continue
		if half_arc < PI and s.angle_to_point(near) > half_arc:
			continue
		var chest := near + Vector3.UP
		if not is_remote and arena.first_hit(s.position + Vector3.UP, chest) != null:
			continue
		var contact := BladeSweep.Contact.new()
		contact.target = target
		contact.zone = BodyZones.Zone.TORSO
		contact.point = chest
		contact.facing_cos = 1.0
		contacts.append(contact)
	return contacts


func _sweep(s: FighterState, from: Vector3, from_yaw: float, targets: Array[FighterState], scales: Dictionary[int, float]) -> BladeSweep.Result:
	var attack := defs[s.id].attacks[s.attack_index]
	var t0 := float(s.action_tick - attack.windup) / attack.active
	return BladeSweep.sweep(s, from, from_yaw, defs[s.id], t0, t0 + 1.0 / attack.active, targets, arena, scales)


func _scales() -> Dictionary[int, float]:
	var scales: Dictionary[int, float] = {}
	for id in defs:
		if defs[id].scale != 1.0:
			scales[id] = defs[id].scale
	return scales


func _take_id() -> int:
	_next_id = _next_id % 60000 + 1
	return _next_id


## Savaşçının olayından dünyada doğanlar: ok, ölü arayan çağrı.
func _begin(s: FighterState, event: CombatEvent, events: Array[CombatEvent]) -> void:
	if event.type == CombatEvent.Type.SHOT:
		Caster.shoot(self, s, event.yaw, event.power)
	elif event.type == CombatEvent.Type.THROWN:
		Caster.throw_weapon(self, s, event.item)
	elif event.type == CombatEvent.Type.CAST_STARTED:
		var ability := rules.book.by_id(event.ability)
		if ability.needs_body > 0.0 and body_near(s.position, ability.needs_body) == null:
			# Ortada ölü yoksa yetenek hiç başlamamış sayılır.
			s.cooldowns[rules.book.slot_of(s, defs[s.id], ability)] = 0
			s.essence += ability.essence
			s.start(Action.FREE, 0)
			event.type = CombatEvent.Type.DENIED
			event.zone = CombatEvent.Lack.NO_BODY
	events.append(event)


func _is_ghost(s: FighterState) -> bool:
	return s.action == Action.CAST and rules.book.by_id(s.cast_id).ghost


## Yanma ve zehir: dokunulmazlık, block ve parry bunları durdurmaz (B3 Kaçış).
func _suffer(targets: Array[FighterState], events: Array[CombatEvent]) -> void:
	var share := Effects.HURT_EVERY * CombatRules.DT
	for s in targets:
		if s.is_down() or arena.is_haven(s.position):
			continue
		if s.effects[Status.PLAGUE] > 0:
			_spread_plague(s, targets, events)
		for pair: Array in [[Status.BURN, rules.burn_per_s, _burners], [Status.POISON, rules.poison_per_s, _poisoners]]:
			if s.effects[pair[0]] > 0 and not s.is_down():
				s.combat_ticks = rules.in_combat_ticks
				_lose_health(s, pair[1] * share, pair[2].get(s.id, -1), events)


## Veba vebalının yanındakine yarı süreyle geçer; sönene dek yayılır (B8 Plaguebringer).
func _spread_plague(from: FighterState, targets: Array[FighterState], events: Array[CombatEvent]) -> void:
	var source: int = _poisoners.get(from.id, -1)
	var left := from.effects[Status.PLAGUE] / 2
	if left < Effects.HURT_EVERY or not fighters.has(source):
		return
	for s in targets:
		if s.id != from.id and not s.is_down() and s.effects[Status.PLAGUE] == 0 and not is_ally(source, s.id) \
				and s.position.distance_to(from.position) <= rules.plague_range:
			afflict(s, {Status.POISON: left, Status.PLAGUE: left}, source, events)


## Silahın ya da alanın bu adımda değebileceği en uzak gövde merkezi; darbenin kendi elemesinden dar olamaz.
func _strike_reach(s: FighterState, attack: AttackDef) -> float:
	var def := defs[s.id]
	var reach := def.blade_length * def.scale + 2.0 * maxf(def.scale, _biggest)
	if attack.is_area():
		reach = maxf(reach, _flat(attack.area_center(s) - s.position).length() + attack.area_radius)
	return reach


## Saldıranın ekranındaki rakipler. within: o anda bundan uzakta duranlar verilmez; durumu geçmişten çıkarmak pahalıdır,
## bu yüzden önce yalnızca yerine bakılır.
func _sight(attacker: FighterState, seen_ticks: Dictionary[int, float], targets: Array[FighterState], within: float) -> Array[FighterState]:
	if history == null or not seen_ticks.has(attacker.id):
		return targets
	var at := clampf(seen_ticks[attacker.id], float(tick - history.keep_ticks), tick)
	return history.around(attacker.position, at, within, REWIND_ROOM, targets, attacker.id)


## Savaşçılar iç içe geçmez (9.12). Yürüyen taraf geri itilir; duran taraf az itilir. Çiftlere numara sırasıyla bakılır;
## kareler yalnızca uzaktakileri eler, sonucu değiştirmez.
func _separate(ids: Array, old_position: Dictionary[int, Vector3]) -> void:
	var cells: Dictionary[Vector2i, PackedInt32Array] = {}
	var crowded: Dictionary[Vector2i, bool] = {}
	for i in ids.size():
		var at := fighters[ids[i]].position
		# Her savaşçı, itilmeyle birlikte değebileceği karelerin hepsine yazılır.
		for x in range(floori((at.x - TOUCH) / TOUCH_CELL), floori((at.x + TOUCH) / TOUCH_CELL) + 1):
			for z in range(floori((at.z - TOUCH) / TOUCH_CELL), floori((at.z + TOUCH) / TOUCH_CELL) + 1):
				var cell := Vector2i(x, z)
				if cells.has(cell):
					cells[cell].append(i)
					crowded[cell] = true
				else:
					cells[cell] = PackedInt32Array([i])
	# Çift tek sayıdır, küçük sıra üstte: sayıların sırası çiftlerin sırasıdır.
	var pairs: Dictionary[int, bool] = {}
	for cell in crowded:
		var here := cells[cell]
		var spots: PackedVector3Array = []
		for i in here:
			spots.append(fighters[ids[i]].position)
		for k in here.size():
			var at := spots[k]
			var high := here[k] << 32
			for l in range(k + 1, here.size()):
				var other := spots[l]
				if absf(at.x - other.x) <= TOUCH * 2.0 and absf(at.z - other.z) <= TOUCH * 2.0:
					pairs[high | here[l]] = true
	for i in ids.size():
		# Uzun beden karelere sığmaz; bir dövüşte birkaç tanedir, herkesle denenir.
		if BodyShape.of(fighters[ids[i]]):
			for l in ids.size():
				if l != i:
					pairs[mini(i, l) << 32 | maxi(i, l)] = true
	if pairs.is_empty():
		return
	var radii: PackedFloat64Array = []
	for id: int in ids:
		radii.append(defs[id].extent())
	var ordered := PackedInt64Array(pairs.keys())
	ordered.sort()
	for pair in ordered:
		var a := fighters[ids[pair >> 32]]
		var b := fighters[ids[pair & 0xffffffff]]
		var gap := b.position - a.position
		var near := radii[pair >> 32] + radii[pair & 0xffffffff]
		if absf(gap.x) > near or absf(gap.z) > near or Vector2(gap.x, gap.z).length() >= near \
				or _is_ghost(a) or _is_ghost(b):
			continue
		var shifts := _separation(a, b, _flat(a.position - old_position[a.id]),
				_flat(b.position - old_position[b.id]), defs[a.id].mass, defs[b.id].mass)
		_shift(a, shifts[0])
		_shift(b, shifts[1])


## Çakışan iki savaşçının ayrılmak için kayması: [a, b].
func _separation(a: FighterState, b: FighterState, moved_a: Vector2, moved_b: Vector2, mass_a: float,
		mass_b: float) -> PackedVector2Array:
	var ends := BodyShape.closest(a, b)
	var offset := _flat(ends[1] - ends[0])
	if offset.is_zero_approx():
		offset = _flat(b.position - a.position) * 0.001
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


func _defence_against(strike: Strike) -> Action:
	var target := strike.contact.target
	var def := defs[target.id]
	var angle := target.angle_to_point(strike.origin)
	# Yer sarsıntısı, alev ve ışın savuşturulacak bir silah değildir; block veya kaçış gerekir.
	if strike.can_parry():
		if target.effects[Status.COUNTER] > 0 and angle <= rules.parry_half_arc:
			return Action.PARRY
		if target.action == Action.PARRY and angle <= rules.parry_half_arc:
			var into := target.action_tick - rules.parry_startup_ticks
			if into >= 0 and into < rules.parry_window_ticks:
				return Action.PARRY
	if target.action == Action.BLOCK and target.action_tick >= rules.block_raise_ticks \
			and angle <= (def.guard_half_arc if def.guard_half_arc > 0.0 else rules.block_half_arc):
		return Action.BLOCK
	return Action.FREE


func _apply(strike: Strike, defence: Action, events: Array[CombatEvent]) -> void:
	var target := strike.contact.target
	var attack := strike.attack
	var contact := strike.contact
	if target.is_down():
		return
	var attacker: FighterState = fighters.get(strike.source)
	if strike.swing:
		strike.swing.hit_ids.append(target.id)
	if attacker:
		attacker.combat_ticks = rules.in_combat_ticks
	target.combat_ticks = rules.in_combat_ticks
	if strike.projectile and defence != Action.FREE:
		# Delip geçen mermi de savunmada durur.
		projectiles.erase(strike.projectile.id)
	if defence == Action.PARRY:
		_parry(strike, events)
		return

	var def := defs[target.id]
	# 9.45: sendeleyenin yorgun eline inen tekme silahı düşürür.
	var is_kicked_loose := strike.swing != null and strike.swing.attack_index == defs[strike.source].kick_index and strike.swing.attack_index >= 0 \
			and target.action == Action.STAGGER and defence == Action.FREE and Grapple.can_disarm(self, strike.swing, target)
	var share := damage_share(strike.source, target.id)
	var event := CombatEvent.create(CombatEvent.Type.HIT, strike.source, contact.point, target.id)
	event.ability = strike.ability
	event.item = strike.projectile.item if strike.projectile else 0
	if strike.projectile and defence != Action.BLOCK and _is_shielded(target, strike.origin):
		# 9.28: pasif kalkan mermiyi durdurur; ağırlığı yine de yorar.
		event.type = CombatEvent.Type.BLOCKED
		events.append(event)
		FighterStep.spend_stamina(target, attack.block_cost * share * 0.5, rules)
		return
	event.zone = contact.zone
	event.band = DamageRules.band_of(contact.facing_cos, rules)
	event.power = clampf(attack.poise_damage * share / 50.0, 0.0, 1.0)
	var behind := PI - target.angle_to_point(strike.origin) <= rules.back_half_arc
	var critical := DamageRules.critical_factor(contact.zone, behind, rules) if strike.can_crit else 1.0
	var poise := attack.poise_damage * share
	var push := attack.knockback * share
	var guard_broken := false
	var armor_left := rules.sunder_armor if target.effects[Status.SUNDER] > 0 else 1.0
	var added: Dictionary[int, int] = {}
	if defence == Action.BLOCK:
		var strength := DamageRules.block_strength(target.stamina / def.stamina, rules)
		event.type = CombatEvent.Type.BLOCKED
		# Kılıç karşılayan silahta durur; zayıf nokta ve açı avantajı kalmaz (9.11, 9.28).
		var reduction := def.guard_reduction if def.guard_reduction > 0.0 else rules.block_reduction
		event.damage = DamageRules.health_damage(attack, def, BodyZones.Zone.ARMS, DamageRules.Band.SQUARE, 1.0, rules, armor_left) \
				* (1.0 - reduction * strength)
		poise *= lerpf(1.0, rules.block_poise_factor, strength)
		push *= 0.5
		FighterStep.spend_stamina(target, attack.block_cost * share * Edges.cost(target, Edges.Kind.GUARD), rules)
		guard_broken = target.stamina <= 0.0
		if strike.swing:
			_end_swing(strike.swing, attack)
	else:
		event.damage = DamageRules.health_damage(attack, def, contact.zone, event.band, critical, rules, armor_left)
		event.critical = critical > 1.0
		var blocked: Array[int] = []
		var had_burn := target.effects[Status.BURN] > 0
		event.damage *= Effects.mix(target, attack.damage_type, rules, added, blocked)
		for status in attack.effects:
			if not blocked.has(status):
				added[status] = maxi(added.get(status, 0), attack.effects[status])
		if attack.damage_type == "wind" and had_burn:
			_spread_fire(target, strike.source, events)
		if strike.swing and strike.source != target.id and strike.swing.attack_index == defs[strike.source].heavy_index:
			_charge_blow(strike.swing, defs[strike.source].strike_spell, added, blocked)
	event.damage *= share * strike.power
	if target.effects[Status.WARD] > 0:
		event.damage *= rules.ward_damage
	if defence != Action.BLOCK:
		zone_damage[target.id][contact.zone] += event.damage
	events.append(event)

	var away := target.position - strike.origin
	away.y = 0.0
	if not away.is_zero_approx() and push > 0.0 and not def.is_fixed:
		target.velocity += away.normalized() * push / def.mass
		target.pushed_ticks = rules.push_ticks
	if def.bleeds:
		# Yara ağırlığı: hasar, bölge, tür ve önceki yaralar birlikte (B9).
		var wound: float = event.damage / def.health * rules.wound_zone[contact.zone] * rules.wound_type[attack.damage_type]
		target.wounds[contact.zone] = minf(1.0, target.wounds[contact.zone] + wound)
	if strike.drain > 0.0 and attacker and not attacker.is_down():
		heal(attacker.id, minf(event.damage, target.health) * strike.drain, attacker.id, strike.ability, events)
	if strike.projectile and defence != Action.BLOCK:
		land_arrow(strike.projectile, target.position, "body")
	_lose_health(target, event.damage, strike.source, events)
	if target.is_down():
		return
	if guard_broken:
		events.append(CombatEvent.create(CombatEvent.Type.GUARD_BROKEN, strike.source, contact.point, target.id))
		_stagger(target, rules.block_break_ticks, strike.source, events)
	else:
		if defence != Action.BLOCK:
			_disturb_cast(target, poise, events)
			_disturb_grapple(target, poise, strike.source, events)
			if is_kicked_loose:
				events.append(CombatEvent.create(CombatEvent.Type.DISARMED, strike.source, target.position, target.id))
		_take_poise(target, poise, defence == Action.BLOCK, strike.source, events)
		afflict(target, added, strike.source, events)
	if defence != Action.BLOCK:
		_answer_blow(target, event.damage)


## Eşyadaki büyü: ağır vuruş isabet edince öz harcar ve etkisini hedefe ekler (B10). Rastlantı yoktur.
func _charge_blow(attacker: FighterState, spell: Spell, added: Dictionary[int, int], blocked: Array[int]) -> void:
	if spell and not blocked.has(spell.status) and _pay_spell(attacker, spell):
		added[spell.status] = maxi(added.get(spell.status, 0), spell.ticks)


## Zırhtaki büyü: ağır darbe yiyince kuşananı korur; sürerken yeniden tetiklenmez.
func _answer_blow(target: FighterState, damage: float) -> void:
	for spell in defs[target.id].hurt_spells:
		if damage >= spell.from_damage and target.effects[spell.status] == 0 and _pay_spell(target, spell):
			target.effects[spell.status] = spell.ticks


func _pay_spell(s: FighterState, spell: Spell) -> bool:
	if s.essence < spell.essence:
		return false
	s.essence -= spell.essence
	s.essence_delay = rules.essence_delay_ticks
	return true


## Kılıcı savuşturmak saldıranı sendeletir; mermiyi savuşturmak onu düşürür. Karşı duruş mermiyi
## baktığı yöne geri savurur.
func _parry(strike: Strike, events: Array[CombatEvent]) -> void:
	var target := strike.contact.target
	var is_counter := target.effects[Status.COUNTER] > 0
	if target.action == Action.PARRY:
		target.start(Action.FREE, 0)
	var event := CombatEvent.create(CombatEvent.Type.PARRIED, target.id, strike.contact.point, strike.source)
	event.ability = strike.ability
	events.append(event)
	if strike.swing:
		_stagger(strike.swing, rules.parry_stagger_ticks, target.id, events)
	elif is_counter:
		var shot := strike.projectile
		shot.source = target.id
		shot.hit_ids.clear()
		shot.velocity = target.forward() * shot.velocity.length()
		shot.position = target.position + Caster.HAND.rotated(Vector3.UP, target.yaw)
		shot.left = maxi(shot.left, CombatRules.TICK_RATE)
		launch(shot)


func _is_shielded(target: FighterState, origin: Vector3) -> bool:
	return shield_center(target) != null and target.angle_to_point(origin) <= SHIELD_HALF_ARC


## Yanana vuran rüzgâr ateşi çevredeki düşmanlara sıçratır (9.5).
func _spread_fire(from: FighterState, source: int, events: Array[CombatEvent]) -> void:
	for s: FighterState in fighters.values():
		if s.id != from.id and not s.is_down() and not is_ally(source, s.id) \
				and s.position.distance_to(from.position) <= rules.gust_range:
			afflict(s, {Status.BURN: rules.gust_burn_ticks}, source, events)


## Darbe hazırlığı keser, kanalizeyi uzatır; ağır darbe ikisini de keser (B3 Cast tipleri).
func _disturb_cast(s: FighterState, poise: float, events: Array[CombatEvent]) -> void:
	var ability := FighterStep.casting(s, rules)
	if ability == null or not ability.is_breakable_at(s.action_tick):
		return
	if poise >= rules.cast_break_poise:
		FighterStep.break_cast(s, defs[s.id], rules, events)
	elif ability.is_channel():
		var more := mini(rules.cast_hold_ticks, rules.cast_hold_max_ticks - s.cast_held)
		s.cast_hold += more
		s.cast_held += more


## Savunmasız yenen vuruş kapmayı boşa çıkarır; üçüncü birinin darbesi boğuşmayı çözer (9.43).
func _disturb_grapple(s: FighterState, poise: float, source: int, events: Array[CombatEvent]) -> void:
	if s.action == Action.GRAB:
		s.start(Action.FREE, 0)
	elif s.action in [Action.HOLD, Action.HELD] and source != s.grip and poise >= rules.grip_break_poise:
		Grapple.release(self, s, events)


## Poise birikir; dolunca ya da tek ağır darbeyle sendeletir (9.7). Evre çarpanı 9.24'tür.
func _take_poise(target: FighterState, amount: float, blocked: bool, source: int, events: Array[CombatEvent]) -> void:
	if target.stagger_grace > 0:
		return
	if target.action == Action.ATTACK:
		amount *= rules.poise_phase_factor[defs[target.id].attacks[target.attack_index].phase_at(target.action_tick)]
	elif target.action == Action.CAST:
		amount *= rules.poise_phase_factor[FighterStep.casting(target, rules).phase_at(target.action_tick)]
	elif target.focusing:
		amount *= rules.focus_poise
	target.poise_taken += amount
	target.poise_decay_delay = rules.poise_decay_delay_ticks
	if target.poise_taken >= defs[target.id].poise * Edges.gain(target, Edges.Kind.POISE) \
			or (not blocked and amount >= rules.poise_instant):
		_stagger(target, rules.stagger_ticks, source, events)


func _stagger(s: FighterState, ticks: int, source: int, events: Array[CombatEvent]) -> void:
	if s.is_down():
		return
	if s.action == Action.CAST:
		FighterStep.break_cast(s, defs[s.id], rules, events)
	s.start(Action.STAGGER, ticks)
	s.focusing = false
	s.poise_taken = 0.0
	s.stagger_grace = ticks + rules.stagger_grace_ticks
	s.buffered_button = 0
	events.append(CombatEvent.create(CombatEvent.Type.STAGGERED, source, s.position, s.id))


func _lose_health(s: FighterState, amount: float, source: int, events: Array[CombatEvent]) -> void:
	if undying.has(s.id):
		return
	s.health = maxf(0.0, s.health - amount)
	if s.health <= 0.0:
		# Kökleyen ya da sersemleten etkiyle düşen kolay bağlanır (B9 özel etkisizleştirme).
		var is_subdued := s.effects[Effects.Status.ROOT] > 0 or s.effects[Effects.Status.STUN] > 0
		s.start(Action.DOWN, 0)
		s.effects = Effects.none()
		s.focusing = false
		var downed := CombatEvent.create(CombatEvent.Type.DOWNED, source, s.position, s.id)
		downed.power = 1.0 if is_subdued else 0.0
		events.append(downed)
		s.blood_ticks = defs[s.id].bleed_ticks if defs[s.id].bleeds else 0
		if s.blood_ticks == 0:
			events.append(kill(s.id, source))


## Duran kılıç doğrudan toparlanmaya geçer.
func _end_swing(s: FighterState, attack: AttackDef) -> void:
	if s.action == Action.ATTACK:
		s.action_tick = attack.windup + attack.active
