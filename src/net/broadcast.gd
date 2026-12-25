class_name Broadcast
extends RefCounted
## Dünyanın o anki hâlini oyunculara dağıtır: kimin neyi göreceğini seçer ve durum paketlerini kurar. Kural işletmez.
##
## Dünya bir ızgaraya yazılır, böylece herkes yalnızca çevresine bakar. Kalabalıkta en yakındakiler her yayında, ötekiler
## iki yayında bir gider; aradaki yayın onların hâlâ orada olduğunu söyler, kimse gizlenmez. Uzaktakiler küçük karelere
## toplanıp bir kez yazılır: aynı kalabalığa bakan herkesin paketine o baytlar olduğu gibi eklenir.
##
## Paketleri iş parçacıklarına bölmek denendi, yavaşlattı: GDScript'te ortak nesneye her dokunuş çekirdekleri bekletir.

## Izgara karesi; hiçbir görüş uzaklığı bundan büyük olamaz (uzaktan görünen ateş ve kuşatma aracı ayrı tutulur).
const CELL := 48.0
## Kalabalığın toplandığı küçük kare.
const PLOT := 8.0
const PLOT_DIAGONAL := PLOT * 1.5
const MAX_ENGINES := 16
const MAX_RIGS := 24
const Session := MatchServer.Session

class Grid:
	var cells: Dictionary[Vector2i, Array] = {}

	func put(at: Vector3, what: Variant) -> void:
		var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if cells.has(cell):
			cells[cell].append(what)
		else:
			cells[cell] = [what]

	## Çevredeki dokuz karedekiler; uzaklığı soran denetler.
	func around(at: Vector3) -> Array:
		var found: Array = []
		var middle := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		for x in range(middle.x - 1, middle.x + 2):
			for z in range(middle.y - 1, middle.y + 2):
				var cell := Vector2i(x, z)
				if cells.has(cell):
					found.append_array(cells[cell])
		return found


class Plot:
	## Küçük karede, açık havadaki savaşçılar.
	var middle := Vector2.ZERO
	var fighters: Array[FighterState] = []
	## fighters sırasıyla: yeri, numarası, bu yayında durumu gidiyor mu ve paketteki baytları (ilk isteyen için yazılır).
	## Kalabalıkta her oyuncu için herkese bakılır; en sıcak döngü budur, nesneye ve çağrıya dokunmaz.
	var flats: PackedVector2Array = []
	var ids: PackedInt32Array = []
	var due: Array[bool] = []
	var parts: Array[PackedByteArray] = []
	## Sırası gelenlerin durumu ve ötekilerin numaraları; ilk isteyen için yazılır.
	var is_written := false
	var count := 0
	var states: PackedByteArray = []
	var held_count := 0
	var held: PackedByteArray = []


class Glow:
	## Görünebilen kamp ve ne kadar uzaktan göründüğü.
	var tent: Campsites.Tent
	var reach := 0.0


## Bütün dünya için bir kez hazırlananlar; paketler kurulurken değişmez.
var _plots: Array[Plot] = []
## Kapalı yerdeki savaşçılar: kimin gördüğüne tek tek bakılır.
var _inside: Array[FighterState] = []
## _inside sırasıyla içinde oldukları yer.
var _shells: Array[Enclosure] = []
## Paketi kurulan oyuncunun içinde olduğu yer; açıktaysa null.
var _shell: Enclosure
## Savaşçı -> açık havada olduğu son adım.
var _outside: Dictionary[int, int] = {}
var _objects: Grid
## RegionLayout.sites sırası.
var _veins: Grid
var _shots: Grid
var _fields: Grid
var _rigs: Grid
var _glows: Array[Glow] = []
var _events: Array[NetMessages.NumberedEvent] = []
## Birden çok pakete giren parçaların baytları.
var _written: Dictionary[RefCounted, PackedByteArray] = {}

var _game: GameWorld
var _sight: Sightlines
var _view_range := 0.0
var _object_range := 0.0
var _max_objects := 0
var _camp_range := 0.0
var _max_camps := 0
var _near_range := 0.0
var _near_least := 0.0
var _near_count := 0
var _every := 1
var _keep := 0


