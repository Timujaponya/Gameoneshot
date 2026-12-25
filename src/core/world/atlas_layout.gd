class_name AtlasLayout
extends RefCounted
## Yaban atlasının bölgesi (docs/WORLD.md): zemin GroundGrid'den, yerler data/world/atlas.json'dan gelir. Koda yer
## yazılmaz; atlas yeniden kurulunca harita kendiliğinden değişir. Planı olan yerin suru, evi, iş yeri, muhafızı, sakini,
## yuvası ve sırrı planından; planı olmayanınki yalnızca türünden ve yaratıklarından kurulur.

const PATH := "res://data/world/atlas.json"
const LAST_STAGE := 3
## Dünyanın bugün açık olan büyüklüğü (D.4 birinci açılış); sonraki açılış bu sayıyı artırır.
const OPEN_STAGE := 1
## Yolun sınıfı: 1 taş, 2 toprak, 3 patika.
const TRAIL := 3
## Ruh taşı olan türler; ilk açılışın şehri başa gelir, yeni oyuncu orada uyanır.
const BINDING: Array[String] = ["city", "town", "village", "outpost", "hub", "stone"]
## Yürüyerek girilen zindan sayılan türler (B18): özleri doğumlarla tükenir.
const LAIRS: Array[String] = ["dungeon", "cave", "mine"]
## Ağaç ve kayanın tür dairesinin tamamında bitmediği yerler; ötekilerin yalnızca ortası boştur.
const BARE: Array[String] = ["city", "town", "village", "outpost", "hub", "stone", "fort", "boss", "dungeon", "raid", "cave", "mine", "vault", "lake"]
const WILD_CLEAR := 8.0
## Atlasta geçen ama yuvası olmayan av hayvanları; onları Wildlife dolaştırır.
const PREY: Array[String] = ["deer", "hare"]
## Ağaçlar kareye göre serpilir ki dünya büyüyünce eskilerin yeri değişmesin.
const PLOT := 64.0
const TRIES := 20
## Girilebilen yapının içinde eşya olan kutular.
const FURNITURE: Array[String] = ["counter", "hearth", "bed", "shed", "wall"]
## Dışarıdaki kutunun görünüşü; yazmayan kendi adıyla kalır.
const LOOKS: Dictionary[String, String] = {"wall": "rampart", "palisade": "wood", "tower": "bastion", "shed": "lean_to", "counter": "lean_to"}
## Anıtın basamağından yükselen gövdesi: çarpılır, ayrı modeli yoktur (tools/atlas/adorn.py).
const CORE := "core"
## Modelinin uzun kenarı z olanlar; planda uzun kenar x'tir.
const ALONG_Z: Array[String] = ["wood", "ruin"]
## Yolun kenarında ağaçsız kalan pay.
const VERGE := 1.5
## Yuvadaki yaratık sayısı -> aralarının yarıçapı.
const NEST_RADIUS: Array[float] = [0.0, 0.0, 1.7, 2.7, 3.5]
## Kaynakların seçildiği karenin kenarı; karede tür başına RegionLayouts.SITES_PER_KIND yer vardır.
const RESOURCE_CELL := 240.0
## Çay boyunca balık yerlerinin arası.
const STREAM_FISHING := 90.0
const TOWER_SIZE := Vector3(4.5, 9.0, 4.5)
## Kapalı zindanların içi.
const HALL_PLAN := "mahzen"
## Kişisel hikâyenin mekânı: içinin planı, yerin kimliği ve bu ektir. Her kopyada başka bir oyuncunun hikâyesi yaşanır.
const TALE_PLAN := "_ici"
const TALE_COPIES := 4


