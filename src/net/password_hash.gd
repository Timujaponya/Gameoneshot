class_name PasswordHash
extends RefCounted
## Parolanın saklanan hâli: PBKDF2-HMAC-SHA256, hesap başına rastgele tuz. Parolanın kendisi hiçbir yere yazılmaz.
## Bilerek yavaştır; sunucu adımının dışında, ayrı iş parçacığında hesaplanır (Accounts).

const SALT_SIZE := 16

var salt: PackedByteArray
var rounds := 0
var digest: PackedByteArray


static func create(password: String, rounds_wanted: int) -> PasswordHash:
	var made := PasswordHash.new()
	made.salt = Crypto.new().generate_random_bytes(SALT_SIZE)
	made.rounds = rounds_wanted
	made.digest = derive(password.to_utf8_buffer(), made.salt, rounds_wanted)
	return made


func matches(password: String) -> bool:
	return Crypto.new().constant_time_compare(digest, derive(password.to_utf8_buffer(), salt, rounds))


## Tek öbek (32 bayt) yeterlidir: çıktı özet boyundadır.
static func derive(password: PackedByteArray, with_salt: PackedByteArray, count: int) -> PackedByteArray:
	var hmac := HMACContext.new()
	hmac.start(HashingContext.HASH_SHA256, password)
	hmac.update(with_salt)
	hmac.update(PackedByteArray([0, 0, 0, 1]))
	var last := hmac.finish()
	var a := last.decode_s64(0)
	var b := last.decode_s64(8)
	var c := last.decode_s64(16)
	var d := last.decode_s64(24)
	for i in count - 1:
		hmac.start(HashingContext.HASH_SHA256, password)
		hmac.update(last)
		last = hmac.finish()
		a ^= last.decode_s64(0)
		b ^= last.decode_s64(8)
		c ^= last.decode_s64(16)
		d ^= last.decode_s64(24)
	last.encode_s64(0, a)
	last.encode_s64(8, b)
	last.encode_s64(16, c)
	last.encode_s64(24, d)
	return last


func to_data() -> Array:
	return [salt.hex_encode(), rounds, digest.hex_encode()]


static func from_data(data: Array) -> PasswordHash:
	var read := PasswordHash.new()
	read.salt = (data[0] as String).hex_decode()
	read.rounds = int(data[1])
	read.digest = (data[2] as String).hex_decode()
	return read
