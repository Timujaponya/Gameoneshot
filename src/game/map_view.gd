class_name MapView
extends Control
## Keşif haritası (10.1, B19 Mini harita). Yalnızca karakterin gördüğü yerler açılır; kuzey yukarıdadır.
## Büyük harita yer adlarını ve bölgeleri de yazar, küçük harita yalnızca araziyi, seni, partiyi ve loncanı gösterir.

const ZONE_CELL := 10.0
const FOG := Color(0.035, 0.04, 0.045)
const PARTY := Color(0.45, 0.72, 0.85)
const GUILD := Color(0.78, 0.62, 0.86)
const ME := Color(0.95, 0.85, 0.55)
const CAMP := Color(1.0, 0.6, 0.3)
const INK := Color(0.9, 0.84, 0.68)
const ROUTE := Color(0.62, 0.8, 0.55)
const PARCHMENT := Color(0.62, 0.52, 0.36, 0.5)
const SIGHT_NAMES: Array[String] = ["yapı", "kamp", "yuva"]
## Yazının çakışmadan durabileceği yerler, denenme sırasıyla: x yazının genişliği, y yüksekliği cinsinden yön.
const SPOTS: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, -1), Vector2(-1, -1),
		Vector2(1, 1), Vector2(-1, 1), Vector2(0, -2), Vector2(0, 2)]
## Yazıların biri ötekine yer bırakırken öncelik sırası: küçük olan önce yerleşir.
enum Rank { PERSON, PLACE, MARK, HEARSAY, UNKNOWN, NOTE }
## Sığmayan yazı imleç bu kadar yakına gelince okunur.
const HOVER := 10.0
const STAGES: Array[String] = ["", "uzaktan görüldü", "ulaşıldı", "araştırıldı", "sırrı bulundu"]

## Büyük haritada tıklanan yer, dünya düzleminde (x, z).
signal clicked(at: Vector2)
## Basılı tutup çizilen çizgi.
signal drawn(points: PackedVector2Array)

var is_big := false
## Çizgi aracı seçiliyse sürükleme çizgi çeker.
var is_drawing := false
## Üstüne serilen, çantadaki okunmuş harita; keşif kaydını değiştirmez (10.2).
var sheet: MapSheet:
	set(value):
		if sheet != value:
			sheet = value
			_paint_sheet()
## Haritanın gösterdiği genişlik, metre.
var across := 100.0

var _client: MatchClient
var _terrain: ImageTexture
var _terrain_across := 0.0
## Pişmiş zeminin risk bölgeleri: kare başına ZONE_CELL metre.
var _zones: ImageTexture
var _fog: ImageTexture
var _fog_image: Image
## Sise işlenmiş kareler.
var _fogged: PackedByteArray = []
var _sheet_ink: ImageTexture
var _stroke: PackedVector2Array = []
var _navigation := Navigation.new(Balance)
## Bu karede yazılacaklar ve yazıların örtmemesi gereken işaretler; her çizimde yeniden toplanır.
var _labels: Array[Note] = []
var _marks_at: Array[Rect2] = []


class Note:
	var at: Vector2
	var text: String
	var color: Color
	var font_size: int
	var rank: Rank

	func _init(where: Vector2, what: String, tint: Color, height: int, order: Rank) -> void:
		at = where
		text = what
		color = tint
		font_size = height
		rank = order


func _init(big: bool) -> void:
	is_big = big
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if big else Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## terrain: RegionView.map_image; genişliği terrain_across metredir.
func set_up(client: MatchClient, terrain: Image, terrain_across: float) -> void:
	_client = client
	_terrain = ImageTexture.create_from_image(terrain)
	_terrain_across = terrain_across
	if is_big:
		across = client.layout.arena.half_extent * 2.0
	_zones = _paint_zones() if client.layout.ground else null
	_fog_image = Image.create_empty(client.chart_side, client.chart_side, false, Image.FORMAT_RGBA8)
	_fog_image.fill(FOG)
	_fogged.resize(client.chart_side * client.chart_side)
	_fogged.fill(Chart.Cell.UNKNOWN)
	show_chart()


