class_name HouseStyle
extends RefCounted
## Bir yerleşimin yapı biçimi (B20 Çevre, B17 biyomlar): ormanda ahşap çatkı, bozkırda kerpiç ve düz dam, dağda kütük ve taş dam.
## HouseParts, TownKit ve EnclosureView parçalarını buradan seçer; ölçüler ve çarpışma kutuları biçime göre değişmez.
## Yerleşimin tamamı merkezinin biyomuna uyar. Biçimi olmayan biyom ormanınkiyle kurulur.

## Kutu ve parça malzemesinin o biyomdaki karşılığı; yazılmayan kendisi kalır.
var paints: Dictionary[String, String] = {}
var skin := "mat_plaster"
var solid: Array[String] = ["prop_city_wall_plaster_a", "prop_city_wall_plaster_a", "prop_city_wall_plaster_a", "prop_city_wall_plaster_b", "prop_city_wall_plaster_c"]
## Tahta kaplı evlerin payı.
var planks := 0.28
var braces: Array[String] = ["prop_city_brace_a", "prop_city_brace_b", "prop_city_brace_c"]
## Göz aralarındaki dikme; yoksa boş.
var stud := "prop_city_stud"
## Katın altındaki ve duvarın üstündeki kiriş; boşsa yalnızca vigas basılır.
var beam := "prop_city_beam"
## Duvarın üstünden çıkan dam kirişleri; yoksa boş.
var vigas := ""
var window := "prop_city_window"
var door := "prop_city_door"
## İki duvarın birleştiği yer, 2 m boyunda; yoksa boş.
var corner := ""
## Panoların sıra boyu; kütük duvarda köşe de aynı sıralarla konur ki kütükler denk gelsin.
var course := 2.4
var is_corner_stacked := false
## Açık kapının sövesi.
var jamb := "prop_city_door_side"
## Penceresi kepenklidir: dar göze kepenksizi konur.
var has_shutters := true
## Pencere ve kapının ortasının duvar ucuna en az uzaklığı.
var margin := 0.0
## Pencerenin yeri, sıranın boyuna payı.
var sill := 0.52
## Taş dibin boyu.
var foot := 0.75
var is_flat := false
## Beşik damın örtüleri (roof_ ve ridge_ parçalarının adı): ilki çoğunluğun, sonuncusu girilebilen evindir.
var roofs: Array[String] = ["shingle", "straw"]
## Damın yükseltisinin evin derinliğine oranı: en az, en çok.
var pitch := Vector2(0.42, 0.56)
## Alnı ören sıra; yoksa çatkı.
var gable := ""
## Saçakta ve mahyada damın karlı eşi (roof_<ad>_snow).
var is_snowy := false
## Alnın tepesindeki süs ve saçaktan sarkan; yoksa boş.
var crest := ""
var fringe := ""
var merlons: Array[String] = ["prop_city_merlon_a", "prop_city_merlon_b"]
## Bütün duran parçanın (TownKit.WHOLE) ve ruh taşının çevresindeki döşemenin (RegionView.INLAY) o biyomdaki eşi.
var whole: Dictionary[String, String] = {}
## Evin sağır duvarına dayanan süsler. Çarpışmaları yoktur: duvardan en çok 0,7 m çıkarlar.
var props: Array[String] = ["prop_city_bench", "prop_city_ivy"]

static var _styles: Dictionary[String, HouseStyle] = {"": HouseStyle.new(), "steppe": _adobe(), "mountain": _logs()}


static func of(biome: String) -> HouseStyle:
	return _styles[biome if _styles.has(biome) else ""]


## Noktanın yerleşiminin biçimi; yerleşim dışında oranın biyomu.
static func at(layout: RegionLayout, spot: Vector3) -> HouseStyle:
	for place in layout.places:
		if Vector2(place.position.x - spot.x, place.position.z - spot.z).length() < place.radius * 1.4:
			return of(layout.biome_at(place.position))
	return of(layout.biome_at(spot))


static func _adobe() -> HouseStyle:
	var made := HouseStyle.new()
	made.paints = {"mat_stone": "mat_sand", "mat_stone_dark": "mat_sand_dark", "mat_stone_light": "mat_sand_light", "mat_shingle": "mat_straw", "mat_shingle_dark": "mat_straw"}
	made.skin = "mat_adobe"
	made.solid = ["prop_city_wall_adobe_a", "prop_city_wall_adobe_a", "prop_city_wall_adobe_a", "prop_city_wall_adobe_b", "prop_city_wall_adobe_c"]
	made.planks = 0.0
	made.braces = []
	made.stud = ""
	made.beam = ""
	made.vigas = "prop_city_viga"
	made.window = "prop_city_window_adobe"
	made.door = "prop_city_door_adobe"
	made.corner = "prop_city_corner_adobe"
	made.jamb = "prop_city_door_side_adobe"
	made.sill = 0.46
	made.margin = 0.95
	made.has_shutters = false
	made.foot = 0.5
	made.is_flat = true
	made.merlons = ["prop_city_merlon_adobe_a", "prop_city_merlon_adobe_b"]
	made.whole = {"bastion": "prop_city_bastion_adobe",
			"monument": "prop_city_monument_adobe", "planter": "prop_city_planter_adobe", "seat": "prop_city_seat_adobe", "lamp": "prop_city_lamp_adobe", "flag": "prop_city_flag_adobe",
			"trough": "prop_city_trough_adobe", "cargo": "prop_city_cargo_adobe", "cart": "prop_city_cart_adobe", "inlay": "prop_city_inlay_adobe"}
	made.props = ["prop_city_rug", "prop_city_jars"]
	return made


static func _logs() -> HouseStyle:
	var made := HouseStyle.new()
	made.paints = {"mat_stone": "mat_crag", "mat_stone_dark": "mat_slate_dark", "mat_stone_light": "mat_crag_light", "mat_shingle": "mat_slate", "mat_shingle_dark": "mat_slate_dark"}
	made.skin = "mat_log"
	made.solid = ["prop_city_wall_log_a", "prop_city_wall_log_b"]
	made.planks = 0.0
	made.braces = []
	made.stud = ""
	made.window = "prop_city_window_log"
	made.door = "prop_city_door_log"
	made.corner = "prop_city_corner_log"
	made.beam = ""
	made.course = 1.8
	made.is_corner_stacked = true
	made.margin = 1.15
	made.foot = 1.0
	made.roofs = ["slate"]
	made.pitch = Vector2(0.6, 0.74)
	made.gable = "prop_city_gable_log"
	made.is_snowy = true
	made.crest = "prop_city_gable_horns"
	made.fringe = "prop_city_icicles"
	made.whole = {"tent": "prop_city_tent_hide",
			"monument": "prop_city_monument_log", "planter": "prop_city_planter_log", "seat": "prop_city_seat_log", "lamp": "prop_city_lamp_log", "flag": "prop_city_flag_log",
			"trough": "prop_city_trough_log", "cargo": "prop_city_cargo_log", "cart": "prop_city_cart_log", "inlay": "prop_city_inlay_log"}
	made.props = ["prop_city_firewood", "prop_city_hide_rack"]
	return made
