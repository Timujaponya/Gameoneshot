class_name StallPanel
extends GameWindow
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
var _rows: VBoxContainer
## Panoda yazılmakta olanlar.
var _drafts: Dictionary = {}


func _ready() -> void:
	build("", Place.LEFT, Vector2(520, 0))
	_rows = scroll_body()

func show_stall(new_stall: NetMessages.Stall, station_name: String, belongings: NetMessages.Belongings) -> void:
	stall = new_stall
	_belongings = belongings
	if stall.kind:
		is_portable = false
	visible = stall.kind != "" or is_portable
	if not visible:
		return
	set_title(station_name if stall.kind else "Elde yapılabilenler")
	set_note("Paran: %d" % belongings.money)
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
			_rows.add_child(BoardRows.new(stall.view, layout, belongings.money, _drafts, asked_in_writing.emit,
					func() -> EventRows: return EventRows.new(stall.view.get("events", {}), belongings.bag, asked.emit)))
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
		var needs: Array[Array] = []
		var is_ready := true
		for i in recipe.inputs.size():
			var have := 0
			for item in _belongings.bag:
				have += item.count if item.def == recipe.inputs[i] else 0
			is_ready = is_ready and have >= recipe.amounts[i]
			needs.append(["%s %d/%d" % [recipe.inputs[i].name.to_lower(), have, recipe.amounts[i]], have >= recipe.amounts[i]])
		var line := UiKit.entry(_rows)
		UiKit.picture(line, UiKit.item_icon(recipe.output))
		UiKit.needs_label(line, "%s%s" % [recipe.output.name, " x%d" % recipe.count if recipe.count > 1 else ""], needs)
		if stall.kind == "camp" and recipe.station == "cauldron" and stall.fuel_seconds <= 0:
			UiKit.label(line, "ateş gerek", UiKit.DIM)
			continue
		_ask_button(line, "Üret", Op.CRAFT, 0, recipe.id, is_ready)
	UiKit.hint(_rows, "Üretim garantilidir. İyi malzeme ve ustalık en düşük kaliteyi yükseltir.")


func _show_camp() -> void:
	var state := "Ateş sönük." if stall.fuel_seconds <= 0 else "Ateş yaklaşık %d dakika daha yanar." % ceili(stall.fuel_seconds / 60.0)
	if stall.is_abandoned:
		state += " Kamp terk edilmiş: %d dakika sonra içindekilerle yok olur." % ceili(stall.left_seconds / 60.0)
	elif stall.is_owner:
		state += " Uzaklaşırsan kamp %d dakika ayakta kalır." % ceili(stall.left_seconds / 60.0)
	UiKit.row_label(_rows, state, UiKit.WARN if stall.is_abandoned else UiKit.DIM)
	var line := UiKit.entry(_rows)
	UiKit.row_label(line, "Yanan ateş ısıtır, dinlendirir ve yerini belli eder")
	_ask_button(line, "Odun at", Op.FUEL, 0, 0)
	if stall.is_owner:
		_ask_button(line, "Kampı topla", Op.PACK, 0, 0, stall.chest.is_empty())
	_show_chest("Sandık")
	UiKit.heading(_rows, "Temel üretim")
	_show_recipes()


func _show_gate() -> void:
	UiKit.hint(_rows, "Kendi cep evrenin: güvenli depo ve üretim. Çıkınca buraya dönersin.")
	_ask_button(_rows, "Inner Domain'ine gir", Op.ENTER, 0, 0)
	for owner_id in stall.people:
		_ask_button(_rows, "%s davet etti: gir" % People.name_of(owner_id), Op.ENTER, 0, owner_id)


func _show_door() -> void:
	_ask_button(_rows, "Çık", Op.LEAVE, 0, 0)
	UiKit.hint(_rows, "Çıkınca alan kapanır, konukların da girdikleri yere döner." if stall.is_owner else "Girdiğin yere dönersin. Dövüşürken çıkılmaz.")
	for other in stall.people:
		if stall.is_owner:
			_ask_button(_rows, "%s: çıkar" % People.name_of(other), Op.EXPEL, 0, other)


## Araba seçilen yere kendi gider; sürücü yanında yürür (B17).
func _show_roads() -> void:
	UiKit.hint(_rows, "Yolu seç, araba kendi gitsin. Yürüme tuşuna basınca dizgini alırsın. Yük arttıkça yavaşlar.")
	for place: int in stall.view.places:
		_ask_button(_rows, "Yola çık: %s" % layout.stations[place].town, Op.SEND_WAGON, 0, place)


func _cargo_kg() -> int:
	return ceili(stall.chest.reduce(func(sum: float, item: Item) -> float: return sum + item.kg(), 0.0))


func _show_chest(title: String) -> void:
	UiKit.heading(_rows, title)
	for i in stall.chest.size():
		var item := stall.chest[i]
		var line := UiKit.item_entry(_rows, item)
		_ask_button(line, "Al", Op.FETCH, item.def.id, i)
	if stall.chest.is_empty():
		UiKit.hint(_rows, "Boş. Koymak için çantandan eşya seç.")


