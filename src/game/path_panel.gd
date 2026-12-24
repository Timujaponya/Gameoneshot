class_name PathPanel
extends PanelContainer
## Sınıf, mastery, beceriler ve puanlar (K). İsteği yalnızca bildirir; kuralı sunucu uygular (B8, 9.16).

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)

const Op := GameWorld.Op

## Hesap kodu, parola ve sunucu kodu (V-41); yalnızca istenince görünür.
var account := AccountRows.new()

var _is_account_shown := false
var _path := 0
var _mastery := 0
## Bakılan sınıf; seçilmiş olması gerekmez.
var _viewed := 1
var _growth: Growth
var _explored := 0
var _column := VBoxContainer.new()
var _book: AbilityBook
var _skills: SkillBook


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	_column.add_theme_constant_override("separation", 6)
	_column.custom_minimum_size.x = 640
	add_child(_column)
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


func refresh() -> void:
	if not is_node_ready() or not visible:
		return
	UiKit.clear(_column)
	var level := _growth.general_level(_skills, _explored)
	var into := inverse_lerp(_skills.general_xp_for(level), _skills.general_xp_for(level + 1), _growth.general + _explored)
	var head := UiKit.row(_column)
	UiKit.row_label(head, "Yolun     Genel seviye %d  (%%%d)" % [level, floori(into * 100.0)], UiKit.TITLE)
	if account.code:
		UiKit.button(head, "Hesabı gizle" if _is_account_shown else "Hesabım", func() -> void:
			_is_account_shown = not _is_account_shown
			account.forget()
			refresh())
		if _is_account_shown:
			# İki bölüm birlikte ekrana sığmaz.
			account.show_in(_column, refresh)
			return
	if _path == 0:
		UiKit.label(_column, "Bir sınıf seç. Sonradan şehirde hemen, arazide kısa bir hazırlıkla değiştirebilirsin; hiçbir gelişim kaybolmaz.", UiKit.DIM, 13)
	var tabs := UiKit.row(_column)
	for path: AbilityBook.Path in _book.paths.slice(1):
		var made := UiKit.button(tabs, path.name, _view.bind(path.id))
		made.add_theme_color_override("font_color", UiKit.QUALITY[3] if path.id == _path else (UiKit.TEXT if path.id == _viewed else UiKit.DIM))
	_show_path(_book.path_of(_viewed))
	_show_loadouts()
	_column.add_child(HSeparator.new())
	_show_skills()


func _view(id: int) -> void:
	_viewed = id
	refresh()


func _show_path(path: AbilityBook.Path) -> void:
	var head := UiKit.row(_column)
	UiKit.row_label(head, "%s: %s. Pasif: %s +%%%d" % [path.name, path.nature.to_lower(), Edges.NAMES[path.passive],
			roundi(path.passive_share * 100.0)], UiKit.TITLE)
	UiKit.button(head, "Seçili" if path.id == _path else "Bu sınıfı seç", func() -> void: asked.emit(Op.PATH, -1, 0, path.id), path.id != _path)
	for ability in path.abilities:
		_show_ability(ability)
	for mastery: AbilityBook.Mastery in _book.masteries.slice(1):
		if mastery.path != path.id:
			continue
		var line := UiKit.row(_column)
		UiKit.picture(line, UiKit.ability_icon(mastery.ability))
		var skill := _skill_of(path)
		var text_of := mastery.ability.text
		if mastery.ability.is_lasting() and path.id == _path:
			text_of += " Yoldaş seviyesi %d." % _skills.level_of(_growth.companion)
		UiKit.row_label(line, "%s: %s Pasif: %s +%%%d" % [mastery.name, text_of, Edges.NAMES[mastery.passive],
				roundi(mastery.passive_share * 100.0)], UiKit.TEXT)
		var is_active := mastery.id == _mastery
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
	var line := UiKit.row(_column)
	UiKit.picture(line, UiKit.ability_icon(ability))
	UiKit.row_label(line, "%s (%s, %d sn): %s" % [ability.name, ", ".join(cost), roundi(ability.cooldown * CombatRules.DT), ability.text])