## stage: dünyanın açıldığı büyüklük (1: 1,2 km, 2: 1,8 km, 3: 2,5 km). Zemin dosyası okunamazsa null.
static func build(stage: int = OPEN_STAGE) -> RegionLayout:
	var ground := GroundGrid.shared()
	if ground == null:
		return null
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var layout := RegionLayout.new()
	layout.key = "atlas"
	layout.name = "Yaban"
	layout.ground = ground
	layout.stage = stage
	var arena := CombatArena.new()
	layout.arena = arena
	arena.half_extent = atlas.half[str(stage)]
	arena.terrain = Terrain.new()
	arena.terrain.grid = ground
	var clear := RegionLayouts.Clear.new()
	var plans := {}
	for plan: Dictionary in atlas.plans:
		plans[plan.id] = plan
	var sites: Array = atlas.sites.filter(func(site: Dictionary) -> bool: return int(site.stage) <= stage)
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kind == "city" and b.kind != "city")
	for site: Dictionary in sites:
		_settle(layout, site, plans.get(site.id, {}), clear)
	_fill_waters(layout, atlas, stage)
	layout.roads = RoadNet.new()
	for road: Dictionary in atlas.roads:
		if int(road.stage) <= stage:
			var line: PackedVector3Array = []
			for point: Array in road.points:
				line.append(Vector3(point[0], point[2], point[1]))
			layout.roads.add_road(line, int(road["class"]) < TRAIL)
			_mark_borders(layout, line, float(road.width), clear)
	for shell in arena.enclosures:
		if shell.is_cave():
			# Mağaranın yeri ağzıdır: ortası kaya olabilir, rehber kapıya götürür.
			_move_to_door(layout.places[layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == shell.name)], shell.doors[0].position)
		var middle := shell.bounds.get_center()
		clear.keep(Vector3(middle.x, 0, middle.y), shell.bounds.size.length() * 0.5 + 2.0)
	_scatter(layout, clear)
	_lay_resources(layout, clear)
	_stock_waters(layout)
	RegionLayouts._dig_rooms(layout)
	for site: Dictionary in sites:
		if site.kind == "vault":
			_dig_hall(layout, site, plans[HALL_PLAN])
	# Hikâyenin içerisi yeri daha açılmadan da vardır (test dünyasında denenir); ağzı yalnızca yeri açılınca.
	for site: Dictionary in atlas.sites:
		if site.kind == "story":
			_dig_tale(layout, site, plans[site.id + TALE_PLAN], int(site.stage) <= stage)
	return layout


## Yeri kurar: adı, planının kutuları, iş yerleri, insanları ve yaratıkları.
static func _settle(layout: RegionLayout, site: Dictionary, plan: Dictionary, clear: RegionLayouts.Clear) -> void:
	var arena := layout.arena
	var middle := Vector2(site.x, site.z)
	var at := Vector3(site.x, arena.base_height(site.x, site.z), site.z)
	var radius := float(site.r)
	clear.keep(at, radius if site.kind in BARE else minf(radius, WILD_CLEAR))
	layout.add_place(site.name, at, radius)
	layout.places[-1].is_lookout = site.kind == "lookout"
	if plan.is_empty():
		if site.kind in BINDING:
			arena.add_on_ground(at.x, at.z, RegionLayouts.STONE_SIZE, 0.6, "bind")
			layout.add_bind_point(site.name, at, 6, 3.2)
		elif site.kind == "lookout":
			arena.add_on_ground(at.x, at.z, TOWER_SIZE, 0.4, "tower")
			clear.keep(at, 9.0)
	else:
		clear.keep(at, float(plan.half) - 4.0, false)
		build_shells(arena, plan, middle)
		_raise_boxes(layout, site.name, plan, middle)
		_place_people(layout, site.name, plan, middle)
	if site.kind in ["vault", "story"]:
		clear.keep(at, 9.0)
	else:
		_place_foes(layout, site, plan, middle)


