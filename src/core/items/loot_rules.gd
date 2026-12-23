class_name LootRules
extends RefCounted
## Yaratığın düşürdükleri (B10). Havuz yaratığa aittir: hesap katılımcı sayısını almaz, bu yüzden
## kalabalıkla büyüyemez (B10 Sabit havuz, B18).


## pool: loot_pools altındaki ad. zone_damage: BodyZones.Zone sırasıyla o bölgeye verilen can hasarı. share: tükenmiş
## zindanda ganimet olasılığının kalan payı (B18).
static func roll(balance: Node, pool: String, def: FighterDef, zone_damage: PackedFloat32Array,
		random: RandomNumberGenerator, share: float = 1.0) -> Array[Item]:
	var catalog := ItemCatalog.shared(balance)
	var found: Array[Item] = []
	var path := "loot_pools.%s." % pool
	for entry: Array in balance.list(path + "items"):
		if random.randf() < entry[1] * share:
			found.append(Item.create(catalog.by_key(entry[0])))
	var quality := int(balance.num(path + "quality")) if balance.has_value(path + "quality") else 0
	if not balance.has_value(path + "gear_chance"):
		return _refined(found, quality)
	var chance: float = balance.num(path + "gear_chance")
	var toughness: float = balance.num(path + "gear_toughness") * def.health
	for code in def.gear:
		if code == 0:
			continue
		var item := catalog.by_id(Item.id_in(code))
		var left := part_durability(item, zone_damage, toughness)
		# Zar her parça için atılır ki bir parçanın kırılması ötekilerin sonucunu değiştirmesin.
		var drops := random.randf() < chance * share
		if drops and left > 0.0:
			found.append(Item.create(item, left))
	return _refined(found, quality)


## Kuşanılan parçaların kalitesi havuzundur; malzeme etkilenmez.
static func _refined(items: Array[Item], quality: int) -> Array[Item]:
	for item in items:
		if item.def.is_wearable():
			item.quality = quality
	return items


## Hasar almamış parça %100 sağlamdır; bölgesine gelen hasar azaltır, 0 parçalanmıştır (B10 Bölgesel hasar).
static func part_durability(item: ItemDef, zone_damage: PackedFloat32Array, toughness: float) -> float:
	if item.slot == ItemDef.Slot.WEAPON:
		return 1.0
	return clampf(1.0 - zone_damage[item.slot - ItemDef.Slot.HEAD] / toughness, 0.0, 1.0)
