extends WorldCase
## Çantadaki mermi eldeki silaha uyar (9.32, 9.35).


func test_each_weapon_takes_its_own_ammo() -> void:
	var catalog := ItemCatalog.shared(balance)
	give(A, item_of("wood_arrow", 5))
	give(A, item_of("iron_bolt", 7))
	for pair: Array in [["hunting_bow", "wood_arrow", 5], ["light_crossbow", "iron_bolt", 7], ["hunting_bow", "wood_arrow", 5]]:
		world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = item_of(pair[0])
		world.sync_gear(A)
		check_eq([a.ammo, a.ammo_left], [catalog.by_key(pair[1]).id, pair[2]], pair[0])
