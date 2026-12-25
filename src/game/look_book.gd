class_name LookBook
extends RefCounted
## Neyin hangi asset dosyasıyla çizildiği: data/look/*.json ve assets/ içindeki adlar. Yeni model, doku ya da ses buradan ve dosya
## adından bulunur; çizim kodu dosya adı bilmez (docs/ART_GUIDE.md "Asset değiştirme"). Kurallar bu sınıfı okumaz.

const FOLDER := "res://data/look"
const MODELS := "res://assets/models/%s.glb"
const TEXTURES := "res://assets/textures"
const IMAGES: Array[String] = ["png", "jpg", "webp"]

static var _files: Dictionary[String, Dictionary] = {}


## Dosyanın bir bölümü; "_" ile başlayan açıklamalar atlanır.
static func section(file: String, name: String) -> Dictionary:
	if not _files.has(file):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FOLDER, file]))
		if not parsed is Dictionary:
			push_error("Görünüm dosyası okunamadı: %s" % file)
			parsed = {}
		_files[file] = parsed
	return _files[file].get(name, {})


static func model(name: String) -> PackedScene:
	return load(MODELS % name)


## Bölümdeki kayıtların field alanında adı yazan modeller; beside verilirse [model, o alan] çifti.
static func models_of(file: String, name: String, field: String, beside: String = "") -> Dictionary[String, Variant]:
	var found: Dictionary[String, Variant] = {}
	var entries := section(file, name)
	for key: String in entries:
		if (entries[key] as Dictionary).has(field):
			var scene := model(entries[key][field])
			found[key] = [scene, entries[key][beside]] if beside else scene
	return found


## "5a4c3e" ya da [r, g, b].
static func color(value: Variant) -> Color:
	return Color(value as String) if value is String else Color(value[0], value[1], value[2])


## Depoya konmamış aday model (tools/check_asset.sh, motion_sheet --body): GLB içe aktarılmadan okunur.
static func open_file(path: String) -> PackedScene:
	if path.begins_with("res://"):
		return load(path)
	var reader := GLTFDocument.new()
	var state := GLTFState.new()
	if reader.append_from_file(path, state) != OK:
		return null
	var root := reader.generate_scene(state)
	if root == null:
		return null
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	scene.resource_path = path
	return scene


## Dokunun haritası (map: albedo, normal, rough); yoksa null.
static func texture(name: String, map: String) -> Texture2D:
	for kind in IMAGES:
		var path := "%s/%s_%s.%s" % [TEXTURES, name, map, kind]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## Ortalama renk; doku bu renge bölününce yalnızca deseni kalır.
static func mean(image: Texture2D) -> Color:
	var pixels := image.get_image()
	if pixels.is_compressed():
		pixels.decompress()
	# En küçük mipmap bütün pikselleri toplar; resize(1, 1) tek noktaya bakardı.
	pixels.clear_mipmaps()
	pixels.convert(Image.FORMAT_RGB8)
	pixels.generate_mipmaps()
	var bytes := pixels.get_data().slice(-3)
	return Color8(bytes[0], bytes[1], bytes[2])