func show_chart() -> void:
	if _fog_image == null:
		return
	var alphas: Array[float] = [1.0, 0.6, 0.0]
	# Büyük haritada on binlerce kare vardır; yalnızca değişen satırlar boyanır.
	var side := _client.chart_side
	for row in side:
		var here := _client.chart.cells.slice(row * side, (row + 1) * side)
		if here == _fogged.slice(row * side, (row + 1) * side):
			continue
		for i in side:
			_fog_image.set_pixel(i, row, Color(FOG, alphas[mini(here[i], 2)]))
	_fogged = _client.chart.cells.duplicate()
	_fog = ImageTexture.create_from_image(_fog_image)
	if sheet:
		_paint_sheet()
	queue_redraw()


## Okunan haritanın bildiği kareler parşömen rengiyle; oyuncunun kendi bildiği yerde arazi zaten açıktır.
func _paint_sheet() -> void:
	_sheet_ink = null
	if sheet and _client and sheet.cells.size() == _client.chart.cells.size():
		var side := _client.chart_side
		var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
		for i in sheet.cells.size():
			image.set_pixel(i % side, i / side, Color(PARCHMENT, PARCHMENT.a if sheet.cells[i] > 0 and _client.chart.cells[i] < Chart.Cell.WALKED else 0.0))
		_sheet_ink = ImageTexture.create_from_image(image)
	queue_redraw()


## Haritadaki noktanın dünyadaki yeri; tam metreye yuvarlanır.
func ground_at(point: Vector2) -> Vector2:
	var half := across * 0.5
	return ((point - size * 0.5) * across / size.x).clamp(Vector2(-half, -half), Vector2(half, half)).round()


func _gui_input(event: InputEvent) -> void:
	if not is_big or _client == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_stroke = [ground_at(event.position)]
		elif not _stroke.is_empty():
			if is_drawing and _stroke.size() > 1:
				drawn.emit(Navigation.simplified(_stroke, MapInk.MAX_POINTS, 1.0))
			elif not is_drawing:
				clicked.emit(_stroke[0])
			_stroke = []
	elif event is InputEventMouseMotion and is_drawing and not _stroke.is_empty():
		var at := ground_at(event.position)
		if at.distance_to(_stroke[-1]) >= 2.0:
			_stroke.append(at)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FOG)
	_labels.clear()
	_marks_at.clear()
	if _client == null or _fog == null or not _client.shown.has(_client.id):
		return
	var me := _client.shown[_client.id]
	var is_outside := not _client.layout.arena.is_in_room(me.position)
	var middle := Vector2.ZERO if is_big else Vector2(me.position.x, me.position.z)
	var scale := size.x / across
	var to_map := func(at: Vector3) -> Vector2: return (Vector2(at.x, at.z) - middle) * scale + size * 0.5
	var half := _client.layout.arena.half_extent
	var corner: Vector2 = to_map.call(Vector3(-half, 0, -half))
	draw_texture_rect(_terrain, Rect2(size * 0.5 - (middle + Vector2.ONE * _terrain_across * 0.5) * scale, Vector2.ONE * _terrain_across * scale), false)
	_draw_zones(to_map, half * scale)
	draw_texture_rect(_fog, Rect2(corner, Vector2.ONE * half * 2.0 * scale), false)
	# Haritanın dışı.
	for side in _outside(Rect2(corner, Vector2.ONE * half * 2.0 * scale)):
		draw_rect(side, FOG)
	if is_big:
		if sheet and _sheet_ink:
			draw_texture_rect(_sheet_ink, Rect2(corner, Vector2.ONE * half * 2.0 * scale), false)
			_draw_ink(sheet.ink, to_map, 0.6)
			_draw_sheet_places(to_map)
		_draw_ink(_client.ink, to_map, 1.0)
		if _stroke.size() > 1:
			_draw_line(_stroke, to_map, INK, 1.6)
		_draw_places(to_map)
	for tent: Campsites.Tent in _client.tents.values():
		if tent.owner_id == _client.id:
			draw_circle(to_map.call(tent.position), 4.0, CAMP)
	for number in _client.guild_mates:
		var near: FighterState = _client.shown.get(number)
		var at: Vector2 = to_map.call(near.position if near else _ground(_client.guild_mates[number]))
		# Renk dışında biçimi de ayrı: baklava lonca, daire grup.
		draw_colored_polygon([at + Vector2(0, -4.5), at + Vector2(4.5, 0), at + Vector2(0, 4.5), at + Vector2(-4.5, 0)], GUILD)
		_block(at, 4.5)
		if is_big:
			_write(at, People.name_of(number), GUILD, Rank.PERSON)
	if _client.party != 0:
		for one in _client.companions:
			if one.number == _client.id or one.seen_tick < 0:
				continue
			# Görünüyorsa tam yeri; haber kesildiyse son bilinen yeri içi boş halka (10.17).
			var near: FighterState = _client.shown.get(one.number)
			var at: Vector2 = to_map.call(near.position if near and one.is_live else _ground(one.at))
			if one.is_live:
				draw_circle(at, 3.5, PARTY)
			else:
				draw_arc(at, 3.5, 0, TAU, 12, Color(PARTY, 0.75), 1.3)
			_block(at, 3.5)
			if is_big:
				_write(at, People.name_of(one.number) + ("" if one.is_live else ", %d dk önce" % maxi(1, one.age / 60)), Color(PARTY, 1.0 if one.is_live else 0.75), Rank.PERSON)
	if is_outside:
		_draw_me(me, to_map)
	_draw_labels()
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.FRAME, false, 1.5)