func _init(balance: Node, game: GameWorld) -> void:
	_game = game
	_keep = CombatRules.to_ticks(balance.num("net.sight_keep_s"))
	_sight = Sightlines.new(game.layout.arena, _keep)
	_view_range = balance.num("net.view_range")
	_object_range = balance.num("net.object_range")
	_max_objects = int(balance.num("net.max_objects"))
	_camp_range = balance.num("camp.seen_range")
	_max_camps = int(balance.num("camp.max_seen"))
	_near_range = balance.num("net.near_range")
	_near_least = balance.num("net.near_least")
	_near_count = int(balance.num("net.near_count"))
	_every = int(balance.num("net.snapshot_every_ticks"))
	if maxf(_view_range, _object_range) > CELL:
		push_error("Görüş uzaklığı yayın ızgarasından büyük: %.0f" % maxf(_view_range, _object_range))


## Verilen oyuncuların durum paketleri, aynı sırayla.
func compose(sessions: Array[Session], events: Array[NetMessages.NumberedEvent]) -> Array[PackedByteArray]:
	var packets: Array[PackedByteArray] = []
	if sessions.is_empty():
		return packets
	_events = events
	_written.clear()
	_lay_out()
	for session in sessions:
		packets.append(NetCodec.snapshot(_seen_by(session), _written))
	return packets


func _lay_out() -> void:
	var world := _game.combat
	_plots.clear()
	_inside.clear()
	_shells.clear()
	var turn := world.tick / _every
	var plots: Dictionary[Vector2i, Plot] = {}
	for s: FighterState in world.fighters.values():
		var at := s.position
		var shell := world.arena.enclosure_at(at)
		if shell:
			_inside.append(s)
			_shells.append(shell)
			continue
		_outside[s.id] = world.tick
		var cell := Vector2i(floori(at.x / PLOT), floori(at.z / PLOT))
		var plot: Plot = plots.get(cell)
		if plot == null:
			plot = Plot.new()
			plot.middle = (Vector2(cell) + Vector2(0.5, 0.5)) * PLOT
			plots[cell] = plot
			_plots.append(plot)
		plot.fighters.append(s)
		plot.flats.append(Vector2(at.x, at.z))
		plot.ids.append(s.id)
		plot.due.append((turn + s.id) % 2 == 0)
		plot.parts.append(PackedByteArray())
	if world.tick % (_keep * 100) < _every:
		# Ayrılanlar birikmesin.
		for id: int in _outside.keys():
			if not world.fighters.has(id):
				_outside.erase(id)
	_objects = Grid.new()
	for object: WorldObject in _game.objects.all.values():
		_objects.put(object.position, object)
	_veins = Grid.new()
	for site in _game.nodes.active:
		_veins.put(_game.layout.sites[site].position, site)
	_shots = Grid.new()
	for shot: Projectile in world.projectiles.values():
		_shots.put(shot.position, shot)
	_fields = Grid.new()
	for field: Field in world.fields.values():
		_fields.put(field.position, field)
	_rigs = Grid.new()
	for rig: Rigs.Rig in _game.rigs.all.values():
		_rigs.put(rig.position, rig)
	_glows.clear()
	for tent: Campsites.Tent in _game.camps.all.values():
		# Yanan ateş ve dumanı uzaktan görünür (B17 Sıcaklık: ateş konumu ele verir).
		var glow := Glow.new()
		glow.tent = tent
		glow.reach = maxf(_object_range, _camp_range * _game.climate.sky_at(_game.layout, tent.position).sight) if tent.is_burning() \
				else _object_range
		_glows.append(glow)


