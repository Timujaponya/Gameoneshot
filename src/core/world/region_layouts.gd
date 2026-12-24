class_name RegionLayouts
extends RefCounted
## Hazır bölgeler. Sunucu sahne açmadan, istemci sunucunun söylediği numarayla aynı bölgeyi kurar.

enum Map { TRAINING, VALE, WORLD, ATLAS }

const PEAK := Vector3(-135, 0, -150)
const STONE_SIZE := Vector3(0.8, 2.6, 0.8)
const SITES_PER_KIND := 24
const ROOMS := 64
## Odalar yan yana bu kadarlık sıralar hâlinde durur; kapalı zindanlar ilk sıranın devamındadır.
const ROOM_COLUMNS := 32
const ROOM_GAP := 120.0
## Kapalı zindanlar: adı, dünyadaki kapısı, olağan yaratığı, bossu (B18). Bölge kuralları kapının yerinden gelir.
const HALLS: Array[Array] = [
	["Unutulmuş Mahzen", Vector3(110, 0, 22), "ghoul", "crypt_keeper"],
	["Buzul Mahzeni", Vector3(-112, 0, -84), "frost_ghoul", "crypt_keeper"],
	["Kor Mahzeni", Vector3(112, 0, -108), "ash_ghoul", "ember_warden"],
]
## Göletler: (x, yarıçap, z). Vadininki dünyadaki sarı dilimde de aynı yerdedir.
const VALE_POND := Vector3(-34, 7.0, 4)
const PONDS: Array[Vector3] = [Vector3(96, 7.0, 134), Vector3(216, 7.5, 152), Vector3(-128, 7.0, 168), Vector3(-168, 9.0, 96), Vector3(-84, 7.0, -30), Vector3(88, 7.0, -24)]
const POND_DEPTH := 1.35
const FISHING_SPOTS := 5
## Ahır çitin dışındadır ki araba yanaşabilsin (B17).
const STABLE_AT := Vector3(23.0, 0, -9.0)
const HOUSES: Array[Vector3] = [Vector3(-9, 0, -4), Vector3(-7, 0, 7), Vector3(4, 0, 10), Vector3(-2, 0, -10)]
## Sakinin mesleği ve yanında çalıştığı iş yeri.
const RESIDENTS: Array[Array] = [["elder", "board"], ["trader", "merchant"], ["smith", "forge"], ["healer", "cauldron"], ["hunter", "guide"]]


class Clear:
	## Ağaç ve kaya konmayacak daireler.
	const CELL := 16.0
	var _discs: Dictionary[Vector2i, Array] = {}
	var _kept: Array[Vector3] = []

	## is_place: yerleşim, taş ya da yıkıntı; orada bitki de çıkmaz.
	func keep(at: Vector3, radius: float, is_place: bool = true) -> void:
		var disc := Vector3(at.x, at.z, radius)
		if is_place:
			_kept.append(disc)
		for x in range(floori((at.x - radius) / CELL), floori((at.x + radius) / CELL) + 1):
			for z in range(floori((at.z - radius) / CELL), floori((at.z + radius) / CELL) + 1):
				_discs.get_or_add(Vector2i(x, z), []).append(disc)

	func is_free(at: Vector2) -> bool:
		for disc: Vector3 in _discs.get(Vector2i(floori(at.x / CELL), floori(at.y / CELL)), []):
			if Vector2(at.x - disc.x, at.y - disc.y).length() < disc.z:
				return false
		return true

	func is_kept(at: Vector2) -> bool:
		for disc in _kept:
			if Vector2(at.x - disc.x, at.y - disc.y).length() < disc.z:
				return true
		return false


static func build(map: Map) -> RegionLayout:
	match map:
		Map.TRAINING:
			return training()
		Map.VALE:
			return vale()
		Map.WORLD:
			return world()
		Map.ATLAS:
			return AtlasLayout.build()
	return null


