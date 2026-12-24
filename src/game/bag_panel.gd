class_name BagPanel
extends GameWindow
## Kuşanılanlar, ızgara çanta ve seçilen eşyayla yapılabilecekler (I). İsteği yalnızca bildirir; sonucu sunucu söyler.

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)

## Çantadaki harita okunacak.
signal map_opened(bag_index: int)

const Op := GameWorld.Op
const SLOT_NAMES: Array[String] = ["Silah", "Baş", "Gövde", "Kollar", "Bacaklar", "Yedek"]
## Yan yana yuvaların sırası: iki silah yan yana.
const SHOWN_ORDER: Array[int] = [0, 5, 1, 2, 3, 4]
const WIDTH := 402.0
## Yer darsa kareler küçülür ki seçilen eşyanın bilgisi de sığsın.
const CELL := 46.0
const SMALL_CELL := 34.0
const ROOMY := 560.0

## Açık iş yeri ve takas; eylemler buna göre değişir.
var stall := NetMessages.Stall.new()
var climate: Climate
var trade := NetMessages.TradeView.new()

var _belongings := NetMessages.Belongings.new()
## GameWorld.item_at biçiminde; -1 seçim yok.
var _selected := -1
var _selected_cell := Vector2i(-1, -1)
var _slots: Array[ItemSlot] = []
var _grid := BagGrid.new()
var _load := ProgressBar.new()
var _details: VBoxContainer


func _ready() -> void:
	build("Çanta", Place.RIGHT, Vector2(WIDTH, 0))
	var worn := UiKit.row(body)
	worn.add_theme_constant_override("separation", 6)
	_slots.resize(SLOT_NAMES.size())
	for slot in SHOWN_ORDER:
		var made := ItemSlot.new(SLOT_NAMES[slot])
		made.pressed.connect(_select.bind(GameWorld.WORN_PLACE + slot))
		worn.add_child(made)
		_slots[slot] = made
	var grid_size: Array = Balance.list("bag.grid")
	_grid.grid = Vector2i(grid_size[0], grid_size[1])
	_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	body.add_child(_grid)
	_load.show_percentage = false
	_load.custom_minimum_size.y = 4
	body.add_child(_load)
	_details = UiKit.scroll(body)
	_grid.picked.connect(_select)
	_grid.used.connect(_use)
	_grid.moved.connect(func(index: int, cell: Vector2i) -> void: asked.emit(Op.MOVE, index, 0, cell.x + cell.y * _grid.grid.x))
	refresh()


func fit(area: Rect2) -> void:
	_grid.resize_cells(CELL if area.size.y >= ROOMY else SMALL_CELL)
	super(area)


func show_belongings(belongings: NetMessages.Belongings) -> void:
	_belongings = belongings
	if _selected >= 0 and _selected < GameWorld.WORN_PLACE:
		_selected = belongings.bag.find_custom(func(one: Item) -> bool: return one.cell == _selected_cell)
	refresh()


func refresh() -> void:
	if not is_node_ready():
		return
	var carried := 0.0
	for slot in _belongings.worn.size():
		var item := _belongings.worn[slot]
		_slots[slot].show_item(item, _selected == GameWorld.WORN_PLACE + slot)
		carried += item.kg() if item else 0.0
	for item in _belongings.bag:
		carried += item.kg()
	var capacity := Balance.num("bag.capacity_kg")
	# Çanta açıkken alt köşedeki kese gizlenir; para burada yazar.
	set_note("%s%d para  ·  %.1f / %d kg" % ["Fazla yük!  " if carried > capacity else "", _belongings.money, carried, roundi(capacity)], UiKit.WARN if carried > capacity else UiKit.DIM)
	_load.max_value = capacity
	_load.value = carried
	_load.modulate = UiKit.WARN if carried > capacity else Color.WHITE
	_grid.items = _belongings.bag
	_grid.selected = _selected
	_grid.offered = trade.my_items if trade.partner != 0 else PackedInt32Array()
	_grid.queue_redraw()
	_show_details()


