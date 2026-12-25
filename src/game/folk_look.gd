class_name FolkLook
extends RefCounted
## Yerleşim sakininin görünüşü (B18 NPC toplumu, B20 Siluet, V-134): kıyafeti mesleğinden, yüzü sırasından çıkar. Sunucu ikisini de
## göndermez; sakinin numarası RegionLayout.residents sırasıdır ve herkeste aynıdır.

const Trait := CharacterSheet.Trait
## Meslek -> [vücut tipleri, saçlar, saç renkleri], character.json "traits" sırasıyla. Başlık takana topuz ve tepeli saç verilmez,
## başlıktan taşar. Muhtarın saçı ağarmıştır.
const TRADES: Dictionary[String, Array] = {
	"elder": [[0, 2], [0, 2], [5, 6]],
	"trader": [[0, 1], [0, 1], [0, 1, 2]],
	"smith": [[1], [0, 1], [0, 1, 2, 3]],
	"healer": [[0, 2], [0, 1], [1, 2, 4, 5]],
	"hunter": [[0, 2], [0, 1, 2], [0, 1, 2, 3, 4]],
	"innkeeper": [[1], [0, 1], [1, 2, 3, 5]],
}
## İnsan teni; "Külrengi" yaşayan sakine verilmez.
const SKINS := 6


## Mesleği; bedeni sakin değilse ya da haritada yeri yoksa boş.
static func trade_of(id: int, layout: RegionLayout) -> String:
	var at := id - Townsfolk.FIRST_ID
	return layout.residents[at].trade if at >= 0 and at < layout.residents.size() else ""


## Yüzü hep aynıdır. Adı uzaktan bilinmediğinden sakal verilmez.
static func face_of(trade: String, id: int) -> PackedByteArray:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([trade, id])
	var look := CharacterSheet.plain_look()
	var kinds := TRADES[trade]
	look[Trait.BODY] = _pick(kinds[0], dice)
	look[Trait.HAIR] = _pick(kinds[1], dice)
	look[Trait.HAIR_COLOR] = _pick(kinds[2], dice)
	look[Trait.FACE] = dice.randi_range(0, Face.HEADS.size() - 1)
	look[Trait.SKIN] = dice.randi_range(0, SKINS - 1)
	look[Trait.EYES] = dice.randi_range(0, 5)
	for one: Trait in [Trait.JAW, Trait.NOSE, Trait.BROW]:
		look[one] = dice.randi_range(1, 3)
	return look


static func _pick(from: Array, dice: RandomNumberGenerator) -> int:
	return from[dice.randi_range(0, from.size() - 1)]
