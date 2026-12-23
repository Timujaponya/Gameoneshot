class_name SaveFile
extends RefCounted
## Dünya kaydının diskteki hâli (TECH.md Kalıcı veri). Yeni kayıt yan dosyaya yazılır, sonra adı değiştirilir:
## yazma yarıda kesilirse bir önceki sağlam kayıt durur.

const VERSION := 19

enum Load { OK, NEW, UNREADABLE, TOO_NEW }

var path := ""
## read() sonrası: kaydın durumu ve içeriği.
var state := Load.NEW
var data := {}


func _init(file_path: String) -> void:
	path = file_path


## Ana dosya bozuksa sırayla yan dosya ve yedek denenir. Hiçbiri okunamıyorsa UNREADABLE döner; üstüne yazılmamalıdır.
func read() -> Load:
	state = Load.NEW
	data = {}
	for candidate: String in [path, path + ".yeni", path + ".yedek"]:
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
			return state
		data = json.data.world
		state = Load.OK
		return state
	return state


## Yazılamazsa false; eski kayıt yerinde kalır.
func write(world: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path + ".yeni", FileAccess.WRITE)
	if file == null:
		return false
	# Tam duyarlık: yazılıp okunan sayı aynı kalsın.
	file.store_string(JSON.stringify({"version": VERSION, "world": world}, "", false, true))
	file.flush()
	var is_written := file.get_error() == OK
	file.close()
	if not is_written:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".yedek"):
			DirAccess.remove_absolute(path + ".yedek")
		if DirAccess.rename_absolute(path, path + ".yedek") != OK:
			return false
	return DirAccess.rename_absolute(path + ".yeni", path) == OK