func _select(place: int) -> void:
	_selected = place
	_selected_cell = _belongings.bag[place].cell if place >= 0 and place < _belongings.bag.size() else Vector2i(-1, -1)
	refresh()


## Çift tıklama: kuşan, kullan ya da takasa koy.
func _use(index: int) -> void:
	var item := _belongings.bag[index]
	if trade.partner != 0:
		asked.emit(Op.TRADE_OFFER, index, 0, 0)
	elif item.def.is_wearable():
		asked.emit(Op.WEAR, index, 0, 0)
	elif item.def.potion or item.def.heals_wound > 0.0 or item.def.is_ammo():
		asked.emit(Op.USE, index, 0, 0)


func _item() -> Item:
	if _selected >= GameWorld.WORN_PLACE:
		return _belongings.worn[_selected - GameWorld.WORN_PLACE]
	return _belongings.bag[_selected] if _selected >= 0 and _selected < _belongings.bag.size() else null


func _show_details() -> void:
	UiKit.clear(_details)
	var item := _item()
	if item == null:
		UiKit.hint(_details, "Bir eşya seç. Sürükleyerek taşı, çift tıklayarak kullan.")
		UiKit.hint(_details, "Ölünce çantanın tamamı cesedinde kalır.")
		return
	UiKit.row_label(_details, UiKit.item_name(item), UiKit.QUALITY[item.quality]).theme_type_variation = &"Strong"
	var facts: PackedStringArray = []
	if item.def.wears_out() or item.def.opens_dungeon or item.def.is_legend:
		facts.append_array(UiKit.facts_of(item))
	facts.append("%.1f kg" % item.kg())
	if item.def.warmth > 0.0:
		facts.append("sıcaklık +%d" % roundi(item.def.warmth))
	if item.def.hides_trail:
		facts.append("[gait]: izini sil ya da ters bas")
	if item.def.is_parchment:
		facts.append("[toggle_map]: haritanı çiz")
	if item.is_starter:
		facts.append("ücretsiz, satılamaz")
	if item.is_insured:
		facts.append("sigortalı")
	UiKit.hint(_details, "  ·  ".join(facts))
	if item.legend:
		UiKit.hint(_details, UiKit.story_of(item))
	var actions := UiKit.flow(_details)
	if trade.partner != 0:
		_offer_trade(actions, item)
	elif _selected >= GameWorld.WORN_PLACE:
		_ask_button(actions, "Çıkar", Op.TAKE_OFF, -1, 0, _selected - GameWorld.WORN_PLACE)
	else:
		_offer_bag(actions, item)
	if trade.partner == 0:
		_offer_care(actions, item)


func _offer_trade(actions: Node, item: Item) -> void:
	if _selected >= GameWorld.WORN_PLACE:
		return
	if trade.my_items.has(_selected):
		_ask_button(actions, "Tekliften çıkar", Op.TRADE_TAKE_BACK, _selected)
	else:
		_ask_button(actions, "Teklif et", Op.TRADE_OFFER, _selected, 0, 0, not item.is_starter)