## Oyuncunun paketine girenler.
func _seen_by(session: Session) -> NetMessages.Snapshot:
	var world := _game.combat
	var message := NetMessages.Snapshot.new()
	message.tick = world.tick
	message.last_command = session.commands.last_number
	message.own = world.fighters[session.fighter_id]
	var here := message.own.position
	_shell = world.arena.enclosure_at(here)
	_add_fighters(session, message, here)
	_add_events(session, message, here)
	message.objects = _near_objects(here)
	for site: int in _veins.around(here):
		var at := _game.layout.sites[site].position
		if at.distance_to(here) < _object_range and _game.nodes.active[site].is_open_to(session.fighter_id) and _is_in_sight(here, at):
			message.veins[site] = _game.nodes.active[site]
	message.tents = _near_tents(here)
	for engine: SiegeEngine in _game.engines.all.values():
		if message.engines.size() < MAX_ENGINES and engine.position.distance_to(here) < _camp_range:
			message.engines.append(engine)
			message.owned_engines.append(_game.engines.is_owner(_game, engine, session.fighter_id))
	for rig: Rigs.Rig in _rigs.around(here):
		if message.rigs.size() < MAX_RIGS and rig.position.distance_to(here) < _object_range and _is_in_sight(here, rig.position):
			message.rigs.append(rig)
	for shot: Projectile in _shots.around(here):
		if message.shots.size() < NetCodec.MAX_SHOTS and shot.position.distance_to(here) < _view_range \
				and (shot.source == session.fighter_id or _is_in_sight(here, shot.position - Vector3.UP * Sightlines.EYE)):
			message.shots.append(shot)
	for field: Field in _fields.around(here):
		if message.fields.size() < NetCodec.MAX_FIELDS and field.position.distance_to(here) < _object_range \
				and _is_in_sight(here, field.position) and _game.danger.is_field_seen(_game, session.fighter_id, field):
			message.fields.append(field)
	return message


## Görüşteki herkes bildirilir. session.clear_range kalabalığa göre daralıp genişler: içinde aşağı yukarı near_count kişi
## kalır, silahın yetiştiği yer (near_least) hep içindedir.
func _add_fighters(session: Session, message: NetMessages.Snapshot, here: Vector3) -> void:
	var crowd := NetMessages.Crowd.new()
	message.crowd = crowd
	var turn := message.tick / _every
	var clear := session.clear_range
	# Diziler başvurudur: buraya eklenen crowd'a eklenir.
	var states := crowd.states
	var held := crowd.held
	var near := 0
	var me := session.fighter_id
	var is_out := _shell == null
	var center := Vector2(here.x, here.z)
	for plot in _plots:
		var gap := plot.middle.distance_to(center)
		if gap >= _view_range + PLOT_DIAGONAL * 0.5:
			continue
		if is_out and gap >= clear + PLOT_DIAGONAL * 0.5 and gap < _view_range - PLOT_DIAGONAL * 0.5:
			if not plot.is_written:
				_write_plot(plot)
			crowd.count += plot.count
			crowd.states.append_array(plot.states)
			crowd.held_count += plot.held_count
			crowd.held.append_array(plot.held)
			continue
		for i in plot.ids.size():
			var id := plot.ids[i]
			var away := center.distance_to(plot.flats[i])
			if away >= _view_range or id == me or not (is_out or _is_seen(session, plot.fighters[i], null, here, message.tick)):
				continue
			if away < clear:
				near += 1
			elif not plot.due[i]:
				crowd.held_count += 1
				held.append(id & 0xff)
				held.append(id >> 8)
				continue
			if plot.parts[i].is_empty():
				plot.parts[i] = NetCodec.part(plot.fighters[i])
			crowd.count += 1
			states.append_array(plot.parts[i])
	for i in _inside.size():
		var s := _inside[i]
		var away := center.distance_to(Vector2(s.position.x, s.position.z))
		if away < _view_range and s.id != session.fighter_id and _is_seen(session, s, _shells[i], here, message.tick):
			near += int(away < clear)
			_add_fighter(crowd, s, away < clear or (turn + s.id) % 2 == 0)
	session.clear_range = clampf(clear * (0.9 if near > _near_count else 1.05), _near_least, _near_range)


func _add_fighter(crowd: NetMessages.Crowd, s: FighterState, is_due: bool) -> void:
	if is_due:
		crowd.count += 1
		crowd.states.append_array(_part(s))
	else:
		crowd.held_count += 1
		crowd.held.append_array([s.id & 0xff, s.id >> 8])


func _write_plot(plot: Plot) -> void:
	plot.is_written = true
	for i in plot.ids.size():
		if plot.due[i]:
			if plot.parts[i].is_empty():
				plot.parts[i] = NetCodec.part(plot.fighters[i])
			plot.count += 1
			plot.states.append_array(plot.parts[i])
		else:
			plot.held_count += 1
			plot.held.append(plot.ids[i] & 0xff)
			plot.held.append(plot.ids[i] >> 8)