static func training() -> RegionLayout:
	var layout := RegionLayout.new()
	layout.key = "training"
	layout.name = "Antrenman alanı"
	var arena := CombatArena.new()
	layout.arena = arena
	arena.half_extent = 16.0
	arena.add_box(Vector3(-6, 1.5, -5), Vector3(5, 3, 0.7), 0.35, "dungeon")
	arena.add_box(Vector3(6.5, 1.1, -4), Vector3(0.8, 2.2, 5), 0.2, "dungeon")
	arena.add_box(Vector3(-5.5, 1.6, 3), Vector3(0.9, 3.2, 0.9), 0.4, "pillar")
	arena.add_box(Vector3(5.5, 1.6, 3.5), Vector3(0.9, 3.2, 0.9), -0.2, "pillar")
	arena.add_box(Vector3(0, 0.12, -9), Vector3(7, 0.24, 4), 0.0, "slab")
	arena.add_box(Vector3(3, 0.35, 8.5), Vector3(1.2, 0.7, 1.2), 0.5, "rock")
	for side: float in [-1.0, 1.0]:
		arena.add_box(Vector3(side * 16.2, 1.0, 0), Vector3(0.8, 2.0, 33), 0.0, "dungeon")
		arena.add_box(Vector3(0, 1.0, side * 16.2), Vector3(33, 2.0, 0.8), 0.0, "dungeon")
	# Doğuş yerlerinin hepsi alanın ortasına bakar.
	var point := RegionLayout.BindPoint.new()
	point.name = layout.name
	# Taşı yoktur; burada bağ kurulmaz ve dinlenilmez.
	point.position = Vector3(0, -100, 0)
	for place: Vector3 in [Vector3(0, 0, 5), Vector3(0, 0, -5), Vector3(9, 0, 1), Vector3(-9, 0, 1)]:
		point.spawns.append(Transform3D(Basis(Vector3.UP, atan2(place.x, place.z)), place))
	layout.bind_points.append(point)
	return layout


## Yalnız Kül Vadisi (160 m): küçük deneme haritası. Dünyada sarı dilimin içindedir.
static func vale() -> RegionLayout:
	var layout := _start("vale", "Kül Vadisi", 80.0)
	layout.add_biome("forest", 0, 0)
	var clear := Clear.new()
	_lay_vale(layout, Vector3.ZERO, clear)
	var area := Rect2(-80, -80, 160, 160)
	_fill_pond(layout, VALE_POND, clear)
	_scatter(layout, clear, area, 190, 1207)
	_add_sites(layout, clear, area, 411)
	_stock_ponds(layout)
	_dig_rooms(layout)
	return layout


## Bütün dünya (480 m): dört risk bölgesi merkezden dışa uzanan dilimlerdir (B17 Harita iskeleti). Yeşil ile siyah
## karşı karşıyadır; ikisinin arasında sarı ya da kırmızıdan geçilir. Arada yükleme ekranı yoktur.
static func world() -> RegionLayout:
	var layout := _start("world", "Yaban", 240.0)
	var arena := layout.arena
	var clear := Clear.new()
	# +X'ten +Z'ye: güneydoğu sarı, güneybatı yeşil, kuzeybatı kırmızı, kuzeydoğu siyah.
	layout.slices = [1, 0, 2, 3]
	for entry: Array in [
		["forest", -130, 150], ["forest", -60, 60], ["swamp", -195, 70],
		["forest", 135, 125], ["steppe", 45, 35], ["steppe", 205, 215],
		["mountain", -135, -150], ["mountain", -60, -210], ["mountain", -70, -50], ["mountain", -210, -50],
		["volcanic", 130, -130], ["volcanic", 60, -60], ["volcanic", 210, -50],
	]:
		layout.add_biome(entry[0], entry[1], entry[2])
	arena.terrain.raise(PEAK, 105.0, 15.0)

	_lay_green(layout, clear)
	_lay_vale(layout, Vector3(130, 0, 130), clear)
	_lay_yellow_edge(layout, clear)
	_lay_red(layout, clear)
	_lay_black(layout, clear)
	_lay_borders(layout, clear)
	_lay_cliffs(layout, clear)
	_lay_warren(layout, Vector3(150, 0, 24), clear)
	for hall in HALLS:
		layout.arena.terrain.settle(hall[1], 6.0)
		clear.keep(hall[1], 7.0)
	for pond in PONDS:
		_fill_pond(layout, pond, clear)
	_scatter(layout, clear, Rect2(-240, -240, 480, 480), 1150, 5521)
	for quarter in 4:
		_add_sites(layout, clear, Rect2((quarter % 2) * 240 - 240, (quarter / 2) * 240 - 240, 240, 240), 411 + quarter)
	_stock_ponds(layout)
	_dig_rooms(layout)
	for hall in HALLS:
		_dig_hall(layout, hall[0], hall[1], hall[2], hall[3])
	return layout


