class_name StoryRows
extends RefCounted
## Kişisel hikâyenin yazıları (B18): Yankı'nın başındaki konuşma, Yolun ekranındaki günlük ve sakinle konuşmadaki payı.

const Op := GameWorld.Op


## Yankı'nın ekranı. asked: (Op, bag_index, amount, target)
static func show_echo(column: Control, story: Story, tale: Story.Tale, bag: Array[Item], asked: Callable) -> void:
	var step := story.current(tale)
	if tale.last >= 0:
		_last_words(column, story, tale)
	if step == null:
		UiKit.hint(column, "Yankı artık susuyor. Anlattıkları Yolun ekranındaki Hikâye sekmesinde.")
		return
	UiKit.heading(column, story.chapter_name(step.chapter))
	if not story.is_open(step):
		UiKit.row_label(column, step.wait)
	elif step.choice:
		UiKit.row_label(column, story.passage(tale, step))
		for i in step.answers.size():
			UiKit.primary(column, step.answers[i], asked.bind(Op.LIVE_STORY, -1, 0, i))
		UiKit.hint(column, "Seçimin geri alınmaz ama hiçbir ödülü kapatmaz.")
	elif step.kind == "listen":
		UiKit.row_label(column, step.goal)
		UiKit.primary(column, "Dinle", asked.bind(Op.LIVE_STORY, -1, 0, 0))
	elif step.kind == "bring":
		var def := ItemCatalog.shared(Balance).by_key(step.item)
		var have: int = bag.reduce(func(sum: int, item: Item) -> int: return sum + (item.count if item.def == def else 0), 0)
		UiKit.row_label(column, step.goal)
		var line := UiKit.entry(column)
		UiKit.picture(line, UiKit.item_icon(def))
		UiKit.row_label(line, "%d %s (sende %d)" % [step.count, def.name.to_lower(), have])
		UiKit.button(line, "Ver", asked.bind(Op.LIVE_STORY, -1, 0, 0), have >= step.count)
	else:
		UiKit.row_label(column, step.goal)
		UiKit.hint(column, "Bu iş dışarıda. Acelesi yok, Yankı bekler.")


## Az önce yaşanan, Yankı'nın başında olduysa sözüyle birlikte.
static func _last_words(column: Control, story: Story, tale: Story.Tale) -> void:
	var last := story.steps[tale.last]
	if last.kind in ["listen", "bring"]:
		UiKit.row_label(column, _told(story, tale, last))


static func _told(story: Story, tale: Story.Tale, step: Story.Step) -> String:
	var text := story.passage(tale, step)
	if step.choice and tale.choices.has(step.choice):
		text += "\nCevabın: %s." % step.answers[clampi(tale.choices[step.choice], 0, step.answers.size() - 1)]
	return text


## Günlük. way: sıradaki işin yerine giden kaba yön; boşsa yazılmaz.
static func show_journal(column: Control, story: Story, tale: Story.Tale, way: String) -> void:
	var step := story.current(tale)
	UiKit.hint(column, "Yalnızca sana ait bir hikâye. Süresi yok, sırasını kaçırmazsın.")
	if step:
		UiKit.heading(column, "Sırada: %s" % step.name)
		UiKit.row_label(column, step.goal if story.is_open(step) else step.wait)
		if way:
			UiKit.hint(column, way.left(1).to_upper() + way.substr(1))
	var lived := story.lived(tale)
	var chapters: Array[int] = []
	for one in lived:
		if not chapters.has(one.chapter):
			chapters.push_front(one.chapter)
	for chapter in chapters:
		UiKit.heading(column, story.chapter_name(chapter))
		for one in lived:
			if one.chapter == chapter:
				UiKit.row_label(column, one.name + UiKit.DETAIL + _told(story, tale, one).replace("\n", UiKit.DETAIL))


## Sakinle konuşmada: sorulacak şey ya da az önce aldığın cevap. view: Story.talk_view.
static func show_talk(column: Control, story: Story, view: Dictionary, asked: Callable) -> void:
	if int(view.said) >= 0:
		UiKit.heading(column, "Yankı'nın izi")
		UiKit.row_label(column, story.steps[int(view.said)].text)
	if int(view.ask) >= 0:
		UiKit.heading(column, "Yankı'nın izi")
		UiKit.primary(column, story.steps[int(view.ask)].ask, asked.bind(Op.LIVE_STORY, -1, 0, 0))


## Hikâyenin kapalı mekânına inen ağız. view: Dungeons.view.
static func show_descent(column: Control, story: Story, tale: Story.Tale, view: Dictionary, asked: Callable) -> void:
	if view.mine or (view.may and not view.full):
		UiKit.row_label(column, story.current(tale).goal if view.may else "Yanındaki seni çağırıyor.")
		UiKit.primary(column, "İçeri gir", asked.bind(Op.ENTER_DUNGEON, -1, 0, 0))
		UiKit.hint(column, "İçerisi yalnızca senin: en çok %d kişi, sen ve yanındaki grup üyesi. Ölüm ve kayıp kuralları dışarıdaki gibidir; yaratıklardan ganimet ve deneyim çıkmaz."
				% int(Balance.num("story.hall_people")))
	elif view.may:
		UiKit.row_label(column, "Aşağıda başkaları var. Biraz sonra yeniden dene.", UiKit.WARN)
	else:
		UiKit.row_label(column, "Aşağısı karanlık ve sessiz. Hikâyen seni daha buraya getirmedi, ya da buradaki işin bitti.")


## Anı Duvarı (V-117). view: Domains.memories.
static func show_wall(column: Control, story: Story, layout: RegionLayout, view: Dictionary) -> void:
	var path := AbilityBook.shared(Balance).path_of(int(view.path))
	UiKit.row_label(column, "%s%s, genel seviye %d" % [People.name_of(int(view.owner)), ", " + path.name if path else "", int(view.level)]).theme_type_variation = &"Strong"
	UiKit.heading(column, "Dünyada ilk araştırdıkları")
	for row: Array in view.firsts:
		var together := " (%d kişi birlikte)" % int(row[2]) if int(row[2]) > 1 else ""
		UiKit.row_label(column, "%s%s%d. gün%s" % [layout.places[int(row[0])].name, UiKit.DETAIL, int(row[1]) + 1, together])
	if view.firsts.is_empty():
		UiKit.hint(column, "Henüz yok. Kimsenin araştırmadığı bir yeri ilk araştıran, adını buraya yazdırır.")
	UiKit.heading(column, "Yankı'nın anlattıkları")
	for i in int(view.chapters):
		UiKit.row_label(column, story.chapter_name(i))
	for step in story.steps:
		# Son bölümü bitirenin seçimi duvarda da durur.
		if step.choice == "light" and int(view.chapters) == story.chapter_count():
			UiKit.hint(column, step.answers[int(view.choices.get(step.choice, 0))])
	if int(view.chapters) == 0:
		UiKit.hint(column, "Bu duvarda daha hiçbir bölüm yazılı değil.")
