class_name Enchanting
extends RefCounted
## Eşyaya büyü işleme (B10 Onarım ve geliştirme, B12). Oyuncu kendi işler: seçkin eşya, meslek seviyesi ve nadir malzeme
## ister, sonucu garantilidir. Bir eşya tek büyü tutar; değiştirmek mümkün ama masraflıdır.

const Note := WorldPlayer.Note

var _balance: Node


func _init(balance: Node) -> void:
	_balance = balance


## Bu büyü bu eşyaya işlenir mi; efsanevi öz taşıyan eşya büyü tutmaz.
static func takes(item: Item, number: int, balance: Node) -> bool:
	var spell := Spell.by_number(balance, number)
	return spell != null and item.spell != number and item.def.station != "" and not item.is_starter and not item.has_legend() \
			and item.durability > 0.0 and item.quality >= int(balance.num("spells.min_quality")) and spell.suits(item.def, balance)


static func _factor(item: Item, balance: Node) -> int:
	return int(balance.num("spells.swap_factor")) if item.spell else 1


static func price_of(item: Item, balance: Node) -> int:
	return int(balance.num("spells.price")) * _factor(item, balance)


## [ItemDef, adet] satırları.
static func materials_of(item: Item, number: int, balance: Node) -> Array:
	var factor := _factor(item, balance)
	return Spell.by_number(balance, number).materials.map(func(row: Array) -> Array:
		return [ItemCatalog.shared(balance).by_key(row[0]), int(row[1]) * factor])


func enchant(world: GameWorld, id: int, place: int, number: int) -> bool:
	var player := world.players[id]
	var item := world.item_at(id, place)
	if item == null or world.combat.fighters[id].in_combat() or not world.economy.is_near(world, id, [item.def.station]):
		return false
	if not takes(item, number, _balance):
		player.tell(Note.IMBUE_REFUSED, item.def)
		return false
	var needed := int(_balance.num("spells.level"))
	if world.workshops.level_in(player, Legends.trade_of(item), world.experience.book) < needed:
		player.tell(Note.SPELL_LEVEL, item.def, needed)
		return false
	var materials := materials_of(item, number, _balance)
	if materials.any(func(row: Array) -> bool: return player.inventory.count_of(row[0]) < row[1]):
		player.tell(Note.NO_MATERIAL)
		return false
	if not player.pay(price_of(item, _balance)):
		player.tell(Note.TOO_POOR, item.def, price_of(item, _balance))
		return false
	for row: Array in materials:
		player.inventory.consume(row[0], row[1])
	item.spell = number
	player.tell(Note.SPELL_SET, item.def, number)
	world.experience.crafted(world, id, Legends.trade_of(item))
	world.sync_gear(id)
	return true
