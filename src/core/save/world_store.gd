class_name WorldStore
extends RefCounted
## Dünyanın diskteki veritabanı (TECH.md Kalıcı veri). Kayıt satırlara bölünür: her oyuncu, her hesap ve her sistem bir
## satırdır. Bir kayıt işlemi yalnızca değişen satırları dosyanın sonuna tek parça ekler; ya bütünü geçerlidir ya hiçbiri.
## Dosya şişince yalnızca son hâlleri içeren yenisi yazılır, bir öncekisi `.yedek` olarak durur.
##
## Biçim: MAGIC, sonra işlemler. İşlem: başlık (sıkıştırılmış boy, açık boy, başlık denetimi), gövde özeti, gövde.
## Özetler bir öncekine zincirlenir; araya giren ya da eksilen işlem fark edilir. Gövde zstd ile sıkıştırılmış JSON'dur.

## Kaydın içerik sürümü: WorldSave'in yazdığı alanlar değişince artar.
const VERSION := 32
const MAGIC := "GOSKAYIT1\n"
const ENDING := ".kayit"
const HEADER := 16
const DIGEST := 32
## Bozuk bir başlık belleği doldurmasın.
const MAX_BODY := 1 << 30
## Dosya, tek parça hâlinin bu katını ve en az bu boyu geçince yeniden yazılır.
const REWRITE_FACTOR := 4
const REWRITE_FROM := 1 << 20
const SPLIT := "\n"

## DAMAGED: ortasında bozulma var; oraya kadarki hâli `data` içindedir.
enum Load { OK, NEW, UNREADABLE, TOO_NEW, DAMAGED }

var path := ""
## read() sonrası: kaydın durumu ve içeriği.
var state := Load.NEW
var data := {}

## Satır -> diskteki hâlinin özeti.
var _on_disk: Dictionary[String, String] = {}
## Son sağlam işlemin bittiği yer ve özeti; dosya henüz bu biçimde değilse 0.
var _end := 0
var _chain: PackedByteArray = []
var _whole_size := 0
## Dosyanın son gördüğümüz boyu; başka bir süreç yazdıysa tutmaz.
var _size := 0
var _task := -1
var _is_written := true


func _init(file_path: String) -> void:
	path = file_path


## Kaydın bütün dosyalarını siler. Biri silinemezse false.
static func erase(file_path: String) -> bool:
	for ending: String in ["", ".yeni", ".yedek"]:
		if FileAccess.file_exists(file_path + ending) and DirAccess.remove_absolute(file_path + ending) != OK:
			return false
	return true


## Ana dosya yoksa sırayla yan dosya, yedek ve eski JSON kaydı denenir. OK ve NEW dışındaki sonuçta üstüne yazılmamalıdır.
func read() -> Load:
	finish()
	_forget()
	state = Load.NEW
	data = {}
	for candidate: String in [path, path + ".yeni", path + ".yedek"]:
		if not FileAccess.file_exists(candidate):
			continue
		state = _read_file(candidate)
		if candidate != path:
			# İlk yazışta ana dosya baştan kurulsun.
			_forget()
		if state != Load.UNREADABLE:
			return state
	if state == Load.NEW:
		_read_json()
	return state


## Bozuk kaydın sağlam kalan başını kullanmayı kabul eder; bozuk dosyanın kendisi `.bozuk` adıyla saklanır.
func accept_damage() -> bool:
	if state != Load.DAMAGED or DirAccess.copy_absolute(path, path + ".bozuk") != OK:
		return false
	_forget()
	state = Load.OK
	return true


## Harita değişirken eski kaydın bir eşi kalıcı olarak saklanır; `.yedek` sonraki yazışlarda yenilenir, bu durur.
func keep_copy(ending: String) -> bool:
	return not FileAccess.file_exists(path) or FileAccess.file_exists(path + ending) or DirAccess.copy_absolute(path, path + ending) == OK


## Kaydeder ve bitmesini bekler. Yazılamazsa false; diskteki son sağlam hâl durur.
func write(world: Dictionary) -> bool:
	begin(world)
	return finish()