## Kayıtlı dizilimler (9.16).
func _show_loadouts() -> void:
	if _path == 0:
		return
	var catalog := ItemCatalog.shared(Balance)
	for i in Loadout.COUNT:
		var one := _growth.loadouts[i]
		var line := UiKit.row(_column)
		var parts: PackedStringArray = []
		if one.path != 0:
			parts.append(_book.path_of(one.path).name)
			if one.mastery != 0:
				parts.append(_book.mastery_of(one.mastery).name)
			for id: int in [one.weapon, one.spare]:
				if catalog.by_id(id):
					parts.append(catalog.by_id(id).name)
		UiKit.row_label(line, "Dizilim %d: %s" % [i + 1, ", ".join(parts) if one.path != 0 else "boş"], UiKit.TEXT if one.path != 0 else UiKit.DIM)
		UiKit.button(line, "Şimdikini kaydet", func() -> void: asked.emit(Op.SAVE_LOADOUT, -1, 0, i))
		UiKit.button(line, "Uygula", func() -> void: asked.emit(Op.USE_LOADOUT, -1, 0, i), one.path != 0)


func _show_skills() -> void:
	var surpass := _growth.free_surpass(_skills, _explored)
	var craft := _growth.free_craft(_skills, _explored)
	UiKit.label(_column, "Beceriler kullandıkça gelişir     Aşım puanı: %d     Zanaatkârlık puanı: %d" % [surpass, craft], UiKit.TITLE)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	_column.add_child(grid)
	for skill in _skills.all:
		if skill.path != 0 and skill.path != _path and _growth.xp[skill.index] <= 0.0:
			continue
		var level := _growth.level(skill, _skills)
		var cell := UiKit.row(grid)
		cell.custom_minimum_size.x = 204
		var extra := ""
		if _growth.surpass[skill.index] > 0:
			extra = " +%.1f" % (_growth.effective_level(skill, _skills) - level)
		if skill.is_trade and _growth.craft[skill.index] > 0:
			extra += "  (%d puan)" % _growth.craft[skill.index]
		var into := inverse_lerp(_skills.xp_for(level), _skills.xp_for(level + 1), _growth.xp[skill.index]) if level < _skills.cap else 1.0
		UiKit.row_label(cell, "%s %d%s  %%%d" % [skill.name, level, extra, floori(into * 100.0)], UiKit.TEXT if level > 0 else UiKit.DIM)
		if surpass > 0 and level >= _skills.cap:
			UiKit.button(cell, "Aş", func() -> void: asked.emit(Op.SURPASS, -1, 0, skill.index))
		if craft > 0 and skill.is_trade:
			UiKit.button(cell, "+", func() -> void: asked.emit(Op.CRAFT_POINT, -1, 0, skill.index))
	var used: bool = Array(_growth.surpass).max() > 0
	var sworn: bool = Array(_growth.craft).max() > 0
	if used or sworn:
		var line := UiKit.row(_column)
		UiKit.row_label(line, "Ritüel, ruh bağı taşında ya da Inner Domain'de: %d %s ve %d para" % [roundi(Balance.num("offering.count")),
				ItemCatalog.shared(Balance).by_key(Balance.text("offering.item")).name.to_lower(), roundi(Balance.num("offering.money"))], UiKit.DIM)
		UiKit.button(line, "Aşım puanlarını geri al", func() -> void: asked.emit(Op.FREE_SURPASS, -1, 0, 0), used)
		UiKit.button(line, "Ustalık Yemini", func() -> void: asked.emit(Op.OATH, -1, 0, 0), sworn)


func _skill_of(path: AbilityBook.Path) -> SkillBook.Skill:
	return _skills.by_key(path.key)
