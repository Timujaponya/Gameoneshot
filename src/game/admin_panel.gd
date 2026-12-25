class_name AdminPanel
extends GameWindow
## Test dünyasının paneli (F10). İsteği yalnızca bildirir; yetkiyi ve kuralı sunucudaki Admin denetler. Ekranın solunda
## durur ki yapılanın sonucu görülsün.

signal asked(order: Admin.Order, amount: int, target: int, text: String)

const Order := Admin.Order
const WIDTH := 540.0
const CREATURES: Dictionary[String, String] = {
	"starved_ghoul": "Aç gulyabani", "ghoul": "Gulyabani", "frost_ghoul": "Ayaz gulyabanisi", "ash_ghoul": "Kül gulyabanisi",
	"warden": "Bekçi", "ember_warden": "Kor Bekçisi", "crypt_keeper": "Mahzen bekçisi", "raider": "Yağmacı", "raider_archer": "Yağmacı okçu",
	"raid_chief": "Yağmacı başı", "drake": "Ejder", "wolf": "Kurt", "boar": "Yaban domuzu",
	"ash_soldier": "Kül Neferi", "root_mother": "Kök Ana", "stone_bull": "Taş Boğa", "rime_mother": "Kırağı Anası",
	"black_regent": "Karataş Naibi", "keep_lord": "Kale Beyi", "sleeping_forge": "Uyuyan Ocak",
	"stair_shade": "Basamaktaki",
}
const HOURS: Dictionary[String, int] = {"Şafak": 6, "Öğle": 12, "Akşam": 19, "Gece yarısı": 0}
const ANSWERS: Array[String] = ["", "Yapıldı.", "Bu dünyada yetkin yok.", "Anahtar tutmadı.",
	"Şu an yapılamaz (yerdesin, nezarettesin, takastasın ya da bu dünyada karşılığı yok).",
	"Burada yer yok. Düz ve boş bir araziye geç.", "Sınıra ulaşıldı.", "Çantaya sığmayan ayağının dibine düştü."]

## Sunucunun son bildirdiği durum (Admin.view).
var view: Dictionary = {}

var _me := 0
var _tabs := TabContainer.new()
var _answer: Label
var _found := VBoxContainer.new()
var _search := LineEdit.new()
var _count: SpinBox
var _quality := OptionButton.new()
var _masteries: HFlowContainer
var _path := 1
var _event: Label
var _foes: Label
var _foe_count: SpinBox
var _places := VBoxContainer.new()
var _people := VBoxContainer.new()
var _shown_people := ""
## Durumuna göre yazısı değişen düğmeler: Admin.view alanı -> [düğme, yazı].
var _switches: Dictionary[String, Array] = {}
var _weathers: Array[Button] = []


func _ready() -> void:
	build("Test dünyası", Place.LEFT, Vector2(WIDTH, 0))
	var column := body
	_tabs.size_flags_vertical = SIZE_EXPAND_FILL
	_tabs.tab_focus_mode = Control.FOCUS_NONE
	column.add_child(_tabs)
	_answer = UiKit.row_label(column, "", UiKit.DIM)
	_answer.custom_minimum_size.y = 20
	_fill_self(_page("Karakter"))
	_fill_items(_page("Eşya"))
	_page("Yer").add_child(_places)
	_fill_world(_page("Dünya"))
	_fill_foes(_page("Düşman"))
	_fill_society(_page("Toplum"))
	_page("Oyuncular").add_child(_people)


## Bölgenin yerleri; dünya değişince yeniden kurulur.
func set_up(layout: RegionLayout, me: int) -> void:
	_me = me
	_shown_people = ""
	UiKit.clear(_places)
	var line := _section(_places, "Olay")
	_ask(line, "Süren olayın yeri", Order.GO, 0, Admin.Spot.EVENT)
	line = _section(_places, "Yerler")
	for i in layout.places.size():
		_ask(line, layout.places[i].name, Order.GO, i, Admin.Spot.PLACE)
	var lines: Dictionary[String, HFlowContainer] = {}
	for i in layout.stations.size():
		var station := layout.stations[i]
		if station.room >= 0 or station.town.is_empty():
			continue
		if not lines.has(station.town):
			lines[station.town] = _section(_places, station.town)
		_ask(lines[station.town], station.name, Order.GO, i, Admin.Spot.STATION)
	line = _section(_places, "Göletler")
	for i in layout.ponds.size():
		_ask(line, "%d. gölet" % (i + 1), Order.GO, i, Admin.Spot.POND)
	line = _section(_places, "Zindanlar")
	for i in layout.lairs.size():
		if not layout.lairs[i].is_tale:
			_ask(line, layout.lairs[i].name, Order.GO, i, Admin.Spot.LAIR)


