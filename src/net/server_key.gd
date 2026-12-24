class_name ServerKey
extends RefCounted
## Sunucunun kimliği: kendinden imzalı sertifika ve özel anahtarı. İlk açılışta üretilir, sonra hep aynısı kullanılır.
## Oyuncular sunucuyu sertifikasının özetinden, yani **sunucu kodundan** tanır (AccountCode ile aynı yazım).

const DIR := "user://sunucu"
const NAME := "CN=gameoneshot,O=Gameoneshot"
const BITS := 2048
## Kötü niyetli bir sunucunun yollayabileceği en uzun sertifika.
const MAX_TEXT := 8192

var key: CryptoKey
var certificate: X509Certificate
## Sertifikanın PEM hâli; gizli değildir, soran herkese gider.
var text := ""


## Kimliği okur, yoksa üretir. Dosya bozuksa ya da yazılamıyorsa null: sessizce yeni kimlik üretmek oyuncuları ürkütürdü.
static func open(dir: String = DIR) -> ServerKey:
	var made := ServerKey.new()
	var key_path := dir.path_join("anahtar.key")
	var certificate_path := dir.path_join("sertifika.crt")
	made.key = CryptoKey.new()
	made.certificate = X509Certificate.new()
	if FileAccess.file_exists(key_path) and FileAccess.file_exists(certificate_path):
		if made.key.load(key_path) != OK or made.certificate.load(certificate_path) != OK:
			return null
	else:
		DirAccess.make_dir_recursive_absolute(dir)
		var crypto := Crypto.new()
		made.key = crypto.generate_rsa(BITS)
		# Geniş aralık: oyuncunun saati yanlış olsa da kimlik geçerli kalsın.
		made.certificate = crypto.generate_self_signed_certificate(made.key, NAME, "20200101000000", "20991231235959")
		if made.key.save(key_path) != OK or made.certificate.save(certificate_path) != OK:
			return null
		keep_private(key_path)
	made.text = FileAccess.get_file_as_string(certificate_path)
	return made if made.text else null


func code() -> String:
	return code_of(text)


## Bozuk sertifikada boş.
static func code_of(pem: String) -> String:
	var body := ""
	for line in pem.split("\n", false):
		if not line.begins_with("-----"):
			body += line.strip_edges()
	var raw := Marshalls.base64_to_raw(body) if _is_base64(body) else PackedByteArray()
	if raw.is_empty():
		return ""
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(raw)
	return AccountCode.write(hashing.finish().slice(0, NetCodec.TOKEN_SIZE))


## Yalnızca dosyanın sahibi okuyabilsin. Windows'ta kullanıcı klasörü zaten kişiseldir.
static func keep_private(path: String) -> void:
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(path, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)


## Motor bozuk base64'e hata yazar; ağdan gelen önce burada elenir.
static func _is_base64(body: String) -> bool:
	if body.is_empty() or body.length() % 4 != 0:
		return false
	var whole := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return whole.search(body) != null
