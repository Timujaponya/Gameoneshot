class_name MapView
extends Control
## Keşif haritası (10.1, B19 Mini harita). Yalnızca karakterin gördüğü yerler açılır; kuzey yukarıdadır.
## Büyük harita yer adlarını ve bölgeleri de yazar, küçük harita yalnızca araziyi, seni ve partiyi gösterir.

const FOG := Color(0.035, 0.04, 0.045)
const PARTY := Color(0.45, 0.72, 0.85)
const ME := Color(0.95, 0.85, 0.55)
const CAMP := Color(1.0, 0.6, 0.3)
const STAGES: Array[String] = ["", "uzaktan görüldü", "ulaşıldı", "araştırıldı", "sırrı bulundu"]

var is_big := false
## Haritanın gösterdiği genişlik, metre.
var across := 100.0

var _client: MatchClient
var _terrain: ImageTexture
var _terrain_across := 0.0
var _fog: ImageTexture
var _fog_image: Image


func _init(big: bool) -> void:
	is_big = big
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## terrain: RegionView.map_image; genişliği terrain_across metredir.
func set_up(client: MatchClient, terrain: Image, terrain_across: float) -> void:
	_client = client
	_terrain = ImageTexture.create_from_image(terrain)
	_terrain_across = terrain_across
	if is_big:
		across = client.layout.arena.half_extent * 2.0
	_fog_image = Image.create_empty(client.chart_side, client.chart_side, false, Image.FORMAT_RGBA8)
	show_chart()


func show_chart() -> void:
	if _fog_image == null:
		return
	var alphas: Array[float] = [1.0, 0.6, 0.0]
	for i in _client.chart.cells.size():
		_fog_image.set_pixel(i % _client.chart_side, i / _client.chart_side, Color(FOG, alphas[mini(_client.chart.cells[i], 2)]))
	_fog = ImageTexture.create_from_image(_fog_image)
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FOG)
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
		_draw_places(to_map)
	for tent: Campsites.Tent in _client.tents.values():
		if tent.owner_id == _client.id:
			draw_circle(to_map.call(tent.position), 4.0, CAMP)
	if _client.party != 0:
		for id in _client.shown:
			if id != _client.id and id < Creatures.FIRST_ID and _client.shown[id].party == _client.party:
				draw_circle(to_map.call(_client.shown[id].position), 3.5, PARTY)
	if is_outside:
		_draw_me(me, to_map)
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.FRAME, false, 1.5)


func _outside(inside: Rect2) -> Array[Rect2]:
	return [Rect2(0, 0, size.x, maxf(0, inside.position.y)), Rect2(0, 0, maxf(0, inside.position.x), size.y),
			Rect2(0, inside.end.y, size.x, maxf(0, size.y - inside.end.y)), Rect2(inside.end.x, 0, maxf(0, size.x - inside.end.x), size.y)]


## Dilimler hafif renkle; sis altında kalan kısım görünmez.
func _draw_zones(to_map: Callable, reach: float) -> void:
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
	var font := get_theme_default_font()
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
		var text := place.name if stage >= Chart.Stage.REACHED else "?"
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var start := Vector2(clampf(at.x - width * 0.5, 4, size.x - width - 4), at.y - 8)
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.8))
		draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)


## Bilinen yerlerin yakınında konum net, vahşi doğada büyük haritada yaklaşıktır (10.3).
func _draw_me(me: FighterState, to_map: Callable) -> void:
	if is_big and not _knows_where(me.position):
		var rough := (me.position / 30.0).round() * 30.0
		var at: Vector2 = to_map.call(rough)
		draw_circle(at, 24.0 * size.x / across, Color(ME, 0.16))
		draw_arc(at, 24.0 * size.x / across, 0, TAU, 24, Color(ME, 0.6), 1.2)
		return
	var tip: Vector2 = to_map.call(me.position)
	var ahead := Vector2(me.forward().x, me.forward().z)
	var side := ahead.orthogonal()
	draw_colored_polygon([tip + ahead * 7.0, tip - ahead * 4.0 + side * 4.5, tip - ahead * 4.0 - side * 4.5], ME)


func _knows_where(at: Vector3) -> bool:
	for i in _client.chart.stages.size():
		if _client.chart.stages[i] >= Chart.Stage.REACHED and _client.layout.places[i].position.distance_to(at) < 45.0:
			return true
	return false


## Yanındaki yerin keşif durumu ve ilk keşfi (10.20, 10.22).
static func describe(client: MatchClient, place: int) -> String:
	var stage := client.chart.stages[place]
	var text := "%s: %s" % [client.layout.places[place].name if stage >= Chart.Stage.REACHED else "?", STAGES[stage]]
	if stage >= Chart.Stage.RESEARCHED and client.chart_view.firsts[place] > 0:
		text += ", ilk keşif %d. gün%s" % [client.chart_view.first_days[place] + 1, " (sen)" if client.chart_view.firsts[place] == 2 else ""]
	if stage == Chart.Stage.RESEARCHED and client.layout.places[place].has_secret:
		text += "\n    " + client.layout.places[place].hint
	return text
