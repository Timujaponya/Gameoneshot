class_name Engines
extends RefCounted
## Kuşatma araçları (9.59–9.64): kurulur, başına geçilir, fizikle atar ya da itilir, aşınır, sabote edilir, ele geçirilir.

const Kind := SiegeEngine.Kind
const Note := WorldPlayer.Note
const Press := CombatInput.Press
const Type := CombatEvent.Type
const SECOND := CombatRules.TICK_RATE

class Spec:
	## Bir türün denge değerleri.
	var parts := 1
	var item: ItemDef
	## null: mühimmat istemez.
	var ammo: ItemDef
	var speed := 0.0
	var gravity := 0.0
	var siege := 0.0
	var burst := 0.0
	var radius := 0.0
	var pitches := Vector2.ZERO
	var arc := 0.0
	var turn := 0.0
	var lift := 0.0
	## Tekerleklinin itilme hızı, m/sn.
	var pace := 0.0
	var move_wear := 0.0
	## Sıfırdan büyükse mermi değil darbedir ve bu kadar uzağa erişir, m.
	var thrust := 0.0
	var reload := 0
	var wear := 0.0
	var toughness := 0.0
	var attack := AttackDef.new()


var all: Dictionary[int, SiegeEngine] = {}

var _balance: Node
var _arena: CombatArena
var _specs: Array[Spec] = []
var _next_id := 1
var _day := 0
var _storm_wear := 0.0


func _init(balance: Node, arena: CombatArena) -> void:
	_balance = balance
	_arena = arena
	_day = CombatRules.to_ticks(balance.num("climate.day_s"))
	_storm_wear = balance.num("exposure.engine")
	var catalog := ItemCatalog.shared(balance)
	for key in SiegeEngine.KEYS:
		var path := "engines.%s." % key
		var spec := Spec.new()
		spec.parts = int(balance.num(path + "parts"))
		spec.item = catalog.by_key(balance.text(path + "item"))
		spec.turn = deg_to_rad(balance.num(path + "turn_deg_s")) * CombatRules.DT
		for name: String in ["toughness", "wear", "speed", "gravity", "siege", "burst", "radius", "pace", "move_wear", "thrust"]:
			if balance.has_value(path + name):
				spec.set(name, balance.num(path + name))
		if balance.has_value(path + "ammo"):
			spec.ammo = catalog.by_key(balance.text(path + "ammo"))
		if spec.pace == 0.0:
			spec.pitches = balance.num_range(path + "pitch_deg") * PI / 180.0
			spec.arc = deg_to_rad(balance.num(path + "arc_deg"))
			spec.lift = deg_to_rad(balance.num(path + "lift_deg_s")) * CombatRules.DT
		if spec.siege > 0.0:
			spec.reload = CombatRules.to_ticks(balance.num(path + "reload_s"))
			spec.attack.damage_type = balance.text(path + "type")
			for name: String in ["damage", "penetration", "poise_damage", "knockback", "block_cost"]:
				spec.attack.set(name, balance.num(path + name))
		_specs.append(spec)


func num(key: String) -> float:
	return _balance.num("engines." + key)


func spec_of(engine: SiegeEngine) -> Spec:
	return _specs[engine.kind]


## Bu eşya kurulunca çıkan araç; araç değilse -1.
func kind_of(item: ItemDef) -> int:
	return _specs.find_custom(func(spec: Spec) -> bool: return spec.item == item)


## Yüzü araca yakın olan; uymuyorsa null.
func near(at: Vector3, reach: float, fits: Callable = Callable()) -> SiegeEngine:
	var best: SiegeEngine = null
	for engine: SiegeEngine in all.values():
		var distance := engine.gap_to(at)
		if distance < reach and (not fits.is_valid() or fits.call(engine)):
			reach = distance
			best = engine
	return best


func is_ready(engine: SiegeEngine) -> bool:
	return engine.parts >= spec_of(engine).parts


func is_owner(world: GameWorld, engine: SiegeEngine, id: int) -> bool:
	var account := world.players[id].account if world.players.has(id) else world.crews.all[id].account
	var guild := world.society.hall.guilds.of(account) if engine.guild != 0 else null
	return engine.account == account or (guild != null and engine.guild == guild.id)


