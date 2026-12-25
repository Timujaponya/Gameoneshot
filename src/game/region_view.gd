class_name RegionView
extends Node3D
## Bölgenin görünümü: zemin (GroundView), ağaç, kaya, yapı, ruh taşı. Yer ve ölçü kurallardan gelir.

## Sınırın dışında görünen yamacın eni.
const RIM := 24.0
const ROCK := preload("res://assets/models/prop_rock.glb")
## Biyomun ağacı; hepsinin boyu ve pivotu aynıdır.
const TREES: Dictionary[String, PackedScene] = {
	"forest": preload("res://assets/models/prop_tree_dead.glb"),
	"swamp": preload("res://assets/models/prop_tree_swamp.glb"),
	"steppe": preload("res://assets/models/prop_tree_steppe.glb"),
	"mountain": preload("res://assets/models/prop_tree_snow.glb"),
	"volcanic": preload("res://assets/models/prop_tree_burnt.glb"),
}
const TREE_HEIGHT := 6.5
## Mağara duvarının kayaları; birim kutuyu doldurur.
const CAVE_ROCKS: Array[PackedScene] = [preload("res://assets/models/prop_cave_rock_a.glb"), preload("res://assets/models/prop_cave_rock_b.glb"),
	preload("res://assets/models/prop_cave_rock_c.glb")]
## Varışta bir karede kurulum için en uzun süre, ms; başlanan parça bitirilir.
const GATHER_MS := 12
## İki kare arasında bundan uzağa giden yürümemiş, ışınlanmıştır.
const LEAP := 20.0
## Kapının iki burcu arasındaki en büyük açıklık.
const GATE_SPAN := 15.0
const PERSON := preload("res://assets/models/chr_wanderer.glb")
## Pivotu çarpışma kutusunun merkezinde olan modeller ve hangi kutu ölçüsü için yapıldıkları.
const MODELS: Dictionary[String, Array] = {
	"house": [preload("res://assets/models/prop_house_vale.glb"), Vector3(5, 3.4, 4)],
	"wood": [preload("res://assets/models/prop_palisade.glb"), Vector3(0.4, 2.4, 6.0)],
	"pillar": [preload("res://assets/models/prop_ruin_pillar.glb"), Vector3(1.3, 4.5, 1.3)],
	"ruin": [preload("res://assets/models/prop_ruin_wall.glb"), Vector3(0.9, 3.0, 5.2)],
	"slab": [preload("res://assets/models/prop_dungeon_floor.glb"), Vector3(4.0, 0.24, 4.0)],
	"bind": [preload("res://assets/models/prop_soulstone.glb"), Vector3(0.8, 2.6, 0.8)],
	"forge": [preload("res://assets/models/prop_forge.glb"), Vector3(1.5, 1.4, 1.0)],
	"bench": [preload("res://assets/models/prop_bench.glb"), Vector3(1.8, 1.35, 0.9)],
	"cauldron": [preload("res://assets/models/prop_cauldron.glb"), Vector3(1.0, 1.3, 1.0)],
	"merchant": [preload("res://assets/models/prop_stall_meshy.glb"), Vector3(2.4, 1.4, 0.9)],
	"terminal": [preload("res://assets/models/prop_terminal.glb"), Vector3(1.0, 2.8, 0.6)],
	"gate": [preload("res://assets/models/prop_essence_gate.glb"), Vector3(1.8, 3.2, 0.5)],
	"door": [preload("res://assets/models/prop_domain_door.glb"), Vector3(1.8, 3.2, 0.5)],
	"rift": [preload("res://assets/models/prop_rift.glb"), Vector3(2.2, 3.6, 0.6)],
	"vault": [preload("res://assets/models/prop_vault.glb"), Vector3(1.6, 1.5, 1.0)],
	"depot": [preload("res://assets/models/prop_depot.glb"), Vector3(1.3, 1.5, 0.9)],
	"board": [preload("res://assets/models/prop_board.glb"), Vector3(2.0, 2.2, 0.4)],
	"guard": [preload("res://assets/models/prop_guard_desk.glb"), Vector3(1.8, 1.2, 0.8)],
	"registry": [preload("res://assets/models/prop_registry_desk.glb"), Vector3(1.6, 1.1, 0.8)],
	"lease": [preload("res://assets/models/prop_lease_chest.glb"), Vector3(1.6, 1.5, 1.0)],
	"guide": [preload("res://assets/models/prop_guide_post.glb"), Vector3(0.9, 1.5, 0.5)],
	"garden": [preload("res://assets/models/prop_garden_bed.glb"), Vector3(3.4, 0.5, 1.4)],
	"grandmaster": [preload("res://assets/models/prop_grand_anvil.glb"), Vector3(1.6, 1.1, 1.0)],
	"stable": [preload("res://assets/models/prop_stable.glb"), Vector3(4.0, 2.8, 1.6)],
	"border": [preload("res://assets/models/prop_border_post.glb"), Vector3(0.45, 3.0, 0.45)],
	"tower": [preload("res://assets/models/prop_tower.glb"), Vector3(4.5, 9.0, 4.5)],
	"cliff": [preload("res://assets/models/prop_cliff.glb"), Vector3(9.0, 8.4, 9.0)],
	"ice_cliff": [preload("res://assets/models/prop_ice_cliff.glb"), Vector3(9.0, 8.4, 9.0)],
}
const WATCHTOWER := preload("res://assets/models/prop_watchtower.glb")
const CARVED_STONE := preload("res://assets/models/prop_carved_stone.glb")
## Zindanın meşaleleri: planın ortasına göre duvardaki yeri ve yönü (RegionLayouts._build_warren).
const TORCHES: Array[Array] = [
	[Vector3(-10, 2.4, 5.5), PI], [Vector3(6, 2.4, 5.5), PI], [Vector3(8, 2.4, -15.5), PI], [Vector3(-9, 2.4, -15.5), PI],
	[Vector3(15.5, 2.4, -2), PI * 0.5], [Vector3(-6, 2.4, 15.5), 0.0],
]
const TORCH_GAP := 9.0
const DOMAIN_CRYSTAL := preload("res://assets/models/prop_domain_crystal.glb")
## Yataktaki bitkinin filiz ve olgun hâli.
const CROPS: Dictionary[String, Array] = {
	"herb": [preload("res://assets/models/prop_herb_sprout.glb"), preload("res://assets/models/prop_herb.glb")],
	"barley": [preload("res://assets/models/prop_barley_sprout.glb"), preload("res://assets/models/prop_barley_ripe.glb")],
}
## İş yeri modelinin önü -Z'dir, kutunun meydana bakan yüzü +Z; kutunun altı da bu kadar gömülüdür.
const WORKPLACES: Array[String] = ["forge", "bench", "cauldron", "merchant", "terminal", "gate", "door", "rift", "vault", "depot", "board", "guard",
	"registry", "guide", "garden", "grandmaster", "stable", "lease"]
