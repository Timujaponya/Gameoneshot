class_name StatusViews
extends Node3D
## Savaşçının üstündeki süreli etkiler (9.1–9.5): bedende yanan alev, dökülen ayaz, dönen sersemlik. Aynı bilgi bedenin
## renginde de vardır (FighterView.STATUS_COLORS); burası onu uzaktan seçilir kılar (B2 Okunabilirlik, B19).

const Status := Effects.Status
const Element := MagicLook.Element
const Motion := MagicKit.Motion
const Grain := MagicKit.Grain
## Etki -> [element, hareket, zerre, sayı, yarıçap, boy, zerre boyu, hız, yerden yükseklik]. Sıra önceliktir.
const SWARMS: Dictionary[Effects.Status, Array] = {
	Status.STUN: [Element.LIGHT, Motion.ORBIT, Grain.FLAKE, 7, 0.34, 0.1, 0.075, 1.3, 2.08],
	Status.BURN: [Element.FIRE, Motion.RISE, Grain.FLAME, 16, 0.3, 1.5, 0.3, 1.2, 0.25],
	Status.PLAGUE: [Element.VENOM, Motion.ORBIT, Grain.DOT, 22, 0.55, 1.5, 0.04, 0.8, 1.0],
	Status.POISON: [Element.VENOM, Motion.RISE, Grain.DOT, 16, 0.34, 1.5, 0.06, 0.7, 0.4],
	Status.FROST: [Element.FROST, Motion.FALL, Grain.FLAKE, 20, 0.42, 1.8, 0.06, 0.45, 0.05],
	Status.SILENCE: [Element.SHADOW, Motion.ORBIT, Grain.PUFF, 9, 0.2, 0.25, 0.17, 0.5, 1.72],
	Status.WET: [Element.FROST, Motion.FALL, Grain.DOT, 10, 0.3, 1.3, 0.028, 0.9, 0.05],
}
## Bedeni saran zar: etki -> [element, güç].
const SHELLS: Dictionary[Effects.Status, Array] = {
	Status.COUNTER: [Element.STEEL, 0.8], Status.WARD: [Element.LIGHT, 0.4], Status.RESIST: [Element.LIGHT, 0.25],
}
## Aynı anda görünen öbek; ötekiler bitince sıradaki gelir.
const MOST_SWARMS := 2

var _shown: Dictionary[int, Node3D] = {}


## is_plain: (savaşçı, yer) -> sade mi (MagicViews._is_plain).
func show_effects(states: Dictionary[int, FighterState], views: Dictionary[int, FighterView], is_plain: Callable) -> void:
	for id: int in _shown.keys():
		if not states.has(id) or not views.has(id):
			_shown[id].queue_free()
			_shown.erase(id)
	for id in states:
		if not views.has(id):
			continue
		var key := _key_of(states[id])
		if _shown.has(id) and _shown[id].get_meta(&"key") != key:
			_shown[id].queue_free()
			_shown.erase(id)
		if key == 0:
			continue
		if not _shown.has(id):
			_shown[id] = _build(key, views[id].def.scale, is_plain.call(id, states[id].position))
		_shown[id].global_position = views[id].body_position()


## Görünen etkilerin bit kümesi; ölünün ve yerdekinin üstünde bir şey dönmez.
static func _key_of(s: FighterState) -> int:
	if s.is_down() or s.effects.count(0) == s.effects.size():
		return 0
	var key := 0
	var swarms := 0
	for status in SWARMS:
		if s.effects[status] > 0 and swarms < MOST_SWARMS:
			key |= 1 << status
			swarms += 1
	for status in SHELLS:
		if s.effects[status] > 0:
			key |= 1 << status
			break
	if s.effects[Status.ROOT] > 0:
		key |= 1 << Status.ROOT
	return key


func _build(key: int, size: float, plain: bool) -> Node3D:
	var root := Node3D.new()
	root.set_meta(&"key", key)
	root.scale = Vector3.ONE * size
	add_child(root)
	for status in SWARMS:
		if key & 1 << status == 0:
			continue
		var row: Array = SWARMS[status]
		var look := MagicLook.make(row[0])
		look.grain = row[2]
		var share := MagicViews.DETAIL[Settings.current.quality] * (0.5 if plain else 1.0)
		var swarm := MagicKit.motes(look, row[1], maxi(4, roundi(row[3] * share)), row[4], row[5], row[6], -1.0)
		swarm.set_instance_shader_parameter(&"pace", row[7])
		swarm.position.y = row[8]
		root.add_child(swarm)
	for status in SHELLS:
		if key & 1 << status:
			var shell := MagicKit.shell(MagicLook.plain(SHELLS[status][0]), 1.0, 0.0, -1.0, SHELLS[status][1])
			shell.scale = Vector3(0.75, 1.1, 0.75)
			shell.position.y = 1.0
			root.add_child(shell)
	if key & 1 << Status.ROOT:
		var hold := MagicKit.seal(MagicLook.plain(Element.FROST if key & 1 << Status.FROST else Element.EARTH), 0.85, MagicKit.Seal.GROUND)
		root.add_child(hold)
	return root