## Takımı önüne kurar; kurulmakta olan aynı aracın yanındaysa ona parça ekler (9.61). Eşyayı çağıran düşer.
func place(world: GameWorld, id: int, kind: Kind) -> Note:
	var s := world.combat.fighters[id]
	var spec := _specs[kind]
	if s.in_combat() or s.action != FighterState.Action.FREE or not s.grounded:
		return Note.ENGINE_BAD_GROUND
	var open := near(s.position, 2.5, func(one: SiegeEngine) -> bool:
		return one.kind == kind and not is_ready(one) and is_owner(world, one, id))
	if open:
		open.parts += 1
		open.is_whole = is_ready(open)
		open.raise(_arena)
		return Note.ENGINE_READY if is_ready(open) else Note.ENGINE_PART
	var size := SiegeEngine.SIZES[kind]
	var at := s.position + s.forward() * maxf(2.2, size.z * 0.5 + 0.9)
	at.y = _arena.base_height(at.x, at.z)
	if not _is_flat(at, maxf(size.x, size.z) * 0.5) or (kind != Kind.WAGON and world.layout.station_near(at, num("town_distance")) >= 0) \
			or near(at, 1.5) or _arena.is_in_room(at) or _arena.first_hit(s.position + Vector3.UP, at + Vector3.UP) != null:
		return Note.ENGINE_BAD_GROUND
	var account := world.players[id].account
	if kind == Kind.WAGON:
		if world.wagons.count_of(world, account) >= int(world.wagons.num("stable_max")):
			return Note.ENGINE_LIMIT
	elif all.values().filter(func(one: SiegeEngine) -> bool: return one.account == account and one.kind != Kind.WAGON).size() >= int(num("max_per_player")):
		return Note.ENGINE_LIMIT
	var engine := SiegeEngine.new()
	engine.kind = kind
	engine.account = account
	engine.guild = world.buildings.guild_id(world, id)
	engine.position = at
	engine.base_yaw = s.yaw
	engine.yaw = s.yaw
	engine.pitch = spec.pitches.x
	engine.reload_ticks = spec.reload
	engine.id = _next_id
	if kind == Kind.WAGON:
		engine.bed = world.wagons.new_bed()
	add(engine)
	return Note.ENGINE_READY if is_ready(engine) else Note.ENGINE_PART


func add(engine: SiegeEngine) -> void:
	_next_id = maxi(_next_id, engine.id + 1)
	engine.is_whole = is_ready(engine)
	engine.raise(_arena)
	all[engine.id] = engine


## Araba bu yere, bu yönde sığar mı.
func has_room(at: Vector3, yaw: float, kind: Kind) -> bool:
	var size := SiegeEngine.SIZES[kind]
	return _is_flat(at, maxf(size.x, size.z) * 0.5 + 0.3) and near(at, size.z) == null \
			and not _arena.is_taken(at + Vector3.UP * (size.y * 0.5 + 0.3), size, yaw, null)


func remove(engine: SiegeEngine) -> void:
	engine.lower(_arena)
	all.erase(engine.id)


