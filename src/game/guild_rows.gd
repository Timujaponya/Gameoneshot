class_name GuildRows
extends VBoxContainer
## Lonca kâtibinin içi (B15 Yönetim): kuruluş, üyeler, tüzük, kasa ve oylama. GuildHall.view'ı çizer.

const Op := GameWorld.Op
const Motion := Guilds.Motion
const TABS: Array[String] = ["Lonca", "Savaş ve ittifak", "Sözleşmeler", "İşçiler"]
const RANKS: Array[String] = ["üye", "konsey", "lider"]
const STYLES: Array[String] = ["Lider karar verir", "Konsey çoğunluğu", "Üye çoğunluğu", "Karma: parada ve kişilerde lider, düzende üyeler"]

var ask: Callable
var drafts: Dictionary = {}

var _view: Dictionary
var _money := 0


func _init(view: Dictionary, old_drafts: Dictionary, asked: Callable, money: int = 0) -> void:
	_view = view
	drafts = old_drafts
	ask = asked
	_money = money
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_show_page()


func _show_page() -> void:
	UiKit.clear(self)
	var page: int = drafts.get("page", 0)
	UiKit.tabs(self, TABS, page, func(i: int) -> void:
		drafts["page"] = i
		_show_page.call_deferred())
	match page:
		1:
			add_child(WarRows.new(_view, drafts, ask))
			return
		2:
			add_child(ContractRows.new(_view, drafts, ask))
			return
		3:
			add_child(WorkerRows.hiring(_view.workers, _money, ask))
			return
	if _view.has("name"):
		_show_guild()
	else:
		_show_founding()
	_show_crew()


## Maaşlı askerler (B15): kasadan tutulur, komutanı yanındayken nöbet ya da yürüyüş emri verir.
func _show_soldiers() -> void:
	var soldiers: Dictionary = _view.get("soldiers", {})
	if soldiers.is_empty():
		return
	UiKit.heading(self, "Askerler")
	UiKit.hint(self, "Peşinden gelir; yanındayken [interact] ile nöbete bırakır ya da geri alırsın. Sancağın yanında oyuncu gibi sayılır. Her oyun günü %d para alır." % int(soldiers.wage))
	for row: Dictionary in soldiers.rows:
		var line := UiKit.entry(self)
		UiKit.row_label(line, "%s, %s\n    komutan %s" % ["Yürüyor" if row.following else "Nöbette", row.place, People.name_of(int(row.by))])
		if soldiers.may:
			UiKit.button(line, "İşten çıkar", func() -> void: ask.call(Op.DISMISS_SOLDIER, 0, int(row.id), ""))
	if not soldiers.may:
		return
	var line := UiKit.row(self)
	if int(soldiers.rows.size()) < int(soldiers.most):
		UiKit.button(line, "Asker tut (%d para)" % int(soldiers.price), func() -> void: ask.call(Op.HIRE_SOLDIER, 0, 0, ""))
	if soldiers.rows.any(func(row: Dictionary) -> bool: return int(row.by) != int(_view.me)):
		UiKit.button(line, "Komutayı al", func() -> void: ask.call(Op.LEAD_SOLDIERS, 0, 0, ""))


## Kuşatma mürettebatı loncasız da tutulur (9.60).
func _show_crew() -> void:
	var crew: Dictionary = _view.get("crew", {})
	if crew.is_empty():
		return
	UiKit.heading(self, "Kuşatma mürettebatı")
	UiKit.hint(self, "Peşinden gelir. Bir kuşatma aracının başındayken [attack_heavy] ile yerini ona bırakırsın; son ayarınla atmayı ya da itmeyi sürdürür. Dövüşmez, ölebilir.")
	var line := UiKit.entry(self)
	UiKit.row_label(line, "%d para, %d dakika. Yanında %d / %d" % [int(crew.price), int(crew.minutes), int(crew.mine), int(crew.most)])
	if int(crew.mine) < int(crew.most):
		UiKit.button(line, "Tut", func() -> void: ask.call(Op.HIRE_CREW, 0, 0, ""))


