class_name PathPanel
extends GameWindow
## Sınıf, mastery, beceriler, dizilimler ve hesap (K), her biri kendi sekmesinde. İsteği yalnızca bildirir; kuralı
## sunucu uygular (B8, 9.16).

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)

const Op := GameWorld.Op
enum Tab { CLASS, SKILLS, LOADOUTS, STORY, PROFILE, ACCOUNT }
const TABS: Array[String] = ["Sınıf ve mastery", "Beceriler", "Dizilimler", "Hikâye", "Profil", "Hesabım"]

## Hesap kodu, parola ve sunucu kodu (V-41); yalnızca kendi sekmesinde görünür.
var account := AccountRows.new()
## Sunucudan son gelen profil (Profiles.view); sekme açılınca istenir.
var profile: Dictionary = {}
## Kişisel hikâye ve sıradaki işin yönü.
var story: Story
var tale := Story.Tale.new()
var way := ""

var _tab := Tab.CLASS
var _path := 0
var _mastery := 0
## Bakılan sınıf; seçilmiş olması gerekmez.
var _viewed := 1
var _growth: Growth
var _explored := 0
var _head := VBoxContainer.new()
var _column: VBoxContainer
var _book: AbilityBook
var _skills: SkillBook


func _ready() -> void:
	build("Yolun", Place.MIDDLE, Vector2(780, 580))
	body.add_child(_head)
	_column = scroll_body()
	_book = AbilityBook.shared(Balance)
	_skills = SkillBook.shared(Balance)
	_growth = Growth.new(_skills)


func show_growth(growth: Growth, explored: int, s: FighterState) -> void:
	if s.path != _path and s.path != 0:
		_viewed = s.path
	_path = s.path
	_mastery = s.mastery
	_growth = growth
	_explored = explored
	refresh()


func open_tab(tab: Tab) -> void:
	_tab = tab
	account.forget()
	if tab == Tab.PROFILE:
		asked.emit(Op.PROFILE, -1, 0, 0)
	refresh()


func refresh() -> void:
	if not is_node_ready() or not visible:
		return
	UiKit.clear(_head)
	UiKit.clear(_column)
	var level := _growth.general_level(_skills, _explored)
	set_note("Genel seviye %d  ·  sonrakine %%%d" % [level, _share(_growth.general + _explored, _skills.general_xp_for(level), _skills.general_xp_for(level + 1))])
	var names := TABS.duplicate()
	if account.code.is_empty():
		names.pop_back()
	UiKit.tabs(_head, names, _tab, func(tab: int) -> void: open_tab.call_deferred(tab))
	match _tab:
		Tab.CLASS:
			_show_classes()
		Tab.SKILLS:
			_show_skills()
		Tab.LOADOUTS:
			_show_loadouts()
		Tab.STORY:
			if story:
				StoryRows.show_journal(_column, story, tale, way)
		Tab.PROFILE:
			ProfileRows.show_in(_column, profile, func(kind: int, number: int) -> void: asked.emit(Op.WEAR_COSMETIC, -1, number, kind))
		Tab.ACCOUNT:
			account.show_in(_column, refresh)


## İki eşik arasında yüzde kaç yol alındığı.
static func _share(xp: float, from: float, to: float) -> int:
	return clampi(floori(inverse_lerp(from, to, xp) * 100.0), 0, 100)


func _view(id: int) -> void:
	_viewed = id
	refresh()


func _show_classes() -> void:
	if _path == 0:
		UiKit.hint(_column, "Bir sınıf seç. Sonradan şehirde hemen, arazide kısa bir hazırlıkla değiştirebilirsin; hiçbir gelişim kaybolmaz.")
	var line := UiKit.flow(_column)
	for path: AbilityBook.Path in _book.paths.slice(1):
		var made := UiKit.button(line, path.name, _view.bind(path.id))
		made.toggle_mode = true
		made.set_pressed_no_signal(path.id == _viewed)
		if path.id == _path:
			made.add_theme_color_override("font_color", UiKit.QUALITY[3])
			made.tooltip_text = "Seçili sınıfın"
	_show_path(_book.path_of(_viewed))