## Kapalı yerlerin dışında duran kutular ve iş yerleri. İçerideki eşyayı build_shells kurmuştur.
static func _raise_boxes(layout: RegionLayout, town: String, plan: Dictionary, middle: Vector2) -> void:
	var arena := layout.arena
	var shelled: Array[int] = []
	for i: int in plan.areas.size():
		if plan.areas[i].has("shell"):
			shelled.append(i)
	for box: Dictionary in plan.boxes:
		var at := middle + Vector2(box.x, box.z)
		var spot := Vector3(at.x, arena.base_height(at.x, at.y), at.y)
		var yaw := deg_to_rad(box.rot)
		if box.has("station"):
			_add_station(layout, town, box, spot, yaw)
			continue
		if plan.has("cave") or int(box.get("of", -1)) in shelled or (box.kind in FURNITURE and arena.enclosure_at(spot + Vector3.UP * 0.5)):
			continue
		var look: String = LOOKS.get(box.kind, box.kind)
		if plan.has("floor") and box.kind == "wall":
			look = "broken_wall"
		if look in ALONG_Z:
			arena.add_on_ground(at.x, at.y, Vector3(box.d, box.h, box.w), yaw + PI * 0.5, look)
		else:
			arena.add_on_ground(at.x, at.y, Vector3(box.w, box.h, box.d), yaw, look)
	for area: Dictionary in plan.areas:
		if area.kind == "field":
			var field := RegionLayout.Crop.new()
			field.position = Vector3(middle.x + area.x, 0, middle.y + area.z)
			field.size = Vector2(area.w, area.d)
			field.yaw = deg_to_rad(area.get("rot", 0.0))
			layout.fields.append(field)
		elif area.kind in ["plaza", "court"] and not area.has("shell"):
			var ring: PackedVector2Array = []
			for point: Array in area.get("points", []):
				ring.append(middle + Vector2(point[0], point[1]))
			if ring.is_empty():
				var turn := -deg_to_rad(area.get("rot", 0.0))
				for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
					ring.append(middle + Vector2(area.x, area.z) + (corner * Vector2(area.w, area.d)).rotated(turn))
			layout.paved.append(ring)


static func _add_station(layout: RegionLayout, town: String, box: Dictionary, at: Vector3, yaw: float) -> void:
	layout.arena.add_on_ground(at.x, at.z, Vector3(box.w, box.h, box.d), yaw, box.station)
	if box.station == "bind":
		layout.add_bind_point(town, at, 6, 3.2)
		return
	layout.add_station(box.station, box.label, at, town)
	layout.stations[-1].facing = Vector3(sin(yaw), 0, cos(yaw))


## Muhafız yerleri, sakinler, gözcü kulesinin yeri, kapıdan meydana giden yol ve sır.
static func _place_people(layout: RegionLayout, town: String, plan: Dictionary, middle: Vector2) -> void:
	var arena := layout.arena
	var put := func(point: Array) -> Vector3:
		var at := middle + Vector2(point[0], point[1])
		return Vector3(at.x, arena.base_height(at.x, at.y), at.y)
	for mark: Dictionary in plan.marks:
		var at: Vector3 = put.call([mark.x, mark.z])
		match mark.kind:
			"guard", "holy":
				layout.add_post(town, at, mark.kind == "holy")
			"watch":
				var work := RegionLayout.Work.new()
				work.town = town
				work.position = at
				layout.works.append(work)
			"secret":
				layout.hide_secret(at, mark.label)
			"ore":
				for i in 2:
					var side := arena.push_out(at + Vector3(i * 2.4 - 1.2, 0, 0), 0.5, 1.8)
					layout.add_site("iron", side.x, side.z)
	for row: Dictionary in plan.get("people", []):
		var one := RegionLayout.Resident.new()
		one.town = town
		one.trade = row.trade
		one.home = put.call(row.home)
		one.work = put.call(row.work)
		one.square = put.call(row.square)
		one.facing = deg_to_rad(row.yaw)
		layout.residents.append(one)
	if not plan.get("ways", []).is_empty() and plan.ways[0].size() > 1:
		var way: PackedVector3Array = []
		for point: Array in plan.ways[0]:
			way.append(put.call(point))
		layout.approaches[town] = way


