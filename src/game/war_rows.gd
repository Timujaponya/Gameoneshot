class_name WarRows
extends VBoxContainer
## Kâtipteki savaş ve ittifak sayfası (12.1–12.4): yerel yasa, tanınan savaşlar, loncanın önergeleri. Society.view_war'ı çizer.

const Op := GameWorld.Op
const Motion := Guilds.Motion

var ask: Callable
var drafts: Dictionary

var _view: Dictionary
var _may_move := false


func _init(view: Dictionary, old_drafts: Dictionary, asked: Callable) -> void:
	_view = view
	drafts = old_drafts
	ask = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	if not _view.has("authority"):
		UiKit.row_label(self, "Bu yerleşim savaş tanıyan bir otoriteye bağlı değil.", UiKit.DIM)
		return
	_may_move = _view.has("name") and int(_view.rank) >= Guilds.Charter.from_code(int(_view.charter)).move
	show_law(self, _view.authority)
	UiKit.label(self, "Tanınan savaşlar", UiKit.TITLE)
	for war: Dictionary in _view.wars:
		_show_war(war)
	if _view.wars.is_empty():
		UiKit.row_label(self, "Yok.", UiKit.DIM)
	if not _view.has("name"):
		UiKit.row_label(self, "Savaş ve ittifak istemek için loncan olmalı.", UiKit.DIM)
		return
	UiKit.label(self, "İttifaklar", UiKit.TITLE)
	for pact: Dictionary in _view.pacts:
		_show_pact(pact)
	if _view.pacts.is_empty():
		UiKit.row_label(self, "Yok.", UiKit.DIM)
	if _may_move:
		_show_form()


## Otoritenin yasası tek paragrafta; muhafız masası da bunu yazar.
static func show_law(parent: Node, law: Dictionary) -> void:
	UiKit.label(parent, law.name, UiKit.TITLE)
	var who := "loncaların üyeleri"
	if law.allies:
		who += ", katılan müttefikler"
	if law.mercenaries:
		who += ", sözleşmeli askerler"
	var crimes := ", ".join(law.excuses.map(func(one: float) -> String: return GuardRows.CRIMES[int(one)]))
	UiKit.row_label(parent, "Tanıdığı savaşta %s birbirine karşı şunlardan suçlanmaz: %s.%s%s Tanıması başka otoriteyi bağlamaz." % [who, crimes,
			" Yerleşimin içinde savaş tanımaz." if law.peace else "", " Savaşı ancak iki taraf da isterse tanır." if law.consent else ""], UiKit.DIM)


static func war_text(war: Dictionary) -> String:
	var sides: PackedStringArray = []
	for i in 2:
		var friends: Array = war.allies[i]
		sides.append(war.names[i] + (" (ve %s)" % ", ".join(friends) if friends else ""))
	var text := " – ".join(sides)
	if war.asked:
		return text + "\n    karşı tarafın da istemesi bekleniyor"
	if int(war.starts) > 0:
		return text + "\n    %d dakika sonra başlıyor" % ceili(war.starts / 60.0)
	return text + "\n    sürüyor, en çok %s daha tanınır" % GuardRows._span(int(war.left))


func _show_war(war: Dictionary) -> void:
	var line := UiKit.row(self)
	UiKit.row_label(line, war_text(war), UiKit.TEXT if int(war.side) == Diplomacy.NOBODY else UiKit.WARN)
	if not _may_move:
		return
	if war.may_join:
		UiKit.button(line, "Müttefikinin yanında katıl", func() -> void: _move(Motion.JOIN_WAR, int(war.id)))
	elif war.asked and int(war.side) == Diplomacy.DEFENDER:
		UiKit.button(line, "Kabul et", func() -> void: _move(Motion.WAR, 0, war.names[0]))
		UiKit.button(line, "Reddet", func() -> void: _move(Motion.PEACE, int(war.id)))
	elif war.main:
		var is_offered: bool = war.peace[1 - int(war.side)]
		if war.peace[int(war.side)]:
			UiKit.label(line, "barış istedin", UiKit.DIM)
		else:
			UiKit.button(line, "Geri çek" if war.asked else "Barışı kabul et" if is_offered else "Barış iste", func() -> void:
				_move(Motion.PEACE, int(war.id)))
	elif int(war.side) != Diplomacy.NOBODY:
		UiKit.button(line, "Savaştan çekil", func() -> void: _move(Motion.PEACE, int(war.id)))


func _show_pact(pact: Dictionary) -> void:
	var line := UiKit.row(self)
	var state := "müttefik" if pact.signed else "yanıtını bekliyorsun" if pact.asked else "ittifak öneriyor"
	var past := ", şimdiye dek %d ittifak bozdu" % int(pact.broken) if int(pact.broken) > 0 else ""
	UiKit.row_label(line, "%s (%s%s)" % [pact.name, state, past])
	if not _may_move:
		return
	if not pact.signed and not pact.asked:
		UiKit.button(line, "İmzala", func() -> void: _move(Motion.ALLY, 0, pact.name))
	UiKit.button(line, "Boz" if pact.signed else "Vazgeç" if pact.asked else "Reddet", func() -> void: _move(Motion.UNALLY, 0, pact.name))


func _show_form() -> void:
	UiKit.label(self, "Önerge ver", UiKit.TITLE)
	UiKit.row_label(self, "Savaş harcı %d para, kasadan çıkar. Tanınmadan da savaşabilirsin, ama gören muhafız suç sayar. Başka loncanın adını kendin öğrenmelisin."
			% int(_view.authority.fee), UiKit.DIM)
	var line := UiKit.row(self)
	var name := LineEdit.new()
	name.placeholder_text = "Karşı loncanın adı"
	name.max_length = int(Balance.num("guild.name_length"))
	name.text = drafts.get("foe", "")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.add_theme_font_size_override("font_size", 13)
	name.text_changed.connect(func(now: String) -> void: drafts["foe"] = now)
	line.add_child(name)
	UiKit.button(line, "Savaş iste", func() -> void: _move(Motion.WAR, 0, name.text))
	UiKit.button(line, "İttifak öner", func() -> void: _move(Motion.ALLY, 0, name.text))


func _move(motion: Motion, value: int, name: String = "") -> void:
	ask.call(Op.MOTION, value, motion, name)