static func _start(key: String, name: String, half_extent: float) -> RegionLayout:
	var layout := RegionLayout.new()
	layout.key = key
	layout.name = name
	layout.arena = CombatArena.new()
	layout.arena.half_extent = half_extent
	layout.arena.terrain = Terrain.new()
	return layout


## En son çağrılır: yerleşimlerin iş yerleri listede önce gelir. Inner Domain odaları haritanın çok uzağındadır; aynı anda bu kadar oyuncunun alanı açık olabilir.
static func _dig_rooms(layout: RegionLayout) -> void:
	for i in ROOMS:
		layout.rooms.append(Vector3(CombatArena.ROOMS_AT + i % ROOM_COLUMNS * ROOM_GAP, 0, i / ROOM_COLUMNS * ROOM_GAP))
	layout.arena.rooms = layout.rooms.duplicate()
	layout.arena.haven_count = ROOMS
	for i in ROOMS:
		for entry: Array in [
			["door", "Çıkış", Vector3(0, 0, 6.6), Vector3(1.8, 3.2, 0.5)],
			["vault", "Kişisel depo", Vector3(-5.2, 0, -4.6), Vector3(1.6, 1.5, 1.0)],
			["bench", "Tezgâh", Vector3(-1.2, 0, -5.8), Vector3(1.8, 1.35, 0.9)],
			["cauldron", "Kazan", Vector3(2.8, 0, -5.4), Vector3(1.0, 1.3, 1.0)],
			["forge", "Örs ve ocak", Vector3(6.0, 0, -2.6), Vector3(1.5, 1.4, 1.0)],
			["garden", "Ekim yatağı", Vector3(-6.0, 0, 1.4), Vector3(3.4, 0.5, 1.4)],
		]:
			_add_station(layout, entry[0], entry[1], "", layout.rooms[i], entry[2], entry[3])
			layout.stations[-1].room = i


## Yürüyerek girilen açık zindan: damsız dehliz, sarı dilimin siyaha bakan ucunda (B17 Kesintisiz dünya, B18).
static func _lay_warren(layout: RegionLayout, at: Vector3, clear: Clear) -> void:
	if layout.arena.terrain:
		layout.arena.terrain.settle(at, 20.0)
	at.y = layout.arena.base_height(at.x, at.z)
	var lair := RegionLayout.Lair.new()
	lair.name = "Kör Dehliz"
	lair.position = at
	lair.radius = 24.0
	layout.lairs.append(lair)
	_build_warren(layout.arena, at)
	for camp in _warren_camps(layout, at, "ghoul", "crypt_keeper"):
		layout.camps.append(camp)
	layout.add_place(lair.name, at, 20.0)
	clear.keep(at, 21.0)


## Dört duvar ve iki perde: güney dehlizinden doğudaki salona, oradan batıdaki boss odasına geçilir. Kapalı ve açık
## zindanın planı birdir; güneybatıdaki açıklık giriştir.
static func _build_warren(arena: CombatArena, at: Vector3) -> void:
	for wall: Array in [
		[Vector2(0, -16), Vector2(33, 1)], [Vector2(-16, 0), Vector2(1, 33)], [Vector2(16, 0), Vector2(1, 33)],
		[Vector2(-14.25, 16), Vector2(4.5, 1)], [Vector2(3.5, 16), Vector2(26, 1)],
		[Vector2(-3.5, 5), Vector2(25, 1)], [Vector2(-1, -11), Vector2(1, 10)], [Vector2(-1, 3), Vector2(1, 4)],
	]:
		arena.add_on_ground(at.x + wall[0].x, at.z + wall[0].y, Vector3(wall[1].x, 4.4, wall[1].y), 0.0, "dungeon")
	for pillar: Vector2 in [Vector2(5, -10), Vector2(11, -4), Vector2(-11, -11), Vector2(-5, 0)]:
		arena.add_on_ground(at.x + pillar.x, at.z + pillar.y, Vector3(1.3, 4.5, 1.3), 0.3, "pillar")


static func _warren_camps(layout: RegionLayout, at: Vector3, common: String, boss: String) -> Array[RegionLayout.Camp]:
	var camps: Array[RegionLayout.Camp] = [
		layout.make_camp(common, at + Vector3(6, 0, 10.5), 3, 2.6),
		layout.make_camp(common, at + Vector3(8, 0, -8), 4, 3.2),
		layout.make_camp(boss, at + Vector3(-8.5, 0, -6), 1, 0.0),
	]
	for camp in camps:
		camp.lair = layout.lairs.size() - 1
	return camps