func show_view(shown: Dictionary) -> void:
	if shown.answer != Admin.Answer.NONE:
		_answer.text = ANSWERS[shown.answer]
		_answer.add_theme_color_override("font_color", UiKit.DIM if shown.answer == Admin.Answer.DONE else UiKit.WARN)
	view = shown
	if not shown.trusted:
		return
	for field in _switches:
		_switches[field][0].text = "%s: %s" % [_switches[field][1], "açık" if shown[field] else "kapalı"]
		_light(_switches[field][0], shown[field])
	for i in _weathers.size():
		_light(_weathers[i], i - 1 == shown.held)
	_foes.text = "Senin çağırdıkların: %d" % shown.foes
	_event.text = _event_text(shown.get("event", {}))
	_show_people(shown.players)


static func _event_text(event: Dictionary) -> String:
	if event.is_empty():
		return "Şu an olay yok."
	# Ağdan gelen sayılar ondalıktır.
	var left := int(event.left)
	return "%s, %s: %s, %d dk %02d sn kaldı" % [EventRows.TITLES[event.kind], event.town,
			"hazırlanıyor" if event.phase == WorldEvents.Phase.RUMOR else "sürüyor", left / 60, left % 60]


func _fill_self(page: VBoxContainer) -> void:
	var line := _section(page, "Durum")
	_switch(line, "god", "Ölümsüzlük", Order.GOD)
	_switch(line, "free", "Sınırsız soluk, öz ve bekleme", Order.FREE)
	line = _flow(page)
	_ask(line, "İyileş, kalk", Order.HEAL)
	_ask(line, "Takımını onar", Order.MEND)
	_ask(line, "Kozmetikleri aç", Order.COSMETICS)
	_ask(line, "Yere düş", Order.DIE)
	line = _section(page, "Para")
	for amount: int in [100, 1000, 10000, 100000]:
		_ask(line, "+%d" % amount, Order.MONEY, amount)
	_ask(line, "Sıfırla", Order.MONEY, -Admin.MAX_MONEY)
	line = _section(page, "Seviye (genel ve bütün beceriler)")
	for level: int in [0, 5, 10, 20, 30, 50, Admin.MAX_LEVEL]:
		_ask(line, str(level), Order.LEVEL, level)
	line = _section(page, "Sınıf ve mastery")
	var book := AbilityBook.shared(Balance)
	for path: AbilityBook.Path in book.paths.slice(1):
		UiKit.button(line, path.name, func() -> void:
			_path = path.id
			asked.emit(Order.PATH, 0, path.id, "")
			_list_masteries())
	_masteries = _flow(page)
	_list_masteries()
	line = _section(page, "Zanaat")
	_ask(line, "Bütün tarifleri öğren", Order.RECIPES, 1)
	_ask(line, "Tarifleri unut", Order.RECIPES, 0)
	_ask(line, "Atölye itibarı 100", Order.RENOWN, 100)
	_ask(line, "Atölye itibarı 0", Order.RENOWN, 0)
	line = _section(page, "Yeni oyuncu")
	_ask(line, "İlk adımları baştan göster", Order.FIRST_STEPS)
	line = _section(page, "Hikâye (Inner Domain'in büyüklüğü genel seviyeye bağlı: 20 ve 40)")
	_ask(line, "Başa al", Order.STORY, 0)
	_ask(line, "Sıradaki adımı geç", Order.STORY, 1)
	_ask(line, "Geç, seçimse ikinci cevapla", Order.STORY, 1, 1)
	_ask(line, "Kuyuya ya da tapınağa in", Order.STORY, 2)
	line = _section(page, "Binek")
	for kind in Mounts.NAMES.size():
		_ask(line, Mounts.NAMES[kind], Order.MOUNT, 0, kind)


