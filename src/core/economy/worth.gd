class_name Worth
extends RefCounted
## Eşyanın temel değeri: tür, kalite, kalan dayanıklılık (B11). Satıcı ve pazar fiyatları bundan başlar.

## Kırık eşyanın hurda payı.
const SCRAP := 0.2


static func as_new(item: Item, balance: Node) -> float:
	return item.def.value * (1.0 + balance.num("quality.worth") * item.quality)


## Bir adedin değeri. Başlangıç takımının değeri yoktur.
static func of(item: Item, balance: Node) -> float:
	if item.is_starter:
		return 0.0
	var left := (item.durability + item.ceiling) * 0.5 if item.def.wears_out() or item.def.opens_dungeon else 1.0
	return as_new(item, balance) * lerpf(SCRAP, 1.0, left)