## Atlastaki "ghoul x7, crypt_keeper" yazısından yuvalar. Planda işaretli yerler varsa oralara dağılır; en son yazılan
## tek yaratık boss işaretinin yerindedir.
static func _place_foes(layout: RegionLayout, site: Dictionary, plan: Dictionary, middle: Vector2) -> void:
	var foes := _foes_of(site.foes)
	if foes.is_empty():
		return
	var lair := -1
	if site.kind in LAIRS:
		var one := RegionLayout.Lair.new()
		one.name = site.name
		one.position = layout.places[-1].position
		one.radius = site.r
		if not plan.is_empty():
			var door: Dictionary = plan.marks.filter(func(mark: Dictionary) -> bool: return mark.kind == "entry")[0]
			var at := middle + Vector2(door.x, door.z)
			one.door = Vector3(at.x, layout.arena.base_height(at.x, at.y), at.y)
			one.center = one.position
			one.position = one.door
			one.radius = site.r * 1.2
			_move_to_door(layout.places[-1], one.door)
		layout.lairs.append(one)
		lair = layout.lairs.size() - 1
	for camp in _camps_of(layout, foes, plan, middle):
		camp.lair = lair
		layout.camps.append(camp)


## Girilen yerin adı kapısındadır, dairesi yine tamamını kaplar.
static func _move_to_door(place: RegionLayout.Place, door: Vector3) -> void:
	place.radius += place.position.distance_to(door)
	place.position = door


## [[tür, sayı], ...]; atlasta yeni diye yazılan, oyunda daha olmayan yaratık atlanır.
static func _foes_of(text: String) -> Array[Array]:
	var found: Array[Array] = []
	for part in text.split(", ", false):
		var words := part.split(" x")
		if not words[0].is_valid_ascii_identifier() or words[0] in PREY:
			continue
		found.append([words[0], int(words[1]) if words.size() > 1 else 1])
	return found


static func _camps_of(layout: RegionLayout, foes: Array[Array], plan: Dictionary, middle: Vector2) -> Array[RegionLayout.Camp]:
	var made: Array[RegionLayout.Camp] = []
	var spots: Array = plan.get("marks", []).filter(func(mark: Dictionary) -> bool: return mark.kind == "foe")
	var thrones: Array = plan.get("marks", []).filter(func(mark: Dictionary) -> bool: return mark.kind == "boss")
	for i in foes.size():
		var creature: String = foes[i][0]
		var count: int = foes[i][1]
		if not thrones.is_empty() and (count == 1 or spots.is_empty()):
			made.append(_nest(layout, creature, middle + Vector2(thrones[0].x, thrones[0].z), count))
		elif spots.is_empty():
			made.append(_nest(layout, creature, middle, count))
		else:
			var left := count
			for k in spots.size():
				var share := mini(left, int(spots[k].get("count", ceili(float(left) / (spots.size() - k)))))
				if share > 0:
					made.append(_nest(layout, creature, middle + Vector2(spots[k].x, spots[k].z), share))
				left -= share
	return made


static func _nest(layout: RegionLayout, creature: String, at: Vector2, count: int) -> RegionLayout.Camp:
	var camp := layout.make_camp(creature, Vector3(at.x, 0, at.y), count, NEST_RADIUS[mini(count, NEST_RADIUS.size() - 1)])
	for i in camp.spots.size():
		var free := layout.arena.push_out(camp.spots[i], 0.7, 2.0)
		camp.spots[i] = Vector3(free.x, layout.arena.base_height(free.x, free.z), free.z)
	return camp


static func _fill_waters(layout: RegionLayout, atlas: Dictionary, stage: int) -> void:
	for lake: Dictionary in atlas.ponds:
		if int(lake.stage) <= stage:
			var pond := RegionLayout.Pond.new()
			pond.radius = lake.r
			pond.level = layout.ground.height(lake.x + pond.radius, lake.z) - 0.3
			pond.position = Vector3(lake.x, pond.level, lake.z)
			layout.ponds.append(pond)
	for entry: Dictionary in atlas.streams:
		if entry.water:
			var stream := RegionLayout.Stream.new()
			stream.width = entry.width
			for point: Array in entry.points:
				stream.points.append(Vector3(point[0], point[2], point[1]))
			layout.streams.append(stream)