## Aynı savaşçıyı ya da olayı çok kişi görür; bir kez yazılır.
func _part(what: RefCounted) -> PackedByteArray:
	if not _written.has(what):
		_written[what] = NetCodec.part(what)
	return _written[what]


## Paketi kurulan oyuncunun durduğu yerden (here) bu nokta görünür mü.
func _is_in_sight(here: Vector3, at: Vector3) -> bool:
	return _sight.is_open_between(here, _shell, at, _game.combat.arena.enclosure_at(at))


## İkisi de az önce açıktaydıysa birbirlerini görüyorlardı; kapıdan giren birden kaybolmaz (V-123).
func _is_seen(session: Session, s: FighterState, shell: Enclosure, here: Vector3, tick: int) -> bool:
	return _sight.keeps_seeing(session.seen, s.id, here, _shell, s.position, shell, tick) \
			or (_outside.get(s.id, -_keep - 1) + _keep >= tick and _outside.get(session.fighter_id, -_keep - 1) + _keep >= tick)


## Oyuncunun kendisini ilgilendiren olaylar hep, sırayla gider. Kalabalıkta yer yetmezse başkalarınınkinden yalnızca
## yakındakiler eklenir; istemci en son aldığı numarayı bildirdiği için atlananlar bir daha denenmez.
func _add_events(session: Session, message: NetMessages.Snapshot, here: Vector3) -> void:
	if _events.is_empty():
		return
	var id := session.fighter_id
	var mine: Array[NetMessages.NumberedEvent] = []
	var rest: Array[NetMessages.NumberedEvent] = []
	# Numaralar ardışıktır: istemcinin bildiklerine hiç bakılmaz.
	for i in range(maxi(0, session.last_event + 1 - _events[0].number), _events.size()):
		var event := _events[i].event
		if event.position.distance_to(here) >= _view_range:
			continue
		if event.source == id or event.target == id:
			mine.append(_events[i])
		# Reddedilen tuş rakibin staminasını ele verir; yalnızca sahibine gider.
		elif event.type != CombatEvent.Type.DENIED and _is_witnessed(session, event, here):
			rest.append(_events[i])
	var room := NetCodec.MAX_EVENTS - mine.size()
	if rest.size() > room:
		rest = rest.filter(func(one: NetMessages.NumberedEvent) -> bool: return one.event.position.distance_to(here) < _near_least)
	if room <= 0:
		message.events = mine.slice(0, NetCodec.MAX_EVENTS)
		return
	message.events = mine + rest.slice(-room)
	for one in message.events:
		_part(one)
	if not mine.is_empty():
		message.events.sort_custom(func(a: NetMessages.NumberedEvent, b: NetMessages.NumberedEvent) -> bool: return a.number < b.number)


## Kapalı yerin içindeki olay dışarıdan duyulmaz; oyuncunun kendi yaptığı ve kendine yapılan hep gider.
func _is_witnessed(session: Session, event: CombatEvent, here: Vector3) -> bool:
	return session.seen.get(event.target, -1) >= _game.combat.tick or _is_in_sight(here, event.position)


func _near_objects(at: Vector3) -> Array[WorldObject]:
	var near: Array[WorldObject] = []
	for object: WorldObject in _objects.around(at):
		if object.position.distance_to(at) < _object_range and _is_in_sight(at, object.position):
			near.append(object)
	if near.size() > _max_objects:
		near.sort_custom(func(a: WorldObject, b: WorldObject) -> bool:
			return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
		near.resize(_max_objects)
	for object in near:
		_part(object)
	return near


func _near_tents(at: Vector3) -> Array[Campsites.Tent]:
	var near: Array[Campsites.Tent] = []
	for glow in _glows:
		if glow.tent.position.distance_to(at) < glow.reach and _is_in_sight(at, glow.tent.position):
			near.append(glow.tent)
	near.sort_custom(func(a: Campsites.Tent, b: Campsites.Tent) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return near.slice(0, _max_camps)
