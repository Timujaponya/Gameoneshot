class_name CharacterSheet
extends RefCounted
## Yaratımda seçilen ad ve görünüş (B8 Karakter yaratımı). Görünüş kurala girmez: isabet, hız ve güç herkeste aynıdır.

## Sırası kayıt ve paket biçimidir; yenisi sona eklenir. Adları data/balance/character.json traits anahtarlarıdır.
enum Trait { BODY, FACE, JAW, NOSE, BROW, HAIR, HAIR_COLOR, BEARD, SKIN, EYES, VOICE, CLOAK }
enum Refusal { NONE, BAD_NAME, NAME_TAKEN, BAD_LOOK }

const KEYS: Array[String] = ["body", "face", "jaw", "nose", "brow", "hair", "hair_color", "beard", "skin", "eyes", "voice", "cloak"]
## İnce ayarların ortası.
const MIDDLE := 2
const LETTERS := "abcçdefgğhıijklmnoöpqrsştuüvwxyzâîû"
const JOINTS := " '-"
const MAX_JOINTS := 2
## Yalnızca işaretiyle ayrılan adlar aynı sayılır; kimse başkasının adını taklit edemesin.
const ALIKE: Dictionary[String, String] = {
	"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u", " ": "", "'": "", "-": "",
}
const SYLLABLES: Array[String] = ["ar", "bel", "cor", "dra", "el", "fen", "gor", "hal", "is", "kor", "lun", "mar", "nev", "or", "ras", "sel",
		"tor", "ul", "var", "yel", "zan"]

var name := ""
var look := plain_look()
## Takılı kozmetikler, Profiles.Kind sırasıyla; 0 yok. Yaratımda seçilmez, sunucu koyar (V-120).
var worn := bare()


static func plain_look() -> PackedByteArray:
	var plain := PackedByteArray()
	plain.resize(KEYS.size())
	for one: Trait in [Trait.JAW, Trait.NOSE, Trait.BROW]:
		plain[one] = MIDDLE
	return plain


static func bare() -> PackedByteArray:
	var none := PackedByteArray()
	none.resize(Profiles.KINDS.size())
	return none


static func random(balance: Node, dice: RandomNumberGenerator) -> CharacterSheet:
	var sheet := CharacterSheet.new()
	sheet.name = ""
	for i in 3:
		sheet.name += SYLLABLES[dice.randi_range(0, SYLLABLES.size() - 1)]
	sheet.name = clean_name(sheet.name)
	for i in KEYS.size():
		sheet.look[i] = dice.randi_range(0, options(balance, i).size() - 1)
	return sheet


static func options(balance: Node, which: Trait) -> Array:
	return balance.list("traits." + KEYS[which])


static func label_of(option: Variant) -> String:
	return option[0] if option is Array else option


## Renkli özelliğin seçili rengi.
static func color_of(balance: Node, sheet_look: PackedByteArray, which: Trait) -> Color:
	var all := options(balance, which)
	return Color(all[mini(sheet_look[which], all.size() - 1)][1])


## Her sözcüğü büyük harfle başlatır, gerisini küçültür, boşlukları teke indirir. Ad kurala uymuyorsa boş döner.
static func clean_name(text: String) -> String:
	var made := ""
	var joints := 0
	var is_start := true
	for letter in text.strip_edges():
		if JOINTS.contains(letter):
			if is_start:
				if letter == " " and made.ends_with(" "):
					continue
				return ""
			joints += 1
			made += letter
			is_start = true
			continue
		var small := _small(letter)
		if not LETTERS.contains(small):
			return ""
		if is_start and letter == small:
			letter = "İ" if small == "i" else ("I" if small == "ı" else small.to_upper())
		made += letter if is_start else small
		is_start = false
	return "" if is_start or joints > MAX_JOINTS else made


## Motorun küçültmesi Türkçe I ve İ'yi karıştırır.
static func _small(letter: String) -> String:
	return "ı" if letter == "I" else ("i" if letter == "İ" else letter.to_lower())


## Benzerlik anahtarı: aynı anahtarı veren iki ad bir dünyada birlikte bulunamaz.
static func alike(text: String) -> String:
	var key := ""
	for letter in text:
		var small := _small(letter)
		key += ALIKE.get(small, small)
	return key


## Adın ve görünüşün kendi başına geçerliliği. Adın boşta olup olmadığına Census bakar.
func problem(balance: Node) -> Refusal:
	if name.is_empty() or name != clean_name(name) or name.length() < int(balance.num("character.name_min")) \
			or name.length() > int(balance.num("character.name_max")):
		return Refusal.BAD_NAME
	if balance.list("character.reserved").any(func(one: String) -> bool: return alike(one) == alike(name)):
		return Refusal.NAME_TAKEN
	if look.size() != KEYS.size():
		return Refusal.BAD_LOOK
	for i in KEYS.size():
		if look[i] >= options(balance, i).size():
			return Refusal.BAD_LOOK
	return Refusal.NONE


func copy() -> CharacterSheet:
	var twin := CharacterSheet.new()
	twin.name = name
	twin.look = look.duplicate()
	twin.worn = worn.duplicate()
	return twin
