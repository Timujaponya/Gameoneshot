class_name SkillBrain
extends RefCounted
## Deneme oyuncusunun yetenek kararı: hedef menzildeyse hazır olan yuvaları sırayla kullanır.
## Yalnızca oyuncunun da gördüğü duruma bakar.

const Action := FighterState.Action

## Son bakılan yuva; her yetenek sırasını bulsun diye döner.
var _last := -1
var _wait := 0
var _pause := 0


func _init(balance: Node) -> void:
	_pause = CombatRules.to_ticks(balance.num("dummy_brain.pause_s"))


## Dövüş girdisine yeteneği ekler. Yetenek sürerken durur ve nişanı hedefte tutar.
func add_to(input: CombatInput, me: FighterState, def: FighterDef, foe: FighterState, rules: CombatRules) -> void:
	_wait = maxi(0, _wait - 1)
	var offset := BodyShape.nearest(foe, me.position) - me.position
	if me.is_down():
		return
	if me.action == Action.CAST:
		input.move = Vector2.ZERO
		input.buttons = 0
		input.aim_yaw = atan2(-offset.x, -offset.z)
		return
	if me.effects[Effects.Status.STUN] > 0 and me.held_buttons == 0:
		input.buttons = CombatInput.SKILLS[AbilityBook.Slot.BREAK]
		return
	if me.action != Action.FREE or _wait > 0 or input.buttons & FighterStep.DEFENCES != 0:
		return
	var distance := Vector2(offset.x, offset.z).length()
	for i in range(1, AbilityBook.Slot.BREAK + 1):
		var slot := (_last + i) % AbilityBook.Slot.BREAK
		var ability := rules.book.in_slot(me, def, slot)
		if ability == null or ability.needs_body > 0.0 or me.cooldowns[slot] > 0 or distance > ability.reach() \
				or me.essence < ability.essence or me.exhausted or me.stamina < ability.stamina:
			continue
		_last = slot
		_wait = _pause
		input.move = Vector2.ZERO
		input.aim_yaw = atan2(-offset.x, -offset.z)
		input.buttons = CombatInput.SKILLS[slot]
		return
