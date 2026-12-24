class_name SkillBar
extends Control
## Alt ortadaki yetenek yuvaları (B19): kısayol, ad, bekleme ve neyin yetmediği.

const SIZE := Vector2(78, 80)
const GAP := 4.0
const ICON := 40.0
const ACTIONS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"skill_5"]
const EMPTY: Array[String] = ["sınıf", "sınıf", "mastery", "silah", ""]

var _state: FighterState
var _def: FighterDef
var _book: AbilityBook


func _init() -> void:
	custom_minimum_size = Vector2(SIZE.x * AbilityBook.SLOTS + GAP * (AbilityBook.SLOTS - 1), SIZE.y)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_fighter(s: FighterState, def: FighterDef, book: AbilityBook) -> void:
	_state = s
	_def = def
	_book = book
	queue_redraw()


func _draw() -> void:
	if _state:
		for slot in AbilityBook.SLOTS:
			_draw_slot(slot, Rect2(Vector2(slot * (SIZE.x + GAP), 0), SIZE))


func _draw_slot(slot: int, box: Rect2) -> void:
	var font := get_theme_default_font()
	var ability := _book.in_slot(_state, _def, slot)
	var wait := _state.cooldowns[slot]
	var has_essence := ability == null or _state.essence >= ability.essence
	var is_ready := ability != null and wait == 0 and has_essence and _state.stamina >= ability.stamina
	draw_rect(box, Color(UiKit.INK, 0.86))
	if ability:
		var icon := UiKit.ability_icon(ability)
		if icon:
			draw_texture_rect(icon, Rect2(box.position + Vector2((SIZE.x - ICON) * 0.5, 17), Vector2(ICON, ICON)), false,
					Color.WHITE if is_ready else Color(0.5, 0.5, 0.5, 0.65))
		if wait > 0:
			var part := float(wait) / ability.cooldown
			draw_rect(Rect2(box.position + Vector2(0, SIZE.y * (1.0 - part)), Vector2(SIZE.x, SIZE.y * part)), Color(UiKit.FRAME, 0.4))
			var left := "%d" % ceili(wait * CombatRules.DT)
			draw_string_outline(font, box.position + Vector2(0, 46), left, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 26, 6, Color(0, 0, 0, 0.8))
			draw_string(font, box.position + Vector2(0, 46), left, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 26, UiKit.TEXT)
		var cost := "%d öz" % roundi(ability.essence) if ability.essence > 0.0 else "%d soluk" % roundi(ability.stamina)
		draw_string(font, box.position + Vector2(22, 14), cost, HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 27, 12,
				UiKit.DIM if has_essence and _state.stamina >= ability.stamina else UiKit.WARN)
	var shortcut := Keybinds.key(ACTIONS[slot])
	draw_string(font, box.position + Vector2(5, 15), shortcut, HORIZONTAL_ALIGNMENT_LEFT, 40, 15 if shortcut.length() < 3 else 11,
			UiKit.TITLE if ability else UiKit.DIM)
	var title := ability.name if ability else EMPTY[slot]
	var title_size := 13
	while title_size > 10 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > SIZE.x - 6:
		title_size -= 1
	draw_string(font, box.position + Vector2(3, SIZE.y - 8), title, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 6, title_size,
			UiKit.TEXT if is_ready else UiKit.DIM)
	draw_rect(box, UiKit.IRON, false, 1.0)
	if ability:
		# Üst çizgi yeteneğin türünün rengidir (büyünün dünyadaki rengi).
		var color := MagicViews.color_of(ability)
		draw_rect(Rect2(box.position, Vector2(SIZE.x, 2)), color if is_ready else color.darkened(0.6))
		if _state.cast_id == ability.id:
			draw_rect(box, UiKit.TITLE, false, 2.0)
