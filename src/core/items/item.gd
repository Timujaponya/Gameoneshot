class_name Item
extends RefCounted
## Dünyadaki tek bir eşya ya da aynı malzemeden bir yığın.

## 4.1-3: durum, dayanıklılığın eşiklerinden okunur.
enum Condition { SOUND, DAMAGED, BROKEN }

const QUALITY_MAX := 3

var def: ItemDef
var count := 1
## Kalan dayanıklılık ve onarımla ulaşılabilecek üst sınırı; yeni eşyada ikisi de 1 (4.1-3).
var durability := 1.0
var ceiling := 1.0
## 0-3, quality.names sırası (B12).
var quality := 0
## Şimdiye dek yapılan acil onarım; her yenisi daha az verir (9.57).
var patches := 0
## Ücretsiz başlangıç takımı: satılamaz, takas edilemez (B9 Ekipman kaybı).
var is_starter := false
var is_insured := false
## Çantadaki sol üst karesi.
var cell := Vector2i.ZERO
## Çizilmiş haritanın içeriği (10.2); başka eşyada null.
var sheet: MapSheet
## Yapan üstadın imzası (B12); imzasızsa null.
var mark: MakerMark
## İşlenen rün: runes.kinds sırası, 1'den başlar (B10); yoksa 0.
var rune := 0
## İşlenen büyü: spells.kinds sırası, 1'den başlar (B10); yoksa 0.
var spell := 0
## Bağlı efsanevi öz ya da ondan kalan iz; yoksa null.
var legend: LegendMark


static func create(item_def: ItemDef, durability_left: float = 1.0, amount: int = 1) -> Item:
	var item := Item.new()
	item.def = item_def
	item.durability = clampf(durability_left, 0.0, 1.0)
	item.count = amount
	return item


func copy() -> Item:
	var other := Item.new()
	for field: StringName in [&"def", &"count", &"durability", &"ceiling", &"quality", &"patches", &"is_starter", &"is_insured", &"cell", &"sheet", &"mark", &"rune", &"spell", &"legend"]:
		other.set(field, get(field))
	return other


func kg() -> float:
	return def.kg * count


func stacks_with(other: Item) -> bool:
	return def == other.def and def.stack > 1 and quality == other.quality


func condition(damaged_below: float) -> Condition:
	if not def.wears_out() or durability >= damaged_below:
		return Condition.SOUND
	return Condition.DAMAGED if durability > 0.0 else Condition.BROKEN


## Kuşanılan eşyanın savaşa etki eden özeti: tür, kalite ve durum tek sayıda. Ağda ve FighterDef'te kullanılır.
func code(damaged_below: float) -> int:
	var made := def.id | quality << 8 | condition(damaged_below) << 10 | rune << 12 | spell << 22
	return made | legend.kind << 16 | legend.stage << 20 if has_legend() else made


## Güç veren bir öz taşıyor mu; kalıntı taşımaz.
func has_legend() -> bool:
	return legend != null and legend.is_alive()


static func id_in(gear_code: int) -> int:
	return gear_code & 0xff


static func quality_in(gear_code: int) -> int:
	return gear_code >> 8 & 3


static func condition_in(gear_code: int) -> int:
	return gear_code >> 10 & 3


static func rune_in(gear_code: int) -> int:
	return gear_code >> 12 & 15


static func legend_in(gear_code: int) -> int:
	return gear_code >> 16 & 15


## Özün güç basamağı, 1-3; özsüzde 0.
static func stage_in(gear_code: int) -> int:
	return gear_code >> 20 & 3


static func spell_in(gear_code: int) -> int:
	return gear_code >> 22 & 15