const SUNK := 0.4
## Işık saçan modeller: [kutu merkezinden yükseklik, renk, güç, erim].
const LIGHTS: Dictionary[String, Array] = {
	"bind": [1.8, Color(0.5, 0.75, 0.95), 1.6, 9.0], "forge": [1.2, Color(1.0, 0.55, 0.25), 2.6, 8.0],
	"cauldron": [0.9, Color(0.5, 0.8, 0.35), 1.3, 5.0], "merchant": [1.0, Color(1.0, 0.7, 0.4), 1.6, 7.0],
	"terminal": [1.0, Color(0.65, 0.5, 0.95), 1.8, 7.0],
	"gate": [0.5, Color(0.6, 0.55, 0.95), 1.8, 7.0], "door": [0.5, Color(0.6, 0.65, 0.95), 1.8, 7.0], "rift": [0.5, Color(0.4, 0.9, 0.65), 1.8, 7.0],
	"vault": [1.0, Color(0.95, 0.75, 0.45), 1.2, 6.0], "depot": [1.0, Color(0.95, 0.75, 0.45), 1.2, 6.0],
	"board": [1.2, Color(1.0, 0.75, 0.45), 1.4, 6.0], "guide": [1.2, Color(1.0, 0.75, 0.45), 1.2, 6.0],
	"guard": [1.4, Color(0.75, 0.8, 1.0), 1.5, 7.0], "registry": [1.2, Color(1.0, 0.75, 0.45), 1.2, 6.0],
	"lease": [1.0, Color(0.95, 0.75, 0.45), 1.4, 7.0],
	"garden": [1.4, Color(0.8, 0.9, 0.6), 1.2, 6.0], "grandmaster": [0.9, Color(1.0, 0.5, 0.25), 2.4, 8.0],
	"stable": [1.4, Color(1.0, 0.75, 0.45), 1.4, 8.0], "tower": [6.0, Color(1.0, 0.65, 0.35), 3.0, 18.0],
}

const COLORS: Dictionary[String, Color] = {"stone": Color(0.25, 0.26, 0.26), "wood": Color(0.2, 0.15, 0.11)}

## Ağaç ve kayalar bu genişlikte kareler hâlinde topluca çizilir; yalnızca oyuncunun çevresindeki kareler kurulur.
const CHUNK := 48.0
const FAR := 130.0
## Sur ve ev uzaktan da görünür; bütün kalitelerde aynıdır.
## Döşeme taşının kenarı.
const SLAB := 0.85
const FAR_TOWN := 190.0
## Yerleşimin ruh taşı çevresindeki taş çember ve yarıçapı; üstünde yürünür. Daha küçük yerdeki taş çembersizdir.
const INLAY := "prop_city_inlay"
const INLAY_RADIUS := 3.0
const INLAID_FROM := 20.0
## Meydan fenerinin ışığı: yerden yüksekliği, rengi, gücü, erimi.
const LAMP: Array = [2.75, Color(1.0, 0.68, 0.4), 2.2, 9.0]
## Şehrin karesinde duran hazır modeller.
const TOWN_MODELS: Array[String] = ["wood", "ruin", "pillar", "dungeon", "fire", "wagon"]
const CAMPFIRE := preload("res://assets/models/prop_campfire.glb")
const WAGON := preload("res://assets/models/prop_wagon.glb")
## Tarlada başakların arası.
const FURROW := 0.85
## Biyomun zemin, ağaç gövdesi, taç ve kaya rengi (B20 Palet: soğuk gölge, yosun, kömür, pas; kar yalnız dağda).
const BIOMES: Dictionary[String, Array] = {
	"forest": [Color(0.18, 0.2, 0.15), Color(0.14, 0.11, 0.09), Color(0.1, 0.14, 0.11), Color(1, 1, 1)],
	"swamp": [Color(0.13, 0.16, 0.12), Color(0.12, 0.12, 0.09), Color(0.14, 0.17, 0.09), Color(0.75, 0.85, 0.7)],
	"steppe": [Color(0.31, 0.26, 0.17), Color(0.2, 0.15, 0.1), Color(0.24, 0.2, 0.1), Color(1.2, 1.05, 0.85)],
	"mountain": [Color(0.42, 0.46, 0.5), Color(0.13, 0.12, 0.12), Color(0.42, 0.48, 0.53), Color(1.1, 1.2, 1.35)],
	"volcanic": [Color(0.17, 0.145, 0.14), Color(0.07, 0.06, 0.06), Color(0.16, 0.08, 0.06), Color(0.5, 0.42, 0.42)],
}
const ZONE_COLORS := Hud.RISK_COLORS

