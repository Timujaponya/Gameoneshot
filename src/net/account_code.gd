class_name AccountCode
extends RefCounted
## Hesap anahtarının elle yazılabilen hâli (V-41): dörtlü yedi küme, son iki buçuk harf yazım denetimi.
## Kod anahtarın kendisidir; bilen karaktere girer.

## I, L, O ve U yoktur: 1, 0 ve V ile karışır.
const DIGITS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const LENGTH := 28


static func write(token: PackedByteArray) -> String:
	var bytes := token.duplicate()
	bytes.append_array(_check(token))
	var code := ""
	for i in LENGTH:
		var value := 0
		for k in 5:
			var bit := i * 5 + k
			value = value << 1 | (bytes[bit / 8] >> (7 - bit % 8) & 1)
		code += ("-" if i > 0 and i % 4 == 0 else "") + DIGITS[value]
	return code


## Yanlış yazılmış kodda boş döner. Küçük harf, boşluk ve çizgi önemsizdir.
static func read(text: String) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(NetCodec.TOKEN_SIZE + 2)
	var count := 0
	for letter in text.to_upper():
		if letter in [" ", "-", "\t", "\n", "\r"]:
			continue
		var value := DIGITS.find({"O": "0", "I": "1", "İ": "1", "L": "1"}.get(letter, letter))
		if value < 0 or count >= LENGTH:
			return PackedByteArray()
		for k in 5:
			var bit := count * 5 + k
			bytes[bit / 8] |= (value >> (4 - k) & 1) << (7 - bit % 8)
		count += 1
	var token := bytes.slice(0, NetCodec.TOKEN_SIZE)
	return token if count == LENGTH and bytes.slice(NetCodec.TOKEN_SIZE) == _check(token) else PackedByteArray()


## 28 harf 140 bittir: anahtardan artan 12 bit denetimdir.
static func _check(token: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(token)
	var sum := hashing.finish().slice(0, 2)
	sum[1] &= 0xf0
	return sum
