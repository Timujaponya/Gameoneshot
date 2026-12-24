class_name ProfileStore
extends RefCounted
## Global profilin diskteki hâli (B8): profil başına bir klasör, dünya başına bir dosya. Aynı bilgisayarda aynı anda
## çalışan dünyalar birbirinin dosyasına yazmaz; profil, klasördeki dosyaların toplamıdır.

const DIR := "user://profiller"
const ENDING := ".json"
const MAX_BYTES := 65536

var dir := ""


func _init(at: String = DIR) -> void:
	dir = at


func write(profile: String, world: String, entry: Dictionary) -> bool:
	if not _is_id(profile) or world.is_empty() or not world.is_valid_filename():
		return false
	var folder := dir.path_join(profile)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var path := folder.path_join(world + ENDING)
	var file := FileAccess.open(path + ".yeni", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(entry))
	file.close()
	return DirAccess.rename_absolute(path + ".yeni", path) == OK


## Dünya adı -> o dünyanın yazdığı. Okunamayan dosya atlanır.
func read(profile: String) -> Dictionary:
	var rows := {}
	var folder := dir.path_join(profile)
	if not _is_id(profile) or not DirAccess.dir_exists_absolute(folder):
		return rows
	for file_name in DirAccess.get_files_at(folder):
		if not file_name.ends_with(ENDING):
			continue
		var file := FileAccess.open(folder.path_join(file_name), FileAccess.READ)
		if file == null or file.get_length() > MAX_BYTES:
			continue
		var json := JSON.new()
		if json.parse(file.get_as_text()) == OK and json.data is Dictionary and json.data.get("stats") is Dictionary \
				and json.data.get("complaints") is Array:
			rows[file_name.trim_suffix(ENDING)] = json.data
	return rows


## Profil adı yalnızca bir özettir; klasörün dışına çıkamaz.
static func _is_id(profile: String) -> bool:
	return profile.length() == 64 and profile.is_valid_hex_number()