## Arazinin kuşbakışı resmi; kenarı map_across metredir.
var map_image: Image:
	get:
		return _ground.picture if _ground else null
var map_across: float:
	get:
		return _ground.picture_across if _ground else 0.0

var enclosures: EnclosureViews

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _layout: RegionLayout
var _drawn_works: Dictionary[int, bool] = {}
## Oda sırası -> yatağındaki bitkilerin kökü.
var _beds: Dictionary[int, Node3D] = {}
## Kare -> {[ "rock" ya da "tree", biyom]: dönüşümler}.
var _crowds: Dictionary[Vector2i, Dictionary] = {}
var _woods: Patches
## Kare -> şehrin o karedeki kutuları.
var _town: Dictionary[Vector2i, Array] = {}
## Kare -> döşeme taşları.
var _paving: Dictionary[Vector2i, Array] = {}
## Kare -> ruh taşı çemberlerinin ortası.
var _inlays: Dictionary[Vector2i, Array] = {}
var _houses: Patches
var _ground: GroundView
## Arka planda dizilen şehir kareleri: [iş, karenin düğümü, çıkan ağlar].
var _jobs: Array[Array] = []
var _is_laid := true
## İçinde bulunulan Inner Domain.
var home: HomeView
## İçinde bulunulan hikâye mekânı (show_hall).
var _hall: Node3D
var _hall_room := -1
var _is_hall_lit := false
var _is_followed := false
var _last_at := Vector3.ZERO
## Ekransız çizicide iki iş parçacığı birden ağ üretemez: varış orada arka plana iş bırakmaz.
var _is_alone := DisplayServer.get_name() == "headless"
var _is_gathering := false

## Işınlanılan yerin çevresi kurulduysa doğru; değilse sahne perdelenir.
var is_settled := true

static var _crowd_meshes: Dictionary[Array, Mesh] = {}


## is_waiting false ise zemin arka planda hesaplanır; is_ready() doğru dönene dek görünüm gizlidir.
func build(layout: RegionLayout, is_waiting: bool = true) -> void:
	_layout = layout
	if layout.arena.terrain:
		visible = false
		_is_laid = false
		_ground = GroundView.new()
		add_child(_ground)
		_ground.start(layout)
	for box in layout.arena.boxes:
		if layout.arena.is_haven(box.center):
			# Inner Domain'i, içine girilince HomeView çizer.
			continue
		var hall := layout.hall_at(box.center)
		if hall and hall.is_tale:
			# Kopyaların her biri ayrı oda; içine girilince show_hall kurar.
			continue
		if box.look in ["watchtower", AtlasLayout.CORE] or box.is_shell or box.look in AtlasLayout.FURNITURE:
			continue
		if layout.stage > 0 and (TownKit.LOOKS.has(box.look) or TOWN_MODELS.has(box.look)) and not layout.arena.is_in_room(box.center):
			_town.get_or_add(Patches.cell_of(box.center, CHUNK), []).append(box)
		elif box.look == "tree" or box.look == "rock":
			_add_to_crowd(box)
		else:
			_build_box(box)
	if layout.stage > 0:
		MeshKit.warm()
		Blaze.frame_at(0.0, 0)
	_span_gates(layout.arena)
	for field in layout.fields:
		_sow(field)
	if layout.stage > 0:
		for bind in layout.bind_points:
			if layout.places.any(func(place: RegionLayout.Place) -> bool: return place.radius > INLAID_FROM and place.position.distance_to(bind.position) < place.radius):
				_inlays.get_or_add(Patches.cell_of(bind.position, CHUNK), []).append(bind.position)
	for ring in layout.paved:
		_lay_stones(ring)
	_houses = Patches.new(CHUNK, FAR_TOWN, _build_town)
	add_child(_houses)
	_woods = Patches.new(CHUNK, FAR + 24.0, _plant_crowd)
	add_child(_woods)
	enclosures = EnclosureViews.new(layout, _ground)
	add_child(enclosures)
	for lair in layout.lairs:
		if not lair.is_tale:
			_build_lair(lair, self, false)
	var water := WaterViews.new()
	water.build(layout.ponds, layout.streams)
	add_child(water)
	show_works()
	for station in layout.stations:
		var hall := layout.hall_at(station.position)
		if not layout.arena.is_haven(station.position) and not (hall and hall.is_tale):
			_add_sign(station)
	for place in layout.places:
		if place.has_secret:
			# Yarı gömülü oyma taş; ipucu olmadan dikkat çekmez.
			_place(CARVED_STONE, place.secret, 0.7)
	for camp in layout.camps:
		if camp.creature.ends_with("ghoul"):
			_build_nest(layout.arena, camp)
		else:
			_add_light(camp.spots[0] + Vector3.UP * 4.0, Color(0.75, 0.25, 0.16), 2.4, 16.0)
	LookPaint.dress(self, true)
	if _ground and is_waiting:
		_ground.finish()
		is_ready()


## Arka plandaki hesap bittiyse zemini yerine koyar. Kurulum sürüyorsa false.
func is_ready() -> bool:
	if not _is_laid and _ground.is_ready():
		_is_laid = true
		visible = true
	return _is_laid