## Kaydı arka planda yazar. Metne çevirme çağıranın iş parçacığındadır: dünya o sırada değişmez.
func begin(world: Dictionary) -> void:
	finish()
	_task = WorkerThreadPool.add_task(_store.bind(_rows_of(world)), true, "kayıt")


## Süren yazmayı bekler; son yazma başarılı mı.
func finish() -> bool:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return _is_written


## Satır adı -> JSON metni. Sözlük olan bölümlerin her girdisi ayrı satırdır; bölümün kendisi boş sözlükle anılır.
static func _rows_of(world: Dictionary) -> Dictionary[String, String]:
	var rows: Dictionary[String, String] = {}
	for part: String in world:
		if world[part] is Dictionary:
			rows[part] = "{}"
			for key: Variant in world[part]:
				rows[part + SPLIT + str(key)] = JSON.stringify(world[part][key], "", false, true)
		else:
			# Tam duyarlık: yazılıp okunan sayı aynı kalsın.
			rows[part] = JSON.stringify(world[part], "", false, true)
	return rows


func _store(rows: Dictionary[String, String]) -> void:
	_is_written = _append(rows) if _end > 0 and _end < maxi(REWRITE_FROM, _whole_size * REWRITE_FACTOR) else _rewrite(rows)


## Yalnızca değişen satırları ekler.
func _append(rows: Dictionary[String, String]) -> bool:
	var digests: Dictionary[String, String] = {}
	var changed: PackedStringArray = []
	for name in rows:
		digests[name] = rows[name].sha256_text()
		if _on_disk.get(name, "") != digests[name]:
			changed.append(name)
	var gone: PackedStringArray = []
	for name in _on_disk:
		if not rows.has(name):
			gone.append(name)
	if changed.is_empty() and gone.is_empty():
		return true
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		return false
	if file.get_length() != _size:
		push_warning("Bu dünyayı başka bir sunucu da yazıyor, kayıt durdu: %s" % path)
		return false
	# Yarım kalmış bir önceki yazmanın artığı.
	file.resize(_end)
	file.seek(_end)
	var body := _body_of(rows, changed, gone)
	var chain := _put(file, body[0], body[1])
	file.flush()
	var is_whole := file.get_error() == OK and file.get_position() == _end + HEADER + DIGEST + (body[0] as PackedByteArray).size()
	if not is_whole:
		file.resize(_end)
		_size = file.get_length()
		return false
	_end = file.get_position()
	_size = _end
	_chain = chain
	_on_disk = digests
	return true


## Bütün satırlarla yeni bir dosya yazıp eskisinin yerine koyar.
func _rewrite(rows: Dictionary[String, String]) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path + ".yeni", FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(MAGIC.to_ascii_buffer())
	_chain = MAGIC.to_ascii_buffer()
	var body := _body_of(rows, rows.keys(), [])
	var chain := _put(file, body[0], body[1])
	file.flush()
	var end := MAGIC.length() + HEADER + DIGEST + (body[0] as PackedByteArray).size()
	var is_whole := file.get_error() == OK and file.get_position() == end
	file.close()
	# Eski dosya ancak yenisi sağlamsa yerinden oynar. Olmazsa sonraki kayıt yine baştan yazar.
	_forget()
	if not is_whole:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".yedek"):
			DirAccess.remove_absolute(path + ".yedek")
		if DirAccess.rename_absolute(path, path + ".yedek") != OK:
			return false
	if DirAccess.rename_absolute(path + ".yeni", path) != OK:
		return false
	_end = end
	_size = end
	_whole_size = end
	_chain = chain
	for name in rows:
		_on_disk[name] = rows[name].sha256_text()
	return true


## [sıkıştırılmış gövde, açık boyu]
static func _body_of(rows: Dictionary[String, String], changed: PackedStringArray, gone: PackedStringArray) -> Array:
	var parts: PackedStringArray = []
	for name in changed:
		parts.append(JSON.stringify(name) + ":" + JSON.stringify(rows[name]))
	var text := '{"version":%d,"gone":%s,"rows":{%s}}' % [VERSION, JSON.stringify(gone), ",".join(parts)]
	var raw := text.to_utf8_buffer()
	return [raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size()]


