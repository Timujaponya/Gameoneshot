class_name RegionLayout
extends RefCounted
## Bir bölgenin kurallarca bilinen kısmı: alan, ruh bağı noktaları, yaratık yuvaları. Sahne bilmez; sunucu ve istemci
## aynısını kurar.

class BindPoint:
	## Ölenin yeniden doğduğu yer (11.1): yerleşim ya da ruh bağı taşı.
	var name := ""
	var position := Vector3.ZERO
	var spawns: Array[Transform3D] = []


class Camp:
	## Yaratık yuvası (B18). Her yer bir yaratığındır.
	var creature := ""
	var spots: Array[Vector3] = []
	## Zindana aitse lairs sırası, değilse -1.
	var lair := -1


class Lair:
	## Zindan (B18). Açık zindanın yaratıkları camps içindedir; kapalınınki yalnızca açılınca doğar.
	var name := ""
	## Açık zindanın ortası ya da kapalı zindanın dünyadaki kapısı.
	var position := Vector3.ZERO
	var facing := Vector3.ZERO
	var radius := 0.0
	## arena.rooms sırası; açık zindanda -1.
	var room := -1
	## Kapalı zindanın ortası ve içerideki çıkışın önü.
	var center := Vector3.ZERO
	var door := Vector3.ZERO
	var camps: Array[Camp] = []
	## Kişisel hikâyenin mekânı (Story): kapısı özle değil hikâyeyle açılır, aynı adda birden çok kopyası vardır.
	var is_tale := false
	## Hikâyenin izlerinin ortaya göre yerleri, planda yazan adlarıyla.
	var spots: Dictionary[String, Vector3] = {}

	func is_closed() -> bool:
		return room >= 0


class Biome:
	## "forest", "swamp", "mountain", "steppe", "volcanic".
	var kind := ""
	var position := Vector3.ZERO


class Place:
	var name := ""
	var position := Vector3.ZERO
	var radius := 0.0
	## Kule ya da zirve: araştırınca çevre uzaktan görülür (10.11).
	var is_lookout := false
	## Ek araştırma isteyen sır (10.20); has_secret değilse yoktur.
	var has_secret := false
	var secret := Vector3.ZERO
	## Yer araştırılınca verilen ipucu.
	var hint := ""


class Site:
	## Kaynağın açılabileceği yer (B17). kind: economy.json nodes anahtarı.
	var kind := ""
	var position := Vector3.ZERO


class Pond:
	## Sığ gölet; balık kıyısından tutulur (B12 Toplama).
	var position := Vector3.ZERO
	var radius := 0.0
	## Su yüzünün yüksekliği.
	var level := 0.0


class Stream:
	## Akarsu; points su yüzünün orta çizgisidir. Sığdır, her yerinden yürünür.
	var points: PackedVector3Array = []
	var width := 0.0


class Station:
	## Kasabadaki iş yeri: "forge", "bench", "cauldron" (B12), "merchant", "terminal" (4.1-1), "depot" (B17 banka), "gate" (B7 sabit kapı),
	## "rift" (B18 kapalı zindanın kapısı), "descent" (kişisel hikâyenin mekânına inen ağız).
	## Inner Domain odasında ayrıca "vault", "garden" ve "door".
	var kind := ""
	var name := ""
	## Yerleşimin adı: tüccarın kasası ve teslimatlar yerleşime aittir (4.1-1).
	var town := ""
	## Inner Domain ya da zindan odasındaysa arena.rooms sırası, değilse -1.
	var room := -1
	## "rift" ise lairs sırası; "descent" ise ilk kopyanınki.
	var lair := -1
	var position := Vector3.ZERO
	## Önünde durulan yan (yerleşimin ortasına doğru).
	var facing := Vector3.ZERO


class Post:
	## Yerleşim muhafızının durduğu yer (B14).
	var town := ""
	var position := Vector3.ZERO
	## Yalanı anlayabilen nadir muhafız.
	var is_holy := false


class Resident:
	## Adı olan yerleşim sakininin yerleri (B18 NPC toplumu); kendisi Townsfolk'tadır.
	var town := ""
	var trade := ""
	var home := Vector3.ZERO
	var work := Vector3.ZERO
	var square := Vector3.ZERO
	var facing := 0.0


