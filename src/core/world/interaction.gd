class_name Interaction
extends RefCounted
## Karakterin yanında ne yapılabileceği. Sunucu karar için, istemci ekrandaki ipucu için aynı hesabı kullanır.

enum Kind { NONE, SELF_HELP, HELP, LOOT, BIND, FINISH, GIVE_UP, STATION, GATHER, CAMP, FORCE, SURVEY, RITUAL, PREPARE, STRUCTURE, BREAK, CLEAR, MEND,
	MAN, SEIZE, MEND_ENGINE, SABOTAGE, RIG, TRACK, DOUSE, WORKER, CARGO, FISH, SKIN,
	TIE, UNTIE, DELIVER, CARRY, DROP_BODY, INSPECT,
	SOLDIER,
	TRACE }

## İş yerleri büyüktür; reach'e eklenen pay (toplamı stations.reach'i aşmaz).
const STATION_EXTRA := 0.6

class Scene:
	## Karakterin çevresinde bilinenler. Verilmeyen şey yok sayılır.
	var fighters: Dictionary[int, FighterState] = {}
	var defs: Dictionary[int, FighterDef] = {}
	var objects: Dictionary[int, WorldObject] = {}
	var veins: Dictionary[int, ResourceNodes.Vein] = {}
	var tents: Dictionary[int, Campsites.Tent] = {}
	var buildings: Buildings
	## (Building, Piece) -> bana açık mı.
	var opens: Callable
	var engines: Engines
	## (SiegeEngine) -> benim mi.
	var owns: Callable
	var rigs: Rigs
	## Karakterin seçebildiği izler.
	var prints: Array[Tracks.Print] = []
	## Kişisel hikâyenin yalnızca bu karaktere görünen izi (Story); yoksa INF.
	var trace := Vector3.INF
	var layout: RegionLayout
	## Chart.stages; boşsa araştırılacak yer aranmaz.
	var stages: PackedByteArray = []
	var reach := 0.0


var kind := Kind.NONE
## Savaşçı, nesne, ruh bağı noktası, iş yeri, damar, kamp veya RegionLayout.places numarası.
var target := -1