## Çalışır aracın başına geçer; başında mürettebat varsa oyuncu kontrolü devralır (9.60).
func man(world: GameWorld, id: int, engine: SiegeEngine) -> bool:
	var s := world.combat.fighters[id]
	var is_relief := Crews.is_crewman(engine.crew) and not Crews.is_crewman(id)
	# Mürettebat alev alan araca yaklaşmaz.
	if engine.is_burning and Crews.is_crewman(id):
		return false
	if (engine.crew != 0 and not is_relief) or not is_ready(engine) or not is_owner(world, engine, id) or s.action != FighterState.Action.FREE:
		return false
	var at := _arena.push_out(engine.post(), BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = _arena.ground_height(at + Vector3.UP * 0.5)
	if at.distance_to(engine.position) > 3.5:
		return false
	if is_relief:
		leave(world, engine)
	if not Crews.is_crewman(id):
		world.crews.step_aside(engine)
	s.position = at
	s.velocity = Vector3.ZERO
	s.crew = engine.id
	engine.crew = id
	engine.held_buttons = Press.LIGHT | Press.HEAVY
	return true


func leave(world: GameWorld, engine: SiegeEngine) -> void:
	if world.combat.fighters.has(engine.crew):
		world.combat.fighters[engine.crew].crew = 0
	engine.crew = 0


func step(world: GameWorld, inputs: Dictionary[int, CombatInput], events: Array[CombatEvent]) -> void:
	for engine: SiegeEngine in all.values():
		if world.combat.tick % SECOND == 0:
			# 9.63: açıkta duran araç yıpranır, kötü havada daha hızlı; sökülüp taşınan yıpranmaz.
			var harsh := world.climate.sky_at(world.layout, engine.position).harsh()
			engine.durability -= num("open_wear_per_day") * (1.0 + _storm_wear * harsh) * SECOND / _day
			engine.ward = maxf(0.0, engine.ward - num("ward_fade_per_day") * SECOND / _day)
			if engine.durability <= 0.0:
				wreck(world, engine, -1, events)
				continue
		if engine.crew != 0:
			_work(world, engine, inputs.get(engine.crew), events)


## Başındakinin yönü ve hareket girdisi namluyu yavaşça çevirir (4.1-4); saldırı tuşu atar.
func _work(world: GameWorld, engine: SiegeEngine, input: CombatInput, events: Array[CombatEvent]) -> void:
	var s: FighterState = world.combat.fighters.get(engine.crew)
	if s == null or s.crew != engine.id or s.action != FighterState.Action.FREE or s.position.distance_to(engine.position) > 3.5 \
			or (input and input.holds(Press.DODGE)) or (engine.is_burning and Crews.is_crewman(engine.crew)):
		leave(world, engine)
		return
	var spec := spec_of(engine)
	var buttons := input.buttons if input else 0
	var pressed := buttons & ~engine.held_buttons
	engine.held_buttons = buttons
	if pressed & Press.HEAVY and engine.kind != Kind.WAGON and world.players.has(engine.crew) and world.crews.relieve(world, engine, engine.crew):
		return
	# Yanındaki her yardımcı doldurmayı ve itmeyi hızlandırır (9.60).
	var helpers := mini(int(num("max_helpers")), (world.players.keys() + world.crews.all.keys()).filter(func(id: int) -> bool:
		return id != engine.crew and is_owner(world, engine, id) and world.combat.fighters[id].action == FighterState.Action.FREE \
				and engine.gap_to(world.combat.fighters[id].position) < 2.0).size())
	if engine.is_wheeled():
		_roll(world, engine, s, input, helpers)
	else:
		_aim(engine, s, input, spec)
	if engine.is_sabotaged or spec.siege <= 0.0:
		return
	engine.reload_ticks = maxi(0, engine.reload_ticks - 1 - helpers)
	if pressed & Press.LIGHT and engine.reload_ticks == 0 and (spec.ammo == null or _take_ammo(world, engine, spec)):
		_fire(world, engine, spec, events)


## Oyuncu önce çantasından, sonra araca yüklenenden atar; mürettebatın yalnızca yüklenmişi vardır.
func _take_ammo(world: GameWorld, engine: SiegeEngine, spec: Spec) -> bool:
	var player: WorldPlayer = world.players.get(engine.crew)
	if player and player.inventory.consume(spec.ammo, 1) >= 0:
		world.sync_gear(engine.crew)
		return true
	if engine.stock > 0:
		engine.stock -= 1
		if engine.stock == 0 and player == null:
			world.tell_account(world.crews.all[engine.crew].account, Note.CREW_OUT_OF_AMMO, engine.kind)
		return true
	if player:
		player.tell(Note.NO_SIEGE_AMMO, spec.ammo)
	return false


## Oyuncunun yanındaki mühimmatı, sığdığı kadar, araca yükler.
func load_stock(world: GameWorld, engine: SiegeEngine, id: int) -> void:
	var ammo := spec_of(engine).ammo
	if ammo == null:
		return
	var inventory := world.players[id].inventory
	var amount := mini(int(num("stock_max")) - engine.stock, inventory.count_of(ammo))
	if amount > 0 and inventory.consume(ammo, amount) >= 0:
		engine.stock += amount
		world.sync_gear(id)


## Araçta kalan mühimmat ve kasadaki yük yere düşer; hiçbir şey kaybolmaz.
func _spill(world: GameWorld, engine: SiegeEngine) -> void:
	if engine.stock > 0:
		var at := engine.position + engine.forward() * -0.5
		world.objects.drop_item(Item.create(spec_of(engine).ammo, 1.0, engine.stock), at, world.combat.tick)
		engine.stock = 0
	if engine.bed:
		Mounts.spill(world, engine.bed, engine.position)


## Tekerlekli araç yerinden kıpırdayamıyor mu.
func is_stuck(world: GameWorld, engine: SiegeEngine) -> bool:
	var at := engine.position + engine.forward() * 0.04
	at.y = _arena.base_height(at.x, at.z)
	return engine.is_wheeled() and not _may_roll(world, engine, at, engine.yaw)


## Koçbaşının darbesinin değeceği bir şey var mı.
func has_target(world: GameWorld, engine: SiegeEngine) -> bool:
	var reach := spec_of(engine).thrust
	var tip := engine.position + Vector3.UP + engine.forward() * (SiegeEngine.SIZES[engine.kind].z * 0.5 + 0.02)
	return _arena.first_hit(tip, tip + engine.forward() * reach) != null or world.combat.fighters.values().any(func(s: FighterState) -> bool:
		return not s.is_down() and s.position.distance_to(tip + engine.forward() * reach * 0.5 + Vector3.DOWN) < reach \
				and world.combat.damage_share(engine.crew, s.id) > 0.0)


## Oyuncuda karakterin baktığı yön (4.1-4), mürettebatta bırakılan ayar.
static func _wanted_yaw(engine: SiegeEngine, s: FighterState) -> float:
	return engine.aim if Crews.is_crewman(engine.crew) else s.yaw


func _aim(engine: SiegeEngine, s: FighterState, input: CombatInput, spec: Spec) -> void:
	var goal := engine.base_yaw + clampf(angle_difference(engine.base_yaw, _wanted_yaw(engine, s)), -spec.arc, spec.arc)
	engine.yaw += clampf(angle_difference(engine.yaw, goal), -spec.turn, spec.turn)
	if input:
		var along := input.move.dot(Vector2(engine.forward().x, engine.forward().z))
		engine.pitch = clampf(engine.pitch + along * spec.lift, spec.pitches.x, spec.pitches.y)


## Tekerlekli araç başındakinin baktığı yöne ağır ağır döner, itildikçe yürür. Dik yamaç, engel ve önünde ayakta duran biri
## durdurur (9.61). Üstündekileri taşır.
func _roll(world: GameWorld, engine: SiegeEngine, s: FighterState, input: CombatInput, helpers: int) -> void:
	if input == null or engine.is_sabotaged:
		return
	var spec := spec_of(engine)
	var push := input.move.dot(Vector2(engine.forward().x, engine.forward().z))
	var heading := _wanted_yaw(engine, s)
	var steer := world.wagons.steer(world, engine, input)
	if not is_nan(steer.y):
		heading = steer.x
		push = steer.y
	var pace := 0.0
	if absf(push) > 0.3:
		pace = spec.pace * (1.0 + num("helper_push") * helpers) * s.footing * (1.0 if push > 0.0 else -0.5) * CombatRules.DT
		if engine.bed:
			pace *= world.wagons.pace_of(engine)
	var turn := clampf(angle_difference(engine.yaw, heading), -spec.turn, spec.turn)
	var has_moved := false
	for step: Vector2 in [Vector2(turn, pace), Vector2(0, pace), Vector2(turn, 0)]:
		if absf(step.x) < 0.0001 and step.y == 0.0:
			continue
		var facing := wrapf(engine.yaw + step.x, -PI, PI)
		var at := engine.position + Vector3.FORWARD.rotated(Vector3.UP, facing) * step.y
		at.y = _arena.base_height(at.x, at.z)
		if _may_roll(world, engine, at, facing):
			_carry(world, engine, at, facing)
			engine.durability = maxf(0.001, engine.durability - spec.move_wear * absf(step.y))
			has_moved = true
			break
	if not engine.route.is_empty():
		world.wagons.watch(world, engine, has_moved)
	s.position = engine.post()
	s.position.y = _arena.ground_height(s.position + Vector3.UP * 0.5)
	s.velocity = Vector3.ZERO


func _may_roll(world: GameWorld, engine: SiegeEngine, at: Vector3, facing: float) -> bool:
	var size := SiegeEngine.SIZES[engine.kind]
	var low := at.y
	var high := at.y
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var corner := at + Vector3(size.x * x, 0, size.z * z).rotated(Vector3.UP, facing)
			var ground := _arena.base_height(corner.x, corner.z)
			low = minf(low, ground)
			high = maxf(high, ground)
	if high - low > num("slope"):
		return false
	# Alçak eşik ve temel engel değildir; tekerlek üstünden geçer.
	var lift := Vector3.UP * (CombatArena.STEP_HEIGHT + 0.05)
	var body := Vector3(size.x, size.y - lift.y, size.z)
	var post := engine.post_at(at, facing)
	post.y = _arena.base_height(post.x, post.z)
	if _arena.is_taken(at + lift + Vector3.UP * body.y * 0.5, body, facing, engine) \
			or _arena.is_taken(post + lift + Vector3.UP * 0.6, Vector3(0.6, 1.2, 0.6), facing, engine) \
			or (engine.kind != Kind.WAGON and world.layout.station_near(at, num("town_distance")) >= 0):
		return false
	for other: FighterState in world.combat.fighters.values():
		if other.id == engine.crew or other.is_down() or engine.is_over_base(other.position) or absf(other.position.y - at.y) > size.y:
			continue
		var local := (other.position - at).rotated(Vector3.UP, -facing)
		if absf(local.x) < size.x * 0.5 + BodyZones.RADIUS and absf(local.z) < size.z * 0.5 + BodyZones.RADIUS:
			# Yandan ve arkadan değen değil, gidilen yönde duran durdurur.
			var before := engine.to_local(other.position)
			if absf(local.z) - absf(before.z) < -0.0001 and absf(before.x) < size.x * 0.5 + 0.1:
				return false
	return true


func _carry(world: GameWorld, engine: SiegeEngine, at: Vector3, facing: float) -> void:
	var turned := angle_difference(engine.base_yaw, facing)
	for other: FighterState in world.combat.fighters.values():
		if other.id != engine.crew and engine.is_over_base(other.position) and other.position.y > engine.position.y + 0.15 \
				and other.position.y < engine.position.y + SiegeEngine.SIZES[engine.kind].y + 1.5:
			other.position = at + (other.position - engine.position).rotated(Vector3.UP, turned)
	engine.position = at
	engine.yaw = facing
	engine.base_yaw = facing
	engine.shift_boxes(_arena)


func _fire(world: GameWorld, engine: SiegeEngine, spec: Spec, events: Array[CombatEvent]) -> void:
	var size := SiegeEngine.SIZES[engine.kind]
	var shot := Projectile.new()
	shot.source = engine.crew
	shot.engine = engine.kind + 1
	shot.attack = spec.attack
	shot.siege = spec.siege
	shot.burst = spec.burst
	shot.radius = spec.radius
	shot.gravity = spec.gravity
	shot.left = SECOND * 12
	shot.position = engine.position + Vector3.UP * (size.y + 0.4) + engine.forward() * (size.z * 0.5 + 0.3)
	if spec.thrust > 0.0:
		# Koçbaşının darbesi: önündeki ilk şeye değen, menzili kısa bir vuruş.
		shot.left = ceili(spec.thrust / spec.speed * SECOND)
		shot.position = engine.position + Vector3.UP + engine.forward() * (size.z * 0.5 + 0.05)
	shot.velocity = (engine.forward() * cos(engine.pitch) + Vector3.UP * sin(engine.pitch)) * spec.speed
	world.combat.launch(shot)
	var event := CombatEvent.create(Type.SHOT, engine.crew, shot.position)
	event.ability = CombatEvent.SIEGE
	events.append(event)
	engine.reload_ticks = spec.reload
	engine.durability -= spec.wear
	if engine.durability <= 0.0:
		wreck(world, engine, -1, events)


func hurt(world: GameWorld, engine: SiegeEngine, damage: float, type: String, source: int, events: Array[CombatEvent]) -> void:
	if not all.has(engine.id):
		return
	var lord := world.combat.lord_of(source)
	if world.players.has(lord) and not is_owner(world, engine, lord):
		world.society.on_tamper(world, lord, engine)
	if engine.ward > 0.0:
		# Büyülü koruma önce kendisi erir (9.62).
		var held := minf(damage, engine.ward * num("ward_strength"))
		engine.ward = maxf(0.0, engine.ward - held / num("ward_strength"))
		if engine.ward < 0.01:
			engine.ward = 0.0
		damage -= held
	engine.durability -= damage * _balance.num("building.against.wood." + type) / spec_of(engine).toughness
	if engine.durability <= 0.0:
		wreck(world, engine, source, events)


## Dağılır; mühimmatı yere saçılır.
func wreck(world: GameWorld, engine: SiegeEngine, source: int, events: Array[CombatEvent]) -> void:
	leave(world, engine)
	_spill(world, engine)
	remove(engine)
	var event := CombatEvent.create(Type.CRUMBLED, source, engine.position + Vector3.UP * 0.6)
	event.power = 1.0
	events.append(event)


## Başı boş düşman aracı alır (9.62).
func seize(world: GameWorld, id: int, engine: SiegeEngine) -> void:
	if engine.crew != 0 or is_owner(world, engine, id):
		return
	world.society.on_tamper(world, id, engine, Law.Crime.THEFT)
	if _breaks_ward(world, id, engine):
		return
	engine.account = world.players[id].account
	engine.guild = world.buildings.guild_id(world, id)
	world.players[id].tell(Note.ENGINE_SEIZED)


## Mekanizmayı görünür biçimde bozar (9.64).
func sabotage(world: GameWorld, id: int, engine: SiegeEngine) -> void:
	if engine.is_sabotaged or is_owner(world, engine, id):
		return
	world.society.on_tamper(world, id, engine)
	if _breaks_ward(world, id, engine):
		return
	engine.is_sabotaged = true
	engine.durability = minf(engine.durability, num("sabotaged_at"))
	leave(world, engine)
	world.players[id].tell(Note.ENGINE_SABOTAGED)


## Korunan araca ilk el uzatan korumayı kırar, işi baştan yapması gerekir (9.62).
func _breaks_ward(world: GameWorld, id: int, engine: SiegeEngine) -> bool:
	if engine.ward <= 0.0:
		return false
	engine.ward = 0.0
	world.players[id].tell(Note.WARD_BROKEN)
	return true


## Mührü yanındaki kendi aracına işler. Eşyayı çağıran düşer.
func seal(world: GameWorld, id: int) -> bool:
	var s := world.combat.fighters[id]
	var engine := near(s.position, 2.5, func(one: SiegeEngine) -> bool: return is_owner(world, one, id) and is_ready(one) and one.ward < 0.9)
	if engine == null or s.in_combat():
		world.players[id].tell(Note.WARD_NOWHERE)
		return false
	engine.ward = 1.0
	world.players[id].tell(Note.WARD_SET)
	return true


func can_mend(world: GameWorld, engine: SiegeEngine, id: int) -> bool:
	return is_owner(world, engine, id) and engine.can_mend(world.combat.fighters[id].in_combat(), _balance)


func mend(world: GameWorld, id: int, engine: SiegeEngine) -> bool:
	var is_patch := world.combat.fighters[id].in_combat()
	var wood := ItemCatalog.shared(_balance).by_key("wood")
	if not can_mend(world, engine, id):
		return false
	if world.players[id].inventory.consume(wood, int(num("mend_wood"))) < 0:
		world.players[id].tell(Note.NO_MATERIAL)
		return false
	world.sync_gear(id)
	engine.mend(is_patch, _balance)
	engine.is_sabotaged = false
	return true


## Sağlam aracı söker; parçaları taşınabilir (9.59, 9.63 depolama).
func pack(world: GameWorld, id: int) -> bool:
	var s := world.combat.fighters[id]
	var engine := near(s.position, 2.0, func(one: SiegeEngine) -> bool: return is_owner(world, one, id))
	if engine == null or engine.crew != 0 or engine.is_burning or s.in_combat():
		return false
	if engine.bed and not engine.bed.bag.is_empty():
		world.players[id].tell(Note.WAGON_NOT_EMPTY)
		return false
	if engine.is_sabotaged or engine.durability < num("pack_from"):
		world.players[id].tell(Note.ENGINE_TOO_WORN)
		return false
	for i in engine.parts:
		var item := Item.create(spec_of(engine).item)
		if not world.give(id, item):
			world.objects.drop_item(item, s.position + Vector3(0.4 * i, 0, 0), world.combat.tick)
	_spill(world, engine)
	remove(engine)
	return true


func _is_flat(at: Vector3, half: float) -> bool:
	var low := INF
	var high := -INF
	for i in 8:
		var edge := at + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * (half + 0.2)
		edge.y = _arena.base_height(edge.x, edge.z)
		low = minf(low, edge.y)
		high = maxf(high, edge.y)
		if _arena.push_out(edge, 0.3, 1.8).distance_to(edge) > 0.01:
			return false
	return high - low < num("slope")


func to_data(stabled: Array[SiegeEngine] = []) -> Array:
	return (all.values() + stabled).map(func(one: SiegeEngine) -> Dictionary:
		return {"id": one.id, "kind": SiegeEngine.KEYS[one.kind], "account": one.account, "guild": one.guild,
				"at": [one.position.x, one.position.y, one.position.z], "yaw": one.base_yaw, "pitch": one.pitch, "parts": one.parts,
				"sabotaged": one.is_sabotaged, "durability": one.durability, "ceiling": one.ceiling, "patches": one.patches,
				"reload": one.reload_ticks, "aim": one.yaw, "stock": one.stock, "ward": one.ward,
				"fuel": one.fuel, "burning": one.is_burning, "stable": one.stable,
				"bed": ItemData.write_all(one.bed.bag) if one.bed else []})


func apply_data(rows: Array, wagons: Wagons = null) -> void:
	for row: Dictionary in rows:
		var one := SiegeEngine.new()
		one.id = int(row.id)
		if not SiegeEngine.KEYS.has(row.kind):
			continue
		one.kind = SiegeEngine.KEYS.find(row.kind) as Kind
		one.account = row.account
		one.guild = int(row.guild)
		one.position = Vector3(row.at[0], row.at[1], row.at[2])
		one.base_yaw = row.yaw
		one.yaw = row.get("aim", row.yaw)
		one.aim = one.yaw
		one.pitch = row.pitch
		one.parts = int(row.parts)
		one.is_sabotaged = row.sabotaged
		one.durability = row.durability
		one.ceiling = row.ceiling
		one.patches = int(row.patches)
		one.reload_ticks = int(row.reload)
		one.stock = int(row.get("stock", 0))
		one.ward = row.get("ward", 0.0)
		one.fuel = row.get("fuel", 1.0)
		one.is_burning = row.get("burning", false)
		one.heat = float(one.is_burning)
		one.stable = row.get("stable", "")
		if one.kind == Kind.WAGON:
			one.bed = wagons.new_bed()
			Mounts.refill(one.bed, row.get("bed", []), _balance)
		if one.stable:
			_next_id = maxi(_next_id, one.id + 1)
			one.is_whole = is_ready(one)
			wagons.stabled.append(one)
		else:
			add(one)


## İstemci: son yayındaki araçlar. Engeli gelince, gidince, parça eklenince ve yürüyünce değişir.
func accept(incoming: Array[SiegeEngine]) -> void:
	var seen: Dictionary[int, bool] = {}
	for one in incoming:
		seen[one.id] = true
		if all.has(one.id):
			var old := all[one.id]
			one.is_whole = is_ready(one)
			one.boxes = old.boxes
			for box in one.boxes:
				box.owner = one
			all[one.id] = one
			if one.parts != old.parts:
				one.raise(_arena)
			elif one.is_wheeled() and (one.position != old.position or one.base_yaw != old.base_yaw):
				one.shift_boxes(_arena)
		else:
			add(one)
	for id: int in all.keys():
		if not seen.has(id):
			remove(all[id])
