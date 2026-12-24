extends NetCase
## Rün ve efsanevi öz kötü hatta: iz, güç ve ustanın tezgâhı sahibine ve karşısındakine doğru gider (B10, B12).

const Op := GameWorld.Op


func test_legend_travels_over_a_bad_link() -> void:
	start_server("yellow", true, RegionLayouts.Map.WORLD)
	var one := add_client(100.0, 20.0, 2.0)
	var other := add_client(100.0, 20.0, 2.0)
	run(60)
	var game := server.game
	game.climate.hold(Climate.Kind.CLEAR)
	var desk := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "grandmaster")
	var station := game.layout.stations[desk]
	real(one).position = station.position + station.facing * 1.8
	real(other).position = station.position + station.facing * 5.0
	var player := game.players[one.id]
	player.money = 5000
	var catalog := ItemCatalog.shared(balance)
	var sword := Item.create(catalog.by_key("steel_sword"))
	sword.quality = 2
	sword.rune = 1
	player.inventory.worn[ItemDef.Slot.WEAPON] = sword
	game.sync_gear(one.id)
	run(30)
	check_eq(one.belongings.worn[0].rune, 1, "rün sahibine gitmedi")
	var essence := game.legends.bring_out(1)
	game.legends.settle(game, sword, essence.legend, Legends.Outcome.BOUND, player)
	run(120)
	var seen := one.belongings.worn[0]
	check(seen.has_legend() and seen.rune == 0, "öz sahibine gitmedi")
	check_eq(seen.legend.lines.size(), 2, "tarihi gitmedi")
	check_eq(Item.legend_in(other.shown[one.id].gear[0]), 1, "karşısındaki özü görmüyor")
	check_near(one.world.defs[one.id].attacks[0].damage, game.combat.defs[one.id].attacks[0].damage, "istemcinin hesabı ayrıldı")
	one.request(Op.OPEN, -1, 0, desk)
	run(30)
	check_eq(one.stall.kind, "grandmaster", "tezgâh açılmadı")
	check_eq(one.stall.view.vouch.size(), 0, "kefil")
	for folk in game.folk.all:
		folk.bonds[player.account] = 80.0
	for key: String in ["iron_ingot", "wood", "hide"]:
		var pile := Item.create(catalog.by_key(key))
		pile.count = 10 if key != "iron_ingot" else 10
		player.inventory.take(pile, false)
	var more := Item.create(catalog.by_key("iron_ingot"))
	more.count = 10
	player.inventory.take(more, false)
	game.sync_gear(one.id)
	one.request(Op.OPEN, -1, 0, desk)
	run(30)
	var rows := MasterRows.new(one.stall.view, one.belongings, one.request)
	var pressed := false
	for button: Button in rows.find_children("*", "Button", true, false):
		if not button.disabled and button.text.begins_with("Ismarla") and not pressed:
			button.pressed.emit()
			pressed = true
	rows.free()
	check(pressed, "ısmarla düğmesi yok")
	run(30)
	check_eq(game.grandmaster.orders.size(), 1, "sipariş sunucuya varmadı")
	check(not one.stall.view.mine.is_empty(), "sipariş istemcide görünmüyor")
	var panel := MasterRows.new(one.stall.view, one.belongings, one.request)
	panel.free()