## Zindan özüyle açılan kapalı zindan ve dünyadaki kapısı. İçi, Inner Domain odalarının ötesindedir.
static func _dig_hall(layout: RegionLayout, name: String, gate: Vector3, common: String, boss: String) -> void:
	var arena := layout.arena
	var center := Vector3(CombatArena.ROOMS_AT + (ROOM_COLUMNS + arena.rooms.size() - arena.haven_count) * ROOM_GAP, 0, 0)
	arena.rooms.append(center)
	gate.y = arena.base_height(gate.x, gate.z)
	var lair := RegionLayout.Lair.new()
	lair.name = name
	lair.position = gate
	lair.radius = 6.0
	lair.room = arena.rooms.size() - 1
	lair.center = center
	lair.door = center + Vector3(-13.2, 0, 13.0)
	layout.lairs.append(lair)
	_build_warren(arena, center)
	lair.camps = _warren_camps(layout, center, common, boss)
	_add_station(layout, "rift", name, "", gate + Vector3(0, 0, -1), Vector3(0, 0, -0.01), Vector3(2.2, 3.6, 0.6))
	layout.stations[-1].lair = layout.lairs.size() - 1
	lair.facing = Vector3(0, 0, 1)
	_add_station(layout, "door", "Çıkış", "", center, Vector3(-11.0, 0, 15.6), Vector3(1.8, 3.2, 0.5))
	layout.stations[-1].room = lair.room


## Güneybatıda yerleşim, arada üç gulyabani yuvası ve bir ruh taşı, kuzeydoğuda Bekçi'nin yıkıntısı.
static func _lay_vale(layout: RegionLayout, origin: Vector3, clear: Clear) -> void:
	var terrain := layout.arena.terrain
	var town := origin + Vector3(-52, 0, 52)
	var stone := origin + Vector3(12, 0, -14)
	var ruin := origin + Vector3(48, 0, -48)
	terrain.flatten(town, 15.0, 0.0)
	terrain.flatten(stone, 6.0, 1.5)
	terrain.flatten(ruin, 17.0, 2.0)
	_build_town(layout, town, "Külkapı", "Tüccar Mera", clear)
	_build_ruin(layout.arena, ruin)
	_add_stone(layout, "Yalnız Taş", stone, clear)
	# İlk yuva yerleşime en yakın ve en kolay olandır.
	_add_nest(layout, "Çürük Koru", "ghoul", origin + Vector3(-18, 0, 26), 2, clear)
	_add_nest(layout, "Kemik Çukuru", "ghoul", origin + Vector3(30, 0, 12), 3, clear)
	_add_nest(layout, "Sessiz Yamaç", "ghoul", origin + Vector3(-26, 0, -26), 3, clear)
	layout.add_camp("warden", ruin, 1, 0.0)
	layout.add_place("Bekçi'nin Yıkıntısı", ruin, 18.0)
	layout.hide_secret(ruin + Vector3(0, 0, -11.5), "Avlunun kuzey ucunda toprak yeni kazılmış.")
	clear.keep(ruin, 19.0)


## Yeşil dilim: ana şehir Akçapınar, zayıf yaratıklar.
static func _lay_green(layout: RegionLayout, clear: Clear) -> void:
	var city := Vector3(-120, 0, 120)
	layout.arena.terrain.flatten(city, 32.0, 0.5)
	_build_town(layout, city, "Akçapınar", "Tüccar Orhun", clear)
	# Kutsal muhafız nadirdir: yalnızca başkentte (B14).
	layout.add_post("Akçapınar", city + Vector3(-5.0, 0, 4.4), true)
	# Şehrin çit dışındaki mahallesi; doğu kapısının önü boştur.
	for i in 7:
		var angle := deg_to_rad(60.0 + i * 40.0)
		var out := Vector3(cos(angle), 0, sin(angle)) * 25.0
		layout.arena.add_on_ground(city.x + out.x, city.z + out.z, Vector3(5, 3.4, 4), -angle + 0.2 * i, "house")
	_add_station(layout, "depot", "Banka", "Akçapınar", Vector3(city.x, 0.5, city.z), Vector3(-4.4, 0, -5.4), Vector3(1.3, 1.5, 0.9))
	clear.keep(city, 31.0)
	var stone := Vector3(-38, 0, 118)
	layout.arena.terrain.settle(stone, 6.0)
	_add_stone(layout, "Söğüt Taşı", stone, clear)
	_add_nest(layout, "Kuru Dere", "starved_ghoul", Vector3(-62, 0, 62), 2, clear)
	_add_nest(layout, "Sazlık", "starved_ghoul", Vector3(-196, 0, 74), 2, clear)
	_add_nest(layout, "Unutulmuş Mezarlık", "starved_ghoul", Vector3(-176, 0, 196), 3, clear)
	layout.hide_secret(Vector3(-176, 0, 204), "Güneydeki isimsiz mezarın taşı yerinden oynamış.")
	clear.keep(Vector3(-176, 0, 204), 3.0)
	_add_nest(layout, "Kesik Orman", "starved_ghoul", Vector3(-52, 0, 190), 2, clear)


