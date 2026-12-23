class_name MapDesk
extends RefCounted
## Harita işleri (10.2, 10.4-10.6): çizme, kopyalama, okuma, defterdeki not ve çizgiler, dünyanın görülen son hâli.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const EVERY_TICKS := 30
## Op.DRAW_MAP içeriği: açık işaretler, çizgiler, rota, gözlemler.
enum Part { MARKS = 1, LINES = 2, ROUTE = 4, SIGHTS = 8 }

var _balance: Node
var _sight := 0.0
var _gone := 0.0
var _title_length := 0


func _init(balance: Node) -> void:
	_balance = balance
	_sight = balance.num("navigation.sight")
	_gone = balance.num("navigation.gone_range")
	_title_length = int(balance.num("navigation.title_length"))


## Yürüyenin çevresinde değişenleri deftere işler. Uzaktakinin değiştiğini defter bilmez (10.6).
func step(world: GameWorld) -> void:
	if world.combat.tick % EVERY_TICKS != 0:
		return
	for id in world.players:
		if not world.combat.fighters[id].is_down() and world.players[id].room < 0:
			_look(world, world.players[id], world.combat.fighters[id].position)


func act(world: GameWorld, id: int, op: Op, index: int, amount: int, target: int, text: String) -> bool:
	var player := world.players[id]
	var ink := player.ink
	var half := world.layout.arena.half_extent
	var is_done := false
	match op:
		Op.DRAW_MAP:
			return _draw(world, id, index, amount, target, text)
		Op.COPY_MAP:
			return _copy(world, id, index)
		Op.READ_MAP:
			var item := player.inventory.in_bag(index)
			if item == null or item.sheet == null:
				return false
			if not item.sheet.is_of(world.layout, player.chart.cells.size()):
				player.tell(Note.FOREIGN_MAP)
				return false
			player.reading = item.sheet
			return true
		Op.MARK:
			var at := MapInk.unpack(amount)
			var icon := target & 0xff
			if icon >= MapInk.Icon.size() or maxf(absf(at.x), absf(at.y)) > half:
				return false
			is_done = ink.add_mark(icon as MapInk.Icon, at, Society.clean(text, MapInk.TEXT_LENGTH), world.climate.days, target & 0x100 != 0) != null
			if not is_done:
				player.tell(Note.JOURNAL_FULL)
		Op.UNMARK:
			var mark := ink.mark_by_id(target)
			ink.marks.erase(mark)
			is_done = mark != null
		Op.SHARE_MARK:
			var mark := ink.mark_by_id(target)
			if mark:
				mark.is_open = not mark.is_open
			is_done = mark != null
		Op.DRAW_LINE:
			var line := MapInk.points_of(text, MapInk.MAX_POINTS, half)
			if line.size() < 2:
				return false
			is_done = ink.lines.size() < MapInk.MAX_LINES
			if is_done:
				ink.lines.append(line)
			else:
				player.tell(Note.JOURNAL_FULL)
		Op.RUB_LINE:
			is_done = target >= 0 and target < ink.lines.size()
			if is_done:
				ink.lines.remove_at(target)
		Op.SET_ROUTE:
			var route := MapInk.points_of(text, MapInk.MAX_ROUTE, half)
			is_done = text.is_empty() or not route.is_empty()
			if is_done:
				ink.route = route
	player.is_ink_changed = player.is_ink_changed or is_done
	return is_done