## Yolun risk bölgesi değiştirdiği yerde iki yanda birer direk durur (B2 Okunabilirlik: sınır dünyadan görünür).
static func _mark_borders(layout: RegionLayout, line: PackedVector3Array, width: float, clear: RegionLayouts.Clear) -> void:
	for i in range(1, line.size()):
		var from := line[i - 1]
		var parts := maxi(1, ceili(from.distance_to(line[i]) / 2.0))
		for k in parts:
			var a := from.lerp(line[i], float(k) / parts)
			var b := from.lerp(line[i], float(k + 1) / parts)
			if layout.ground.zone_at(a) == layout.ground.zone_at(b) or not clear.is_free(Vector2(b.x, b.z)):
				continue
			var side := (b - a).cross(Vector3.UP).normalized() * (width * 0.5 + 1.2)
			clear.keep(b, 2.0, false)
			for at: Vector3 in [b + side, b - side]:
				layout.arena.add_on_ground(at.x, at.z, Vector3(0.45, 3.0, 0.45), 0.0, "border")


## Damar kayanın, kereste ağacın dibinde, kanotu açıktadır; öz yatağı yalnızca kırmızı ve siyahtadır (B17 Kaynaklar).
static func _lay_resources(layout: RegionLayout, clear: RegionLayouts.Clear) -> void:
	var arena := layout.arena
	var inner := arena.half_extent - 6.0
	var count: Dictionary[Vector3i, int] = {}
	for box in arena.boxes:
		var kind := "iron" if box.look == "rock" else ("timber" if box.look == "tree" else "")
		if kind.is_empty():
			continue
		var out := maxf(box.size.x, box.size.z) * 0.72 + 0.5
		var at := Vector2(box.center.x + cos(box.yaw * 5.0) * out, box.center.z + sin(box.yaw * 5.0) * out)
		var cell := Vector3i(floori(at.x / RESOURCE_CELL), floori(at.y / RESOURCE_CELL), int(kind == "iron"))
		if count.get(cell, 0) < RegionLayouts.SITES_PER_KIND and maxf(absf(at.x), absf(at.y)) < inner and not clear.is_kept(at) \
				and RegionLayouts._is_open(arena, at):
			layout.add_site(kind, at.x, at.y)
			count[cell] = count.get(cell, 0) + 1
	var random := RandomNumberGenerator.new()
	var last := ceili(arena.half_extent / RESOURCE_CELL)
	for z in range(-last, last):
		for x in range(-last, last):
			random.seed = (x + 512) * 1024 + z + 40000512
			for i in RegionLayouts.SITES_PER_KIND * 3 / 2:
				var kind := "herb" if i % 3 != 2 else "essence"
				var at := Vector2(x + random.randf(), z + random.randf()) * RESOURCE_CELL
				if maxf(absf(at.x), absf(at.y)) < inner and not clear.is_kept(at) and RegionLayouts._is_open(arena, at) \
						and (kind == "herb" or layout.ground.zone_at(Vector3(at.x, 0, at.y)) >= 2) and layout.ground.worn_at(at.x, at.y) < 0.0:
					layout.add_site(kind, at.x, at.y)


## Balık yerleri kaynakların sonuna eklenir: göletlerin kıyısı ve çayın kenarı.
static func _stock_waters(layout: RegionLayout) -> void:
	RegionLayouts._stock_ponds(layout)
	var inner := layout.arena.half_extent - 8.0
	for stream in layout.streams:
		var walked := 0.0
		for i in range(1, stream.points.size()):
			var a := stream.points[i - 1]
			var b := stream.points[i]
			walked += a.distance_to(b)
			if walked < STREAM_FISHING or maxf(absf(b.x), absf(b.z)) > inner:
				continue
			walked = 0.0
			var at := b + (b - a).cross(Vector3.UP).normalized() * stream.width * 0.3 * (1.0 if i % 2 else -1.0)
			layout.add_site("fish", at.x, at.z)
			layout.sites[-1].position.y = b.y