func _outside(inside: Rect2) -> Array[Rect2]:
	return [Rect2(0, 0, size.x, maxf(0, inside.position.y)), Rect2(0, 0, maxf(0, inside.position.x), size.y),
			Rect2(0, inside.end.y, size.x, maxf(0, size.y - inside.end.y)), Rect2(inside.end.x, 0, maxf(0, size.x - inside.end.x), size.y)]


func _paint_zones() -> ImageTexture:
	var half := _client.layout.arena.half_extent
	var side := roundi(half * 2.0 / ZONE_CELL)
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for z in side:
		for x in side:
			var at := Vector3((x + 0.5) * ZONE_CELL - half, 0, (z + 0.5) * ZONE_CELL - half)
			image.set_pixel(x, z, Color(Hud.RISK_COLORS[_client.layout.ground.zone_at(at)], 0.2))
	return ImageTexture.create_from_image(image)


## Bölgeler hafif renkle; sis altında kalan kısım görünmez.
func _draw_zones(to_map: Callable, reach: float) -> void:
	if _zones:
		draw_texture_rect(_zones, Rect2(to_map.call(Vector3(-1, 0, -1) * _client.layout.arena.half_extent), Vector2.ONE * reach * 2.0), false)
		return
	var slices := _client.layout.slices
	if slices.size() < 2:
		return
	var center: Vector2 = to_map.call(Vector3.ZERO)
	for i in slices.size():
		var fan: PackedVector2Array = [center]
		for step in 9:
			fan.append(center + Vector2.from_angle(TAU * (i + step / 8.0) / slices.size()) * reach * 1.5)
		draw_colored_polygon(fan, Color(Hud.RISK_COLORS[slices[i]], 0.13))
	for i in slices.size():
		draw_line(center, center + Vector2.from_angle(TAU * i / slices.size()) * reach * 1.5, Color(0.8, 0.75, 0.6, 0.35), 1.0)