## Boş parşömene bugünkü bilgisini çizer. parts: Part bitleri; slice: 0 bütün dünya, yoksa risk bölgesi + 1.
func _draw(world: GameWorld, id: int, index: int, parts: int, slice: int, title: String) -> bool:
	var player := world.players[id]
	if not _may_write(world, id) or slice < 0 or slice > RiskZones.KEYS.size():
		return false
	var blank := player.inventory.in_bag(index)
	if blank == null or not blank.def.is_parchment:
		return false
	var sheet := MapSheet.new()
	sheet.title = Society.clean(title, _title_length)
	sheet.author = player.number
	sheet.day = world.climate.days
	sheet.map = world.layout.key
	var fits := func(at: Vector2) -> bool: return slice == 0 or world.risk.at(Vector3(at.x, 0, at.y)) == slice - 1
	sheet.cells = player.chart.cells.duplicate()
	for i in sheet.cells.size():
		if sheet.cells[i] != 0 and not fits.call(world.maps.center_of(i)):
			sheet.cells[i] = 0
	for i in player.chart.stages.size():
		var place := world.layout.places[i]
		if player.chart.stages[i] > 0 and fits.call(Vector2(place.position.x, place.position.z)):
			sheet.places[place.name] = mini(player.chart.stages[i], Chart.Stage.REACHED)
	if parts & Part.MARKS:
		for mark in player.ink.marks:
			if mark.is_open and fits.call(mark.at):
				sheet.ink.add_mark(mark.icon, mark.at, mark.text, mark.day, true)
	if parts & Part.LINES:
		sheet.ink.lines = player.ink.lines.filter(func(line: PackedVector2Array) -> bool: return Array(line).all(fits))
	if parts & Part.ROUTE and Array(player.ink.route).all(fits):
		sheet.ink.route = player.ink.route.duplicate()
	if parts & Part.SIGHTS:
		for key in player.ink.sights:
			if fits.call(player.ink.sights[key].at):
				sheet.ink.sights[key] = player.ink.sights[key]
	sheet.seal()
	if sheet.share == 0:
		player.tell(Note.NOTHING_TO_DRAW)
		return false
	return _hand_out(world, id, index, sheet, Note.MAP_DRAWN)


func _copy(world: GameWorld, id: int, index: int) -> bool:
	var inventory := world.players[id].inventory
	var original := inventory.in_bag(index)
	if original == null or original.sheet == null or not _may_write(world, id):
		return false
	var blank := inventory.find_in_bag(func(item: Item) -> bool: return item.def.is_parchment)
	if blank < 0:
		world.players[id].tell(Note.NO_PARCHMENT)
		return false
	return _hand_out(world, id, blank, original.sheet, Note.MAP_COPIED)


## Parşömeni harcar, haritayı verir; yer yoksa ikisi de olmaz.
func _hand_out(world: GameWorld, id: int, blank: int, sheet: MapSheet, note: Note) -> bool:
	var player := world.players[id]
	var trial := player.inventory.copy()
	trial.remove_from_bag(blank, 1)
	var drawn := Item.create(ItemCatalog.shared(_balance).by_key("map"))
	drawn.sheet = sheet
	if not trial.take(drawn, false):
		player.tell(Note.NO_ROOM, drawn.def)
		return false
	player.inventory.become(trial)
	player.tell(note)
	world.sync_gear(id)
	return true


## Dövüşürken kâğıt kalem çıkmaz.
func _may_write(world: GameWorld, id: int) -> bool:
	return not world.combat.fighters[id].in_combat()


func _look(world: GameWorld, player: WorldPlayer, at: Vector3) -> void:
	var day := world.climate.days
	var present: Dictionary[String, bool] = {}
	var changed := false
	for building: Building in world.buildings.all.values():
		if _is_near(building.origin, at, _sight) and not building.pieces.is_empty():
			present[MapInk.key_of(MapInk.Sort.BUILDING, building.origin)] = true
			changed = player.ink.note(MapInk.Sort.BUILDING, building.origin, day, building.is_abandoned) or changed
	for tent: Campsites.Tent in world.camps.all.values():
		if _is_near(tent.position, at, _sight):
			present[MapInk.key_of(MapInk.Sort.CAMP, tent.position)] = true
			changed = player.ink.note(MapInk.Sort.CAMP, tent.position, day, tent.is_abandoned) or changed
	for i in world.layout.camps.size():
		var nest := world.layout.camps[i].spots[0]
		if _is_near(nest, at, _sight):
			present[MapInk.key_of(MapInk.Sort.NEST, nest)] = true
			changed = player.ink.note(MapInk.Sort.NEST, nest, day, not world.creatures.is_nest_alive(i)) or changed
	for key: String in player.ink.sights.keys():
		var where := player.ink.sights[key].at
		if not present.has(key) and _is_near(Vector3(where.x, 0, where.y), at, _gone):
			player.ink.sights.erase(key)
			changed = true
	player.is_ink_changed = player.is_ink_changed or changed


static func _is_near(a: Vector3, b: Vector3, reach: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < reach