## Girilen ya da ışınlanılan yerin çevresini arka planda ve karelere bölerek kurar; bittiyse true. Tek karede kurulan şehir
## oyunu donduruyor, yavaş bilgisayarda net.timeout_s'yi aşıp bağlantıyı koparıyordu. Ardından gelen follow'a iş kalmaz.
func gather(at: Vector3) -> bool:
	if _layout.arena.is_in_room(at):
		return true
	var until := Time.get_ticks_msec() + GATHER_MS
	if _is_alone:
		_finish_town(true)
		enclosures.finish()
	_is_gathering = true
	var is_done := (_ground == null or _ground.gather(at, until)) and _woods.gather(at, until)
	is_done = _houses.gather(at, until) and is_done
	is_done = enclosures.gather(at, until, _is_alone) and is_done
	_is_gathering = false
	_finish_town(false, until)
	if not is_done or not _jobs.is_empty():
		return false
	enclosures.lit.emit()
	# Kurulan yerden, daha hiç çizilmeden ışınlanan da perdeyle varır.
	_is_followed = true
	_last_at = at
	return true


## Oyuncunun çevresini kurar; her karede çağrılır. İlk çağrıda, önce gather ile kurulmadıysa, çevrenin tamamı beklenir.
## Işınlanınca çevre karelere bölünür; bitene dek is_settled yanlıştır.
func follow(at: Vector3) -> void:
	if not _is_laid:
		return
	if _layout.arena.is_in_room(at):
		is_settled = true
		return
	if _is_followed and at.distance_to(_last_at) > LEAP:
		is_settled = false
	_last_at = at
	if not is_settled:
		is_settled = gather(at)
		if not is_settled:
			return
	var is_whole := not _is_followed
	_is_followed = true
	if _ground:
		_ground.follow(at, is_whole)
	_woods.follow(at, is_whole)
	var is_built := _houses.follow(at, is_whole)
	# Çevresi bir kerede kurulan yerde boş arsa görünmez.
	_finish_town(is_whole)
	if is_built:
		enclosures.lit.emit()
	enclosures.follow(at, is_whole)


func share_image() -> Image:
	return _ground.share_image()


func height_image() -> Image:
	return _ground.height_image()


## Dünya olayıyla yükselen ortak yapılar; her biri bir kez çizilir.
func show_works() -> void:
	for i in _layout.works.size():
		var work := _layout.works[i]
		if not work.is_raised or _drawn_works.has(i):
			continue
		_drawn_works[i] = true
		var ground := Vector3(work.position.x, _layout.arena.base_height(work.position.x, work.position.z), work.position.z)
		LookPaint.dress(_place(WATCHTOWER, ground, work.yaw), true)
		_add_light(ground + Vector3.UP * (RegionLayout.WORK_SIZE.y - 1.0), Color(1.0, 0.65, 0.35), 3.0, 20.0)


## Kapının iki burcu arasına, başların çok üstüne asılan ahşap geçit; yalnızca görünüştür.
func _span_gates(arena: CombatArena) -> void:
	var towers := arena.boxes.filter(func(box: CombatArena.Box) -> bool: return box.look == "bastion")
	var walls := arena.boxes.filter(func(box: CombatArena.Box) -> bool: return box.look == "rampart")
	for i in towers.size():
		for k in range(i + 1, towers.size()):
			var a: CombatArena.Box = towers[i]
			var b: CombatArena.Box = towers[k]
			var way := b.center - a.center
			var middle := (a.center + b.center) * 0.5
			if way.length() > GATE_SPAN or walls.any(func(wall: CombatArena.Box) -> bool:
					var at := wall.to_local(Vector3(middle.x, wall.center.y, middle.z)).abs()
					return at.x < wall.size.x * 0.5 and at.z < wall.size.z * 0.5):
				continue
			var span := CombatArena.Box.new()
			span.look = "gate_bridge"
			span.size = Vector3(Vector2(way.x, way.z).length() - a.size.x + 0.5, minf(a.size.y, b.size.y), 1.6)
			span.yaw = atan2(-way.z, way.x)
			span.center = middle
			_town.get_or_add(Patches.cell_of(middle, CHUNK), []).append(span)


## Şehrin bir karesi: parçalardan kurulanlar çeyrek başına tek ağ, hazır modeller ayrı düğüm.
func _build_town(cell: Vector2i) -> Node3D:
	if not _town.has(cell) and not _paving.has(cell) and not _inlays.has(cell):
		return null
	var root := Node3D.new()
	# Seyrek eş ağın tamamı uzaklaşınca çizilir; kare dörde bölünür ki yanı başındaki ev bütün mahalleyi ayrıntılı tutmasın.
	var kits: Dictionary[Vector2i, MeshKit] = {}
	var slabs: Array = _paving.get(cell, [])
	var stamped: Array[CombatArena.Box] = []
	for box: CombatArena.Box in _town.get(cell, []):
		var ground := Vector3(box.center.x, box.bottom() + SUNK, box.center.z)
		match box.look:
			"fire":
				ModelPaint.light_up(_place(CAMPFIRE, ground, box.yaw, root), "mat_glow", 2.0)
				_add_light(ground + Vector3.UP * 0.9, Color(1.0, 0.58, 0.3), 3.0, 13.0, root)
			"wagon":
				_place(WAGON, ground, box.yaw, root)
			"bastion":
				stamped.append(box)
				_add_light(ground + Vector3.UP * (box.size.y + 0.4), Color(1.0, 0.65, 0.35), 2.2, 14.0, root)
			"lamp":
				stamped.append(box)
				# Meydanda çoktur: hiçbir kalitede gölge atmaz.
				_add_light(ground + Vector3.UP * LAMP[0], LAMP[1], LAMP[2], LAMP[3], root).remove_from_group(RichLook.LAMP_GROUP)
			_:
				if TOWN_MODELS.has(box.look):
					_build_box(box, root)
				else:
					stamped.append(box)
	LookPaint.dress(root)
	var made: Array[MeshInstance3D] = []
	var work := func() -> void:
		for slab: Transform3D in slabs:
			var kit: MeshKit = kits.get_or_add(Patches.cell_of(slab.origin, CHUNK * 0.5), MeshKit.new())
			kit.paints = HouseStyle.at(_layout, slab.origin).paints
			kit.box("mat_stone", slab.origin, slab.basis.get_scale(), slab.basis.orthonormalized())
		for box in stamped:
			TownKit.new(kits.get_or_add(Patches.cell_of(box.center, CHUNK * 0.5), MeshKit.new()), HouseStyle.at(_layout, box.center)).add(box)
		for at: Vector3 in _inlays.get(cell, []):
			_inlay(kits.get_or_add(Patches.cell_of(at, CHUNK * 0.5), MeshKit.new()), at)
		for kit: MeshKit in kits.values():
			made.append(kit.build())
	if _is_gathering and _is_alone:
		work.call()
		for part in made:
			root.add_child(part)
		LookPaint.dress(root)
	else:
		# Perde arkasında beklenen iş öne geçer ve bütün çekirdekleri kullanır.
		_jobs.append([WorkerThreadPool.add_task(work, _is_gathering, "town"), root, made])
	return root


