class_name Guides
extends RefCounted
## Yerleşimlerin rehberleri (10.16): parayla tutulur, yolu yürüyerek gösterir. Yalnızca kendi çevresini iyi bilir; uzağı
## kulaktan duymuştur ve yanılabilir. Bekler, korkar, kaçar ve ölebilir. Yuva haberleri o sabahki hâlidir (10.6).

const FIRST_ID := 4500
const KIND := "guide"
const DESK: Array[String] = ["guide"]
const Note := WorldPlayer.Note
const CELL := 2.0
enum State { HOME, LEADING, RETURNING, DEAD }

class Guide:
	var id := 0
	var station := 0
	var town := ""
	var post := Vector3.ZERO
	var state := State.HOME
	var client := 0
	var place := -1
	## Yeri iyi bilmiyor; vardığı nokta yanlış olabilir.
	var is_unsure := false
	var rest := 0
	var path: PackedVector2Array = []
	var next := 0
	var wait_ticks := 0
	var has_called := false
	var back_at := 0
	var steering := Steering.new()
	## RegionLayout.camps sırası -> o sabah canlı mıydı.
	var news: Dictionary[int, bool] = {}
	var news_day := -1


var all: Array[Guide] = []

var _layout: RegionLayout
var _def: FighterDef
var _near := 0.0
var _far := 0.0
var _error := 0.0
var _base := 0.0
var _per_meter := 0.0
var _zones: Array = []
var _news_price := 0
var _wait_at := 0.0
var _wait_ticks := 0
var _fear := 0.0
var _nest_gap := 0.0
var _respawn := 0
var _seen := 0.0
var _reach := 0.0


func _init(balance: Node, layout: RegionLayout) -> void:
	_layout = layout
	_def = FighterDef.load_from(balance, KIND)
	_near = balance.num("guides.near")
	_far = balance.num("guides.far")
	_error = balance.num("guides.error")
	_base = balance.num("guides.price")
	_per_meter = balance.num("guides.per_meter")
	_zones = balance.list("guides.zones")
	_news_price = int(balance.num("guides.news_price"))
	_wait_at = balance.num("guides.wait_range")
	_wait_ticks = CombatRules.to_ticks(balance.num("guides.wait_s"))
	_fear = balance.num("guides.fear")
	_nest_gap = balance.num("guides.nest_gap")
	_respawn = CombatRules.to_ticks(balance.num("guides.respawn_s"))
	_seen = balance.num("guides.seen_range")
	_reach = balance.num("stations.reach")
	for i in layout.stations.size():
		if layout.stations[i].kind == KIND:
			var guide := Guide.new()
			guide.id = FIRST_ID + all.size()
			guide.station = i
			guide.town = layout.stations[i].town
			guide.post = layout.stations[i].position + layout.stations[i].facing.rotated(Vector3.UP, PI / 2) * 1.8
			guide.post = layout.arena.push_out(guide.post, BodyZones.RADIUS, BodyZones.HEIGHT)
			guide.post.y = layout.arena.base_height(guide.post.x, guide.post.z)
			all.append(guide)


func by_id(id: int) -> Guide:
	return all[id - FIRST_ID] if id >= FIRST_ID and id < FIRST_ID + all.size() else null


func in_town(town: String) -> Guide:
	for guide in all:
		if guide.town == town:
			return guide
	return null


## Yolda olan rehberler; yaratıklar onları da görür.
func states(world: GameWorld) -> Array[FighterState]:
	var out: Array[FighterState] = []
	for guide in all:
		if guide.state == State.LEADING or guide.state == State.RETURNING:
			out.append(world.combat.fighters[guide.id])
	return out


## 0: götürmez, 1: kulaktan biliyor, 2: yolu iyi biliyor.
func knowledge(world: GameWorld, guide: Guide, place: int) -> int:
	var at := _layout.places[place].position
	if _layout.places[place].name == guide.town or _zones[world.risk.at(at)] <= 0.0:
		return 0
	var away := at.distance_to(guide.post)
	return 2 if away < _near else (1 if away < _far else 0)


func price(world: GameWorld, guide: Guide, place: int) -> int:
	var at := _layout.places[place].position
	return roundi((_base + _per_meter * at.distance_to(guide.post)) * _zones[world.risk.at(at)])