func _show_founding() -> void:
	for one: Dictionary in _view.get("invites", []):
		var line := UiKit.entry(self)
		UiKit.row_label(line, "%s seni çağırdı" % one.name)
		UiKit.button(line, "Katıl", func() -> void: ask.call(Op.JOIN_GUILD, 0, int(one.id), ""))
	UiKit.heading(self, "Lonca kur")
	UiKit.hint(self, "Kuruluş %d para. Loncanın adını ve üyelerini yalnızca kendi üyeleri görür. Yapı kurmak için lonca gerekir."
			% int(_view.get("fee", 0)))
	var line := UiKit.row(self)
	var name := LineEdit.new()
	name.placeholder_text = "Loncanın adı"
	name.max_length = int(Balance.num("guild.name_length"))
	name.text = drafts.get("guild", "")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_changed.connect(func(now: String) -> void: drafts["guild"] = now)
	line.add_child(name)
	UiKit.primary(line, "Kur", func() -> void: ask.call(Op.FOUND_GUILD, 0, 0, name.text))


func _show_guild() -> void:
	var rank := int(_view.rank)
	var charter := Guilds.Charter.from_code(int(_view.charter))
	UiKit.heading(self, _view.name)
	_show_motions()
	var may_move := rank >= charter.move
	UiKit.heading(self, "Kasa: %d para" % int(_view.purse))
	var line := UiKit.row(self)
	var money := _number(line, "give", int(Balance.num("board.max_reward")), 50)
	UiKit.button(line, "Kasaya koy", func() -> void: ask.call(Op.GIVE_TO_GUILD, int(money.value), 0, ""))
	if may_move:
		var who := _choice(line, "paid", _view.members.map(func(row: Array) -> String: return People.name_of(int(row[0]))))
		UiKit.button(line, "Ona ödemeyi öner", func() -> void:
			_move(Motion.SPEND, int(_view.members[who.selected][0]), int(money.value)))
	_show_members(may_move, rank >= charter.invite)
	_show_charter(charter, may_move)
	UiKit.heading(self, "Yapılar")
	for row: Array in _view.places:
		UiKit.row_label(self, "%s, %d parça, bakımı %.1f gün yeter" % [row[0], int(row[1]), row[2]], UiKit.WARN if row[2] < 1.0 else UiKit.TEXT)
	if _view.places.is_empty():
		UiKit.hint(self, "Yok. Yerleşimlerden uzakta [toggle_build] tuşuyla inşa edilir.")
	_show_soldiers()
	# Geri alınmaz iş, üstteki düğmelerden ayrı durur.
	UiKit.heading(self, "Üyelik")
	UiKit.button(self, "Loncadan ayrıl", func() -> void: ask.call(Op.LEAVE_GUILD, 0, 0, ""))


func _show_motions() -> void:
	for one: Dictionary in _view.motions:
		var line := UiKit.entry(self)
		UiKit.row_label(line, "Oylama: %s\n    öneren %s, %d evet, %d hayır" % [_motion_text(one), People.name_of(int(one.by)), int(one.yes), int(one.no)], UiKit.WARN)
		UiKit.button(line, "Evet", func() -> void: ask.call(Op.VOTE, 1, int(one.id), ""))
		UiKit.button(line, "Hayır", func() -> void: ask.call(Op.VOTE, 0, int(one.id), ""))


func _show_members(may_move: bool, may_call: bool) -> void:
	UiKit.heading(self, "Üyeler")
	for row: Array in _view.members:
		var number := int(row[0])
		var rank := int(row[1])
		var facts: PackedStringArray = [RANKS[rank]]
		if number == int(_view.acting) and rank != Guilds.Rank.LEADER:
			facts.append("lider yokken vekil")
		if number == int(_view.heir):
			facts.append("halef")
		if number == int(_view.me):
			facts.append("sen")
		var line := UiKit.entry(self)
		UiKit.row_label(line, "%s\n    %s" % [People.name_of(number), ", ".join(facts)])
		if not may_move or rank == Guilds.Rank.LEADER:
			continue
		line = UiKit.row(self)
		line.alignment = BoxContainer.ALIGNMENT_END
		UiKit.button(line, "Konseye al" if rank == Guilds.Rank.MEMBER else "Konseyden çıkar", func() -> void:
			_move(Motion.RANK, number, 1 - rank))
		UiKit.button(line, "Halef", func() -> void: _move(Motion.HEIR, number, 0))
		UiKit.button(line, "Lider yap", func() -> void: _move(Motion.RANK, number, Guilds.Rank.LEADER))
		UiKit.button(line, "Çıkar", func() -> void: _move(Motion.EXPEL, number, 0))
	if may_call:
		var line := UiKit.row(self)
		var called := People.box(line, drafts, "called")
		UiKit.button(line, "Çağır", func() -> void:
			var number := People.picked(called, drafts, "called")
			if number != 0:
				ask.call(Op.CALL_TO_GUILD, 0, number, ""))


