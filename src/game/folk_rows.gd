class_name FolkRows
extends VBoxContainer
## Yerleşim sakiniyle konuşma (B18 NPC toplumu): ilişki, bildikleri, ihtiyacı, hediye. Townsfolk.view'ı çizer.

const Op := GameWorld.Op
const About := Townsfolk.About
const TRADES: Dictionary[String, String] = {"elder": "muhtar", "trader": "tezgâhtar", "smith": "demirci", "healer": "şifacı", "hunter": "avcı"}
const CRIMES: Array[String] = ["birine saldırdı", "birini öldürdü", "hırsızlık yaptı", "bir yapıya zarar verdi", "muhafıza karşı geldi", "yalan söyledi"]
## Karşısındakine anlatırken.
const YOUR_CRIMES: Array[String] = ["birine saldırdın", "birini öldürdün", "hırsızlık yaptın", "bir yapıya zarar verdin", "muhafıza karşı geldin", "yalan söyledin"]
const EVENTS: Array[String] = ["bir ejder inmiş", "yağmacılar toplanıyormuş", "erzak kalmamış", "gözcü kulesi yapılacakmış"]


## asked: (Op, bag_index, amount, target)
func _init(view: Dictionary, bag: Array[Item], asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	UiKit.row_label(self, _greeting(view), UiKit.WARN if view.hostile else UiKit.TEXT)
	if view.hostile:
		return
	UiKit.label(self, "Bildikleri", UiKit.TITLE)
	for news: Dictionary in view.news:
		UiKit.row_label(self, "\"%s\"" % tell(news), UiKit.TEXT if news.sure > 0.6 else UiKit.DIM)
	if view.news.is_empty():
		UiKit.row_label(self, "\"Buralar sakin, anlatacak bir şey yok.\"", UiKit.DIM)
	if view.holds_back:
		UiKit.row_label(self, "Bir şey biliyor gibi ama sana anlatmıyor.", UiKit.WARN)
	if not view.need.is_empty():
		_show_need(view.need, bag, asked)
	if view.aid:
		UiKit.button(self, "Yaranı göster", func() -> void: asked.call(Op.FOLK_AID, 0, 0, 0))
	UiKit.label(self, "Hediye", UiKit.TITLE)
	if not view.gift:
		UiKit.row_label(self, "Az önce bir iyilik gördü. Daha sonra yine uğra.", UiKit.DIM)
		return
	for i in bag.size():
		if bag[i].is_starter or bag[i].def.value <= 0:
			continue
		var line := UiKit.row(self)
		UiKit.row_label(line, UiKit.item_name(bag[i]), UiKit.QUALITY[bag[i].quality])
		UiKit.button(line, "Ver", asked.bind(Op.FOLK_GIFT, i, 1, 0))


static func _greeting(view: Dictionary) -> String:
	if view.hostile:
		return "Yüzünü çeviriyor. Seninle konuşmak istemiyor."
	var bond := int(view.bond)
	var text := "Seni dostu sayıyor." if bond >= int(Balance.num("townsfolk.friend")) else "Sana ısınmaya başlamış." if bond >= 10 \
			else "Sana kırgın." if bond < 0 else "Seni pek tanımıyor."
	if view.novice:
		text += " İşi ustasından yeni devralmış."
	if float(view.discount) > 0.0:
		text += " Tezgâhta sana %%%d indirim yapıyor." % roundi(float(view.discount) * 100.0)
	return text


func _show_need(need: Dictionary, bag: Array[Item], asked: Callable) -> void:
	var def := ItemCatalog.shared(Balance).by_key(need.item)
	var have := 0
	for item in bag:
		have += item.count if item.def == def else 0
	UiKit.label(self, "Bir isteği var", UiKit.TITLE)
	var line := UiKit.row(self)
	UiKit.row_label(line, "%d %s (sende %d). Karşılığı %d para. %d dakika sonra başka çare arayacak" % [int(need.count), def.name.to_lower(), have,
			int(need.reward), ceili(need.left / 60.0)])
	UiKit.button(line, "Ver", asked.bind(Op.FOLK_NEED, 0, 0, 0), have >= int(need.count))


## Bildiğinin sözü: kimden duyduğu ve ne kadar emin olduğu belli olur.
static func tell(news: Dictionary) -> String:
	var who := "sen" if news.me else People.name_of(int(news.who)) if int(news.who) > 0 else "biri"
	var text := ""
	match int(news.about):
		About.CRIME:
			text = "%s yakınında %s %s" % [news.place, who, (YOUR_CRIMES if news.me else CRIMES)[int(news.detail)]]
		About.HELP:
			var ending := "n" if news.me else ""
			text = "%s bize el uzattı%s" % [who, ending] if int(news.detail) == 1 else "%s yakınında bir canavarı %s devirdi%s" % [news.place, who, ending]
		About.DEATH:
			text = "%s yakınında biri öldü" % news.place
		About.EVENT:
			text = "%s tarafında %s" % [news.place, EVENTS[int(news.detail)]]
	var age := int(news.age)
	text = ("Bugün " if age == 0 else "Dün " if age == 1 else "%d gün önce " % age) + text + "."
	if news.from:
		text = "%s anlattı: %s" % [str(news.from).capitalize() if news.from == "haberci" else news.from, text]
	return text if float(news.sure) > 0.6 else text + " Ama emin değilim."
