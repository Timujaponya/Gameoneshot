class_name Identity
extends RefCounted
## Sunucunun verdiği karakter anahtarının bu bilgisayardaki kaydı. Her sunucu adresi için ayrıdır: bir sunucu, başka
## sunucudaki karakterin anahtarını göremez. Aynı bilgisayardan ikinci pencere sıradaki yeri (slot) kullanır.

const PATH := "user://kimlik.json"


## host: aynı pencerede kurulan sunucu dünyasıyla, uzaktaki adresiyle anılır.
static func key_for(options: LaunchOptions, slot: int) -> String:
	if options.profile.is_empty() or (options.is_host and options.world.is_empty()):
		return ""
	var place := "dunya:" + options.world if options.is_host else "%s:%d" % [options.address, options.port]
	return "%s@%s#%d" % [options.profile, place, slot]


static func recall(key: String) -> PackedByteArray:
	return (_read().get(key, "") as String).hex_decode() if key else PackedByteArray()


static func remember(key: String, token: PackedByteArray) -> void:
	if key.is_empty():
		return
	# İki pencere aynı anda yazabilir; dosya her seferinde yeniden okunur.
	var known := _read()
	if known.get(key, "") == token.hex_encode():
		return
	known[key] = token.hex_encode()
	var file := FileAccess.open(PATH + ".yeni", FileAccess.WRITE)
	if file == null:
		push_warning("Karakter anahtarı kaydedilemedi")
		return
	file.store_string(JSON.stringify(known))
	file.close()
	DirAccess.rename_absolute(PATH + ".yeni", PATH)


static func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or not json.data is Dictionary:
		return {}
	return json.data