func _list_masteries() -> void:
	UiKit.clear(_masteries)
	var book := AbilityBook.shared(Balance)
	UiKit.label(_masteries, book.path_of(_path).name + ":", UiKit.DIM)
	for mastery: AbilityBook.Mastery in book.masteries.slice(1):
		if mastery.path == _path and mastery.ability:
			_ask(_masteries, mastery.name, Order.PATH, mastery.id, _path)


func _fill_items(page: VBoxContainer) -> void:
	var line := _section(page, "Hazır takımlar")
	for kit in Balance.keys("admin.kits"):
		_ask(line, Balance.text("admin.kits.%s.name" % kit), Order.KIT, 0, 0, kit)
	var row := UiKit.row(page)
	_search.placeholder_text = "Eşya ara"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _list_items())
	row.add_child(_search)
	for quality: String in Balance.list("quality.names"):
		_quality.add_item(quality)
	_quality.focus_mode = Control.FOCUS_NONE
	row.add_child(_quality)
	_count = UiKit.number_box(row, Admin.MAX_ITEMS, 1)
	_count.min_value = 1
	_ask(row, "Çantayı boşalt", Order.CLEAR_BAG)
	page.add_child(_found)
	_list_items()


func _list_items() -> void:
	UiKit.clear(_found)
	var wanted := _search.text.strip_edges().to_lower()
	for key in Balance.keys("items"):
		var def := ItemCatalog.shared(Balance).by_key(key)
		if def == null or def.key == "map" or (wanted and not def.name.to_lower().contains(wanted)):
			continue
		var row := UiKit.entry(_found)
		UiKit.picture(row, UiKit.item_icon(def), 26.0)
		UiKit.row_label(row, def.name)
		UiKit.button(row, "Ver", func() -> void:
			asked.emit(Order.GIVE, int(_count.value) | _quality.selected << 16, def.id, ""))


func _fill_world(page: VBoxContainer) -> void:
	var line := _section(page, "Saat")
	for hour in HOURS:
		_ask(line, hour, Order.TIME, HOURS[hour] * 60)
	line = _section(page, "Mevsim")
	for season in Climate.SEASON_NAMES.size():
		_ask(line, Climate.SEASON_NAMES[season], Order.SEASON, 0, season)
	line = _section(page, "Hava")
	_weathers.append(_ask(line, "Kendi seyrinde", Order.WEATHER, 0, 0))
	for kind in Climate.KIND_NAMES.size():
		_weathers.append(_ask(line, Climate.KIND_NAMES[kind].capitalize(), Order.WEATHER, 0, kind + 1))
	line = _section(page, "Dünya olayı (en yakın yerleşimde)")
	for kind in EventRows.TITLES.size():
		_ask(line, EventRows.TITLES[kind], Order.EVENT, 0, kind)
	_event = UiKit.hint(page, "")
	line = _flow(page)
	_ask(line, "Yanına git", Order.GO, 0, Admin.Spot.EVENT)
	_ask(line, "Beklemeyi atla", Order.EVENT_HURRY)
	_ask(line, "Başarıyla bitir", Order.EVENT_END, 1)
	_ask(line, "Başarısız bitir", Order.EVENT_END, 0)
	_ask(line, "İptal et", Order.EVENT_CANCEL)
	line = _section(page, "Keşif ve yaratıklar")
	_ask(line, "Haritamı aç", Order.CHART)
	_ask(line, "Gizli kaynakları göster, en yakınına git", Order.HIDDEN)
	_ask(line, "Yuvaları doldur", Order.WAKE_NESTS)
	_ask(line, "Zindan enerjisini doldur", Order.FILL_DUNGEONS)
	_ask(line, "Yakındaki yuvayı seyrelt", Order.HERD, 0)
	_ask(line, "Yakındaki yuvayı kalabalıklaştır", Order.HERD, 1)
	_ask(line, "Göç başlat, yanına git", Order.HERD, 2)