func _show_merchant() -> void:
	var merchant := merchant_of(stall, climate)
	UiKit.hint(_rows, "Tüccarın kasası: %d. Satmak için çantandan eşya seç." % stall.budget)
	var discount := stall.discount / 100.0
	if stall.discount > 0:
		UiKit.row_label(_rows, "Tezgâhtar seni tanıyor: fiyatlarda %%%d indirim" % stall.discount, UiKit.GOOD)
	var line := UiKit.entry(_rows)
	UiKit.row_label(line, "Başlangıç takımı, ücretsiz")
	_ask_button(line, "Eksikleri al", Op.STARTER, 0, 0)
	for key in stall.stock:
		var def := ItemCatalog.shared(Balance).by_key(key)
		var price := merchant.price_of(key, 1, discount)
		line = UiKit.entry(_rows)
		UiKit.picture(line, UiKit.item_icon(def))
		UiKit.row_label(line, "%s\n    stokta %d" % [def.name, stall.stock[key]], UiKit.TEXT if price >= 0 else UiKit.DIM)
		_ask_button(line, "Al (%d)" % price if price >= 0 else "Yok", Op.BUY, 1, def.id, price >= 0 and price <= _belongings.money)
		var many := mini(5, def.stack)
		var total := merchant.price_of(key, many, discount)
		if many > 1 and total >= 0:
			_ask_button(line, "%d al (%d)" % [many, total], Op.BUY, many, def.id, total <= _belongings.money)


func _show_terminal() -> void:
	var page: int = _drafts.get("terminal_page", 0)
	var waiting := stall.parcels.size()
	UiKit.tabs(_rows, ["İlanlar", "Teslimatların (%d)" % waiting if waiting > 0 else "Teslimatların", "Sigorta"], page, func(i: int) -> void:
		_drafts["terminal_page"] = i
		_show_again.call_deferred())
	match page:
		0:
			_show_listings()
		1:
			_show_parcels()
		2:
			_show_insurance()


func _show_again() -> void:
	UiKit.clear(_rows)
	_show_terminal()


func _show_parcels() -> void:
	if stall.parcels.is_empty():
		UiKit.hint(_rows, "Bekleyen teslimatın yok.")
	for i in stall.parcels.size():
		var line := UiKit.item_entry(_rows, stall.parcels[i])
		if stall.parcel_stations[i] != stall.station:
			UiKit.label(line, "%s terminalinde" % layout.stations[stall.parcel_stations[i]].town, UiKit.DIM)
			continue
		_ask_button(line, "Teslim al" if stall.parcel_seconds[i] <= 0 else "Yolda, %d sn" % stall.parcel_seconds[i], Op.COLLECT, 0, i,
				stall.parcel_seconds[i] <= 0)


func _show_listings() -> void:
	var market := Market.new(Balance)
	UiKit.hint(_rows, "İlan bedeli %%%d, satışta komisyon %%%d. Teslimat ağırlığa göre. İlan vermek için çantandan eşya seç." % [
			roundi(Balance.num("market_rules.listing_fee") * 100.0), roundi(Balance.num("market.sales_commission") * 100.0)])
	for listing in stall.listings:
		var line := UiKit.item_entry(_rows, listing.item, UiKit.facts_of(listing.item))
		var delivery := market.delivery_fee(listing.item)
		if listing.is_mine:
			UiKit.label(line, str(listing.price), UiKit.DIM)
			_ask_button(line, "Geri çek", Op.WITHDRAW, 0, listing.id)
		else:
			_ask_button(line, "Al (%d + %d teslimat)" % [listing.price, delivery], Op.PURCHASE, listing.price, listing.id,
					listing.price + delivery <= _belongings.money)
	if stall.listings.is_empty():
		UiKit.hint(_rows, "Şu an ilan yok.")


func _show_insurance() -> void:
	UiKit.heading(_rows, "Sigorta fonun: %d para" % _belongings.fund)
	UiKit.hint(_rows, "Kurulum ve her ölümde değerin beşte biri. Ücret önce fondan, sonra parandan kendiliğinden kesilir.")
	for slot in _belongings.worn.size():
		var item := _belongings.worn[slot]
		if item == null or item.is_starter:
			continue
		var line := UiKit.item_entry(_rows, item)
		var fee := stall.insurance_fees[slot]
		_ask_button(line, "Sigortalı" if item.is_insured else "Sigortala (%d)" % fee, Op.INSURE, 0, GameWorld.WORN_PLACE + slot,
				not item.is_insured and fee <= _belongings.money)
	var fund := UiKit.entry(_rows)
	UiKit.row_label(fund, "Sigorta fonuna para koy")
	_ask_button(fund, str(FUND_STEP), Op.FUND, FUND_STEP, 0, _belongings.money >= FUND_STEP)


func _ask_button(parent: Node, text: String, op: GameWorld.Op, amount: int, target: int, enabled: bool = true) -> void:
	UiKit.button(parent, text, func() -> void: asked.emit(op, -1, amount, target), enabled)