func _draw_places(to_map: Callable) -> void:
	for i in _client.chart.stages.size():
		var stage := _client.chart.stages[i]
		if stage == Chart.Stage.UNKNOWN:
			continue
		var place := _client.layout.places[i]
		var at: Vector2 = to_map.call(place.position)
		var color := UiKit.TEXT if stage >= Chart.Stage.REACHED else UiKit.DIM
		if stage >= Chart.Stage.RESEARCHED:
			draw_circle(at, 3.5, color)
		else:
			draw_arc(at, 3.5, 0, TAU, 12, color, 1.2)
		_block(at, 3.5)
		var is_known := stage >= Chart.Stage.REACHED
		_write(at, place.name if is_known else "?", color, Rank.PLACE if is_known else Rank.UNKNOWN)


## Yalnızca okunan haritanın bildiği yerler; karakterin kendi kaydına girmez.
func _draw_sheet_places(to_map: Callable) -> void:
	for i in _client.layout.places.size():
		var place := _client.layout.places[i]
		if sheet.places.has(place.name) and _client.chart.stages[i] < Chart.Stage.REACHED:
			var at: Vector2 = to_map.call(place.position)
			draw_arc(at, 3.5, 0, TAU, 12, Color(INK, 0.7), 1.2)
			_block(at, 3.5)
			var is_named := sheet.places[place.name] >= Chart.Stage.REACHED
			_write(at, place.name if is_named else "?", Color(INK, 0.75), Rank.HEARSAY if is_named else Rank.UNKNOWN)


func _draw_ink(ink: MapInk, to_map: Callable, strength: float) -> void:
	for line in ink.lines:
		_draw_line(line, to_map, Color(INK, 0.8 * strength), 1.6)
	if not ink.route.is_empty():
		_draw_line(ink.route, to_map, Color(ROUTE, strength), 2.2)
		for point in ink.route:
			draw_circle(to_map.call(_ground(point)), 3.0, Color(ROUTE, strength))
	for sight: MapInk.Sight in ink.sights.values():
		var at: Vector2 = to_map.call(_ground(sight.at))
		var color := Color(UiKit.DIM if sight.is_quiet else CAMP, strength)
		match sight.sort:
			MapInk.Sort.BUILDING:
				draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), color, false, 1.5)
			MapInk.Sort.CAMP:
				draw_polyline([at + Vector2(-4, 3), at + Vector2(0, -4), at + Vector2(4, 3), at + Vector2(-4, 3)], color, 1.5)
			MapInk.Sort.NEST:
				draw_line(at + Vector2(-3, -3), at + Vector2(3, 3), color, 1.5)
				draw_line(at + Vector2(-3, 3), at + Vector2(3, -3), color, 1.5)
		_block(at, 4.0)
		# Gün yazısı işaretin altında durmayı yeğler.
		_write(at + Vector2(0, 20), "%s%d. gün" % ["duyum, " if sight.is_hearsay else "", sight.day + 1], Color(color, 0.8 * strength), Rank.NOTE, 10)
	for mark in ink.marks:
		var at: Vector2 = to_map.call(_ground(mark.at))
		draw_icon(self, mark.icon, at, 6.0, Color(INK, strength))
		_block(at, 6.0)
		if mark.text:
			_write(at, mark.text, Color(INK, strength), Rank.MARK)