func _show_charter(charter: Guilds.Charter, may_move: bool) -> void:
	UiKit.heading(self, "Tüzük")
	UiKit.hint(self, "%s. Çağırabilen: %s, inşa edebilen: %s, önerge verebilen: %s. Lider %d saat görünmezse yerine halefi karar verir." % [
			STYLES[charter.style], RANKS[charter.invite], RANKS[charter.build], RANKS[charter.move], charter.absence])
	if not may_move:
		return
	var line := UiKit.row(self)
	var style := _choice(line, "style", STYLES, charter.style)
	line = UiKit.row(self)
	UiKit.label(line, "Çağrı", UiKit.DIM)
	var invite := _choice(line, "invite", RANKS, charter.invite)
	UiKit.label(line, "İnşa", UiKit.DIM)
	var build := _choice(line, "build", RANKS, charter.build)
	UiKit.label(line, "Önerge", UiKit.DIM)
	var move := _choice(line, "move", RANKS, charter.move)
	UiKit.label(line, "Saat", UiKit.DIM)
	var absence := _number(line, "absence", 720, charter.absence)
	UiKit.primary(self, "Bu tüzüğü öner", func() -> void:
		var one := Guilds.Charter.new()
		one.style = style.selected as Guilds.Style
		one.invite = invite.selected as Guilds.Rank
		one.build = build.selected as Guilds.Rank
		one.move = move.selected as Guilds.Rank
		one.absence = int(absence.value)
		_move(Motion.CHARTER, 0, one.to_code()))


func _move(motion: Motion, who: int, value: int) -> void:
	ask.call(Op.MOTION, value, motion | who << 4, "")


static func _motion_text(one: Dictionary) -> String:
	var who := People.name_of(int(one.who))
	match int(one.motion):
		Motion.SPEND:
			return "kasadan %s için %d para" % [who, int(one.value)]
		Motion.EXPEL:
			return "%s loncadan çıkarılsın" % who
		Motion.RANK:
			return "%s %s olsun" % [who, RANKS[int(one.value)]]
		Motion.HEIR:
			return "%s halef olsun" % who
		Motion.WAR:
			return "%s ile savaş tanınsın" % one.about
		Motion.PEACE:
			return "%s savaşından çekilelim" % one.about
		Motion.JOIN_WAR:
			return "%s savaşına katılalım" % one.about
		Motion.ALLY:
			return "%s ile ittifak" % one.about
		Motion.UNALLY:
			return "%s ile ittifak bitsin" % one.about
	var charter := Guilds.Charter.from_code(int(one.value))
	return "yeni tüzük: %s; çağrı %s, inşa %s, önerge %s, %d saat" % [STYLES[charter.style], RANKS[charter.invite], RANKS[charter.build],
			RANKS[charter.move], charter.absence]


func _choice(line: Control, key: String, labels: Array, value: int = 0) -> OptionButton:
	var made := UiKit.choice(line, labels, drafts.get(key, value))
	made.item_selected.connect(func(index: int) -> void: drafts[key] = index)
	return made


func _number(line: Control, key: String, highest: int, value: int) -> SpinBox:
	var made := UiKit.number_box(line, highest, drafts.get(key, value))
	made.min_value = 1
	made.value_changed.connect(func(now: float) -> void: drafts[key] = int(now))
	return made
