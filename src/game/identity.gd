class_name Identity
extends RefCounted
## Hesap anahtarının bu bilgisayardaki kaydı. Her sunucu adresi için ayrıdır: bir sunucu, başka
## sunucudaki karakterin anahtarını göremez. Aynı bilgisayardaki her kişinin kendi yeri (slot) vardır; menüden seçilir.

const PATH := "user://kimlik.json"


## host: aynı pencerede kurulan sunucu dünyasıyla, uzaktaki adresiyle anılır.
static func key_for(options: LaunchOptions) -> String:
	if options.profile.is_empty() or (options.is_host and options.world.is_empty()):
		return ""
	var place := "dunya:" + options.world if options.is_host else "%s:%d" % [options.address, options.port]
	return "%s@%s#%d" % [options.profile, place, options.slot]


## Global profilin bu kurulumdaki gizli anahtarı (B8); ilk istenişte üretilir. Sunucu sertifikasına bağlıdır: aynı
## kurulumun bütün dünyalarında birdir, başka bir sunucu onu göremez.
static func profile_key(options: LaunchOptions, certificate: String) -> PackedByteArray:
	if options.profile.is_empty() or certificate.is_empty():
		return PackedByteArray()
	var key := "profil:%s#%d@%s" % [options.profile, options.slot, certificate.sha256_text()]
	var known := recall(key)
	if known.size() != NetCodec.TOKEN_SIZE:
		known = Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
		remember(key, known)
	return known


static func recall(key: String) -> PackedByteArray:
	return (_read().get(key, "") as String).hex_decode() if key else PackedByteArray()


## Bu adreste daha önce görülen sunucunun sertifikası (ServerPin).
static func known_server(options: LaunchOptions) -> String:
	return _read().get("sunucu:%s:%d" % [options.address, options.port], "")


static func remember_server(options: LaunchOptions, text: String) -> void:
	if options.profile:
		_write("sunucu:%s:%d" % [options.address, options.port], text)


## Menüde gösterilen: o yerdeki kişinin son oynadığı karakter.
static func last_name(slot: int) -> String:
	return _read().get("ad#%d" % slot, "")


static func remember_name(options: LaunchOptions, name: String) -> void:
	if key_for(options) and not options.is_test:
		_write("ad#%d" % options.slot, name)


static func remember(key: String, token: PackedByteArray) -> void:
	if key:
		_write(key, token.hex_encode())


static func _write(key: String, value: String) -> void:
	# İki pencere aynı anda yazabilir; dosya her seferinde yeniden okunur.
	var known := _read()
	if known.get(key, "") == value:
		return
	known[key] = value
	var file := FileAccess.open(PATH + ".yeni", FileAccess.WRITE)
	if file == null:
		push_warning("Karakter anahtarı kaydedilemedi")
		return
	file.store_string(JSON.stringify(known))
	file.close()
	ServerKey.keep_private(PATH + ".yeni")
	DirAccess.rename_absolute(PATH + ".yeni", PATH)


static func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or not json.data is Dictionary:
		return {}
	return json.data