## Etkileşim tuşunun yapacağı iş: önce yaralıya yardım, sonra ganimet, iş yeri, kaynak, kamp, ruh bağı, araştırma.
static func for_interact(me: FighterState, scene: Scene) -> Interaction:
	var reach := scene.reach
	var objects := scene.objects
	var layout := scene.layout
	if me.is_dead():
		return Interaction.new()
	if me.is_down():
		return Interaction.new() if me.mark & FighterState.Mark.BOUND != 0 else _create(Kind.SELF_HELP, me.id)
	var wounded := _nearest_downed(me, scene.fighters, scene.defs, reach)
	if wounded >= 0:
		return _create(Kind.HELP, wounded)
	var best := -1
	var best_distance := reach
	for id in objects:
		var distance := me.position.distance_to(objects[id].position)
		if distance < best_distance and not objects[id].items.is_empty():
			best = id
			best_distance = distance
	if best >= 0:
		return _create(Kind.LOOT, best)
	if layout == null:
		return Interaction.new()
	best_distance = reach + STATION_EXTRA
	for id in scene.fighters:
		var distance := me.position.distance_to(scene.fighters[id].position)
		if Wildlife.is_one(id) and scene.fighters[id].is_dead() and distance < best_distance:
			best = id
			best_distance = distance
	if best >= 0:
		return _create(Kind.SKIN, best)
	var station := layout.station_near(me.position, reach + STATION_EXTRA)
	# Tuttuğun işçi ve yerleşimin sakini iş yerinin dibinde durur; hangisine yakınsan o açılır.
	var worker := _nearest_worker(me, scene.fighters, reach + STATION_EXTRA)
	if worker >= 0 and (station < 0 or me.position.distance_to(scene.fighters[worker].position) < me.position.distance_to(layout.stations[station].position)):
		return _create(Kind.WORKER, worker)
	if station >= 0:
		return _create(Kind.STATION, station)
	for id in scene.fighters:
		# Komutanı olduğun asker (B15); komutanlığı sunucu bildirir.
		if Soldiers.is_soldier(id) and scene.fighters[id].master == me.id and not scene.fighters[id].is_down() \
				and me.position.distance_to(scene.fighters[id].position) < reach:
			return _create(Kind.SOLDIER, id)
	var engine := scene.engines.near(me.position, reach) if scene.engines else null
	if engine and (engine.crew == 0 or Crews.is_crewman(engine.crew) and scene.owns.call(engine)):
		if not scene.owns.call(engine):
			return _create(Kind.SEIZE, engine.id)
		if engine.kind == SiegeEngine.Kind.WAGON and engine.to_local(me.position).z > 0.4:
			# Arabanın arkası kasadır, önü dizgin.
			return _create(Kind.CARGO, engine.id)
		if scene.engines.is_ready(engine):
			return _create(Kind.MAN, engine.id)
	if scene.buildings:
		var aimed := scene.buildings.aimed(me, func(piece: Piece) -> bool: return Buildings.USABLE.has(piece.kind))
		if not aimed.is_empty():
			var is_free: bool = aimed[1].kind == Piece.Kind.BANNER or scene.opens.call(aimed[0], aimed[1])
			return _create(Kind.STRUCTURE if is_free else Kind.BREAK, aimed[1].kind)
		if not scene.buildings.rubble_near(me.position, reach).is_empty():
			return _create(Kind.CLEAR, 0)
	best_distance = reach
	for site in scene.veins:
		var distance := me.position.distance_to(layout.sites[site].position)
		if distance < best_distance + (STATION_EXTRA if layout.sites[site].kind == ResourceNodes.FISH else 0.0) and scene.veins[site].is_open_to(me.id):
			best = site
			best_distance = distance
	if best >= 0:
		return _create(Kind.FISH if layout.sites[best].kind == ResourceNodes.FISH else Kind.GATHER, best)
	best_distance = reach + STATION_EXTRA
	for id in scene.tents:
		var distance := me.position.distance_to(scene.tents[id].position)
		if distance < best_distance:
			best = id
			best_distance = distance
	if best >= 0:
		return _create(Kind.CAMP if scene.tents[best].is_open_to(me.id) else Kind.FORCE, best)
	var rig := scene.rigs.near(me.position, reach) if scene.rigs else null
	if rig:
		return _create(Kind.RIG, rig.id)
	if me.position.distance_to(scene.trace) < reach + STATION_EXTRA:
		return _create(Kind.TRACE, me.id)
	for i in layout.bind_points.size():
		if me.position.distance_to(layout.bind_points[i].position) < reach + 0.6:
			return _create(Kind.BIND, i)
	for i in scene.stages.size():
		var place := layout.places[i]
		var spot := place.secret if scene.stages[i] == Chart.Stage.RESEARCHED else place.position
		var range := reach + STATION_EXTRA if scene.stages[i] == Chart.Stage.RESEARCHED else place.radius
		if (scene.stages[i] == Chart.Stage.REACHED or (scene.stages[i] == Chart.Stage.RESEARCHED and place.has_secret)) \
				and Vector2(me.position.x - spot.x, me.position.z - spot.z).length() < range:
			return _create(Kind.SURVEY, i)
	best_distance = reach
	for print in scene.prints:
		var distance := print.at.distance_to(Vector2(me.position.x, me.position.z))
		if distance < best_distance:
			best = print.id
			best_distance = distance
	return _create(Kind.TRACK, best) if best >= 0 else Interaction.new()