## İşlemi yazar, yeni zincir özetini döndürür.
func _put(file: FileAccess, body: PackedByteArray, raw_size: int) -> PackedByteArray:
	var header := PackedByteArray()
	header.resize(8)
	header.encode_u32(0, body.size())
	header.encode_u32(4, raw_size)
	header.append_array(_digest(_chain, header).slice(0, 8))
	var chain := _digest(header, body)
	file.store_buffer(header)
	file.store_buffer(chain)
	file.store_buffer(body)
	return chain


static func _digest(first: PackedByteArray, second: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(first)
	if not second.is_empty():
		hashing.update(second)
	return hashing.finish()


## Sondaki yarım işlem atılır: elektrik yazma sırasında kesilmiştir. Bozulma daha öndeyse DAMAGED.
func _read_file(file_path: String) -> Load:
	var bytes := FileAccess.get_file_as_bytes(file_path)
	var magic := MAGIC.to_ascii_buffer()
	if bytes.slice(0, magic.size()) != magic:
		push_warning("Kayıt okunamadı: %s" % file_path)
		return Load.UNREADABLE
	var rows: Dictionary[String, String] = {}
	var version := VERSION
	var at := magic.size()
	_chain = magic
	_whole_size = 0
	var is_damaged := false
	while at < bytes.size():
		var header := bytes.slice(at, at + HEADER)
		if header.size() < HEADER or _digest(_chain, header.slice(0, 8)).slice(0, 8) != header.slice(8):
			# Yeri ayrılmış ama içi yazılmamış son da yarım işlemdir.
			is_damaged = header.size() == HEADER and bytes.slice(at).count(0) < bytes.size() - at
			break
		var from := at + HEADER + DIGEST
		var end := from + header.decode_u32(0)
		var body := bytes.slice(from, end)
		var is_last := end >= bytes.size()
		var chain := bytes.slice(at + HEADER, from)
		if end > bytes.size() or header.decode_u32(4) > MAX_BODY or _digest(header, body) != chain:
			is_damaged = not is_last
			break
		var json := JSON.new()
		if json.parse(body.decompress(header.decode_u32(4), FileAccess.COMPRESSION_ZSTD).get_string_from_utf8()) != OK:
			is_damaged = true
			break
		version = int(json.data.version)
		if version > VERSION:
			return Load.TOO_NEW
		for name: String in json.data.gone:
			rows.erase(name)
		for name: String in json.data.rows:
			rows[name] = json.data.rows[name]
		at = end
		_chain = chain
		if _whole_size == 0:
			_whole_size = at
	if rows.is_empty():
		push_warning("Kayıt okunamadı: %s" % file_path)
		return Load.UNREADABLE
	data = _world_of(rows)
	_on_disk.clear()
	if version == VERSION:
		_end = at
		_size = bytes.size()
		for name in rows:
			_on_disk[name] = rows[name].sha256_text()
	# Eski sürümün kaydı ilk yazışta baştan yazılır; yükseltmeden önceki hâli `.yedek` olarak kalır.
	return Load.DAMAGED if is_damaged else Load.OK


static func _world_of(rows: Dictionary[String, String]) -> Dictionary:
	var world := {}
	for name: String in rows:
		if not name.contains(SPLIT):
			world[name] = JSON.parse_string(rows[name])
	for name: String in rows:
		var at := name.find(SPLIT)
		if at >= 0:
			world[name.left(at)][name.substr(at + 1)] = JSON.parse_string(rows[name])
	return world


## Sürüm 24'ten önceki kayıt tek JSON dosyasıydı (ad.json). İçeri alınır, kendisine dokunulmaz.
func _read_json() -> void:
	var old := path.trim_suffix(ENDING) + ".json"
	for candidate: String in [old, old + ".yeni", old + ".yedek"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		var is_whole := json.parse(FileAccess.get_file_as_string(candidate)) == OK
		if not is_whole or not json.data is Dictionary or not json.data.has("version") or not json.data.has("world"):
			push_warning("Kayıt okunamadı: %s" % candidate)
			state = Load.UNREADABLE
			continue
		if int(json.data.version) > VERSION:
			state = Load.TOO_NEW
			return
		data = json.data.world
		state = Load.OK
		return


func _forget() -> void:
	_on_disk.clear()
	_end = 0
	_size = 0
	_whole_size = 0
	_chain = []
