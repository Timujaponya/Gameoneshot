class_name FolkRows
extends VBoxContainer
## Yerleşim sakiniyle konuşma (B18 NPC toplumu): ilişki, bildikleri, ihtiyacı, hediye. Townsfolk.view'ı çizer.

const Op := GameWorld.Op
const About := Townsfolk.About
const TRADES: Dictionary[String, String] = {"elder": "muhtar", "trader": "tezgâhtar", "smith": "demirci", "healer": "şifacı", "hunter": "avcı", "innkeeper": "hancı"}
const CRIMES: Array[String] = ["birine saldırdı", "birini öldürdü", "hırsızlık yaptı", "bir yapıya zarar verdi", "muhafıza karşı geldi", "yalan söyledi"]
## Karşısındakine anlatırken.
const YOUR_CRIMES: Array[String] = ["birine saldırdın", "birini öldürdün", "hırsızlık yaptın", "bir yapıya zarar verdin", "muhafıza karşı geldin", "yalan söyledin"]
const EVENTS: Array[String] = ["bir ejder inmiş", "yağmacılar toplanıyormuş", "erzak kalmamış", "gözcü kulesi yapılacakmış"]

## Herds.State sırasıyla.
const HERDS: Array[String] = ["%s yakınında %s seyrelmiş", "%s yakınında %s çoğalmış, aç geziyorlar", "%s tarafına %s göçüyormuş"]
const BEASTS: Dictionary[String, String] = {"ghoul": "gulyabaniler", "starved_ghoul": "cılız gulyabaniler", "frost_ghoul": "buz gulyabanileri",
	"ash_ghoul": "kül gulyabanileri", "raider": "haydutlar", "wolf": "kurtlar", "boar": "domuzlar"}


## asked: (Op, bag_index, amount, target)
func _init(view: Dictionary, story: Story, bag: Array[Item], asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	UiKit.row_label(self, _greeting(view), UiKit.WARN if view.hostile else UiKit.TEXT)
	if view.hostile:
		return
	StoryRows.show_talk(self, story, view.story, asked)
	UiKit.heading(self, "Bildikleri")
	for news: Dictionary in view.news:
		UiKit.row_label(self, "\"%s\"" % tell(news), UiKit.TEXT if news.sure > 0.6 else UiKit.DIM)
	if view.news.is_empty():
		UiKit.hint(self, "\"Buralar sakin, anlatacak bir şey yok.\"")
	if view.holds_back:
		UiKit.row_label(self, "Bir şey biliyor gibi ama sana anlatmıyor.", UiKit.WARN)
	if not view.need.is_empty():
		_show_need(view.need, bag, asked)
	if view.aid:
		UiKit.button(self, "Yaranı göster", func() -> void: asked.call(Op.FOLK_AID, 0, 0, 0))
	_show_lessons(view.lessons, asked)
	UiKit.heading(self, "Hediye")
	if not view.gift:
		UiKit.hint(self, "Az önce bir iyilik gördü. Daha sonra yine uğra.")
		return
	for i in bag.size():
		if bag[i].is_starter or bag[i].def.value <= 0:
			continue
		var line := UiKit.entry(self)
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


## Zanaatını yalnızca dostuna öğretir (B12 tarif öğrenme).
func _show_lessons(lessons: Dictionary, asked: Callable) -> void:
	if lessons.recipes.is_empty():
		return
	UiKit.heading(self, "Zanaatı")
	if not lessons.open:
		UiKit.hint(self, "Bildiği bir tarif var ama onu yalnızca dostuna öğretir.")
		return
	for id: int in lessons.recipes:
		var recipe := RecipeBook.shared(Balance).by_id(id)
		var line := UiKit.entry(self)
		UiKit.picture(line, UiKit.item_icon(recipe.output))
		UiKit.row_label(line, "%s nasıl yapılır" % recipe.output.name)
		UiKit.button(line, "Öğren (%d)" % recipe.price, asked.bind(Op.LEARN, -1, 0, id))


func _show_need(need: Dictionary, bag: Array[Item], asked: Callable) -> void:
	var def := ItemCatalog.shared(Balance).by_key(need.item)
	var have := 0
	for item in bag:
		have += item.count if item.def == def else 0
	UiKit.heading(self, "Bir isteği var")
	var line := UiKit.entry(self)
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
		About.HERD:
			var kind := FighterDef.KINDS[mini(int(news.detail) >> 2, FighterDef.KINDS.size() - 1)]
			text = HERDS[mini(int(news.detail) & 3, HERDS.size() - 1)] % [news.place, BEASTS.get(kind, "yaratıklar")]
	var age := int(news.age)
	text = ("Bugün " if age == 0 else "Dün " if age == 1 else "%d gün önce " % age) + text + "."
	if news.from:
		text = "%s anlattı: %s" % [str(news.from).capitalize() if news.from == "haberci" else news.from, text]
	return text if float(news.sure) > 0.6 else text + " Ama emin değilim."
