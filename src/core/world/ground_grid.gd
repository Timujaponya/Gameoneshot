class_name GroundGrid
extends RefCounted
## Büyük haritanın pişmiş zemini (data/world/ground.bin; tools/atlas/ground.py yazar). Sunucu ve istemci aynı dosyayı
## okur. Biyomların ve risk bölgelerinin biçimi yalnızca buradadır: düzensiz, iç içe ya da birkaç parça olabilirler.

const PATH := "res://data/world/ground.bin"
## Basılmışlığın doyduğu uzaklık (LookLand.DEPTH ile aynı).
const WEAR := 6.0

## Dünyanın ve ızgaranın yarı kenarı; ızgara sınırın dışındaki yamacı da taşır.
var half := 0.0
var edge := 0.0
## Izgaranın aralığı ve bir kenarındaki nokta sayısı; ilk nokta (-edge, -edge).
var step := 2.0
var side := 0
## Payların sırası; ilki dört kanalın kalanıdır.
var biomes: PackedStringArray = []
var heights: PackedFloat32Array = []
## Nokta başına dört bayt: biomes'un ikincisinden başlayarak paylar.
var shares: PackedByteArray = []
## RiskZones.KEYS sırası.
var zones: PackedByteArray = []
## Suyun örttüğü pay, 0-255.
var water: PackedByteArray = []
## Yol ve su yatağı, 1 m karelerle, LookLand.wear biçiminde.
var wear: PackedByteArray = []
## Dosyayı yazanın 10.000 noktada bulduğu yüksekliklerin mührü.
var seal := 0

var _picture: PackedByteArray = []

static var _shared: GroundGrid


## Dosya bir kez okunur; içeriği değişmediği için herkes aynısını kullanır.
static func shared() -> GroundGrid:
	if _shared == null:
		_shared = read()
	return _shared


## Dosya yoksa ya da bozuksa null.
static func read(path: String = PATH) -> GroundGrid:
	var data := FileAccess.get_file_as_bytes(path)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "YZMN":
		push_error("zemin okunamadı: %s (git lfs pull gerekebilir)" % path)
		return null
	var at := 8 + data.decode_u32(4)
	var head: Dictionary = JSON.parse_string(data.slice(8, at).get_string_from_utf8())
	var blocks: Dictionary[String, PackedByteArray] = {}
	for entry: Array in head.blocks:
		blocks[entry[0]] = data.slice(at, at + int(entry[1])).decompress(int(entry[2]), FileAccess.COMPRESSION_DEFLATE)
		at += int(entry[1])
	var made := GroundGrid.new()
	made.half = head.half
	made.edge = head.edge
	made.step = head.step
	made.side = roundi(made.edge * 2.0 / made.step) + 1
	made.biomes = PackedStringArray(head.biomes)
	made.seal = int(head.seal)
	made.shares = blocks.share
	made.zones = blocks.zone
	made.water = blocks.water
	made.wear = blocks.wear
	made._picture = blocks.picture
	var raw := blocks.height
	var unit := 1.0 / float(head.unit)
	made.heights.resize(made.side * made.side)
	for i in made.heights.size():
		made.heights[i] = raw.decode_s16(i * 2) * unit
	return made


## Kareyi görünen zemin ağıyla aynı köşegenden iki üçgene böler: ayak tam çizilen zemine basar.
func height(x: float, z: float) -> float:
	var u := clampf((x + edge) / step, 0.0, side - 1.001)
	var v := clampf((z + edge) / step, 0.0, side - 1.001)
	var i := int(v) * side + int(u)
	u -= floorf(u)
	v -= floorf(v)
	var right := heights[i + 1]
	var down := heights[i + side]
	if u + v < 1.0:
		var here := heights[i]
		return here + u * (right - here) + v * (down - here)
	var across := heights[i + side + 1]
	return across + (1.0 - u) * (down - across) + (1.0 - v) * (right - across)


## Yerin biyomu: payı en büyük olan.
func biome_at(at: Vector3) -> String:
	var i := _nearest(at) * 4
	var rest := 255
	var best := 0
	var most := 0
	for k in 4:
		var share := shares[i + k]
		rest -= share
		if share > most:
			most = share
			best = k + 1
	return biomes[best if most > rest else 0]


func zone_at(at: Vector3) -> int:
	return zones[_nearest(at)]


## Yolun ya da suyun kenarına uzaklık, metre: içindeyse artı, uzaktaysa -WEAR.
func worn_at(x: float, z: float) -> float:
	var across := int(edge * 2.0)
	var i := clampi(floori(x + edge), 0, across - 1)
	var j := clampi(floori(z + edge), 0, across - 1)
	return wear[j * across + i] / 255.0 * WEAR * 2.0 - WEAR


## Oyun içi haritanın kuşbakışı resmi; piksel başına step metre.
func picture() -> Image:
	var image := Image.new()
	image.load_jpg_from_buffer(_picture)
	return image


func _nearest(at: Vector3) -> int:
	return clampi(roundi((at.z + edge) / step), 0, side - 1) * side + clampi(roundi((at.x + edge) / step), 0, side - 1)