## İşaret simgeleri çizgiyle çizilir; 8 simge MapInk.Icon sırasındadır.
static func draw_icon(on: CanvasItem, icon: MapInk.Icon, at: Vector2, r: float, color: Color) -> void:
	on.draw_circle(at, r + 2.0, Color(0, 0, 0, 0.55))
	match icon:
		MapInk.Icon.FLAG:
			on.draw_line(at + Vector2(-0.5, 0.9) * r, at + Vector2(-0.5, -0.9) * r, color, 1.5)
			on.draw_colored_polygon([at + Vector2(-0.5, -0.9) * r, at + Vector2(0.8, -0.45) * r, at + Vector2(-0.5, 0.0) * r], color)
		MapInk.Icon.DANGER:
			on.draw_polyline([at + Vector2(0, -0.9) * r, at + Vector2(0.9, 0.75) * r, at + Vector2(-0.9, 0.75) * r, at + Vector2(0, -0.9) * r], color, 1.5)
			on.draw_line(at + Vector2(0, -0.3) * r, at + Vector2(0, 0.4) * r, color, 1.5)
		MapInk.Icon.LOOT:
			on.draw_colored_polygon([at + Vector2(0, -r), at + Vector2(r * 0.8, 0), at + Vector2(0, r), at + Vector2(-r * 0.8, 0)], color)
		MapInk.Icon.WATER:
			for y: float in [-0.35, 0.35]:
				on.draw_polyline([at + Vector2(-0.9, y) * r, at + Vector2(-0.45, y - 0.35) * r, at + Vector2(0, y) * r,
						at + Vector2(0.45, y - 0.35) * r, at + Vector2(0.9, y) * r], color, 1.5)
		MapInk.Icon.HOME:
			on.draw_polyline([at + Vector2(-0.7, 0.8) * r, at + Vector2(-0.7, -0.1) * r, at + Vector2(0, -0.9) * r,
					at + Vector2(0.7, -0.1) * r, at + Vector2(0.7, 0.8) * r, at + Vector2(-0.7, 0.8) * r], color, 1.5)
		MapInk.Icon.FOE:
			on.draw_line(at + Vector2(-0.8, -0.8) * r, at + Vector2(0.8, 0.8) * r, color, 1.5)
			on.draw_line(at + Vector2(0.8, -0.8) * r, at + Vector2(-0.8, 0.8) * r, color, 1.5)
			on.draw_arc(at, r * 0.5, 0, TAU, 12, color, 1.2)
		MapInk.Icon.CAVE:
			on.draw_arc(at + Vector2(0, 0.6) * r, r * 0.9, PI, TAU, 12, color, 2.0)
			on.draw_line(at + Vector2(-0.9, 0.6) * r, at + Vector2(0.9, 0.6) * r, color, 1.5)
		MapInk.Icon.CROSS:
			on.draw_line(at + Vector2(-0.8, -0.8) * r, at + Vector2(0.8, 0.8) * r, color, 2.0)
			on.draw_line(at + Vector2(0.8, -0.8) * r, at + Vector2(-0.8, 0.8) * r, color, 2.0)


func _draw_line(points: PackedVector2Array, to_map: Callable, color: Color, width: float) -> void:
	var line: PackedVector2Array = []
	for point in points:
		line.append(to_map.call(_ground(point)))
	if line.size() > 1:
		draw_polyline(line, color, width, true)


func _write(at: Vector2, text: String, color: Color, rank: Rank, font_size: int = 12) -> void:
	_labels.append(Note.new(at, text, color, font_size, rank))


func _block(at: Vector2, radius: float) -> void:
	_marks_at.append(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))


## Yazılar en son ve birbirine binmeden basılır; sığmayan, imleç işaretinin üstüne gelince okunur.
func _draw_labels() -> void:
	# Aynı sıradakiler geliş sırasını korusun: yazılar kareden kareye yer değiştirmez.
	var ordered: Array[Note] = []
	for rank in Rank.size():
		ordered.append_array(_labels.filter(func(one: Note) -> bool: return one.rank == rank))
	var font := get_theme_default_font()
	var anchors: PackedVector2Array = []
	var sizes: PackedVector2Array = []
	for one in ordered:
		anchors.append(one.at)
		sizes.append(Vector2(font.get_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.font_size).x, font.get_height(one.font_size)))
	var spots := placed(anchors, sizes, size, _marks_at)
	for i in ordered.size():
		if spots[i].has_area():
			_print(ordered[i], spots[i])
	if not is_big:
		return
	var mouse := get_local_mouse_position()
	for i in ordered.size():
		if not spots[i].has_area() and mouse.distance_to(anchors[i]) <= HOVER:
			var rect := _spot(anchors[i], sizes[i], SPOTS[0], size)
			draw_rect(rect.grow(2.0), Color(0, 0, 0, 0.85))
			_print(ordered[i], rect)
			return


