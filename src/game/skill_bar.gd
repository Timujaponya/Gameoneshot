class_name SkillBar
extends Control
## Alt ortadaki yetenek yuvaları (B19): kısayol, ad, bekleme ve neyin yetmediği.

const SIZE := Vector2(92, 74)
const GAP := 6.0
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
	if _state == null:
		return
	var font := get_theme_default_font()
	for slot in AbilityBook.SLOTS:
		var box := Rect2(Vector2(slot * (SIZE.x + GAP), 0), SIZE)
		var ability := _book.in_slot(_state, _def, slot)
		draw_rect(box, Color(0.05, 0.05, 0.05, 0.75))
		var wait := _state.cooldowns[slot]
		var is_ready := ability != null and wait == 0 and _state.essence >= ability.essence and _state.stamina >= ability.stamina
		if ability:
			var color := MagicViews.color_of(ability)
			draw_rect(Rect2(box.position, Vector2(SIZE.x, 4)), color if is_ready else color.darkened(0.6))
			var icon := UiKit.ability_icon(ability)
			if icon:
				draw_texture_rect(icon, Rect2(box.position + Vector2((SIZE.x - 36.0) * 0.5, 20), Vector2(36, 36)), false,
						Color.WHITE if is_ready else Color(0.5, 0.5, 0.5, 0.7))
			if wait > 0:
				var part := float(wait) / ability.cooldown
				draw_rect(Rect2(box.position + Vector2(0, SIZE.y * (1.0 - part)), Vector2(SIZE.x, SIZE.y * part)), Color(0.3, 0.27, 0.22, 0.45))
				draw_string(font, box.position + Vector2(0, 45), "%d" % ceili(wait * CombatRules.DT), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 20, UiKit.TEXT)
			var cost := "%d öz" % roundi(ability.essence) if ability.essence > 0.0 else "%d soluk" % roundi(ability.stamina)
			draw_string(font, box.position + Vector2(24, 17), cost, HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 30, 11,
					UiKit.DIM if _state.essence >= ability.essence else UiKit.WARN)
		var is_used := ability != null and _state.cast_id == ability.id
		var shortcut := Keybinds.key(ACTIONS[slot])
		draw_string(font, box.position + Vector2(6, 18), shortcut, HORIZONTAL_ALIGNMENT_LEFT, 44, 14 if shortcut.length() < 3 else 10, UiKit.TITLE)
		draw_string(font, box.position + Vector2(2, 68), ability.name if ability else EMPTY[slot], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 4, 12,
				UiKit.TEXT if is_ready else UiKit.DIM)
		draw_rect(box, UiKit.TITLE if is_used else UiKit.FRAME, false, 1.5)