## Bağlama tuşunun işi (B9 canlı yakalama ve ceset): elindekini bırakır ya da teslim eder; boş elle yerdekini bağlar,
## o yoksa cesedi sürükler.
static func for_seize(me: FighterState, scene: Scene) -> Interaction:
	if me.is_down() or me.crew != 0:
		return Interaction.new()
	if me.tow != 0:
		var desk := scene.layout.station_near(me.position, scene.reach + STATION_EXTRA, Justice.POST) if scene.layout else -1
		return _create(Kind.DELIVER if desk >= 0 else Kind.UNTIE, me.tow)
	if me.haul != 0:
		return _create(Kind.DROP_BODY, me.haul)
	var best := -1
	var best_distance := scene.reach
	for id in scene.fighters:
		var s := scene.fighters[id]
		var distance := me.position.distance_to(s.position)
		if id != me.id and Custody.is_person(id) and s.is_down() and not s.is_dead() and s.mark & FighterState.Mark.BOUND == 0 \
				and distance < best_distance:
			best = id
			best_distance = distance
	if best >= 0:
		return _create(Kind.TIE, best)
	best = nearest_body(me, scene.objects, scene.reach)
	return _create(Kind.CARRY, best) if best >= 0 else Interaction.new()


## Erişimdeki en yakın ceset; yoksa -1.
static func nearest_body(me: FighterState, objects: Dictionary[int, WorldObject], reach: float) -> int:
	var best := -1
	var best_distance := reach
	for id in objects:
		var distance := me.position.distance_to(objects[id].position)
		if objects[id].kind == WorldObject.Kind.CORPSE and distance < best_distance:
			best = id
			best_distance = distance
	return best


## Vahşi doğadan kendi alanına giriş ritüeli (B7). Savaşta ve odanın içinde yapılmaz.
static func for_ritual(me: FighterState, layout: RegionLayout) -> Interaction:
	if not Domains.may_travel(me) or layout.rooms.is_empty() or layout.arena.is_in_room(me.position):
		return Interaction.new()
	return _create(Kind.RITUAL, me.id)


## Bitirme tuşunun yapacağı iş: ayaktayken yerdekini bitirmek, önündeki yangını söndürmek ya da hasarlı parçayı onarmak (9.52, 9.56), yerdeyken
## vazgeçmek (B9 Düşme ve yara).
static func for_finish(me: FighterState, fighters: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef],
		reach: float, can_mend: bool = false, engine: SiegeEngine = null, is_mine: bool = false,
		is_burning: bool = false, body: int = -1) -> Interaction:
	if me.is_dead():
		return Interaction.new()
	if me.is_down():
		return _create(Kind.GIVE_UP, me.id)
	var wounded := _nearest_downed(me, fighters, defs, reach)
	if wounded < 0 and is_burning:
		return _create(Kind.DOUSE, me.id)
	if wounded < 0 and engine and not (is_mine and can_mend):
		return _create(Kind.MEND_ENGINE if is_mine else Kind.SABOTAGE, engine.id)
	if wounded < 0 and can_mend:
		return _create(Kind.MEND, me.id)
	if wounded >= 0:
		return _create(Kind.FINISH, wounded)
	return _create(Kind.INSPECT, body) if body >= 0 else Interaction.new()


static func _nearest_worker(me: FighterState, fighters: Dictionary[int, FighterState], reach: float) -> int:
	var best := -1
	for id in fighters:
		if ((Workers.is_worker(id) or Mounts.is_beast(id)) and fighters[id].master == me.id or Townsfolk.is_one(id)) and not fighters[id].is_down() \
				and me.position.distance_to(fighters[id].position) < reach:
			best = id
			reach = me.position.distance_to(fighters[id].position)
	return best


static func _nearest_downed(me: FighterState, fighters: Dictionary[int, FighterState],
		defs: Dictionary[int, FighterDef], reach: float) -> int:
	var best := -1
	var best_distance := reach
	for id in fighters:
		var s := fighters[id]
		# Kendi esirin ardında sürünür; onu kaldırmak için önce bağını çözersin.
		if id == me.id or id == me.tow or not s.is_down() or s.is_dead() or not defs.has(id) or not defs[id].bleeds:
			continue
		var distance := me.position.distance_to(s.position)
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


static func _create(what: Kind, at: int) -> Interaction:
	var interaction := Interaction.new()
	interaction.kind = what
	interaction.target = at
	return interaction