## Zindan özüyle açılan kapalı zindan ve dünyadaki kapısı (B18).
static func _dig_hall(layout: RegionLayout, site: Dictionary, plan: Dictionary) -> void:
	# Mahzenin olağan yaratığı işaretlerdeki sayı kadardır; atlas yalnızca türünü söyler.
	var foes := _foes_of(site.foes)
	foes[0][1] = 0
	for mark: Dictionary in plan.marks:
		foes[0][1] += int(mark.get("count", 0))
	var lair := _dig_room(layout, site, plan, foes)
	RegionLayouts._add_station(layout, "rift", site.name, "", lair.position + Vector3.FORWARD, Vector3(0, 0, -0.01), Vector3(2.2, 3.6, 0.6))
	layout.stations[-1].lair = layout.lairs.size() - 1
	_add_exit(layout, lair)


## Kişisel hikâyenin mekânı (V-142): aynı planın kopyaları ve yeri açıksa hepsinin ortak ağzı.
static func _dig_tale(layout: RegionLayout, site: Dictionary, plan: Dictionary, is_open: bool) -> void:
	var first := layout.lairs.size()
	for i in TALE_COPIES:
		var lair := _dig_room(layout, site, plan, _foes_of(site.foes))
		lair.is_tale = true
		for mark: Dictionary in plan.marks:
			if mark.kind == "tale":
				lair.spots[mark.label] = Vector3(mark.x, 0, mark.z)
		_add_exit(layout, lair)
	if is_open:
		var mouth: Dictionary = plan.mouth
		var at := layout.lairs[first].position + Vector3.FORWARD
		layout.arena.add_on_ground(at.x, at.z, Vector3(mouth.w, mouth.h, mouth.d), 0.0, mouth.look)
		layout.add_station("descent", site.name, at)
		layout.stations[-1].facing = Vector3.BACK
		layout.stations[-1].lair = first


static func _add_exit(layout: RegionLayout, lair: RegionLayout.Lair) -> void:
	RegionLayouts._add_station(layout, "door", "Çıkış", "", lair.center, lair.door - lair.center + Vector3(0, 0, 2.2), Vector3(1.8, 3.2, 0.5))
	layout.stations[-1].room = lair.room


## Dünyanın uzağındaki kapalı oda. İçi, Inner Domain odalarının ötesindedir.
static func _dig_room(layout: RegionLayout, site: Dictionary, plan: Dictionary, foes: Array[Array]) -> RegionLayout.Lair:
	var arena := layout.arena
	var center := Vector3(CombatArena.ROOMS_AT + (RegionLayouts.ROOM_COLUMNS + arena.rooms.size() - arena.haven_count) * RegionLayouts.ROOM_GAP, 0, 0)
	arena.rooms.append(center)
	var middle := Vector2(center.x, center.z)
	for box: Dictionary in plan.boxes:
		arena.add_on_ground(middle.x + box.x, middle.y + box.z, Vector3(box.w, box.h, box.d), deg_to_rad(box.rot), "dungeon" if box.kind == "wall" else String(box.kind))
	var entry: Dictionary = plan.marks.filter(func(mark: Dictionary) -> bool: return mark.kind == "entry")[0]
	var lair := RegionLayout.Lair.new()
	lair.name = site.name
	lair.position = Vector3(site.x, arena.base_height(site.x, site.z), site.z)
	lair.radius = 6.0
	lair.room = arena.rooms.size() - 1
	lair.center = center
	lair.door = center + Vector3(entry.x, 0, entry.z)
	lair.facing = Vector3.BACK
	layout.lairs.append(lair)
	lair.camps = _camps_of(layout, foes, plan, middle)
	for camp in lair.camps:
		camp.lair = layout.lairs.size() - 1
	return lair