## Yerleşimde adı bilinen yerler; panodan rehber ararken de yazılabilir.
func heard_of(world: GameWorld, town: String) -> PackedInt32Array:
	var found: PackedInt32Array = []
	var guide := in_town(town)
	if guide:
		for i in _layout.places.size():
			if knowledge(world, guide, i) > 0:
				found.append(i)
	return found


func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var guide := in_town(_layout.stations[player.open_station].town)
	var mine := guide.state == State.LEADING and guide.client == player.number
	return {"state": guide.state, "mine": mine, "news": _news_price, "places": Array(heard_of(world, guide.town)).map(func(i: int) -> Dictionary:
		return {"id": i, "price": price(world, guide, i), "known": knowledge(world, guide, i) == 2,
				"zone": world.risk.at(_layout.places[i].position)})}


func act(world: GameWorld, id: int, op: GameWorld.Op, target: int) -> bool:
	var player := world.players[id]
	if op == GameWorld.Op.SEND_OFF:
		for guide in all:
			if guide.state == State.LEADING and guide.client == id:
				_turn_back(world, guide, Note.GUIDE_LEFT)
				return true
		return false
	var desk := _layout.station_near(world.combat.fighters[id].position, _reach, DESK)
	if desk < 0 or world.society.justice.is_barred(world, id, desk):
		return false
	var guide := in_town(_layout.stations[desk].town)
	if guide.state != State.HOME:
		player.tell(Note.GUIDE_AWAY)
		return false
	if op == GameWorld.Op.ASK_NEWS:
		return _tell_news(world, guide, player)
	if target < 0 or target >= _layout.places.size() or knowledge(world, guide, target) == 0 \
			or all.any(func(one: Guide) -> bool: return one.state == State.LEADING and one.client == id):
		return false
	return _hire(world, guide, id, target)


func _hire(world: GameWorld, guide: Guide, id: int, place: int) -> bool:
	var player := world.players[id]
	var cost := price(world, guide, place)
	if player.money < cost:
		player.tell(Note.TOO_POOR, null, cost)
		return false
	guide.is_unsure = knowledge(world, guide, place) == 1
	var goal := _layout.places[place].position
	if guide.is_unsure:
		# Yanılgısı o gün için sabittir; yeniden tutmak doğrusunu öğretmez.
		var angle := (hash([guide.town, place, world.climate.days]) % 628) / 100.0
		goal += Vector3(cos(angle), 0, sin(angle)) * _error
	var path := _path(world, guide.post, goal)
	if path.is_empty():
		player.tell(Note.GUIDE_NO_WAY)
		return false
	# Yuvanın içine girmez; görünen yerde durur.
	var stop := _layout.places[place].radius * 0.4
	if _layout.camps.any(func(camp: RegionLayout.Camp) -> bool: return camp.spots[0].distance_to(_layout.places[place].position) < 12.0):
		stop = _nest_gap
	while path.size() > 1 and path[-2].distance_to(Vector2(goal.x, goal.z)) < stop:
		path.remove_at(path.size() - 1)
	guide.rest = cost / 2
	player.pay(cost - guide.rest)
	guide.state = State.LEADING
	guide.client = id
	guide.place = place
	guide.path = path
	guide.next = 0
	guide.wait_ticks = 0
	guide.has_called = false
	_note_news(world, guide, player)
	player.tell_place(Note.GUIDE_HIRED, place, guide.rest)
	world.economy.refresh_stalls(world, KIND)
	return true


func _tell_news(world: GameWorld, guide: Guide, player: WorldPlayer) -> bool:
	if not player.pay(_news_price):
		player.tell(Note.TOO_POOR, null, _news_price)
		return false
	_note_news(world, guide, player)
	player.tell(Note.GUIDE_NEWS, null, guide.news.size())
	return true