func _offer_bag(actions: Node, item: Item) -> void:
	if item.def.is_wearable():
		_ask_button(actions, "Kuşan", Op.WEAR, _selected)
		if item.def.slot == ItemDef.Slot.WEAPON:
			_ask_button(actions, "Yedeğe koy", Op.SPARE, _selected)
	elif item.def.is_ammo():
		_ask_button(actions, "Atışa tak", Op.USE, _selected)
	elif item.def.potion or item.def.heals_wound > 0.0:
		_ask_button(actions, "Kullan", Op.USE, _selected)
	elif item.def.engine:
		_ask_button(actions, "Önüne kur", Op.USE, _selected, 0)
	elif item.def.wards:
		_ask_button(actions, "Yanındaki araca işle", Op.USE, _selected)
	elif item.def.rig:
		_ask_button(actions, "Önündeki yüzeye as" if item.def.rig == "rope" else "Önündeki boşluğa kur", Op.USE, _selected)
	elif item.def.teaches:
		_ask_button(actions, "Oku ve öğren", Op.USE, _selected)
	elif item.def.pitches:
		_ask_button(actions, "Kamp kur", Op.USE, _selected)
	elif item.sheet:
		UiKit.button(actions, "Oku", map_opened.emit.bind(_selected))
		_ask_button(actions, "Kopyala", Op.COPY_MAP, _selected, 0, 0,
				_belongings.bag.any(func(one: Item) -> bool: return one.def.is_parchment))
	if (stall.kind == "lease" and stall.view.open) or stall.kind in ["camp", "vault", "depot", "chest", "worker", "bags", "wagon"]:
		_ask_button(actions, "Yükle" if stall.kind in ["bags", "wagon"] else "Sandığa koy" if stall.kind in ["camp", "chest", "worker", "lease"] else "Depoya koy", Op.STORE, _selected, item.count)
	_ask_button(actions, "Bırak", Op.DROP, _selected)
	if item.count > 1:
		_ask_button(actions, "Yarısını bırak", Op.DROP, _selected, item.count / 2)
	if stall.kind == "merchant" and not item.is_starter and not item.has_legend():
		for amount: int in ([1, item.count] if item.count > 1 else [1]):
			var price := _merchant().offer_for(item, amount)
			_ask_button(actions, "%d adet sat (%d)" % [amount, price] if price >= 0 else "Tüccar almıyor", Op.SELL, _selected,
					amount, 0, price >= 0 and price <= stall.budget)
	if stall.kind == "registry":
		for one: Dictionary in stall.view.get("contracts", {}).get("mine", []):
			if int(one.kind) == Contracts.Kind.CRAFT and int(one.state) == Contracts.State.SIGNED and not one.issuer \
					and Notary.fits_order(item, one.item, int(one.quality)):
				_ask_button(actions, "Siparişe teslim et: %s" % People.name_of(int(one.other)), Op.DELIVER_ORDER, _selected, 0, int(one.id))
	if stall.kind == "terminal" and not item.is_starter:
		var suggested := maxi(1, roundi(Worth.of(item, Balance) * item.count))
		var line := UiKit.row(_details)
		UiKit.label(line, "Bedel", UiKit.DIM)
		var price := UiKit.number_box(line, int(Balance.num("market_rules.max_price")), suggested)
		UiKit.label(line, "Adet", UiKit.DIM)
		var amount := UiKit.number_box(line, item.count, item.count)
		var index := _selected
		UiKit.button(line, "İlana koy", func() -> void: asked.emit(Op.LIST, index, int(price.value), int(amount.value)))


## Onarım ve kalite artırımı; bedelleri sunucuyla aynı hesaptan yazar.
func _offer_care(actions: Node, item: Item) -> void:
	if not item.def.wears_out():
		return
	if (stall.kind == "merchant" or stall.kind == "forge") and WearRules.can_repair(item, Balance):
		var price := WearRules.repair_price(item, Worth.as_new(item, Balance), Balance)
		_ask_button(actions, "Onar (%d)" % price, Op.REPAIR, -1, 0, _selected, price <= _belongings.money)
	var kit := _belongings.bag.find_custom(func(one: Item) -> bool: return one.def.repairs)
	if kit >= 0 and WearRules.can_patch(item, Balance):
		_ask_button(actions, "Acil onar", Op.PATCH, kit, 0, _selected)
	var needed := Crafting.upgrade_count(item, Balance)
	if _selected < GameWorld.WORN_PLACE and stall.kind == item.def.station and stall.kind and needed > 0:
		var material := Crafting.upgrade_material(item, Balance)
		var is_critical := Crafting.is_critical(item, Balance)
		_ask_button(actions, "%s (%d %s)" % ["Kritik geliştir" if is_critical else "Kaliteyi artır", needed, material.name.to_lower()],
				Op.UPGRADE, _selected)
		if is_critical:
			UiKit.row_label(_details, "Kritik geliştirme %%%d olasılıkla eşyayı yok eder." % roundi(100.0 * (1.0 - Balance.num("quality.critical_success"))),
					UiKit.WARN)
	if stall.kind == item.def.station and stall.kind:
		_offer_imbue(actions, item)
		_offer_spells(actions, item)


