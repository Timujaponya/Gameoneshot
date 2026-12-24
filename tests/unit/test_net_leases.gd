extends NetCase
## Kiralık lonca binası istemciden (B15): iş yeri açılır, kira ödenir, ortak sandık kullanılır.

const Op := GameWorld.Op


func test_a_client_rents_the_hall_and_uses_its_chest() -> void:
	start_server("yellow", false, RegionLayouts.Map.ATLAS)
	var ada := add_client(40.0)
	run(60)
	var hall := ada.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "lease")
	var one := ada.layout.stations[hall]
	var guild := server.game.society.hall.guilds.found("Kül", server.game.players[ada.id].account, 0)
	guild.purse = 1000
	server.world.reset_fighter(ada.id, one.position + one.facing * 1.4, 0.0)
	run(20)
	ada.request(Op.OPEN, -1, 0, hall)
	run(20)
	check_eq(ada.stall.kind, "lease", "bina açılmadı")
	if ada.stall.kind.is_empty():
		return
	check_eq([ada.stall.view.tenant, ada.stall.view.may], ["", true], "boş bina")
	ada.request(Op.RENT_HALL, -1, 0, 0)
	run(20)
	check_eq([ada.stall.view.tenant, ada.stall.view.mine, ada.stall.view.open], ["Kül", true, true], "kiralanan bina")
	server.game.players[ada.id].inventory.take(Item.create(ItemCatalog.shared(balance).by_key("iron_ore"), 1.0, 4), false)
	server.game.sync_gear(ada.id)
	run(20)
	ada.request(Op.STORE, ada.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.key == "iron_ore"), 4, 0)
	run(20)
	check_eq(ada.stall.chest.size(), 1, "sandıktaki istemciye gelmedi")