## Sarı dilimin vadi dışındaki yarısı: ikinci kasaba ve bozkır.
static func _lay_yellow_edge(layout: RegionLayout, clear: Clear) -> void:
	var town := Vector3(48, 0, 46)
	layout.arena.terrain.settle(town, 16.0)
	_build_town(layout, town, "Tozluhan", "Tüccar Sefa", clear)
	_add_nest(layout, "Rüzgâr Ovası", "ghoul", Vector3(204, 0, 204), 3, clear)


## Kırmızı dilim: dağ. Yalnızca onarım yapılabilen ileri karakol vardır (B17).
static func _lay_red(layout: RegionLayout, clear: Clear) -> void:
	var arena := layout.arena
	var post := Vector3(-72, 0, -58)
	arena.terrain.settle(post, 12.0)
	arena.terrain.settle(PEAK, 7.0)
	post.y = arena.base_height(post.x, post.z)
	arena.add_on_ground(post.x, post.z, STONE_SIZE, 0.5, "bind")
	arena.add_on_ground(post.x - 5.0, post.z + 4.5, Vector3(5, 3.4, 4), 0.7, "house")
	_add_station(layout, "forge", "Örs ve ocak", "Donuk Karakol", post, Vector3(1.0, 0, -6.0), Vector3(1.5, 1.4, 1.0))
	# Dünyanın tek efsanevi ustası insanlardan uzakta çalışır (B12).
	_add_station(layout, "grandmaster", "Demir Ana", "Donuk Karakol", post, Vector3(-7.2, 0, -2.2), Vector3(1.6, 1.1, 1.0))
	_add_station(layout, "depot", "Karakol deposu", "Donuk Karakol", post, Vector3(6.4, 0, 2.6), Vector3(1.3, 1.5, 0.9))
	for i in range(1, 10):
		var angle := deg_to_rad(i * 36.0)
		arena.add_on_ground(post.x + cos(angle) * 10.5, post.z + sin(angle) * 10.5, Vector3(0.4, 2.4, 6.0), -angle, "wood")
	layout.add_bind_point("Donuk Karakol", post, 6, 3.2)
	layout.add_place("Donuk Karakol", post, 11.0)
	clear.keep(post, 13.0)
	layout.add_place("Buzul Doruğu", PEAK, 8.0)
	layout.places[-1].is_lookout = true
	layout.hide_secret(PEAK + Vector3(5.5, 0, 0), "Doruğun doğu kenarında buzun altında bir şey parlıyor.")
	clear.keep(PEAK, 8.0)
	_add_nest(layout, "Kırağı Geçidi", "frost_ghoul", Vector3(-150, 0, -56), 3, clear)
	_add_nest(layout, "Donmuş Kamp", "frost_ghoul", Vector3(-58, 0, -148), 3, clear)
	_add_nest(layout, "Uluyan Sırt", "frost_ghoul", Vector3(-206, 0, -146), 4, clear)
	_add_nest(layout, "Buz Mezarı", "frost_ghoul", Vector3(-122, 0, -216), 3, clear)


## Siyah dilim: yerleşim ve ruh taşı yoktur, yalnızca harabe (B17).
static func _lay_black(layout: RegionLayout, clear: Clear) -> void:
	var court := Vector3(166, 0, -172)
	layout.arena.terrain.settle(court, 17.0)
	_build_ruin(layout.arena, court)
	layout.add_camp("ember_warden", court, 1, 0.0)
	layout.add_place("Kor Avlusu", court, 18.0)
	layout.hide_secret(court + Vector3(0, 0, -11.5), "Kuzey duvarının önündeki taşların altı hâlâ sıcak.")
	clear.keep(court, 19.0)
	_add_nest(layout, "Kül Ağzı", "ash_ghoul", Vector3(66, 0, -62), 3, clear)
	_add_nest(layout, "Kara Yarık", "ash_ghoul", Vector3(156, 0, -62), 3, clear)
	_add_nest(layout, "Sönmüş Ocak", "ash_ghoul", Vector3(62, 0, -166), 4, clear)