class Work:
	## Dünya olayıyla yükselebilen kalıcı ortak yapı (B18): yerleşimin gözcü kulesi.
	var town := ""
	var position := Vector3.ZERO
	var yaw := 0.0
	var is_raised := false


class Crop:
	## Ekili tarla; yalnızca görünür, toplanmaz.
	var position := Vector3.ZERO
	var size := Vector2.ZERO
	var yaw := 0.0


## İş yerine elle uzanılan en büyük uzaklık (stations.reach bunun altındadır); ötesi "yakınında mı" sorusudur.
const ARM := 6.0
const WORK_SIZE := Vector3(2.8, 7.5, 2.8)
## İş yeri dizininin karesi; bundan uzağı arayan bütün listeye bakar.
const STATION_CELL := 64.0

## Kayıtta ve ağda haritayı ayırt eden ad.
var key := ""
var name := ""
var arena: CombatArena
## RiskZones.slices; boşsa bölgeyi sunucu seçer.
var slices: PackedInt32Array = []
## Pişmiş zemin; doluysa biyom ve risk bölgesi ondan okunur, slices ve biomes boştur.
var ground: GroundGrid
## Atlasın yol ağı; yoksa yol bütün haritanın ızgarasında aranır.
var roads: RoadNet
## Biyomların tohum noktaları: her yer en yakın noktanın biyomundadır (B17 Biyomlar).
var biomes: Array[Biome] = []
## İlki yerleşimdir; yeni oyuncu ona bağlı başlar.
var bind_points: Array[BindPoint] = []
var camps: Array[Camp] = []
## Adı olan yerler; oyuncu girince ekranda yazar.
var places: Array[Place] = []
var sites: Array[Site] = []
var ponds: Array[Pond] = []
var streams: Array[Stream] = []
var stations: Array[Station] = []
var posts: Array[Post] = []
var lairs: Array[Lair] = []
var residents: Array[Resident] = []
var works: Array[Work] = []
var fields: Array[Crop] = []
## Taş döşeli meydan ve avluların çevresi (yalnızca görünüş).
var paved: Array[PackedVector2Array] = []
## Yerleşimin kapısının dışından meydanına giden yol; surun içine düz yürünmez (akın bunu izler).
var approaches: Dictionary[String, PackedVector3Array] = {}
## Atlasın açılışı (1-3); öteki haritalarda 0.
var stage := 0
## Inner Domain'lerin açıldığı odalar; arena.rooms'un başındadırlar, ardından kapalı zindanlar gelir.
var rooms: Array[Vector3] = []
## Odaların kurulu olduğu basamak (HomePlan).
var haven_tiers: PackedInt32Array = []

## Kare -> oradan STATION_CELL içinde olabilecek iş yerleri, sırayla. İş yeri eklenince baştan kurulur.
var _station_cells: Dictionary[Vector2i, Array] = {}
var _stations_known := 0
var _by_kinds: Dictionary[Array, Array] = {}
## Inner Domain odası -> içindeki kutular.
var _room_boxes: Dictionary[int, Array] = {}


## Biyomu olan harita; antrenman alanında hava ve mevsim yoktur.
func has_climate() -> bool:
	return ground != null or not biomes.is_empty()


func slices_or(zone: String) -> PackedInt32Array:
	return slices if not slices.is_empty() else PackedInt32Array([RiskZones.KEYS.find(zone)])


## Dört risk bölgesinin dördü de var mı.
func has_every_zone() -> bool:
	return ground != null or slices.size() >= 4


func add_biome(kind: String, x: float, z: float) -> void:
	var biome := Biome.new()
	biome.kind = kind
	biome.position = Vector3(x, 0, z)
	biomes.append(biome)


func biome_at(at: Vector3) -> String:
	if ground:
		return ground.biome_at(at)
	var best := "forest"
	var best_distance := INF
	for biome in biomes:
		var distance := Vector2(at.x - biome.position.x, at.z - biome.position.z).length_squared()
		if distance < best_distance:
			best = biome.kind
			best_distance = distance
	return best