## Planın girilebilen yerlerini at'e kurar.
static func build_shells(arena: CombatArena, plan: Dictionary, at: Vector2) -> void:
	if plan.has("cave"):
		_raise(arena, _shell_of(arena, at, Enclosure.CAVE, plan.title, plan.cave, plan.floor, plan.mouths), plan.boxes, at)
	for area: Dictionary in plan.areas:
		if area.has("shell"):
			var shell := _shell_of(arena, at, area.shell.kind, area.label, area.shell.h, [area.points], area.shell.doors)
			if area.shell.has("hearth"):
				shell.has_hearth = true
				shell.hearth = Vector3(area.shell.hearth[0] + at.x, shell.level, area.shell.hearth[1] + at.y)
			_raise(arena, shell, plan.boxes.filter(func(box: Dictionary) -> bool: return box.get("of", -1) == plan.areas.find(area)), at)
			for box: Dictionary in plan.boxes:
				var spot := Vector2(box.x, box.z) + at
				if not box.has("of") and box.kind in FURNITURE and shell.covers(spot):
					var size := Vector3(box.w, box.h, box.d)
					shell.furniture.append(arena.add_box(Vector3(spot.x, shell.level + size.y * 0.5, spot.y), size, deg_to_rad(box.rot),
							"wall" if box.kind == "wall" else String(box.kind)))


static func _shell_of(arena: CombatArena, at: Vector2, kind: String, name: String, height: float, rings: Array, doors: Array) -> Enclosure:
	var shell := Enclosure.new()
	shell.kind = kind
	shell.name = name
	shell.height = height
	for ring: Array in rings:
		var line: PackedVector2Array = []
		for point: Array in ring:
			line.append(Vector2(point[0], point[1]) + at)
		shell.rings.append(line)
	# Yapıların yeri düzlenmiştir; zemin kapıda ölçülür.
	var first := Vector2(doors[0].x, doors[0].z) + at
	shell.level = arena.base_height(first.x, first.y)
	for entry: Dictionary in doors:
		var door := Enclosure.Door.new()
		door.position = Vector3(entry.x + at.x, shell.level, entry.z + at.y)
		door.width = entry.w
		door.yaw = deg_to_rad(entry.rot)
		shell.doors.append(door)
	return shell


static func _raise(arena: CombatArena, shell: Enclosure, boxes: Array, at: Vector2) -> void:
	var walls: Array[Dictionary] = []
	for box: Dictionary in boxes:
		walls.append({"at": Vector2(box.x, box.z) + at, "size": Vector2(box.w, box.d), "yaw": deg_to_rad(box.rot)})
	shell.raise(arena, walls)


## RegionLayouts._scatter'ın kareli hâli; sıklık ve ölçüler aynıdır.
static func _scatter(layout: RegionLayout, clear: RegionLayouts.Clear) -> void:
	var arena := layout.arena
	var inner := arena.half_extent - 4.0
	var last := ceili(arena.half_extent / PLOT)
	var random := RandomNumberGenerator.new()
	for z in range(-last, last):
		for x in range(-last, last):
			random.seed = (x + 512) * 1024 + z + 512
			for i in TRIES:
				var at := Vector3((x + random.randf()) * PLOT, 0, (z + random.randf()) * PLOT)
				var yaw := random.randf_range(0.0, PI)
				var size := random.randf()
				if maxf(absf(at.x), absf(at.z)) > inner or not clear.is_free(Vector2(at.x, at.z)) \
						or layout.ground.worn_at(at.x, at.z) > -VERGE:
					continue
				var biome := layout.ground.biome_at(at)
				if biome == "steppe" and i % 4 != 0 and i % 5 != 0:
					continue
				clear.keep(at, 3.2, false)
				if i % 4 == 0 or (i % 4 == 1 and (biome == "mountain" or biome == "volcanic")):
					arena.add_on_ground(at.x, at.z, Vector3(1.6 + size * 2.4, 1.6 + size * 2.0, 1.4 + size * 1.6), yaw, "rock")
				else:
					arena.add_on_ground(at.x, at.z, Vector3(0.5, 5.0 + size * 3.0, 0.5), yaw, "tree")