## Dört dilimin buluştuğu kule ve dilim sınırlarındaki işaret direkleri (B2 Okunabilirlik: sınır dünyadan görünür).
static func _lay_borders(layout: RegionLayout, clear: Clear) -> void:
	layout.arena.terrain.settle(Vector3.ZERO, 8.0)
	layout.arena.add_on_ground(0, 0, Vector3(4.5, 9.0, 4.5), 0.4, "tower")
	layout.add_place("Dörtyol Kulesi", Vector3.ZERO, 10.0)
	layout.places[-1].is_lookout = true
	clear.keep(Vector3.ZERO, 9.0)
	for i in range(1, 11):
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var at := way * i * 22.0
			if clear.is_free(at):
				layout.arena.add_on_ground(at.x, at.y, Vector3(0.45, 3.0, 0.45), 0.0, "border")
				clear.keep(Vector3(at.x, 0, at.y), 3.0)


## Kırmızı dilimin ucunda iki dik kaya: ilki yalnızca halatla çıkılır, buz tutmuş ikincisine ancak köprüyle geçilir (10.10).
static func _lay_cliffs(layout: RegionLayout, clear: Clear) -> void:
	var at := Vector3(-200, 0, -212)
	layout.arena.terrain.settle(at, 14.0)
	layout.arena.add_on_ground(at.x - 7.0, at.z, Vector3(9, 8, 9), 0.0, "cliff")
	layout.arena.add_on_ground(at.x + 7.0, at.z, Vector3(9, 8, 9), 0.0, "ice_cliff")
	layout.add_place("İkiz Kayalar", at, 14.0)
	layout.hide_secret(at + Vector3(8.5, 0, 0), "Buz tutmuş kayanın tepesinde bir yığın taş var. Ona tırmanılmaz; komşu kayadan geçilebilir.")
	layout.places[-1].secret.y += 7.6
	clear.keep(at, 16.0)


## Suyun yüzü kıyıdan biraz alçaktır; dibine kadar yürünür, yüzme yoktur.
static func _fill_pond(layout: RegionLayout, spec: Vector3, clear: Clear) -> void:
	var terrain := layout.arena.terrain
	var pond := RegionLayout.Pond.new()
	pond.radius = spec.y
	terrain.settle(Vector3(spec.x, 0, spec.z), pond.radius + 1.0)
	pond.level = terrain.height(spec.x, spec.z) - 0.3
	terrain.dig(Vector3(spec.x, 0, spec.z), pond.radius, POND_DEPTH)
	pond.position = Vector3(spec.x, pond.level, spec.z)
	layout.ponds.append(pond)
	clear.keep(pond.position, pond.radius + 2.0)


## Balık yerleri kaynakların sonuna eklenir; ötekilerin sırası değişmez.
static func _stock_ponds(layout: RegionLayout) -> void:
	for pond in layout.ponds:
		for i in FISHING_SPOTS:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / FISHING_SPOTS) * (pond.radius - 2.6)
			layout.add_site("fish", pond.position.x + out.x, pond.position.z + out.z)
			layout.sites[-1].position.y = pond.level


static func _add_stone(layout: RegionLayout, name: String, at: Vector3, clear: Clear) -> void:
	at.y = layout.arena.base_height(at.x, at.z)
	layout.arena.add_on_ground(at.x, at.z, STONE_SIZE, 0.3, "bind")
	layout.add_bind_point(name, at, 6, 3.0)
	layout.add_place(name, at, 8.0)
	clear.keep(at, 7.0)


static func _add_nest(layout: RegionLayout, name: String, creature: String, at: Vector3, count: int, clear: Clear) -> void:
	layout.add_camp(creature, at, count, 3.5)
	layout.add_place(name, at, 11.0)
	clear.keep(at, 6.0, false)