func _show_path(path: AbilityBook.Path) -> void:
	var head := UiKit.entry(_column, path.id == _path)
	UiKit.row_label(head, "%s\n    %s. Pasif: %s +%%%d" % [path.name, path.nature.left(1).to_upper() + path.nature.substr(1).to_lower(), Edges.NAMES[path.passive],
			roundi(path.passive_share * 100.0)]).theme_type_variation = &"Strong"
	if path.id == _path:
		UiKit.label(head, "Sınıfın", UiKit.TITLE)
	else:
		UiKit.primary(head, "Bu sınıfı seç", func() -> void: asked.emit(Op.PATH, -1, 0, path.id))
	UiKit.heading(_column, "Yetenekleri")
	for ability in path.abilities:
		_show_ability(ability)
	UiKit.heading(_column, "Mastery: birini etkin tutarsın")
	for mastery: AbilityBook.Mastery in _book.masteries.slice(1):
		if mastery.path != path.id:
			continue
		var is_active := mastery.id == _mastery
		var line := UiKit.entry(_column, is_active)
		UiKit.picture(line, UiKit.ability_icon(mastery.ability))
		var skill := _skill_of(path)
		var text_of := mastery.ability.text
		if mastery.ability.is_lasting() and path.id == _path:
			text_of += " Yoldaş seviyesi %d." % _skills.level_of(_growth.companion)
		UiKit.row_label(line, "%s\n    %s Pasif: %s +%%%d" % [mastery.name, text_of, Edges.NAMES[mastery.passive], roundi(mastery.passive_share * 100.0)])
		var is_open := path.id == _path and _growth.level(skill, _skills) >= _skills.mastery_from
		var text := "Bırak" if is_active else ("Etkinleştir" if is_open else "%s %d gerekir" % [path.name, _skills.mastery_from])
		UiKit.button(line, text, func() -> void: asked.emit(Op.MASTERY, -1, 0, 0 if is_active else mastery.id), is_active or is_open)


func _show_ability(ability: AbilityDef) -> void:
	var cost: PackedStringArray = []
	if ability.essence > 0.0:
		cost.append("%d öz" % roundi(ability.essence))
	if ability.stamina > 0.0:
		cost.append("%d soluk" % roundi(ability.stamina))
	if ability.blood > 0.0:
		cost.append("%d can" % roundi(ability.blood))
	cost.append("%d sn" % roundi(ability.cooldown * CombatRules.DT))
	var line := UiKit.entry(_column)
	UiKit.picture(line, UiKit.ability_icon(ability))
	UiKit.row_label(line, "%s\n    %s" % [ability.name, ability.text])
	UiKit.label(line, " · ".join(cost), UiKit.DIM)


## Kayıtlı dizilimler (9.16).
func _show_loadouts() -> void:
	if _path == 0:
		UiKit.hint(_column, "Önce bir sınıf seç.")
		return
	UiKit.hint(_column, "Dizilim sınıfını, mastery'ni ve iki silahını birlikte hatırlar.")
	var catalog := ItemCatalog.shared(Balance)
	for i in Loadout.COUNT:
		var one := _growth.loadouts[i]
		var line := UiKit.entry(_column)
		var parts: PackedStringArray = []
		if one.path != 0:
			parts.append(_book.path_of(one.path).name)
			if one.mastery != 0:
				parts.append(_book.mastery_of(one.mastery).name)
			for id: int in [one.weapon, one.spare]:
				if catalog.by_id(id):
					parts.append(catalog.by_id(id).name)
		UiKit.row_label(line, "Dizilim %d\n    %s" % [i + 1, ", ".join(parts) if one.path != 0 else "boş"], UiKit.TEXT if one.path != 0 else UiKit.DIM)
		UiKit.button(line, "Şimdikini kaydet", func() -> void: asked.emit(Op.SAVE_LOADOUT, -1, 0, i))
		UiKit.button(line, "Uygula", func() -> void: asked.emit(Op.USE_LOADOUT, -1, 0, i), one.path != 0)