## Çevresinde count doğuş yeri olan nokta; doğanlar dışarı bakar.
func add_bind_point(point_name: String, at: Vector3, count: int, radius: float) -> void:
	var point := BindPoint.new()
	point.name = point_name
	point.position = at
	for i in count:
		var angle := TAU * i / count
		var away := Vector3(-sin(angle), 0, -cos(angle))
		point.spawns.append(Transform3D(Basis(Vector3.UP, angle), at + away * radius))
	bind_points.append(point)


func add_camp(creature: String, at: Vector3, count: int, radius: float) -> void:
	camps.append(make_camp(creature, at, count, radius))


func make_camp(creature: String, at: Vector3, count: int, radius: float) -> Camp:
	var camp := Camp.new()
	camp.creature = creature
	for i in count:
		var spot := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * radius
		spot.y = arena.base_height(spot.x, spot.z)
		camp.spots.append(spot)
	return camp


func add_place(place_name: String, at: Vector3, radius: float) -> void:
	var place := Place.new()
	place.name = place_name
	place.position = at
	place.radius = radius
	places.append(place)


## Göletin ya da akarsuyun içinde mi; köprüdeki değildir.
func is_in_water(at: Vector3) -> bool:
	for pond in ponds:
		if Vector2(at.x - pond.position.x, at.z - pond.position.z).length() < pond.radius and at.y < pond.level + 0.1:
			return true
	var flat := Vector2(at.x, at.z)
	for stream in streams:
		for i in range(1, stream.points.size()):
			var a := stream.points[i - 1]
			var b := stream.points[i]
			var near := Geometry2D.get_closest_point_to_segment(flat, Vector2(a.x, a.z), Vector2(b.x, b.z))
			if near.distance_to(flat) < stream.width * 0.5 and at.y < maxf(a.y, b.y) + 0.1:
				return true
	return false


## Son eklenen yere sır koyar.
func hide_secret(at: Vector3, hint: String) -> void:
	var place := places[-1]
	place.has_secret = true
	place.secret = Vector3(at.x, arena.base_height(at.x, at.z), at.z)
	place.hint = hint


func add_site(kind: String, x: float, z: float) -> void:
	var site := Site.new()
	site.kind = kind
	site.position = Vector3(x, arena.base_height(x, z), z)
	sites.append(site)


func add_station(kind: String, station_name: String, at: Vector3, town: String = "") -> void:
	var station := Station.new()
	station.kind = kind
	station.name = station_name
	station.town = town
	station.position = Vector3(at.x, arena.base_height(at.x, at.z), at.z)
	stations.append(station)


func add_post(town: String, at: Vector3, is_holy: bool = false) -> void:
	var post := Post.new()
	post.town = town
	post.position = Vector3(at.x, arena.base_height(at.x, at.z), at.z)
	post.is_holy = is_holy
	posts.append(post)


## Ortak yapıyı dünyaya diker; sunucu ve istemci aynısını yapar.
func raise_work(index: int) -> void:
	var work := works[index]
	if not work.is_raised:
		work.is_raised = true
		arena.add_on_ground(work.position.x, work.position.z, WORK_SIZE, work.yaw, "watchtower")


## Inner Domain odasını sahibinin basamağına göre kurar (B7, V-117); sunucu ve istemci aynısını yapar. İş yerlerinin
## numarası değişmez, yalnızca yeri değişir.
func furnish(room: int, tier: int) -> void:
	if haven_tiers[room] == tier:
		return
	var plan := HomePlan.of(tier)
	var middle := rooms[room]
	for box in _room_boxes.get(room, []):
		arena.remove_box(box)
	var boxes: Array[CombatArena.Box] = []
	var at := stations.find_custom(func(one: Station) -> bool: return one.room == room and one.lair < 0)
	for i in plan.fittings.size():
		var fitting := plan.fittings[i]
		var station := stations[at + i]
		station.position = middle + fitting.spot
		station.facing = Vector3.BACK.rotated(Vector3.UP, fitting.yaw)
		if fitting.size != Vector3.ZERO:
			boxes.append(arena.add_on_ground(station.position.x, station.position.z, fitting.size, fitting.yaw, fitting.kind))
	for wall in plan.walls:
		boxes.append(arena.add_on_ground(middle.x + wall.spot.x, middle.z + wall.spot.z, wall.size, wall.yaw, wall.look, 0.0))
	_room_boxes[room] = boxes
	arena.haven_half[room] = plan.half
	haven_tiers[room] = tier
	_stations_known = 0