## Ağaç ve kayaların yeri sabit tohumdandır; sunucu ve istemci aynısını bulur. Bozkırda ağaç azdır, dağda kaya çoktur.
static func _scatter(layout: RegionLayout, clear: Clear, area: Rect2, count: int, random_seed: int) -> void:
	var arena := layout.arena
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	var inner := area.grow(-4.0)
	for i in count:
		var at := Vector3(random.randf_range(inner.position.x, inner.end.x), 0, random.randf_range(inner.position.y, inner.end.y))
		var yaw := random.randf_range(0.0, PI)
		var size := random.randf()
		if not clear.is_free(Vector2(at.x, at.z)):
			continue
		var biome := layout.biome_at(at)
		if biome == "steppe" and i % 4 != 0 and i % 5 != 0:
			continue
		clear.keep(at, 3.2, false)
		if i % 4 == 0 or (i % 4 == 1 and (biome == "mountain" or biome == "volcanic")):
			arena.add_on_ground(at.x, at.z, Vector3(1.6 + size * 2.4, 1.6 + size * 2.0, 1.4 + size * 1.6), yaw, "rock")
		else:
			arena.add_on_ground(at.x, at.z, Vector3(0.5, 5.0 + size * 3.0, 0.5), yaw, "tree")


## Damar kayanın, kereste ağacın dibinde, kanotu açıktadır. Engel değildirler; yalnızca toplanır (B17 Kaynaklar).
## Öz yatağı yalnızca kırmızı ve siyah dilimde, açıktadır.
static func _add_sites(layout: RegionLayout, clear: Clear, area: Rect2, random_seed: int) -> void:
	var arena := layout.arena
	var inner := area.grow(-3.0)
	var count: Dictionary[String, int] = {}
	for box: CombatArena.Box in arena.boxes:
		var kind := "iron" if box.look == "rock" else ("timber" if box.look == "tree" else "")
		if kind.is_empty() or count.get(kind, 0) >= SITES_PER_KIND:
			continue
		var angle := box.yaw * 5.0
		var out := maxf(box.size.x, box.size.z) * 0.72 + 0.5
		var at := Vector2(box.center.x + cos(angle) * out, box.center.z + sin(angle) * out)
		if inner.has_point(at) and _is_open(arena, at):
			layout.add_site(kind, at.x, at.y)
			count[kind] = count.get(kind, 0) + 1
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	var span := area.grow(-6.0)
	var wanted := {"herb": SITES_PER_KIND}
	if layout.slices.size() > 1 and RiskZones.slice_at(layout.slices, Vector3(area.get_center().x, 0, area.get_center().y)) >= 2:
		wanted["essence"] = SITES_PER_KIND / 2
	for kind: String in wanted:
		while count.get(kind, 0) < wanted[kind]:
			var at := Vector2(random.randf_range(span.position.x, span.end.x), random.randf_range(span.position.y, span.end.y))
			if _is_open(arena, at) and not clear.is_kept(at):
				layout.add_site(kind, at.x, at.y)
				count[kind] = count.get(kind, 0) + 1


## Yanında durulabilecek kadar boş mu.
static func _is_open(arena: CombatArena, at: Vector2) -> bool:
	var point := Vector3(at.x, arena.base_height(at.x, at.y), at.y)
	return arena.push_out(point, 0.45, 1.8).distance_to(point) < 0.01


