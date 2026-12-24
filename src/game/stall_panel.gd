class_name StallPanel
extends PanelContainer
## Açık iş yeri: üretim, tüccar ya da pazar terminali (B12, 4.1-1). Satış çantadan yapılır (BagPanel).

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)
## Yazı da taşıyan istekler (pano).
signal asked_in_writing(op: GameWorld.Op, amount: int, target: int, text: String)

const Op := GameWorld.Op
const FUND_STEP := 25

var stall := NetMessages.Stall.new()
## Tüccarın fiyatı mevsime uyar.
var climate: Climate
var layout: RegionLayout
## İş yeri olmadan, elde yapılabilen tarifler gösteriliyor (C).
var is_portable := false

var _belongings := NetMessages.Belongings.new()
var _title: Label
var _purse: Label
var _rows := VBoxContainer.new()
## Panoda yazılmakta olanlar.
var _drafts: Dictionary = {}


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var head := UiKit.row(column)
	_title = UiKit.row_label(head, "", UiKit.TITLE)
	_purse = UiKit.label(head, "", UiKit.TITLE)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	scroll.add_child(_rows)


func show_stall(new_stall: NetMessages.Stall, station_name: String, belongings: NetMessages.Belongings) -> void:
	stall = new_stall
	_belongings = belongings
	if stall.kind:
		is_portable = false
	visible = stall.kind != "" or is_portable
	if not visible:
		return
	_title.text = station_name if stall.kind else "Elde yapılabilenler"
	_purse.text = "Paran: %d" % belongings.money
	UiKit.clear(_rows)
	match stall.kind:
		"merchant":
			_show_merchant()
		"terminal":
			_show_terminal()
		"camp":
			_show_camp()
		"vault":
			_show_chest("Yalnızca sana açılır, ölünce kaybolmaz")
		"depot":
			_show_chest("Bu yerleşimdeki eşyaların")
		"gate":
			_show_gate()
		"door":
			_show_door()
		"rift":
			_rows.add_child(DungeonRows.new(stall.view, belongings.bag, asked.emit))
		"board":
			_rows.add_child(EventRows.new(stall.view.get("events", {}), belongings.bag, asked.emit))
			_rows.add_child(BoardRows.new(stall.view, layout, belongings.money, _drafts, asked_in_writing.emit))
		"guard":
			_rows.add_child(GuardRows.new(stall.view, _drafts, asked_in_writing.emit))
		"garden":
			_rows.add_child(GardenRows.new(stall.view, belongings, asked_in_writing.emit))
		"guide":
			_rows.add_child(GuideRows.new(stall.view, layout, belongings.money, asked_in_writing.emit))
		"grandmaster":
			_rows.add_child(MasterRows.new(stall.view, belongings, asked.emit))
		"stable":
			_rows.add_child(StableRows.new(stall.view, belongings, asked_in_writing.emit))
		"bags":
			_show_chest("Heybesi: %d / %d kg" % [_cargo_kg(), int(stall.view.limit)])
		"wagon":
			_show_roads()
			_show_chest("Kasası: %d / %d kg" % [_cargo_kg(), int(stall.view.limit)])
		"registry":
			_rows.add_child(GuildRows.new(stall.view, _drafts, asked_in_writing.emit, belongings.money))
		"banner":
			_rows.add_child(BannerRows.new(stall.view, _drafts, asked_in_writing.emit))
		"worker":
			_show_chest("Sandığı: malzeme koy, bitenleri al")
			_rows.add_child(WorkerRows.working(stall.view, belongings, stall.chest, asked_in_writing.emit))
		"person":
			_rows.add_child(FolkRows.new(stall.view, belongings.bag, asked.emit))
		"workshop":
			_show_recipes()
			_rows.add_child(WorkerRows.hiring(stall.view, belongings.money, asked_in_writing.emit))
		"chest":
			_show_chest("Loncanın emaneti: kimin ne aldığı yalnızca sözle sorulur")
		_:
			_show_recipes()


## İletideki stoktan, sunucuyla aynı fiyatları veren tüccar.
static func merchant_of(from: NetMessages.Stall, climate: Climate) -> Merchant:
	var merchant := Merchant.new(Balance)
	merchant.climate = climate
	merchant.apply_data({"budget": from.budget, "stock": from.stock})
	return merchant