## Rün ve efsanevi öz: bedel ve bağlamanın riskleri işlemden önce yazılır (B10).
func _offer_imbue(actions: Node, item: Item) -> void:
	var cost := Legends.rune_cost(item, Balance)
	var kinds := Imbuement.runes(Balance)
	var is_offered := false
	for i in kinds.size():
		if Legends.takes_rune(item, i + 1, Balance):
			is_offered = true
			_ask_button(actions, "%s rünü" % kinds[i].name, Op.CARVE, -1, i + 1, _selected, cost.y <= _belongings.money)
	if is_offered:
		UiKit.hint(_details, "Rün: %d öz kırığı ve %d para. Bir eşya tek rün tutar%s." % [cost.x, cost.y, ", eskisi silinir" if item.rune else ""])
	for i in _belongings.bag.size():
		var essence := _belongings.bag[i]
		if not Legends.takes_legend(item, essence, Balance):
			continue
		_ask_button(actions, "Bağla: %s" % Imbuement.legend(Balance, essence.legend.kind).name, Op.BIND_LEGEND, i, 0, _selected,
				_belongings.money >= Balance.num("legends.price"))
		UiKit.row_label(_details, "%s Bedeli %d öz kırığı, %d külçe, %d para. Yalnızca mesleğinin üstadı bağlayabilir%s." % [risk_text("player", item),
				int(Balance.num("legends.shards")), int(Balance.num("legends.ingots")), int(Balance.num("legends.price")),
				", rün silinir" if item.rune else ""], UiKit.WARN)


## Büyü işleme (B10, B12): etkisi, öz bedeli ve malzemesi düğmeden önce yazılır.
func _offer_spells(actions: Node, item: Item) -> void:
	var spells := Spell.all(Balance)
	for i in spells.size():
		if not Enchanting.takes(item, i + 1, Balance):
			continue
		var needs: Array[Array] = []
		var is_ready := _belongings.money >= Enchanting.price_of(item, Balance)
		for row: Array in Enchanting.materials_of(item, i + 1, Balance):
			var have: int = _belongings.bag.reduce(func(sum: int, one: Item) -> int: return sum + (one.count if one.def == row[0] else 0), 0)
			needs.append(["%s %d/%d" % [row[0].name.to_lower(), have, row[1]], have >= row[1]])
			is_ready = is_ready and have >= row[1]
		var line := UiKit.entry(_details)
		UiKit.needs_label(line, "%s büyüsü" % spells[i].name, needs)
		_ask_button(line, "İşle (%d)" % Enchanting.price_of(item, Balance), Op.ENCHANT, -1, i + 1, _selected, is_ready)
		UiKit.hint(_details, UiKit.spell_effect(spells[i]))
	if item.spell:
		UiKit.hint(_details, "Bir eşya tek büyü tutar; yenisi eskisini siler ve iki kat pahalıdır.")


static func risk_text(by: String, item: Item) -> String:
	var odds := Legends.odds(by, item, Balance)
	return "%%%d tutar. %%%d malzeme boşa gider, %%%d eşya hasar görür, %%%d öz doğaya döner." % [
			roundi(odds[0] * 100.0), roundi(odds[1] * 100.0), roundi(odds[2] * 100.0), roundi(odds[3] * 100.0)]


func _merchant() -> Merchant:
	return StallPanel.merchant_of(stall, climate)


func _ask_button(parent: Node, text: String, op: GameWorld.Op, index: int, amount: int = 0, target: int = 0, enabled: bool = true) -> void:
	UiKit.button(parent, text, func() -> void: asked.emit(op, index, amount, target), enabled)
