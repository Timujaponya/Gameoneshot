class_name RoadNet
extends RefCounted
## Atlasın yolları tek bir ağ olarak (docs/WORLD.md D.2). Uzun yol burada aranır, ızgara yalnızca uçlarda ve kapanan
## yerlerde kurulur. Yollar yer ortalarında birleşir; birbirinin üstünden geçen yollar da oradan bağlanır.

## Bu kadar yakın noktaları olan iki yol birbirine bağlıdır, m.
const JOIN := 6.0

var points: PackedVector2Array = []
## Noktanın yolu; uçları paylaşan yollarda ilk yazılan.
var road_of: PackedInt32Array = []
## Noktadan komşularına en dik gidiş, m/m. Arabaya açık yolda 0: atlas taş ve toprak yolu arabanın çıkacağı eğimde açar.
var steep: PackedFloat32Array = []

var _links: Array[Vector2i] = []
var _by_cell: Dictionary[Vector2i, PackedInt32Array] = {}
var _graphs: Dictionary[String, AStar2D] = {}


## line: yolun noktaları, y zeminin yüksekliği. for_carts: taş ya da toprak yol.
func add_road(line: PackedVector3Array, for_carts: bool) -> void:
	var road := 0 if road_of.is_empty() else road_of[-1] + 1
	var last := -1
	for i in line.size():
		var at := Vector2(line[i].x, line[i].z)
		var id := _point_at(at) if i == 0 or i == line.size() - 1 else -1
		if id < 0:
			id = points.size()
			points.append(at)
			road_of.append(road)
			steep.append(0.0)
			var near: PackedInt32Array = _by_cell.get(_cell(at), PackedInt32Array())
			for other in _around(at, JOIN):
				if road_of[other] != road:
					_links.append(Vector2i(other, id))
			near.append(id)
			_by_cell[_cell(at)] = near
		if last >= 0 and last != id:
			_links.append(Vector2i(last, id))
		if last >= 0 and last != id and not for_carts:
			var rise := absf(line[i].y - line[i - 1].y) / maxf(at.distance_to(points[last]), 0.1)
			steep[last] = maxf(steep[last], rise)
			steep[id] = maxf(steep[id], rise)
		last = id


## Bu yolcuya açık ağ. Yuva ve risk bölgesi yer değiştirmediği için aynı istekte yeniden kurulmaz.
func graph(land: Roads.Land, wish: Roads.Wish) -> AStar2D:
	var key := var_to_str([wish.nest_gap, wish.climb, wish.zones])
	if _graphs.has(key):
		return _graphs[key]
	var made := AStar2D.new()
	made.reserve_space(points.size())
	for i in points.size():
		made.add_point(i, points[i])
		if not wish.is_open(land.risk, points[i]) or (wish.climb > 0.0 and steep[i] * Roads.CELL * 2.0 > wish.climb):
			made.set_point_disabled(i)
	for link in _links:
		made.connect_points(link.x, link.y)
	for camp in land.layout.camps:
		for i in _around(Vector2(camp.spots[0].x, camp.spots[0].z), wish.nest_gap):
			made.set_point_weight_scale(i, Roads.NEST_WEIGHT)
	_graphs[key] = made
	return made


## Her yolun reach içindeki en yakın açık noktası, yakından uzağa.
func doors(open: AStar2D, at: Vector2, reach: float) -> PackedInt32Array:
	var best: Dictionary[int, int] = {}
	for i in _around(at, reach):
		if not open.is_point_disabled(i) \
				and (not best.has(road_of[i]) or points[i].distance_squared_to(at) < points[best[road_of[i]]].distance_squared_to(at)):
			best[road_of[i]] = i
	var found := best.values()
	found.sort_custom(func(a: int, b: int) -> bool: return points[a].distance_squared_to(at) < points[b].distance_squared_to(at))
	return PackedInt32Array(found)


func _point_at(at: Vector2) -> int:
	var found := _around(at, 0.5)
	return -1 if found.is_empty() else found[0]


func _around(at: Vector2, reach: float) -> PackedInt32Array:
	var found: PackedInt32Array = []
	var low := _cell(at - Vector2(reach, reach))
	var high := _cell(at + Vector2(reach, reach))
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			for i in _by_cell.get(Vector2i(x, y), PackedInt32Array()):
				if points[i].distance_to(at) <= reach:
					found.append(i)
	return found


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / 32.0), floori(at.y / 32.0))