func _show_recipes() -> void:
	for recipe in RecipeBook.shared(Balance).all:
		if recipe.station != stall.kind and (stall.kind != "camp" or not Campsites.CRAFTS.has(recipe.station)) \
				and (stall.kind != "workshop" or not recipe.station in ["forge", "bench"]):
			continue
		var needs: PackedStringArray = []
		var is_ready := true
		for i in recipe.inputs.size():
			var have := 0
			for item in _belongings.bag:
				have += item.count if item.def == recipe.inputs[i] else 0
			is_ready = is_ready and have >= recipe.amounts[i]
			needs.append("%s %d/%d" % [recipe.inputs[i].name.to_lower(), have, recipe.amounts[i]])
		var line := UiKit.row(_rows)
		UiKit.picture(line, UiKit.item_icon(recipe.output))
		UiKit.row_label(line, "%s%s\n    %s" % [recipe.output.name, " x%d" % recipe.count if recipe.count > 1 else "", ", ".join(needs)],
				UiKit.TEXT if is_ready else UiKit.DIM)
		if stall.kind == "camp" and recipe.station == "cauldron" and stall.fuel_seconds <= 0:
			UiKit.label(line, "ateş gerek", UiKit.DIM)
			continue
		_ask_button(line, "Üret", Op.CRAFT, 0, recipe.id, is_ready)
	UiKit.row_label(_rows, "Üretim garantilidir. İyi malzeme ve ustalık en düşük kaliteyi yükseltir.", UiKit.DIM)


func _show_camp() -> void:
	var state := "Ateş sönük." if stall.fuel_seconds <= 0 else "Ateş yaklaşık %d dakika daha yanar." % ceili(stall.fuel_seconds / 60.0)
	if stall.is_abandoned:
		state += " Kamp terk edilmiş: %d dakika sonra içindekilerle yok olur." % ceili(stall.left_seconds / 60.0)
	elif stall.is_owner:
		state += " Uzaklaşırsan kamp %d dakika ayakta kalır." % ceili(stall.left_seconds / 60.0)
	UiKit.row_label(_rows, state, UiKit.WARN if stall.is_abandoned else UiKit.DIM)
	var line := UiKit.row(_rows)
	UiKit.row_label(line, "Yanan ateş ısıtır, dinlendirir ve yerini belli eder")
	_ask_button(line, "Odun at", Op.FUEL, 0, 0)
	if stall.is_owner:
		_ask_button(line, "Kampı topla", Op.PACK, 0, 0, stall.chest.is_empty())
	_show_chest("Sandık")
	UiKit.label(_rows, "Temel üretim", UiKit.TITLE)
	_show_recipes()


func _show_gate() -> void:
	UiKit.row_label(_rows, "Kendi cep evrenin: güvenli depo ve üretim. Çıkınca buraya dönersin.", UiKit.DIM)
	_ask_button(_rows, "Inner Domain'ine gir", Op.ENTER, 0, 0)
	for owner_id in stall.people:
		_ask_button(_rows, "%s davet etti: gir" % People.name_of(owner_id), Op.ENTER, 0, owner_id)


func _show_door() -> void:
	_ask_button(_rows, "Çık", Op.LEAVE, 0, 0)
	UiKit.row_label(_rows, "Çıkınca alan kapanır, konukların da girdikleri yere döner." if stall.is_owner else "Girdiğin yere dönersin. Dövüşürken çıkılmaz.", UiKit.DIM)
	for other in stall.people:
		if stall.is_owner:
			_ask_button(_rows, "%s: çıkar" % People.name_of(other), Op.EXPEL, 0, other)


## Araba seçilen yere kendi gider; sürücü yanında yürür (B17).
func _show_roads() -> void:
	UiKit.row_label(_rows, "Yolu seç, araba kendi gitsin. Yürüme tuşuna basınca dizgini alırsın. Yük arttıkça yavaşlar.", UiKit.DIM)
	for place: int in stall.view.places:
		_ask_button(_rows, "Yola çık: %s" % layout.stations[place].town, Op.SEND_WAGON, 0, place)


func _cargo_kg() -> int:
	return ceili(stall.chest.reduce(func(sum: float, item: Item) -> float: return sum + item.kg(), 0.0))


func _show_chest(title: String) -> void:
	UiKit.label(_rows, title, UiKit.TITLE)
	for i in stall.chest.size():
		var item := stall.chest[i]
		var line := UiKit.row(_rows)
		UiKit.row_label(line, UiKit.item_name(item), UiKit.QUALITY[item.quality])
		_ask_button(line, "Al", Op.FETCH, item.def.id, i)
	if stall.chest.is_empty():
		UiKit.row_label(_rows, "Boş. Koymak için çantandan eşya seç.", UiKit.DIM)