## Dört yapı, ruh taşı, iş yerleri ve doğuya açılan bir çit.
static func _build_town(layout: RegionLayout, at: Vector3, town: String, merchant: String, clear: Clear) -> void:
	var arena := layout.arena
	at.y = arena.base_height(at.x, at.z)
	for house in HOUSES:
		arena.add_on_ground(at.x + house.x, at.z + house.z, Vector3(5, 3.4, 4), house.x * 0.13, "house")
	# Ortak üretim alanı ve pazar (B12, 4.1-1); meydanın çevresinde, doğuş yerlerinin dışında.
	for entry: Array in [
		["forge", "Örs ve ocak", Vector3(5.5, 0, -6.5), Vector3(1.5, 1.4, 1.0)],
		["bench", "Tezgâh", Vector3(1.5, 0, -8.0), Vector3(1.8, 1.35, 0.9)],
		["cauldron", "Kazan", Vector3(-7.5, 0, 1.5), Vector3(1.0, 1.3, 1.0)],
		["merchant", merchant, Vector3(-2.0, 0, 8.0), Vector3(2.4, 1.4, 0.9)],
		["terminal", "Pazar terminali", Vector3(8.0, 0, 4.0), Vector3(1.0, 2.8, 0.6)],
		["gate", "Öz kapısı", Vector3(9.6, 0, -2.6), Vector3(1.8, 3.2, 0.5)],
		["board", "Görev panosu", Vector3(-9.8, 0, 3.6), Vector3(2.0, 2.2, 0.4)],
		["guard", "Muhafız karakolu", Vector3(3.0, 0, 6.4), Vector3(1.8, 1.2, 0.8)],
		["registry", "Lonca kâtibi", Vector3(10.5, 0, -7.0), Vector3(1.6, 1.1, 0.8)],
		["guide", "Rehber", Vector3(11.4, 0, 1.2), Vector3(0.9, 1.5, 0.5)],
		# Çitin dışında: araba oraya yanaşır (B17).
		["stable", "Ahır", STABLE_AT, Vector3(4.0, 2.8, 1.6)],
	]:
		_add_station(layout, entry[0], entry[1], town, at, entry[2], entry[3])
	for i in range(1, 13):
		var angle := deg_to_rad(20.0 + i * 24.0)
		var out := Vector3(cos(angle), 0, sin(angle)) * 15.0
		arena.add_on_ground(at.x + out.x, at.z + out.z, Vector3(0.4, 2.4, 6.0), -angle, "wood")
	arena.add_on_ground(at.x, at.z, STONE_SIZE, 0.6, "bind")
	layout.add_bind_point(town, at, 6, 3.2)
	layout.add_place(town, at, 15.0)
	for side: float in [35.0, 215.0]:
		layout.add_post(town, at + Vector3(cos(deg_to_rad(side)), 0, sin(deg_to_rad(side))) * 11.5)
	clear.keep(at, 17.0)
	_settle_people(layout, at, town)
	# Gözcü kulesinin yeri: doğu girişinin yanı.
	var work := RegionLayout.Work.new()
	work.town = town
	work.position = at + Vector3(20, 0, 0).rotated(Vector3.UP, deg_to_rad(-40.0))
	layout.works.append(work)
	clear.keep(work.position, 4.0)
	clear.keep(at + STABLE_AT * 0.85, 9.0)


## Sakinlerin evi, işi ve akşam toplandığı yer (B18 Günlük yaşam). Çalışan, iş yerinin yanında durur; önünü kapatmaz.
static func _settle_people(layout: RegionLayout, at: Vector3, town: String) -> void:
	for i in RESIDENTS.size():
		var one := RegionLayout.Resident.new()
		one.town = town
		one.trade = RESIDENTS[i][0]
		var station := layout.stations[layout.stations.find_custom(func(other: RegionLayout.Station) -> bool:
			return other.town == town and other.kind == RESIDENTS[i][1])]
		var house := HOUSES[i % HOUSES.size()]
		one.home = at + house - house.normalized() * 3.8
		one.work = station.position + station.facing * 0.7 + station.facing.cross(Vector3.UP) * 2.0
		one.square = at + Vector3(4.6, 0, 0).rotated(Vector3.UP, TAU * (i + 0.5) / RESIDENTS.size())
		one.facing = atan2(-station.facing.x, -station.facing.z)
		for place: StringName in [&"home", &"work", &"square"]:
			var spot := layout.arena.push_out(one.get(place), BodyZones.RADIUS, BodyZones.HEIGHT)
			spot.y = layout.arena.base_height(spot.x, spot.z)
			one.set(place, spot)
		layout.residents.append(one)


static func _add_station(layout: RegionLayout, kind: String, name: String, town: String, at: Vector3, out: Vector3, size: Vector3) -> void:
	var spot := at + out
	layout.arena.add_on_ground(spot.x, spot.z, size, atan2(-out.x, -out.z), kind)
	layout.add_station(kind, name, spot, town)
	layout.stations[-1].facing = -out.normalized()


## Yıkık avlu: arkasına saklanılabilen sütunlar, güneybatıya açık duvarlar (B2 Fiziksel isabet).
static func _build_ruin(arena: CombatArena, at: Vector3) -> void:
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		arena.add_on_ground(at.x + cos(angle) * 8.0, at.z + sin(angle) * 8.0, Vector3(1.3, 4.5, 1.3), angle, "pillar")
	for i in 16:
		var angle := TAU * i / 16.0
		# Güneybatı (135 derece) girişi açık kalır.
		if absf(angle_difference(angle, deg_to_rad(135.0))) < 0.45:
			continue
		var tall := 2.2 + 1.6 * absf(sin(i * 2.3))
		arena.add_on_ground(at.x + cos(angle) * 15.5, at.z + sin(angle) * 15.5, Vector3(0.9, tall, 5.2), -angle, "ruin")