## Haber deftere duyum olarak geçer; kendi gözüyle gördüğünün yerini tutmaz (10.6).
func _note_news(world: GameWorld, guide: Guide, player: WorldPlayer) -> void:
	for nest in guide.news:
		if player.ink.note(MapInk.Sort.NEST, _layout.camps[nest].spots[0], guide.news_day, not guide.news[nest], true):
			player.is_ink_changed = true


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for guide in all:
		if guide.state == State.DEAD:
			if world.combat.tick >= guide.back_at:
				_go_home(world, guide)
		elif not world.combat.fighters.has(guide.id):
			_go_home(world, guide)
		if guide.news_day != world.climate.days:
			guide.news_day = world.climate.days
			for nest in _layout.camps.size():
				if _layout.camps[nest].spots[0].distance_to(guide.post) < _near:
					guide.news[nest] = world.creatures.is_nest_alive(nest)
		if guide.state != State.LEADING and guide.state != State.RETURNING:
			continue
		var me := world.combat.fighters[guide.id]
		var input := CombatInput.new()
		input.aim_yaw = me.yaw
		inputs[guide.id] = input
		if me.is_down():
			continue
		if guide.state == State.LEADING:
			_lead(world, guide, me, input)
		else:
			_return(world, guide, me, input)


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		var guide := by_id(event.target)
		if guide == null or guide.state == State.DEAD:
			continue
		if event.type == CombatEvent.Type.DIED:
			_tell(world, guide, Note.GUIDE_DIED)
			guide.state = State.DEAD
			guide.client = 0
			guide.back_at = world.combat.tick + _respawn
			world.economy.refresh_stalls(world, KIND)
		elif event.type == CombatEvent.Type.HIT and guide.state == State.LEADING:
			# Asker değildir: vurulan rehber kaçar.
			_turn_back(world, guide, Note.GUIDE_FLED)


func _lead(world: GameWorld, guide: Guide, me: FighterState, input: CombatInput) -> void:
	var player: WorldPlayer = world.players.get(guide.client)
	if player == null or world.combat.fighters[guide.client].is_dead():
		_turn_back(world, guide, Note.GUIDE_LEFT)
		return
	var client := world.combat.fighters[guide.client]
	if player.room >= 0 or client.position.distance_to(me.position) > _wait_at:
		guide.wait_ticks += 1
		if not guide.has_called and guide.wait_ticks > 180:
			guide.has_called = true
			player.tell(Note.GUIDE_WAITS)
		if guide.wait_ticks > _wait_ticks:
			_turn_back(world, guide, Note.GUIDE_LEFT)
		return
	guide.wait_ticks = 0
	guide.has_called = false
	var threat := _threat(world, me)
	if threat:
		# Tutanın arkasına saklanır.
		var behind := client.position + (client.position - threat.position).normalized() * 5.0
		guide.steering.walk(input, me, behind, 1.5, 1.0, world.layout.arena)
		return
	if _follow_path(world, guide, me, input):
		_arrive(world, guide, player, me)


func _arrive(world: GameWorld, guide: Guide, player: WorldPlayer, me: FighterState) -> void:
	# Kulaktan bildiği yeri bulduramadıysa kalanı isteyemez.
	if guide.is_unsure and player.chart.stages[guide.place] < Chart.Stage.REACHED:
		player.tell_place(Note.GUIDE_UNSURE, guide.place, 0)
	else:
		var due := mini(player.money, guide.rest)
		player.pay(due)
		var goal := _layout.places[guide.place].position - me.position
		player.tell_place(Note.GUIDE_ARRIVED, guide.place, due | posmod(roundi(atan2(goal.x, -goal.z) / (TAU / 8.0)), 8) << 24)
	guide.client = 0
	_start_return(world, guide)


func _return(world: GameWorld, guide: Guide, me: FighterState, input: CombatInput) -> void:
	var is_seen := world.players.keys().any(func(id: int) -> bool:
		return world.combat.fighters[id].position.distance_to(me.position) < _seen)
	if not is_seen or _follow_path(world, guide, me, input):
		_go_home(world, guide)
		return
	if _threat(world, me):
		input.buttons = CombatInput.Press.SPRINT


## Yolun sonuna vardıysa true.
func _follow_path(world: GameWorld, guide: Guide, me: FighterState, input: CombatInput) -> bool:
	var here := Vector2(me.position.x, me.position.z)
	while guide.next < guide.path.size() and here.distance_to(guide.path[guide.next]) < CELL * 1.2:
		guide.next += 1
	if guide.next >= guide.path.size():
		return true
	var goal := guide.path[guide.next]
	guide.steering.walk(input, me, Vector3(goal.x, me.position.y, goal.y), 0.3, 1.0, world.layout.arena)
	return false