## Dizilmiş kareleri, saat until'e varana dek yerine koyar; is_waiting ise bitmeyenleri de bekler.
func _finish_town(is_waiting: bool, until: int = 1 << 60) -> void:
	for job: Array in _jobs.duplicate():
		if Time.get_ticks_msec() >= until:
			return
		if not is_waiting and not WorkerThreadPool.is_task_completed(job[0]):
			continue
		WorkerThreadPool.wait_for_task_completion(job[0])
		_jobs.erase(job)
		for part: MeshInstance3D in job[2]:
			if is_instance_valid(job[1]) and not (job[1] as Node).is_queued_for_deletion():
				(job[1] as Node).add_child(part)
				LookPaint.dress(job[1])
			else:
				part.free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for job in _jobs:
			WorkerThreadPool.wait_for_task_completion(job[0])
			for part: MeshInstance3D in job[2]:
				part.free()
		_jobs.clear()


## Ruh taşının çevresindeki çember; zeminin eğimine uyar.
func _inlay(kit: MeshKit, at: Vector3) -> void:
	var style := HouseStyle.at(_layout, at)
	kit.paints = style.paints
	var since := kit.mark()
	kit.stamp(style.whole.get("inlay", INLAY), Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.z)))
	kit.bend(since, func(point: Vector3) -> Vector3: return point + Vector3.UP * _layout.arena.base_height(point.x, point.z))


## Meydanın aşınmış döşeme taşları: kenara doğru seyrelir, aralarında toprak kalır. Yürümeyi etkilemez.
func _lay_stones(ring: PackedVector2Array) -> void:
	var arena := _layout.arena
	var frame := Rect2(ring[0], Vector2.ZERO)
	for point in ring:
		frame = frame.expand(point)
	var many := Vector2i((frame.size / SLAB).ceil())
	for i in many.x * many.y:
		var row := i / many.x
		var at := frame.position + Vector2((i % many.x + 0.5 * (row % 2)) * SLAB, row * SLAB) + Vector2(sin(i * 2.3), sin(i * 3.7)) * 0.03
		if not Geometry2D.is_point_in_polygon(at, ring) or _is_inlaid(at):
			continue
		var edge := INF
		for k in ring.size():
			edge = minf(edge, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ring[k], ring[(k + 1) % ring.size()])))
		if absf(sin(i * 12.9898) * 43.7) - floorf(absf(sin(i * 12.9898) * 43.7)) > 0.35 + edge * 0.2:
			continue
		var here := arena.base_height(at.x, at.y)
		var up := Vector3(here - arena.base_height(at.x + 0.5, at.y), 0.5, here - arena.base_height(at.x, at.y + 0.5)).normalized()
		var side := up.cross(Vector3(sin(i * 5.1) * 0.08, 0, 1)).normalized()
		var spot := Vector3(at.x, here - 0.07 + 0.006 * sin(i * 7.7), at.y)
		var shape := Vector3(SLAB * (0.9 + 0.06 * sin(i * 4.1)), 0.2, SLAB * (0.9 + 0.06 * sin(i * 6.3)))
		_paving.get_or_add(Patches.cell_of(spot, CHUNK), []).append(Transform3D(Basis(side, up, side.cross(up)).scaled_local(shape), spot))


## Tarlanın başakları; sıraları tarlanın yönündedir.
func _sow(field: RegionLayout.Crop) -> void:
	var turn := Basis(Vector3.UP, field.yaw)
	var many := Vector2i((field.size / FURROW).floor())
	for i in many.x * many.y:
		var x := (i % many.x + 0.5) * FURROW - field.size.x * 0.5
		var z := (i / many.x + 0.5) * FURROW - field.size.y * 0.5
		var at := field.position + turn * Vector3(x + 0.2 * sin(i * 2.3), 0, z + 0.2 * sin(i * 3.7))
		if sin(i * 12.9) > 0.8 or _layout.arena.is_taken(at + Vector3.UP * (_layout.arena.base_height(at.x, at.z) + 0.6), Vector3(0.5, 1.0, 0.5), 0.0, null):
			continue
		at.y = _layout.arena.base_height(at.x, at.z)
		var cell: Dictionary = _crowds.get_or_add(Patches.cell_of(at, CHUNK), {})
		cell.get_or_add(["barley", "steppe"], []).append(Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * (0.9 + 0.25 * sin(i * 5.1))), at))