func _show_merchant() -> void:
	var merchant := merchant_of(stall, climate)
	UiKit.row_label(_rows, "Tüccarın kasası: %d. Satmak için çantandan eşya seç." % stall.budget, UiKit.DIM)
	var discount := stall.discount / 100.0
	if stall.discount > 0:
		UiKit.row_label(_rows, "Tezgâhtar seni tanıyor: fiyatlarda %%%d indirim" % stall.discount, UiKit.TITLE)
	var line := UiKit.row(_rows)
	UiKit.row_label(line, "Başlangıç takımı, ücretsiz")
	_ask_button(line, "Eksikleri al", Op.STARTER, 0, 0)
	for key in stall.stock:
		var def := ItemCatalog.shared(Balance).by_key(key)
		var price := merchant.price_of(key, 1, discount)
		line = UiKit.row(_rows)
		UiKit.picture(line, UiKit.item_icon(def))
		UiKit.row_label(line, "%s   (stok %d)" % [def.name, stall.stock[key]], UiKit.TEXT if price >= 0 else UiKit.DIM)
		_ask_button(line, "Al (%d)" % price if price >= 0 else "Yok", Op.BUY, 1, def.id, price >= 0 and price <= _belongings.money)
		var many := mini(5, def.stack)
		var total := merchant.price_of(key, many, discount)
		if many > 1 and total >= 0:
			_ask_button(line, "%d al (%d)" % [many, total], Op.BUY, many, def.id, total <= _belongings.money)


func _show_terminal() -> void:
	var market := Market.new(Balance)
	if not stall.parcels.is_empty():
		UiKit.label(_rows, "Teslimatların", UiKit.TITLE)
	for i in stall.parcels.size():
		var line := UiKit.row(_rows)
		UiKit.row_label(line, UiKit.item_name(stall.parcels[i]), UiKit.QUALITY[stall.parcels[i].quality])
		if stall.parcel_stations[i] != stall.station:
			UiKit.label(line, "%s terminalinde" % layout.stations[stall.parcel_stations[i]].town, UiKit.DIM)
			continue
		_ask_button(line, "Teslim al" if stall.parcel_seconds[i] <= 0 else "Yolda, %d sn" % stall.parcel_seconds[i], Op.COLLECT, 0, i,
				stall.parcel_seconds[i] <= 0)
	UiKit.label(_rows, "İlanlar", UiKit.TITLE)
	UiKit.row_label(_rows, "İlan bedeli %%%d, satışta komisyon %%%d. Teslimat ağırlığa göre. İlan vermek için çantandan eşya seç." % [
			roundi(Balance.num("market_rules.listing_fee") * 100.0), roundi(Balance.num("market.sales_commission") * 100.0)], UiKit.DIM)
	for listing in stall.listings:
		var line := UiKit.row(_rows)
		var condition := ", ".join(UiKit.facts_of(listing.item))
		UiKit.row_label(line, UiKit.item_name(listing.item) + ("\n    " + condition if condition else ""), UiKit.QUALITY[listing.item.quality])
		var delivery := market.delivery_fee(listing.item)
		if listing.is_mine:
			UiKit.label(line, str(listing.price), UiKit.DIM)
			_ask_button(line, "Geri çek", Op.WITHDRAW, 0, listing.id)
		else:
			_ask_button(line, "Al (%d + %d teslimat)" % [listing.price, delivery], Op.PURCHASE, listing.price, listing.id,
					listing.price + delivery <= _belongings.money)
	if stall.listings.is_empty():
		UiKit.label(_rows, "Şu an ilan yok.", UiKit.DIM)
	UiKit.label(_rows, "Sigorta   (fon: %d)" % _belongings.fund, UiKit.TITLE)
	UiKit.row_label(_rows, "Kurulum ve her ölümde değerin beşte biri. Ücret önce fondan, sonra parandan kendiliğinden kesilir.", UiKit.DIM)
	for slot in _belongings.worn.size():
		var item := _belongings.worn[slot]
		if item == null or item.is_starter:
			continue
		var line := UiKit.row(_rows)
		var fee := stall.insurance_fees[slot]
		UiKit.row_label(line, UiKit.item_name(item), UiKit.QUALITY[item.quality])
		_ask_button(line, "Sigortalı" if item.is_insured else "Sigortala (%d)" % fee, Op.INSURE, 0, GameWorld.WORN_PLACE + slot,
				not item.is_insured and fee <= _belongings.money)
	var fund := UiKit.row(_rows)
	UiKit.row_label(fund, "Sigorta fonuna para koy")
	_ask_button(fund, str(FUND_STEP), Op.FUND, FUND_STEP, 0, _belongings.money >= FUND_STEP)


func _ask_button(parent: Node, text: String, op: GameWorld.Op, amount: int, target: int, enabled: bool = true) -> void:
	UiKit.button(parent, text, func() -> void: asked.emit(op, -1, amount, target), enabled)