func _show_skills() -> void:
	var surpass := _growth.free_surpass(_skills, _explored)
	var craft := _growth.free_craft(_skills, _explored)
	UiKit.hint(_column, "Beceriler kullandıkça gelişir. Boştaki aşım puanı: %d, zanaatkârlık puanı: %d." % [surpass, craft])
	var shown := _skills.all.filter(func(skill: SkillBook.Skill) -> bool:
		return skill.path == 0 or skill.path == _path or _growth.xp[skill.index] > 0.0)
	_list_skills("Dövüş ve beden", shown.filter(func(skill: SkillBook.Skill) -> bool: return skill.path == 0 and not skill.is_trade), surpass, craft)
	_list_skills("Zanaat", shown.filter(func(skill: SkillBook.Skill) -> bool: return skill.is_trade), surpass, craft)
	_list_skills("Sınıflar", shown.filter(func(skill: SkillBook.Skill) -> bool: return skill.path != 0), surpass, craft)
	var used: bool = Array(_growth.surpass).max() > 0
	var sworn: bool = Array(_growth.craft).max() > 0
	if used or sworn:
		UiKit.heading(_column, "Puanlarını geri al")
		UiKit.hint(_column, "Ruh bağı taşında ya da Inner Domain'de ritüelle: %d %s ve %d para." % [roundi(Balance.num("offering.count")),
				ItemCatalog.shared(Balance).by_key(Balance.text("offering.item")).name.to_lower(), roundi(Balance.num("offering.money"))])
		var line := UiKit.row(_column)
		UiKit.button(line, "Aşım puanlarını geri al", func() -> void: asked.emit(Op.FREE_SURPASS, -1, 0, 0), used)
		UiKit.button(line, "Ustalık Yemini", func() -> void: asked.emit(Op.OATH, -1, 0, 0), sworn)


func _list_skills(title: String, skills: Array, surpass: int, craft: int) -> void:
	if skills.is_empty():
		return
	UiKit.heading(_column, title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_column.add_child(grid)
	for skill: SkillBook.Skill in skills:
		_show_skill(grid, skill, surpass, craft)


func _show_skill(grid: Node, skill: SkillBook.Skill, surpass: int, craft: int) -> void:
	var level := _growth.level(skill, _skills)
	var line := UiKit.entry(grid)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(column)
	var head := UiKit.row(column)
	UiKit.row_label(head, skill.name, UiKit.TEXT if level > 0 else UiKit.DIM)
	var extra := ""
	if _growth.surpass[skill.index] > 0:
		extra = " +%.1f" % (_growth.effective_level(skill, _skills) - level)
	if skill.is_trade and _growth.craft[skill.index] > 0:
		extra += "  (%d puan)" % _growth.craft[skill.index]
	UiKit.label(head, "%d%s" % [level, extra], UiKit.TITLE if level > 0 else UiKit.DIM)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 3
	bar.value = 100 if level >= _skills.cap else _share(_growth.xp[skill.index], _skills.xp_for(level), _skills.xp_for(level + 1))
	bar.tooltip_text = "Sonraki seviyeye %%%d" % roundi(bar.value) if level < _skills.cap else "En üst seviye"
	column.add_child(bar)
	if surpass > 0 and level >= _skills.cap:
		UiKit.button(line, "Aş", func() -> void: asked.emit(Op.SURPASS, -1, 0, skill.index))
	if craft > 0 and skill.is_trade:
		UiKit.button(line, "+", func() -> void: asked.emit(Op.CRAFT_POINT, -1, 0, skill.index))


func _skill_of(path: AbilityBook.Path) -> SkillBook.Skill:
	return _skills.by_key(path.key)