## parent verilmezse hep durur; verilirse onunla birlikte kalkar.
func _build_box(box: CombatArena.Box, parent: Node3D = self) -> void:
	var holder := Node3D.new()
	holder.position = box.center
	holder.rotation.y = box.yaw
	parent.add_child(holder)
	if MODELS.has(box.look):
		var model: Node3D = (MODELS[box.look][0] as PackedScene).instantiate()
		model.scale = box.size / (MODELS[box.look][1] as Vector3)
		holder.add_child(model)
		ModelPaint.light_up(model, "mat_glow", 1.6)
		if box.look in WORKPLACES:
			model.rotation.y = PI
			model.position.y = SUNK
		match box.look:
			"merchant", "grandmaster":
				_add_merchant(holder, -box.size.y * 0.5 + SUNK, box.look == "grandmaster")
			"gate", "door", "rift":
				_veil(model)
			"border":
				_add_gems(holder, box.center)
			"garden":
				_add_crops(holder)
			"slab":
				# Döşemenin başlangıç noktası üst yüzündedir.
				model.position.y = box.size.y * 0.5
		if _layout.arena.enclosure_at(box.center):
			# Dam altındaki iş yerine kar ve yağmur değmez.
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				part.set_instance_shader_parameter(&"roofed", 1.0)
		if LIGHTS.has(box.look):
			var light: Array = LIGHTS[box.look]
			_add_light(box.center + Vector3.UP * float(light[0]), light[1], light[2], light[3], parent)
	elif LookBook.section("halls", "halls")[""].props.has(box.look):
		_build_hall_prop(holder, box, _hall_look(_layout.hall_at(box.center)).props[box.look])
	elif box.look == "dungeon":
		_build_dungeon_wall(holder, box.size, _hall_look(_layout.hall_at(box.center)))
	else:
		_add(holder, _box(box.size), Vector3.ZERO, COLORS.get(box.look, COLORS["stone"]))


## prop: [model, ölçüsü]; kutuyu doldurur.
func _build_hall_prop(holder: Node3D, box: CombatArena.Box, prop: Array) -> void:
	var model: Node3D = LookBook.model(prop[0]).instantiate()
	model.scale = box.size / Vector3(prop[1][0], prop[1][1], prop[1][2])
	model.position.y = -box.size.y * 0.5
	holder.add_child(model)


## Uzun duvar yan yana parçalardan kurulur; parça uzunluğu en çok yarı yarıya esner.
func _build_dungeon_wall(holder: Node3D, size: Vector3, look: Dictionary) -> void:
	var model := LookBook.model(look.wall)
	var made := Vector3(look.wall_size[0], look.wall_size[1], look.wall_size[2])
	var is_deep := size.z > size.x
	var long := maxf(size.x, size.z)
	var count := maxi(1, roundi(long / made.x))
	for i in count:
		var part: Node3D = model.instantiate()
		part.scale = Vector3(long / count, size.y, minf(size.x, size.z)) / made
		var along := long * ((i + 0.5) / count - 0.5)
		part.position = Vector3(0, 0, along) if is_deep else Vector3(along, 0, 0)
		part.rotation.y = PI * 0.5 if is_deep else 0.0
		holder.add_child(part)


## Kapının içindeki perde yarı saydamdır.
static func _veil(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var shared: StandardMaterial3D = part.mesh.surface_get_material(i)
			if shared.resource_name == "mat_veil":
				var veil: StandardMaterial3D = shared.duplicate()
				veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				veil.albedo_color.a = 0.55
				part.set_surface_override_material(i, veil)


## Direğin köşelerindeki taşlar, baktıkları yandaki bölgenin rengindedir.
func _add_gems(holder: Node3D, at: Vector3) -> void:
	for side: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]:
		var gem := _add(holder, _box(Vector3(0.14, 0.5, 0.14)), side * 0.15 + Vector3(0, 0.75, 0), Color.WHITE)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = ZONE_COLORS[_layout.ground.zone_at(at + side * 3.0) if _layout.ground else RiskZones.slice_at(_layout.slices, at + side * 2.0)]
		gem.material_override = glow


## Yatağın başındaki sahibi ne ekili olduğunu görünce bitkiler ona göre çizilir (B7).
func _add_crops(holder: Node3D) -> void:
	var bed := Node3D.new()
	bed.position.y = 0.68
	holder.add_child(bed)
	_beds[_layout.arena.room_at(holder.position)] = bed


## İçinde bulunulan Inner Domain; odanın basamağı RegionLayout.furnish ile kurulmuştur.
## Yeniden bağlanınca istemcinin haritası yenilenir, görünüm kalır; odanın hâli yenisinden okunur.
func show_home(layout: RegionLayout, room: int, path: int) -> void:
	_layout = layout
	if home and home.room == room and home.tier == _layout.haven_tiers[room] and home.path == path:
		return
	if home:
		home.queue_free()
	_beds.clear()
	home = HomeView.new(self, _layout, room, path)
	add_child(home)
	LookPaint.dress(home, true)


## İçinde bulunulan hikâye mekânı; at başka yerdeyse önceki kalkar. is_lit: hikâyenin adımı orayı aydınlattı mı.
## Yeni ışık konduysa true.
func show_hall(layout: RegionLayout, at: Vector3, is_lit: bool) -> bool:
	var hall := layout.hall_at(at)
	var room := hall.room if hall and hall.is_tale else -1
	if room == _hall_room and is_lit == _is_hall_lit:
		return false
	_hall_room = room
	_is_hall_lit = is_lit
	if _hall:
		_hall.queue_free()
		_hall = null
	if room < 0:
		return false
	_layout = layout
	_hall = Node3D.new()
	add_child(_hall)
	for box in layout.arena.boxes:
		if box.center.distance_to(hall.center) < CombatArena.HALL_HALF * 1.6:
			if TownKit.LOOKS.has(box.look):
				var kit := MeshKit.new()
				TownKit.new(kit).add(box)
				_hall.add_child(kit.build())
			else:
				_build_box(box, _hall)
	for station in layout.stations:
		if station.room == room:
			_add_sign(station, _hall)
	_build_lair(hall, _hall, is_lit)
	if is_lit:
		_light_fires(hall)
	LookPaint.dress(_hall)
	return true