func _print(one: Note, rect: Rect2) -> void:
	var font := get_theme_default_font()
	var start := rect.position + Vector2(0, font.get_ascent(one.font_size))
	draw_string_outline(font, start, one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.font_size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, start, one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.font_size, one.color)


## Her yazı için, öncelik sırasıyla, ne ötekilere ne işaretlere binen ilk yer; yer yoksa alanı olmayan Rect2.
static func placed(anchors: PackedVector2Array, sizes: PackedVector2Array, within: Vector2, marks: Array[Rect2] = []) -> Array[Rect2]:
	var taken := marks.duplicate()
	var out: Array[Rect2] = []
	for i in anchors.size():
		var found := Rect2()
		for way in SPOTS:
			var rect := _spot(anchors[i], sizes[i], way, within)
			if not taken.any(func(other: Rect2) -> bool: return rect.intersects(other)):
				found = rect
				taken.append(rect)
				break
		out.append(found)
	return out


## Noktanın verilen yanındaki yazı kutusu; haritanın içinde tutulur.
static func _spot(at: Vector2, text: Vector2, way: Vector2, within: Vector2) -> Rect2:
	var gap := 5.0
	var middle := at + Vector2(way.x * (text.x * 0.5 + gap), way.y * (text.y * 0.5 + gap))
	var from := middle - text * 0.5
	from.x = clampf(from.x, 4.0, maxf(4.0, within.x - text.x - 4.0))
	from.y = clampf(from.y, 2.0, maxf(2.0, within.y - text.y - 2.0))
	return Rect2(from.round(), text)


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


## Haritadaki yerin yanılma payı (Navigation.error_at): bilinen yerde 0, kaybolmuşsa Navigation.LOST.
func error_at(me: FighterState) -> float:
	var skill := SkillBook.shared(Balance).by_key("cartography")
	return _navigation.error_at(me.position, _client.chart.stages, _client.layout, _client.growth.level(skill, SkillBook.shared(Balance)),
			_client.belongings.bag.any(func(item: Item) -> bool: return item.def.is_compass), me.focusing, _client.climate.murk(_client.layout, me.position))


## Bilinen yerlerin yakınında konum net, vahşi doğada büyük haritada yaklaşıktır ya da hiç bilinmez (10.3).
func _draw_me(me: FighterState, to_map: Callable) -> void:
	var error := error_at(me) if is_big else 0.0
	if error < 0.0:
		return
	if error > 0.0:
		var at: Vector2 = to_map.call(_ground(Navigation.rough(me.position, error)))
		draw_circle(at, error * size.x / across, Color(ME, 0.16))
		draw_arc(at, error * size.x / across, 0, TAU, 24, Color(ME, 0.6), 1.2)
		return
	var tip: Vector2 = to_map.call(me.position)
	var ahead := Vector2(me.forward().x, me.forward().z)
	var side := ahead.orthogonal()
	draw_colored_polygon([tip + ahead * 7.0, tip - ahead * 4.0 + side * 4.5, tip - ahead * 4.0 - side * 4.5], ME)


## Yanındaki yerin keşif durumu ve ilk keşfi (10.20, 10.22).
static func describe(client: MatchClient, place: int) -> String:
	var stage := client.chart.stages[place]
	var text := "%s: %s" % [client.layout.places[place].name if stage >= Chart.Stage.REACHED else "?", STAGES[stage]]
	if stage >= Chart.Stage.RESEARCHED and client.chart_view.firsts[place] > 0:
		text += ", ilk keşif %d. gün%s" % [client.chart_view.first_days[place] + 1, " (sen)" if client.chart_view.firsts[place] == 2 else ""]
	if stage == Chart.Stage.RESEARCHED and client.layout.places[place].has_secret:
		text += "\n    " + client.layout.places[place].hint
	return text