func _threat(world: GameWorld, me: FighterState) -> FighterState:
	for spot in world.creatures.spots:
		if spot.is_alive and spot.brain.target_id >= 0 and world.combat.fighters[spot.id].position.distance_to(me.position) < _fear:
			return world.combat.fighters[spot.id]
	return null


func _turn_back(world: GameWorld, guide: Guide, note: Note) -> void:
	_tell(world, guide, note)
	guide.client = 0
	_start_return(world, guide)


func _start_return(world: GameWorld, guide: Guide) -> void:
	guide.state = State.RETURNING
	guide.path = _path(world, world.combat.fighters[guide.id].position, guide.post)
	guide.next = 0
	world.economy.refresh_stalls(world, KIND)


func _tell(world: GameWorld, guide: Guide, note: Note) -> void:
	if world.players.has(guide.client):
		world.players[guide.client].tell_place(note, guide.place, 0)


func _go_home(world: GameWorld, guide: Guide) -> void:
	if world.combat.fighters.has(guide.id):
		world.combat.remove_fighter(guide.id)
	guide.state = State.HOME
	guide.client = 0
	var way := _layout.stations[guide.station].facing
	world.combat.add_fighter(guide.id, _def, guide.post, atan2(-way.x, -way.z))
	world.economy.refresh_stalls(world, KIND)


## Engellerin çevresinden, yuvalardan uzak ve yasasız bölgeye girmeden giden yol. Yapılar değiştiği için her seferinde kurulur.
func _path(world: GameWorld, from: Vector3, to: Vector3) -> PackedVector2Array:
	var half := _layout.arena.half_extent
	var side := floori(half * 2.0 / CELL)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, side, side)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(CELL * 0.5 - half, CELL * 0.5 - half)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var cell_of := func(x: float, z: float) -> Vector2i:
		return Vector2i(clampi(floori((x + half) / CELL), 0, side - 1), clampi(floori((z + half) / CELL), 0, side - 1))
	for y in side:
		for x in side:
			var at := grid.get_point_position(Vector2i(x, y))
			if _zones[world.risk.at(Vector3(at.x, 0, at.y))] <= 0.0:
				grid.set_point_solid(Vector2i(x, y))
	for camp in _layout.camps:
		_paint(grid, cell_of, camp.spots[0], _nest_gap, func(id: Vector2i) -> void: grid.set_point_weight_scale(id, 8.0))
	for box in _layout.arena.boxes:
		if box.top() - _layout.arena.base_height(box.center.x, box.center.z) < 0.4:
			continue
		var reach := Vector2(box.size.x, box.size.z).length() * 0.5 + 0.6
		_paint(grid, cell_of, box.center, reach, func(id: Vector2i) -> void:
			var at := grid.get_point_position(id) - Vector2(box.center.x, box.center.z)
			var inside := Vector3(at.x, 0, at.y).rotated(Vector3.UP, -box.yaw)
			if absf(inside.x) < box.size.x * 0.5 + 0.55 and absf(inside.z) < box.size.z * 0.5 + 0.55:
				grid.set_point_solid(id))
	var start := _open_cell(grid, cell_of.call(from.x, from.z))
	var goal := _open_cell(grid, cell_of.call(to.x, to.z))
	if start.x < 0 or goal.x < 0:
		return []
	return grid.get_point_path(start, goal)


static func _paint(grid: AStarGrid2D, cell_of: Callable, center: Vector3, reach: float, brush: Callable) -> void:
	var low: Vector2i = cell_of.call(center.x - reach, center.z - reach)
	var high: Vector2i = cell_of.call(center.x + reach, center.z + reach)
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if grid.get_point_position(Vector2i(x, y)).distance_to(Vector2(center.x, center.z)) <= reach:
				brush.call(Vector2i(x, y))


## En yakın boş kare; 8 kare içinde yoksa x -1.
static func _open_cell(grid: AStarGrid2D, near: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for y in range(-8, 9):
		for x in range(-8, 9):
			var id := near + Vector2i(x, y)
			if grid.is_in_boundsv(id) and not grid.is_point_solid(id) \
					and (best.x < 0 or (id - near).length_squared() < (best - near).length_squared()):
				best = id
	return best