## Hikâyenin yaktığı ateş, parçanın üstünde yanar.
func _light_fires(hall: RegionLayout.Lair) -> void:
	var look := _hall_look(hall)
	for box in _layout.arena.boxes:
		if look.fires.has(box.look) and _layout.hall_at(box.center) == hall:
			var fire: Array = look.fires[box.look]
			var top := box.center + Vector3.UP * box.size.y * 0.5
			var flame := MagicKit.motes(MagicLook.plain(MagicLook.Element.FIRE), MagicKit.Motion.RISE, 40, fire[0], fire[1], 0.3, -1.0)
			flame.position = top
			_hall.add_child(flame)
			_add_light(top + Vector3.UP * fire[1], LookBook.color(look.lit_light[0]), look.lit_light[1], look.lit_light[2], _hall)


## plots: Garden.view'daki [bitki, kalan saniye ya da -1] satırları.
func show_garden(room: int, plots: Array) -> void:
	if not _beds.has(room):
		return
	for old in _beds[room].get_children():
		old.queue_free()
	for i in plots.size():
		var left := int(plots[i][1])
		if left < 0:
			continue
		var crop := ItemCatalog.shared(Balance).by_id(int(plots[i][0]))
		for k in 9:
			var plant: Node3D = (CROPS[crop.key][1 if left == 0 else 0] as PackedScene).instantiate()
			plant.position = Vector3(-1.52 + (i + 0.18 + 0.32 * (k % 3)) * 3.04 / plots.size(), 0, -0.4 + (k / 3) * 0.4)
			plant.rotation.y = (i * 9 + k) * 1.7
			plant.scale = Vector3.ONE * (0.75 if crop.key == "herb" and left == 0 else 1.0)
			_beds[room].add_child(plant)
	LookPaint.dress(_beds[room])


func _place(scene: PackedScene, at: Vector3, yaw: float, parent: Node3D = self) -> Node3D:
	var model: Node3D = scene.instantiate()
	model.position = at
	model.rotation.y = yaw
	parent.add_child(model)
	return model


## Tezgâhın arkasında, meydana bakar.
func _add_merchant(holder: Node3D, ground: float, is_master: bool) -> void:
	var person := BodyFrame.open(PERSON)
	person.position = Vector3(0, ground, -0.85)
	person.rotation.y = PI
	if is_master:
		FighterView.wear(person, FighterView.OUTFITS["grandmaster"])
	for part in person.find_children("Armor_*", "MeshInstance3D") + person.find_children("Shoulder_*", "MeshInstance3D"):
		part.visible = is_master and not ("Head" in part.name or "Legs" in part.name)
	FighterView.hang_arms(person)
	holder.add_child(person)


## Görünüşü biyomdan gelir; model ve ölçü kurallardaki kutudandır.
func _add_to_crowd(box: CombatArena.Box) -> void:
	var at := Transform3D(Basis(Vector3.UP, box.yaw), box.center)
	var size := box.size if box.look == "rock" else Vector3.ONE * box.size.y / TREE_HEIGHT
	var cell: Dictionary = _crowds.get_or_add(Patches.cell_of(box.center, CHUNK), {})
	cell.get_or_add([box.look, _layout.biome_at(box.center)], []).append(at.scaled_local(size))


func _plant_crowd(cell: Vector2i) -> Node3D:
	return crowd_of(_crowds.get(cell, {}), CHUNK, cell, FAR, true)


## Karedeki kalabalıklar; kinds: {[ne, biyom]: dönüşümler}. far metreden uzağı çizilmez. Boşsa null.
static func crowd_of(kinds: Dictionary, size: float, cell: Vector2i, far: float, has_shadow: bool) -> Node3D:
	if kinds.is_empty():
		return null
	var root := Node3D.new()
	root.position = Vector3(cell.x + 0.5, 0, cell.y + 0.5) * size
	for kind: Array in kinds:
		var places: Array = kinds[kind]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = crowd_mesh(kind[0], kind[1])
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, (places[i] as Transform3D).translated(-root.position))
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.visibility_range_end = far
		if not has_shadow:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)
	LookPaint.dress(root)
	return root


## Modelin biyom renklerindeki kopyası.
## look: "rock", "tree", ekin ya da CAVE_ROCKS'taki sıra.
static func crowd_mesh(look: String, biome: String) -> Mesh:
	if _crowd_meshes.has([look, biome]):
		return _crowd_meshes[[look, biome]]
	var colors := BIOMES[biome]
	var model: Node3D = (CAVE_ROCKS[int(look)] if look.is_valid_int() else ROCK if look == "rock" else CROPS[look][1] if CROPS.has(look) else TREES[biome]).instantiate()
	var part: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = part.mesh.duplicate()
	model.free()
	for i in mesh.get_surface_count():
		var shared: StandardMaterial3D = mesh.surface_get_material(i)
		var color: Color = shared.albedo_color
		if CROPS.has(look):
			break
		if look == "rock" or look.is_valid_int():
			color *= colors[3]
		elif shared.resource_name == "mat_needles":
			color = colors[2]
		elif shared.resource_name == "mat_bark":
			color = colors[1]
		mesh.surface_set_material(i, ModelPaint.painted(shared, color))
	_crowd_meshes[[look, biome]] = mesh
	return mesh


