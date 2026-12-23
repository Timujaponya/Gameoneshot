extends NetCase
## Defter ve harita ağ üzerinden (B16 10.2, 10.5, 10.6): yalnızca sahibine gider, içerik okununca iner.

const Op := GameWorld.Op


func before_each() -> void:
	super()
	start_server("yellow", false, RegionLayouts.Map.VALE)


func _give(client: MatchClient, key: String) -> void:
	server.game.give(client.id, Item.create(ItemCatalog.shared(balance).by_key(key), 1.0, 1))


func _find(client: MatchClient, key: String) -> int:
	return client.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.key == key)


func test_journal_and_map_reach_only_their_owner() -> void:
	var ada := add_client()
	var can := add_client()
	run(20)
	_give(ada, "parchment")
	ada.request(Op.MARK, -1, MapInk.pack(Vector2(4, -7)), MapInk.Icon.LOOT | 0x100, "eski kuyu")
	run(10)
	check_eq(ada.ink.marks.size(), 1, "işaret istemciye dönmedi")
	check_eq([ada.ink.marks[0].text, ada.ink.marks[0].at], ["eski kuyu", Vector2(4, -7)], "işaret")
	check(can.ink.marks.is_empty(), "not başkasına gitti (10.5)")
	ada.request(Op.DRAW_MAP, _find(ada, "parchment"), MapDesk.Part.MARKS, 0, "Kuyu yolu")
	run(10)
	var index := _find(ada, "map")
	check(index >= 0, "harita gelmedi")
	var cover := ada.belongings.bag[index].sheet
	check_eq([cover.title, cover.cells.size()], ["Kuyu yolu", 0], "kapak")
	check(ada.sheets.is_empty(), "içerik istenmeden indi")
	ada.request(Op.READ_MAP, index)
	run(10)
	check(ada.sheets.has(cover.id), "içerik inmedi")
	check_eq(ada.sheets[cover.id].ink.marks.size(), 1, "haritadaki işaret")


func test_journal_comes_back_after_reconnecting() -> void:
	var ada := add_client()
	run(20)
	ada.request(Op.SET_ROUTE, -1, 0, 0, "1,2;30,40")
	run(10)
	var token := ada.token
	ada.close()
	run(10)
	var again := add_client(80.0, 10.0, 2.0, token)
	run(120)
	check_eq(again.ink.route, PackedVector2Array([Vector2(1, 2), Vector2(30, 40)]), "rota")