func boxes_of(room: int) -> Array[CombatArena.Box]:
	return _room_boxes[room]


## Erişilen en yakın iş yeri; kinds boşsa hepsi sayılır. Yoksa -1. El erişiminde duvarın öte yanındaki sayılmaz.
func station_near(at: Vector3, reach: float, kinds: Array[String] = []) -> int:
	if reach > STATION_CELL:
		return _nearest_of(_of_kinds(kinds), at, reach, kinds)
	if _stations_known != stations.size():
		_index_stations()
	return _nearest_of(_station_cells.get(Vector2i(floori(at.x / STATION_CELL), floori(at.z / STATION_CELL)), []), at, reach, kinds)


## Bu türlerden iş yerlerinin sırası; bütün haritada aranırken yüzlercesine bakılmaz.
func _of_kinds(kinds: Array[String]) -> Array:
	if _stations_known != stations.size():
		_index_stations()
	if not _by_kinds.has(kinds):
		_by_kinds[kinds.duplicate()] = range(stations.size()).filter(func(i: int) -> bool: return kinds.is_empty() or kinds.has(stations[i].kind))
	return _by_kinds[kinds]


## Her iş yeri, STATION_CELL kadar yakınındaki karelerin hepsine yazılır: arayan yalnızca kendi karesine bakar.
func _index_stations() -> void:
	_station_cells.clear()
	_by_kinds.clear()
	_stations_known = stations.size()
	for i in stations.size():
		var cell := Vector2i(floori(stations[i].position.x / STATION_CELL), floori(stations[i].position.z / STATION_CELL))
		for x in range(cell.x - 1, cell.x + 2):
			for z in range(cell.y - 1, cell.y + 2):
				_station_cells.get_or_add(Vector2i(x, z), []).append(i)


func _nearest_of(candidates: Array, at: Vector3, reach: float, kinds: Array[String]) -> int:
	var best := -1
	var best_distance := reach
	for i: int in candidates:
		var distance := at.distance_to(stations[i].position)
		if distance < best_distance and (kinds.is_empty() or kinds.has(stations[i].kind)) and (reach > ARM or is_same_side(at, i)):
			best = i
			best_distance = distance
	return best


## Yerleşimin dışından meydanına giden yol. Kapısı yazılmamış haritalarda açıklık doğudadır.
func way_into(town: String) -> PackedVector3Array:
	if approaches.has(town):
		return approaches[town]
	var place := places.find_custom(func(one: Place) -> bool: return one.name == town)
	var square := places[place].position if place >= 0 else Vector3.ZERO
	return [square + Vector3(17, 0, 0), square + Vector3(3.0, 0, 2.0)]


## İkisi de aynı yapının içinde ya da ikisi de açıkta mı.
func is_same_side(at: Vector3, station: int) -> bool:
	return arena.enclosures.is_empty() or arena.enclosure_at(at + Vector3.UP * 0.3) == arena.enclosure_at(stations[station].position + Vector3.UP * 0.3)


## Terminali olan ilk yerleşim; hiç yoksa boş.
func first_town() -> String:
	for station in stations:
		if station.kind == "terminal":
			return station.town
	return ""


## Yerleşimin terminali; o yerleşim yoksa ilk terminal, hiç yoksa -1.
func terminal_in(town: String) -> int:
	var first := -1
	for i in stations.size():
		if stations[i].kind == "terminal":
			if stations[i].town == town:
				return i
			first = i if first < 0 else first
	return first


## Noktanın içinde olduğu kapalı zindan ya da hikâye mekânı; başka yerdeyse null.
func hall_at(at: Vector3) -> Lair:
	if not arena.is_in_room(at) or arena.is_haven(at):
		return null
	var room := arena.room_at(at)
	var found := lairs.find_custom(func(one: Lair) -> bool: return one.room == room)
	return lairs[found] if found >= 0 else null


## Bulunulan yerin adı; adsız araziyse bölgenin adı.
func place_name_at(at: Vector3) -> String:
	if arena.is_in_room(at):
		var hall := hall_at(at)
		return hall.name if hall else "Inner Domain"
	for place in places:
		if Vector2(at.x - place.position.x, at.z - place.position.z).length() < place.radius:
			return place.name
	return name