func _add_sign(station: RegionLayout.Station, parent: Node3D = self) -> void:
	var sign := Label3D.new()
	sign.text = station.name
	sign.font_size = 40
	sign.pixel_size = 0.006
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.85, 0.78, 0.62)
	sign.outline_size = 10
	# Geçitlerin kemeri yüksektir; yazı modelin arkasında kalmasın.
	sign.position = station.position + Vector3.UP * (4.2 if station.kind in ["gate", "door", "rift", "descent"] else 3.1)
	sign.visibility_range_end = 22.0
	parent.add_child(sign)
	WorldSigns.add(sign)


func _build_nest(arena: CombatArena, camp: RegionLayout.Camp) -> void:
	var center := Vector3.ZERO
	for spot in camp.spots:
		center += spot / camp.spots.size()
	for i in 14:
		var angle := i * 2.4
		var at := center + Vector3(cos(angle), 0, sin(angle)) * (0.6 + i * 0.3)
		at.y = arena.base_height(at.x, at.z) + 0.05
		var bone := _add(self, _box(Vector3(0.07, 0.07, 0.45)), at, Color(0.55, 0.52, 0.43))
		bone.rotation = Vector3(0, i * 1.7, 0.2)
	_add_light(center + Vector3.UP * 1.6, Color(0.5, 0.65, 0.3), 1.2, 8.0)


## Görünen zeminin yüksekliği: yürünemeyen sınır, dünyayı çeviren yamaç olarak görünür.
static func shown_height(arena: CombatArena, x: float, z: float) -> float:
	return arena.terrain.height(x, z) + rim_rise(arena, x, z)


static func rim_rise(arena: CombatArena, x: float, z: float) -> float:
	return maxf(0.0, maxf(absf(x), absf(z)) - arena.half_extent) * 1.1


## Kapalı mekânın görünüşü (data/look/halls.json); hall null ise açık zindanınki.
static func _hall_look(hall: RegionLayout.Lair) -> Dictionary:
	var halls := LookBook.section("halls", "halls")
	return (halls.get(hall.name if hall else "", {}) as Dictionary).merged(halls[""])


## Kapalı zindanın zemini ve iki türünün de meşaleleri.
func _build_lair(lair: RegionLayout.Lair, parent: Node3D, is_lit: bool) -> void:
	var look := _hall_look(lair)
	var flame: Array = look.lit_flame if is_lit and look.has("lit_flame") else look.flame
	var light: Array = look.lit_light if is_lit and look.has("lit_light") else look.light
	var shade := LookBook.color(light[0]) if lair.is_closed() else Color(1.0, 0.58, 0.3)
	var center := lair.center if lair.is_closed() else lair.position
	if lair.is_closed():
		_pave(center, LookBook.model(look.floor), parent)
	for spot in (TORCHES if _layout.stage == 0 else _torch_spots(center, CombatArena.HALL_HALF if lair.is_closed() else lair.radius)):
		var torch := _place(LookBook.model(look.torch), center + spot[0], spot[1], parent)
		if lair.is_closed():
			ModelPaint.paint(torch, "mat_glow", LookBook.color(flame[0]), flame[1])
		else:
			ModelPaint.light_up(torch, "mat_glow", 2.0)
		_add_light(center + spot[0] + Vector3.FORWARD.rotated(Vector3.UP, spot[1]) * 0.6 + Vector3.UP * 0.5,
				shade, light[1], light[2], parent)


## Atlastaki zindanın meşaleleri: önü boş, uzun duvarlarda, birbirinden uzak. Biçim TORCHES'inkidir.
func _torch_spots(center: Vector3, radius: float) -> Array[Array]:
	var arena := _layout.arena
	var spots: Array[Array] = []
	for box in arena.boxes:
		if not box.look in ["dungeon", "broken_wall"] or box.size.x < 2.4 or Vector2(box.center.x - center.x, box.center.z - center.z).length() > radius:
			continue
		for side: float in [1.0, -1.0]:
			var way := Vector3(0, 0, side).rotated(Vector3.UP, box.yaw)
			var at := box.center + way * (box.size.z * 0.5)
			at.y = arena.base_height(at.x, at.z) + 2.4
			var before := Vector3(at.x, at.y - 2.0, at.z) + way * 1.2
			if arena.push_out(before, 0.9, 1.8).distance_to(before) > 0.01 \
					or spots.any(func(other: Array) -> bool: return (center + other[0]).distance_to(at) < TORCH_GAP):
				continue
			spots.append([at - center, atan2(-way.x, -way.z)])
			break
	return spots


func _pave(center: Vector3, slab: PackedScene, parent: Node3D) -> void:
	var across := CombatArena.HALL_HALF * 2.0
	var count := roundi(across / 4.0)
	var tile: Node3D = slab.instantiate()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = (tile.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	tile.free()
	many.instance_count = count * count
	for i in count * count:
		var at := Vector3((i % count + 0.5) / count - 0.5, 0, (i / count + 0.5) / count - 0.5) * across
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (i * 7 % 4) * PI * 0.5) * Basis.from_scale(Vector3.ONE * (across / count / 4.0)), at))
	var floor_view := MultiMeshInstance3D.new()
	floor_view.multimesh = many
	floor_view.position = center
	parent.add_child(floor_view)


func _is_inlaid(at: Vector2) -> bool:
	return _inlays.values().any(func(stones: Array) -> bool:
		return stones.any(func(stone: Vector3) -> bool: return at.distance_to(Vector2(stone.x, stone.z)) < INLAY_RADIUS + SLAB * 0.45))


func _add_light(at: Vector3, color: Color, energy: float, reach: float, parent: Node3D = self) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.add_to_group(RichLook.LAMP_GROUP)
	parent.add_child(light)
	return light


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(color)
	part.position = at
	parent.add_child(part)
	return part


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	return _materials[color]


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