func _fill_foes(page: VBoxContainer) -> void:
	var row := UiKit.row(page)
	UiKit.row_label(row, "Kaç tane çağrılsın (en çok 10)")
	_foe_count = UiKit.number_box(row, 10, 1)
	_foe_count.min_value = 1
	var line := _section(page, "Yaratık (önüne gelir)")
	for creature in Admin.creatures(Balance):
		_summon(line, CREATURES.get(creature, creature), creature)
	line = _section(page, "Av hayvanı (az ileride belirir)")
	for animal in Wildlife.kinds(Balance):
		_summon(line, News.SPECIES[animal].capitalize(), animal, Order.ANIMAL)
	line = _section(page, "Deneme rakibi")
	_summon(line, "Kukla (durur, ölmez)", Admin.DUMMY)
	_summon(line, "Rakip (senin sınıfın ve takımınla dövüşür)", Admin.RIVAL)
	_foes = _section_label(page, "")
	line = _flow(page)
	_ask(line, "Çağırdıklarımı kaldır", Order.CLEAR_FOES)
	_switch(line, "still", "Bütün yaratıklar dursun", Order.STILL)


func _summon(parent: Node, text: String, creature: String, order: Order = Order.SPAWN) -> void:
	UiKit.button(parent, text, func() -> void: asked.emit(order, int(_foe_count.value), 0, creature))


func _fill_society(page: VBoxContainer) -> void:
	var line := _section(page, "Lonca ve kuşatma")
	_ask(line, "Kendi loncanı kur", Order.GUILD)
	_ask(line, "Önüne düşman kalesi dik", Order.FORT)
	_ask(line, "Lonca askeri al", Order.SOLDIER, 0, 0)
	_ask(line, "Düşman askeri dik", Order.SOLDIER, 0, 1)
	_ask(line, "Yakındaki binayı loncana kirala", Order.LEASE, 0, 0)
	_ask(line, "Yakındaki binayı düşmana kirala", Order.LEASE, 0, 1)
	_ask(line, "Kuşatma takımı al", Order.KIT, 0, 0, "siege")
	_ask(line, "İnşaat malzemesi al", Order.KIT, 0, 0, "building")
	line = _section(page, "Suç ve itibar")
	_ask(line, "Aranır ol", Order.WANTED)
	_ask(line, "Suçlarını sil", Order.PARDON)


func _show_people(players: Array) -> void:
	var now := str(players)
	if now == _shown_people:
		return
	_shown_people = now
	UiKit.clear(_people)
	var is_alone := true
	for one: Array in players:
		if one[0] == _me:
			continue
		is_alone = false
		var row := UiKit.entry(_people)
		UiKit.row_label(row, People.name_of(one[0]) + (" (yetkili)" if one[1] else ""))
		_ask(row, "Yanına git", Order.GO, one[0], Admin.Spot.PLAYER)
		_ask(row, "Yanıma getir", Order.BRING, 0, one[0])
		_ask(row, "Yetkisini al" if one[1] else "Yetki ver", Order.TRUST, 0, one[0])
	if is_alone:
		UiKit.row_label(_people, "Senden başka kimse yok. Bu dünyaya bağlanan arkadaşın burada görünür; paneli kullanabilmesi için yetki vermen gerekir.",
				UiKit.DIM)


func _page(title: String) -> VBoxContainer:
	var page := UiKit.scroll(_tabs)
	_tabs.get_child(-1).name = title
	return page


func _section(parent: Node, title: String) -> HFlowContainer:
	_section_label(parent, title)
	return _flow(parent)


func _section_label(parent: Node, title: String) -> Label:
	return UiKit.heading(parent, title)


func _flow(parent: Node) -> HFlowContainer:
	return UiKit.flow(parent)


func _ask(parent: Node, text: String, order: Admin.Order, amount: int = 0, target: int = 0, words: String = "") -> Button:
	return UiKit.button(parent, text, func() -> void: asked.emit(order, amount, target, words))


func _switch(parent: Node, field: String, text: String, order: Admin.Order) -> void:
	_switches[field] = [_ask(parent, text, order), text]


func _light(button: Button, is_on: bool) -> void:
	button.add_theme_color_override("font_color", UiKit.QUALITY[3] if is_on else UiKit.TEXT)
