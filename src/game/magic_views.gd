class_name MagicViews
extends Node3D
## Yeteneklerin görüntüsü (B2 Okunabilirlik, B3 Cast tipleri): toplanan büyü, mermi, kurulu alan, ışın, vuruş. Kuralın
## kullandığı yer, ölçü ve süre çizilir; görünüşü MagicLook, parçaları MagicKit verir.

const SNARE := preload("res://assets/models/prop_snare.glb")
const MINE := preload("res://assets/models/prop_mine.glb")
## Kendi modeli olan mermiler.
const SHOTS: Dictionary[String, PackedScene] = {
	"javelin": preload("res://assets/models/wpn_spear_hunting.glb"), "pinning_bolt": preload("res://assets/models/wpn_bolt.glb"),
	"ice_lance": preload("res://assets/models/prop_ice_lance.glb"), "firebomb": preload("res://assets/models/prop_fire_pot.glb"),
	"elixir_flask": preload("res://assets/models/prop_potion.glb"),
}
## Havada dönen kaplar.
const LOBBED: Array[String] = ["firebomb", "elixir_flask"]
const SIEGE_BOLT := preload("res://assets/models/prop_siege_bolt.glb")
const SIEGE_STONE := preload("res://assets/models/prop_siege_stone.glb")
const COLORS: Dictionary[String, Color] = {
	"slash": Color(0.8, 0.8, 0.78), "pierce": Color(0.75, 0.68, 0.5), "blunt": Color(0.62, 0.5, 0.36),
	"fire": Color(1.0, 0.45, 0.12), "cold": Color(0.55, 0.82, 1.0), "lightning": Color(0.85, 0.8, 1.0),
	"wind": Color(0.7, 0.88, 0.78), "essence": Color(0.62, 0.45, 0.9),
}
const HEAL := Color(0.45, 0.85, 0.5)
const FRIEND := Color(0.35, 0.65, 0.95)
const FOE := Color(0.85, 0.16, 0.1)
const NAMED: Dictionary[String, Color] = {
	"shadow_step": Color(0.35, 0.3, 0.5), "smoke": Color(0.5, 0.5, 0.52), "turret": Color(0.62, 0.5, 0.36),
	"call_wraith": Color(0.62, 0.45, 0.9), "raise_dead": Color(0.5, 0.7, 0.4), "sanctuary": HEAL, "life_wave": HEAL,
	"life_tether": HEAL, "riposte": Color(1.0, 0.86, 0.55), "venom_cut": Color(0.5, 0.75, 0.25), "break_free": Color(0.9, 0.85, 0.7),
	"shield_call": Color(0.9, 0.8, 0.45), "call_hound": Color(0.6, 0.45, 0.3), "renewal": HEAL, "plague_bolt": Color(0.45, 0.6, 0.15),
	"hush": Color(0.45, 0.25, 0.6), "shadow_gate": Color(0.35, 0.3, 0.5), "call_herald": Color(0.95, 0.88, 0.6),
	"regent_stance": Color(1.0, 0.86, 0.55), "gate_ward": Color(0.9, 0.8, 0.45), "forge_crack": Color(1.0, 0.45, 0.12),
	"call_demon": Color(0.75, 0.15, 0.1), "barricade": Color(0.62, 0.5, 0.36), "elixir_flask": Color(0.35, 0.75, 0.65),
}

## Mermi ve iz gibi yalnızca süs olan ışıkların aynı anda en çoğu.
const MOST_LIGHTS := 6
## Çevrede bu kadar savaşçı varken başkalarının efektleri sadeleşir (B19); uzaktakiler her zaman sadedir.
const CROWD := 12
const CROWD_RANGE := 25.0
const PLAIN_RANGE := 45.0
## Aynı anda oynayan parça bu sayıyı geçince süs eklenmez.
const MOST_PARTS := 120
## Kaliteye göre zerre sayısının payı.
const DETAIL: Array[float] = [0.5, 0.75, 1.0, 1.0]
## Bundan kısa hazırlıkta toplanan büyü gösterilmez.
const CHARGE_TICKS := 12

class Part:
	## Ömrü dolunca silinen parça.
	var view: Node3D
	var age := 0.0
	var life := 0.4
	## Peşinden gittiği savaşçı; 0: yerinde durur.
	var follow := 0
	var offset := Vector3.ZERO
	## Işığın ilk gücü.
	var energy := 0.0


## Kendi karakterinin efektleri hiç sadeleşmez.
var player_id := 0
var arena: CombatArena

var _shots: Dictionary[int, Node3D] = {}
var _fields: Dictionary[int, Node3D] = {}
var _streams: Dictionary[int, Node3D] = {}
var _charges: Dictionary[int, Node3D] = {}
var _parts: Array[Part] = []
var _status := StatusViews.new()
var _eruptions := EruptionViews.new()
var _views: Dictionary[int, FighterView] = {}
var _time := 0.0
var _lights := 0
var _is_crowded := false


func _ready() -> void:
	add_child(_status)
	add_child(_eruptions)
	_warm_up()


## Her parçadan bir görünmez örnek: gölgelendiriciler ilk büyüde değil, dünya açılırken derlenir.
func _warm_up() -> void:
	var look := MagicLook.plain(MagicLook.Element.SPIRIT)
	for part: MeshInstance3D in [MagicKit.seal(look, 1.0, MagicKit.Seal.WAVE, 0.0), MagicKit.motes(look, MagicKit.Motion.BURST, 1, 0.1, 0.0, 0.01, 0.0, 0.0),
			MagicKit.ribbon(look, MagicKit.Weave.TAIL, 0.1, 0.01, 0.0), MagicKit.sweep(look, 0.1, 0.1, 0.5, 0.0), MagicKit.shell(look, 0.1, 0.0, 0.0, 0.0)]:
		add_child(part)
		_play(part, 0.5)


static func color_of(ability: AbilityDef) -> Color:
	if ability == null:
		return COLORS.pierce
	if NAMED.has(ability.key):
		return NAMED[ability.key]
	return COLORS[ability.hit.damage_type] if ability.hit else COLORS.essence


## views: savaşçıların çizilen yerleri. is_friend: savaşçı numarası -> dost mu.
func show_magic(states: Dictionary[int, FighterState], views: Dictionary[int, FighterView], rules: CombatRules,
		shots: Dictionary[int, Projectile], fields: Dictionary[int, Field], is_friend: Callable, delta: float) -> void:
	_time += delta
	_views = views
	_is_crowded = _count_near(states) > CROWD
	_show_shots(shots, rules.book)
	_show_fields(fields, is_friend)
	_show_streams(states, rules)
	_show_charges(states, rules)
	_status.show_effects(states, views, _is_plain)
	_age_parts(delta)
	_eruptions.age(delta)


func _age_parts(delta: float) -> void:
	for part: Part in _parts.duplicate():
		part.age += delta
		if part.age >= part.life:
			if part.energy > 0.0:
				_lights -= 1
			part.view.queue_free()
			_parts.erase(part)
			continue
		var share := part.age / part.life
		if part.energy > 0.0:
			(part.view as OmniLight3D).light_energy = part.energy * (1.0 - share) * (1.0 - share)
		else:
			(part.view as MeshInstance3D).set_instance_shader_parameter(&"age", share)
		if part.follow and _views.has(part.follow):
			part.view.global_position = _views[part.follow].body_position() + part.offset


func _count_near(states: Dictionary[int, FighterState]) -> int:
	if not states.has(player_id):
		return 0
	var near := 0
	for s: FighterState in states.values():
		if s.position.distance_squared_to(states[player_id].position) < CROWD_RANGE * CROWD_RANGE:
			near += 1
	return near


## Sade: yer izi, yay ve mermi durur, zerre azalır, ışık yanmaz. Neyin nereye vurduğu hep görünür.
func _is_plain(source: int, at: Vector3) -> bool:
	if source == player_id:
		return false
	return _is_crowded or _views.has(player_id) and _views[player_id].body_position().distance_to(at) > PLAIN_RANGE


func show_event(event: CombatEvent, book: AbilityBook) -> void:
	var ability := book.by_id(event.ability) if event.ability < CombatEvent.THROW else null
	var look := MagicLook.of(ability)
	var plain := _is_plain(event.source, event.position)
	match event.type:
		CombatEvent.Type.BURST:
			_show_burst(event.position, maxf(0.6, event.power), look, plain)
			if ability and ability.erupts:
				_eruptions.erupt(ability.key, event.position, ability.radius, arena)
		CombatEvent.Type.HEALED:
			_show_heal(event, look if ability else MagicLook.plain(MagicLook.Element.LIFE), plain)
		CombatEvent.Type.DISPELLED:
			_spray(event.position + Vector3.UP * 0.6, _smoky(look), 14, 1.1, -0.5, 0.35, 0.7, plain)
			_spray(event.position + Vector3.UP * 0.6, look, 14, 1.4, 0.6, 0.09, 0.6, plain)
		CombatEvent.Type.INTERRUPTED:
			_spray(event.position + _hand(event.source), _smoky(look), 8, 0.5, -0.4, 0.2, 0.5, plain)
		CombatEvent.Type.HIT, CombatEvent.Type.HIT_WALL, CombatEvent.Type.BLOCKED:
			# Patlayan merminin kendi olayı vardır.
			if ability and ability.shape == AbilityDef.Shape.BOLT and ability.burst <= 0.0 and look.element != MagicLook.Element.STEEL:
				_show_impact(event.position, look, plain)
		CombatEvent.Type.CAST:
			if ability:
				_show_cast(event, ability, look, plain)


## Tek seferlik alan yeteneğinin vurduğu yer: çizilen sınır, kuralın dairesi ya da dilimidir.
func show_area(s: FighterState, ability: AbilityDef) -> void:
	var look := MagicLook.of(ability)
	var center := s.position + s.forward() * ability.offset
	var plain := _is_plain(s.id, center)
	if ability.dash > 0.0:
		_show_rush(s, ability, look, plain)
		return
	if ability.hit.damage_type in ["slash", "pierce"]:
		_show_sweep(s, ability, look, plain)
		return
	var life := 1.5 if look.element in [MagicLook.Element.EARTH, MagicLook.Element.FROST] else 0.8
	_play(_lay(MagicKit.seal(look, ability.radius, MagicKit.Seal.WAVE, 1.0, ability.half_arc), center, s.yaw), life)
	match look.element:
		MagicLook.Element.EARTH:
			_ring(center, s.yaw, _smoky(look), 22, ability, 0.5, 0.5, 0.9, plain)
			_ring(center, s.yaw, look, 26, ability, 1.3, 0.13, 0.7, plain)
		MagicLook.Element.FROST:
			_ring(center, s.yaw, look, 44, ability, 0.7, 0.16, 0.6, plain)
			_ring(center, s.yaw, _smoky(look), 18, ability, 0.4, 0.55, 1.1, plain)
			_flash(center + Vector3.UP, look, 2.2, ability.radius * 2.0, 0.5, plain)
		MagicLook.Element.STORM:
			_show_strike(center, look, plain)
		MagicLook.Element.WIND:
			_ring(center, s.yaw, look, 40, ability, 0.8, 0.07, 0.5, plain)
			for i in 2:
				var gust := MagicKit.sweep(look, ability.radius * (1.0 - 0.25 * i), ability.half_arc, 0.6, 0.55)
				_play(_turned(gust, s.position + Vector3.UP * (0.6 + 0.6 * i), s.yaw), 0.4)
		_:
			_ring(center, s.yaw, look, 40, ability, 1.6, 0.09, 0.9, plain)
			_flash(center + Vector3.UP, look, 1.8, ability.radius * 2.0, 0.6, plain)


## Yaratığın alan vuruşu: alev, ayaz ya da öz; düz darbe yeri sarsar.
func show_slam(s: FighterState, attack: AttackDef) -> void:
	if attack.is_area() and not attack.is_gesture():
		var center := attack.area_center(s)
		_show_burst(center, attack.area_radius, MagicLook.plain(MagicLook.BY_TYPE[attack.damage_type]), _is_plain(s.id, center))


## Gökten inen yıldırım: vurduğu yerde kalın, yukarıda dallanır.
func _show_strike(at: Vector3, look: MagicLook, plain: bool) -> void:
	for i in 1 if plain else 3:
		var fork := MagicKit.ribbon(look, MagicKit.Weave.FORK, 16.0 - i * 4.0, 0.2 - i * 0.055)
		var lean := Vector3(0.12 * i, 0, -0.1 * i * i)
		add_child(fork)
		fork.look_at_from_position(at, at + (Vector3.UP + lean) * 10.0, Vector3.RIGHT)
		_play(fork, 0.32 + 0.06 * i)
	_spray(at + Vector3.UP * 0.1, look, 34, 2.6, 1.4, 0.07, 0.55, plain)
	_play(_put(MagicKit.shell(look, 0.8, 1.0, 0.0, 0.8), at + Vector3.UP * 0.2), 0.18)
	_flash(at + Vector3.UP * 1.5, look, 6.0, 14.0, 0.35, plain)


func _show_sweep(s: FighterState, ability: AbilityDef, look: MagicLook, plain: bool) -> void:
	# Yay, silahın aktif evredeki dönüşüyle birlikte açılır (FighterView._cast_pose).
	var turning := (ability.every if ability.is_channel() else ability.active) * CombatRules.DT
	var life := turning + 0.22
	var part := MagicKit.sweep(look, ability.radius, minf(ability.half_arc, PI), turning / life)
	_turned(part, s.position + Vector3.UP * 1.1, s.yaw)
	_play(part, life, s.id, Vector3.UP * 1.1)
	if look.element != MagicLook.Element.STEEL:
		_spray(s.position + s.forward() * ability.radius * 0.6 + Vector3.UP * 1.1, look, 14, 0.9, 0.5, 0.08, 0.5, plain)


## Atılarak vuran: önünde hava yarılır, ayağının dibinden toz kalkar.
func _show_rush(s: FighterState, ability: AbilityDef, look: MagicLook, plain: bool) -> void:
	var life := ability.active * CombatRules.DT + 0.15
	var front := MagicKit.sweep(MagicLook.plain(MagicLook.Element.STEEL), ability.offset + ability.radius, 0.9, 0.15, 0.5)
	_turned(front, s.position + Vector3.UP * 1.0, s.yaw)
	_play(front, life, s.id, Vector3.UP * 1.0)
	_show_dash(s.position, s.yaw, ability.dash, _smoky(look), plain)


## Atılmanın yolu boyunca kalan iz.
func _show_dash(from: Vector3, yaw: float, length: float, look: MagicLook, plain: bool) -> void:
	var trail := MagicKit.motes(look, MagicKit.Motion.WAKE, _amount(30, plain), 0.9, absf(length), 0.42)
	_play(_turned(trail, from + Vector3.UP * 0.5, yaw + (PI if length > 0.0 else 0.0)), 0.75)


func _show_burst(at: Vector3, radius: float, look: MagicLook, plain: bool) -> void:
	_play(_lay(MagicKit.seal(look, radius, MagicKit.Seal.WAVE), at, 0.0), 1.3)
	_play(_put(MagicKit.shell(look, radius * 0.75, 0.0, 0.0, 0.7), at), 0.35)
	_spray(at, look, 40, radius, 0.8, 0.1 if look.grain != MagicKit.Grain.FLAME else 0.5, 0.6, plain)
	_spray(at, _smoky(look), 16, radius * 0.8, -0.8, 0.7, 1.1, plain)
	if look.is_bright():
		_flash(at + Vector3.UP * 0.6, look, 4.0, radius * 3.5, 0.45, plain)


func _show_impact(at: Vector3, look: MagicLook, plain: bool) -> void:
	_spray(at, look, 22, 1.0, 0.7, 0.1, 0.5, plain)
	_play(_put(MagicKit.shell(look, 0.45, 0.0, 0.0), at), 0.25)
	_spray(at, _smoky(look), 6, 0.5, -0.3, 0.3, 0.7, plain)
	_flash(at, look, 1.8, 5.0, 0.3, plain)


func _show_heal(event: CombatEvent, look: MagicLook, plain: bool) -> void:
	# Aralıklarla iyileştiren alan her vuruşta yeni öbek yığmaz.
	for part in _parts:
		if part.follow == event.target and part.age < 0.4 and part.view.has_meta(&"heal"):
			return
	var rising := MagicKit.motes(look, MagicKit.Motion.RISE, _amount(18, plain), 0.45, 1.9, 0.07)
	rising.set_meta(&"heal", true)
	_play(_put(rising, event.position), 0.9, event.target)
	_play(_lay(MagicKit.seal(look, 0.8, MagicKit.Seal.WAVE, 0.8), event.position, 0.0), 0.7)


func _show_cast(event: CombatEvent, ability: AbilityDef, look: MagicLook, plain: bool) -> void:
	var yaw := _views[event.source].rotation.y if _views.has(event.source) else 0.0
	match ability.shape:
		AbilityDef.Shape.SUMMON:
			# Kanalizede çağrı sonunda gelir; o ana dek toplanan çember görünür.
			if not ability.is_channel():
				for i in ability.count:
					_show_arrival(_spot(event.position, yaw, ability, i), ability, look, plain)
		AbilityDef.Shape.FIELD:
			if ability.triggers or ability.erupts:
				return
			for i in ability.count:
				_play(_lay(MagicKit.seal(look, ability.radius, MagicKit.Seal.WAVE), _spot(event.position, yaw, ability, i), yaw), 0.8)
		AbilityDef.Shape.BOLT:
			if look.element != MagicLook.Element.STEEL and ability.burst <= 0.0:
				_spray(event.position + _hand(event.source), look, 10, 0.6, 0.2, 0.07, 0.3, plain)
		AbilityDef.Shape.SELF:
			if ability.dash != 0.0:
				_show_dash(event.position, yaw, ability.dash, look, plain)
				_spray(event.position + Vector3.UP, look, 14, 0.9, -0.3, 0.5, 0.6, plain)
				return
			var radius := maxf(1.1, ability.radius)
			_play(_put(MagicKit.shell(look, 1.25, 0.0, 0.0), event.position + Vector3.UP), 0.45, event.source, Vector3.UP)
			if ability.radius > 0.0:
				_play(_lay(MagicKit.seal(look, radius, MagicKit.Seal.WAVE), event.position, yaw), 0.8)
			_spray(event.position + Vector3.UP, look, 20, 1.4, 0.2, 0.07, 0.5, plain)


func _show_arrival(at: Vector3, ability: AbilityDef, look: MagicLook, plain: bool) -> void:
	_play(_lay(MagicKit.seal(look, 1.0, MagicKit.Seal.WAVE), at, 0.0), 0.9)
	if ability.essence > 0.0:
		_play(_put(MagicKit.motes(look, MagicKit.Motion.RISE, _amount(40, plain), 0.6, 2.4, 0.09), at), 1.0)
		_flash(at + Vector3.UP, look, 2.5, 6.0, 0.6, plain)
	else:
		_spray(at + Vector3.UP * 0.2, _smoky(look), 12, 1.0, -0.4, 0.45, 0.8, plain)


## Toplanan büyü: elde yoğunlaşan ışık, yerde kurulacak alanın ya da çağrının çemberi (B3 Hazırlıklı, Kurulumlu).
func _show_charges(states: Dictionary[int, FighterState], rules: CombatRules) -> void:
	for id: int in _charges.keys():
		if states.has(id) and _charging(states[id], rules) and int(_charges[id].get_meta(&"ability")) == states[id].cast_id:
			continue
		var ability := rules.book.by_id(_charges[id].get_meta(&"ability"))
		# Kanalize çağrı sonuna vardıysa gelen, çemberden çıkar.
		if ability.shape == AbilityDef.Shape.SUMMON and ability.is_channel() and float(_charges[id].get_meta(&"part")) > 0.9:
			_show_arrival(_charges[id].get_node("Seal0").global_position, ability, MagicLook.of(ability), _is_plain(id, _charges[id].global_position))
		_charges[id].queue_free()
		_charges.erase(id)
	for id in states:
		var s := states[id]
		if not _charging(s, rules):
			continue
		var ability := rules.book.by_id(s.cast_id)
		var length := ability.windup + (ability.active if _holds_circle(ability) else 0)
		var part := clampf(float(s.action_tick) / length, 0.0, 1.0)
		if not _charges.has(id):
			_charges[id] = _build_charge(s, ability)
		var root := _charges[id]
		root.set_meta(&"part", part)
		var body := _views[id].body_position() if _views.has(id) else s.position
		var hand: Node3D = root.get_node("Hand")
		hand.global_position = body + _hand(id)
		var orb: MeshInstance3D = hand.get_node("Orb")
		orb.scale = Vector3.ONE * (0.04 + 0.13 * part * (1.0 + 0.12 * sin(_time * 23.0)))
		for i in ability.count:
			if root.has_node("Seal%d" % i):
				var circle: MeshInstance3D = root.get_node("Seal%d" % i)
				_settle(circle, _spot(s.position, s.yaw, ability, i), s.yaw)
				circle.set_instance_shader_parameter(&"age", part)


## Öz enerjisiyle yapılan yeteneğin hazırlığı; gücünü bedenden alan yalnızca duruşuyla okunur.
func _charging(s: FighterState, rules: CombatRules) -> bool:
	var ability := FighterStep.casting(s, rules)
	return ability != null and ability.essence > 0.0 and ability.windup >= CHARGE_TICKS \
			and s.action_tick < ability.windup + (ability.active if _holds_circle(ability) else 0)


static func _holds_circle(ability: AbilityDef) -> bool:
	return ability.shape == AbilityDef.Shape.SUMMON and ability.is_channel()


func _build_charge(s: FighterState, ability: AbilityDef) -> Node3D:
	var look := MagicLook.of(ability)
	var plain := _is_plain(s.id, s.position)
	var root := Node3D.new()
	root.set_meta(&"ability", ability.id)
	add_child(root)
	var hand := Node3D.new()
	hand.name = "Hand"
	root.add_child(hand)
	var orb := MagicKit.shell(look, 0.1, 1.0)
	orb.name = "Orb"
	hand.add_child(orb)
	var gathering := MagicKit.motes(_dotted(look), MagicKit.Motion.GATHER, _amount(26, plain), 0.75, 0.0, 0.055, -1.0)
	gathering.set_instance_shader_parameter(&"pace", 1.8)
	hand.add_child(gathering)
	if look.is_bright() and not plain and Settings.current.quality > 0:
		hand.add_child(MagicKit.light(look, 0.9, 4.0))
	if ability.shape in [AbilityDef.Shape.FIELD, AbilityDef.Shape.SUMMON]:
		for i in ability.count:
			var circle := MagicKit.seal(look, ability.radius if ability.shape == AbilityDef.Shape.FIELD else 1.0, MagicKit.Seal.CHARGE)
			circle.name = "Seal%d" % i
			root.add_child(circle)
	return root


func _show_shots(shots: Dictionary[int, Projectile], book: AbilityBook) -> void:
	for id: int in _shots.keys():
		if not shots.has(id):
			_shots[id].queue_free()
			_shots.erase(id)
	for id in shots:
		var shot := shots[id]
		if not _shots.has(id):
			_shots[id] = _build_shot_of(shot, book)
			_shots[id].set_meta(&"from", shot.position)
		var root := _shots[id]
		root.global_position = shot.position
		if shot.velocity.length() > 0.1:
			var up := Vector3.UP if absf(shot.velocity.normalized().y) < 0.99 else Vector3.RIGHT
			root.global_basis = Basis.looking_at(shot.velocity, up)
			if shot.item or root.has_meta(&"spins"):
				# Fırlatılan silah ve kap öne takla atar.
				root.get_child(0).rotation.x = -Time.get_ticks_msec() * 0.016
		if root.has_node("Tail"):
			# İz, merminin çıktığı elin gerisine uzamaz.
			var tail: MeshInstance3D = root.get_node("Tail")
			var flown := shot.position.distance_to(root.get_meta(&"from"))
			MagicKit.stretch(tail, maxf(0.01, minf(flown, tail.get_meta(&"length"))))


func _build_shot_of(shot: Projectile, book: AbilityBook) -> Node3D:
	if shot.item:
		var root := Node3D.new()
		add_child(root)
		var spin := Node3D.new()
		root.add_child(spin)
		var model := WeaponProps.weapon(ItemCatalog.shared(Balance).by_id(shot.item).weapon)
		if model:
			model.position.z = 0.25
			spin.add_child(model)
		return root
	return _build_siege_shot(shot.engine) if shot.engine else _build_shot(book.by_id(shot.ability), _is_plain(shot.source, shot.position))


func _build_siege_shot(engine: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	if engine - 1 == SiegeEngine.Kind.RAM:
		# Darbeyi koçbaşının kendisi gösterir.
		return root
	root.add_child((SIEGE_BOLT if engine - 1 == SiegeEngine.Kind.BALLISTA else SIEGE_STONE).instantiate())
	_add_tail(root, MagicLook.plain(MagicLook.Element.STEEL), 3.0, 0.12, 0.3)
	return root


func _build_shot(ability: AbilityDef, plain: bool) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var look := MagicLook.of(ability) if ability else MagicLook.plain(MagicLook.Element.STEEL)
	if ability and SHOTS.has(ability.key):
		var model: Node3D = SHOTS[ability.key].instantiate()
		root.add_child(model)
		if ability.key == "elixir_flask":
			model.scale = Vector3.ONE * 2.2
			ModelPaint.paint(model, "mat_liquid", color_of(ability))
		elif ability.key == "pinning_bolt":
			model.scale = Vector3.ONE * 1.6
		if ability.key == "ice_lance" or ability.key == "firebomb":
			ModelPaint.light_up(model, "mat_glow", 1.6)
		if ability.key in LOBBED:
			root.set_meta(&"spins", true)
	elif ability == null or ability.hit.damage_type == "pierce":
		var length := 0.75 if ability == null or ability.with_weapon else 1.5
		var arrow: Node3D = ObjectViews.ARROW.instantiate()
		arrow.scale = Vector3.ONE * length / WeaponProps.ARROW_LENGTH
		root.add_child(arrow)
	else:
		root.add_child(MagicKit.shell(look, maxf(0.13, ability.radius), 1.0))
		root.add_child(MagicKit.shell(look, maxf(0.13, ability.radius) * 1.7, 0.0))
	if look.element == MagicLook.Element.STEEL:
		# Delici atış uzaktan seçilsin; sıradan ok ince kalır.
		var is_strong := ability != null and ability.pierces
		_add_tail(root, look, 4.5 if is_strong else 1.8, 0.09 if is_strong else 0.045, 0.75 if is_strong else 0.6)
		return root
	_add_tail(root, look, 1.7, maxf(0.1, ability.radius) * 0.9, 0.85)
	var is_fire := look.element == MagicLook.Element.FIRE
	root.add_child(MagicKit.motes(look, MagicKit.Motion.WAKE, _amount(20, plain), 0.28, 1.5, 0.22 if is_fire else 0.05, -1.0))
	(root.get_child(-1) as MeshInstance3D).set_instance_shader_parameter(&"pace", 2.6)
	if look.is_bright() and not plain and Settings.current.quality > 0 and _shots.size() < MOST_LIGHTS:
		root.add_child(MagicKit.light(look, 1.4, 5.0))
	return root


func _add_tail(root: Node3D, look: MagicLook, length: float, size: float, strength: float) -> void:
	var tail := MagicKit.ribbon(look, MagicKit.Weave.TAIL, 0.01, size, strength)
	tail.name = "Tail"
	tail.set_meta(&"length", length)
	tail.rotation.y = PI
	root.add_child(tail)


func _show_fields(fields: Dictionary[int, Field], is_friend: Callable) -> void:
	for id: int in _fields.keys():
		if not fields.has(id):
			_fields[id].queue_free()
			_fields.erase(id)
	for id in fields:
		var field := fields[id]
		if not _fields.has(id):
			_fields[id] = _build_field(field, is_friend.call(field.source))
		if field.ability.hides:
			_fields[id].rotation.y = _time * 0.3
		elif field.ability.triggers:
			# Kurulmakta olan tuzak sönük durur.
			var ring: MeshInstance3D = _fields[id].get_node("Ring")
			var color: Color = ring.get_meta(&"edge")
			color.a = 0.5 if field.arm_left > 0 else 0.8 - 0.2 * sin(_time * 5.0)
			ring.set_instance_shader_parameter(&"edge", color)


func _build_field(field: Field, is_friend: bool) -> Node3D:
	var ability := field.ability
	var look := MagicLook.of(ability)
	var plain := _is_plain(field.source, field.position)
	var root := Node3D.new()
	add_child(root)
	root.position = field.position
	if ability.erupts:
		# Yeri ve anı Telegraphs gösterir; burada yalnızca zemin kıpırdar.
		_add_rising(root, look, 8, ability.radius * 0.7, 0.6, 0.06, 0.8, plain)
		return root
	if ability.hides:
		for i in 9:
			var angle := i * TAU / 8.0
			var away := ability.radius * 0.62 if i < 8 else 0.0
			for high: float in [0.7, 1.9]:
				var cloud := QuadMesh.new()
				cloud.size = Vector2.ONE * ability.radius * (1.5 if high < 1.0 else 1.25)
				var part := MeshInstance3D.new()
				part.mesh = cloud
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				part.material_override = Blaze.puff(Color(color_of(ability), 0.8))
				part.position = Vector3(cos(angle) * away, high + 0.25 * (i % 3), sin(angle) * away)
				root.add_child(part)
		return root
	# Dost ve düşman alanı renkle ve şekille ayrılır (B19): dostunki düz, düşmanınki dişli halka.
	var ring := MagicKit.seal(look, ability.radius, MagicKit.Seal.GROUND, 0.0 if ability.triggers else 1.0)
	ring.name = "Ring"
	var color := MagicKit.tone(Color((FRIEND if is_friend else FOE) * 1.25, 0.95))
	ring.set_meta(&"edge", color)
	ring.set_instance_shader_parameter(&"edge", color)
	ring.set_instance_shader_parameter(&"is_foe", 0.0 if is_friend else 1.0)
	root.add_child(ring)
	_settle(ring, field.position, 0.0)
	if ability.triggers:
		var trap: Node3D = (SNARE if ability.burst <= 0.0 else MINE).instantiate()
		ModelPaint.light_up(trap, "mat_glow", 1.2)
		root.add_child(trap)
		return root
	match look.element:
		MagicLook.Element.FIRE:
			root.add_child(Blaze.over(Vector3.UP * 0.35, Vector3(ability.radius * 1.5, 0.5, ability.radius * 1.4), true))
			_add_rising(root, _dotted(look), 24, ability.radius * 0.8, 2.6, 0.045, 0.6, plain)
		MagicLook.Element.SHADOW:
			# Geride kalan gölge: ayakta duran sis.
			_add_rising(root, look, 22, 0.3, 1.8, 0.4, 0.45, plain)
		_:
			_add_rising(root, look, 34, ability.radius * 0.92, 1.8, 0.055, 0.4, plain)
			if look.is_bright() and not plain and Settings.current.quality > 0:
				var lamp := MagicKit.light(look, 1.1, ability.radius * 2.2)
				lamp.position.y = 1.2
				root.add_child(lamp)
	return root


func _add_rising(root: Node3D, look: MagicLook, amount: int, wide: float, reach: float, size: float, pace: float, plain: bool) -> void:
	var rising := MagicKit.motes(look, MagicKit.Motion.RISE, _amount(amount, plain), wide, reach, size, -1.0)
	rising.set_instance_shader_parameter(&"pace", pace)
	root.add_child(rising)


## Süren kanalizeler: alev dilimi, can bağı, çevreye işleyen dalga.
func _show_streams(states: Dictionary[int, FighterState], rules: CombatRules) -> void:
	for id: int in _streams.keys():
		if not states.has(id) or not _is_streaming(states[id], rules) or int(_streams[id].get_meta(&"ability")) != states[id].cast_id:
			_streams[id].queue_free()
			_streams.erase(id)
	for id in states:
		var s := states[id]
		if not _is_streaming(s, rules):
			continue
		var ability := rules.book.by_id(s.cast_id)
		if not _streams.has(id):
			_streams[id] = _build_stream(ability, _is_plain(id, s.position))
			_streams[id].set_meta(&"ability", ability.id)
			_streams[id].set_meta(&"beat", -1)
		var root := _streams[id]
		var body := _views[id].body_position() if _views.has(id) else s.position
		if ability.shape == AbilityDef.Shape.BEAM:
			_aim_beam(root, body + _hand(id), _beam_end(s, ability, states, rules))
			continue
		root.global_position = body
		root.rotation.y = _views[id].rotation.y if _views.has(id) else s.yaw
		if ability.half_arc < PI:
			continue
		var beat := (s.action_tick - ability.windup) / ability.every
		if beat != int(root.get_meta(&"beat")):
			root.set_meta(&"beat", beat)
			var look := MagicLook.of(ability)
			if ability.hit.damage_type == "slash":
				_show_sweep(s, ability, look, _is_plain(id, body))
			else:
				_play(_lay(MagicKit.seal(look, ability.radius, MagicKit.Seal.WAVE), body, s.yaw), ability.every * CombatRules.DT * 1.3)


func _aim_beam(root: Node3D, from: Vector3, to: Vector3) -> void:
	var length := maxf(0.1, from.distance_to(to))
	if length > 0.1:
		root.look_at_from_position(from, to)
	for part: MeshInstance3D in root.get_children():
		if part.has_meta(&"strand"):
			MagicKit.stretch(part, length)
		elif part.name == &"End":
			part.position = Vector3(0, 0, -length)
		else:
			part.set_instance_shader_parameter(&"reach", length)


## Işının ucu: kuralın baktığı çizgide ilk savaşçı ya da engel (Caster._strike_beam).
func _beam_end(s: FighterState, ability: AbilityDef, states: Dictionary[int, FighterState], rules: CombatRules) -> Vector3:
	var from := s.position + Vector3.UP * 1.2
	var way := s.forward()
	if arena:
		way = way.rotated(way.cross(Vector3.UP).normalized(), Archery.slope(s, arena, rules))
	var to := from + way * ability.length
	var wall: Variant = arena.first_hit(from, to, true) if arena else null
	if wall != null:
		to = wall
	var nearest := to
	for other: FighterState in states.values():
		if other == s or other.is_down() or other.position.distance_squared_to(s.position) > ability.length * ability.length * 1.5:
			continue
		var contact := Projectile.touch(from, to, ability.radius, other, _views[other.id].def.scale if _views.has(other.id) else 1.0)
		if contact and from.distance_to(contact.point) < from.distance_to(nearest):
			nearest = contact.point
	return nearest


func _is_streaming(s: FighterState, rules: CombatRules) -> bool:
	var ability := FighterStep.casting(s, rules)
	return ability != null and ability.is_channel() and ability.shape in [AbilityDef.Shape.AREA, AbilityDef.Shape.BEAM] \
			and ability.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE


func _build_stream(ability: AbilityDef, plain: bool) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var look := MagicLook.of(ability)
	if ability.shape == AbilityDef.Shape.BEAM:
		for i in 1 if plain else 2:
			var strand := MagicKit.ribbon(look, MagicKit.Weave.BRAID, 1.0, 0.075)
			strand.set_instance_shader_parameter(&"seed", float(i))
			strand.set_meta(&"strand", true)
			root.add_child(strand)
		var flowing := MagicKit.motes(look, MagicKit.Motion.JET, _amount(26, plain), 0.2, 1.0, 0.06, -1.0)
		flowing.set_instance_shader_parameter(&"half_arc", 0.02)
		flowing.custom_aabb = AABB(Vector3(-1, -1, -ability.length - 1), Vector3(2, 2, ability.length + 2))
		root.add_child(flowing)
		var end := MagicKit.motes(look, MagicKit.Motion.ORBIT, _amount(16, plain), 0.42, 1.0, 0.06, -1.0)
		end.name = "End"
		root.add_child(end)
		return root
	if ability.half_arc >= PI:
		# Çevreye işleyen kanalize: her vuruşta açılan halka, vuruş anında eklenir.
		_add_rising(root, look, 30, ability.radius * 0.9, 1.6, 0.06, 0.7, plain)
		return root
	var jet := MagicKit.motes(look, MagicKit.Motion.JET, 32 if plain else 52, 0.3, ability.radius, 0.44, -1.0, 0.85)
	jet.set_instance_shader_parameter(&"half_arc", ability.half_arc)
	jet.set_instance_shader_parameter(&"pace", 1.9)
	jet.position = Vector3(0, 1.15, -0.45)
	jet.set_instance_shader_parameter(&"reach", ability.radius - 0.7)
	root.add_child(jet)
	var sparks := MagicKit.motes(_dotted(look), MagicKit.Motion.JET, _amount(30, plain), 0.3, ability.radius, 0.04, -1.0)
	sparks.set_instance_shader_parameter(&"half_arc", ability.half_arc)
	sparks.set_instance_shader_parameter(&"pace", 1.4)
	sparks.position = jet.position
	root.add_child(sparks)
	if not plain and Settings.current.quality > 0:
		var lamp := MagicKit.light(look, 2.4, ability.radius * 1.6)
		lamp.position = Vector3(0, 1.3, -ability.radius * 0.5)
		root.add_child(lamp)
	return root


## Büyünün çıktığı yer (Caster.HAND), savaşçıya göre.
func _hand(id: int) -> Vector3:
	if not _views.has(id):
		return Vector3.UP * Caster.HAND.y
	return Caster.HAND.rotated(Vector3.UP, _views[id].rotation.y) * _views[id].def.scale


## Kurulacak alanın yeri (Caster.spot_ahead'in engelsiz hâli).
static func _spot(at: Vector3, yaw: float, ability: AbilityDef, i: int) -> Vector3:
	return at + Vector3(Caster.aside(ability, i), 0, -ability.offset).rotated(Vector3.UP, yaw)


func _amount(full: int, plain: bool) -> int:
	return maxi(3, roundi(full * DETAIL[Settings.current.quality] * (0.35 if plain else 1.0)))


## Tek seferlik saçılma. drop: ömrün sonunda ne kadar düştüğü, m; eksi: yükselir.
func _spray(at: Vector3, look: MagicLook, amount: int, wide: float, drop: float, size: float, life: float, plain: bool) -> void:
	if _parts.size() < MOST_PARTS:
		_play(_put(MagicKit.motes(look, MagicKit.Motion.BURST, _amount(amount, plain), wide, drop, size), at), life)


## Yerde açılan halkayla giden zerreler; yeteneğin dilimi kadar.
func _ring(at: Vector3, yaw: float, look: MagicLook, amount: int, ability: AbilityDef, height: float, size: float, life: float, plain: bool) -> void:
	if _parts.size() >= MOST_PARTS:
		return
	var ring := MagicKit.motes(look, MagicKit.Motion.RING, _amount(amount, plain), ability.radius * 0.95, height, size)
	ring.set_instance_shader_parameter(&"half_arc", ability.half_arc)
	_play(_turned(ring, at + Vector3.UP * 0.1, yaw), life)


func _flash(at: Vector3, look: MagicLook, energy: float, reach: float, life: float, plain: bool) -> void:
	if plain or Settings.current.quality == 0 or _lights >= MOST_LIGHTS:
		return
	var lamp := MagicKit.light(look, energy, reach)
	add_child(lamp)
	lamp.global_position = at
	_lights += 1
	_play(lamp, life).energy = energy


func _play(view: Node3D, life: float, follow: int = 0, offset: Vector3 = Vector3.ZERO) -> Part:
	var part := Part.new()
	part.view = view
	part.life = life
	part.follow = follow
	part.offset = offset
	_parts.append(part)
	return part


func _put(part: MeshInstance3D, at: Vector3) -> MeshInstance3D:
	add_child(part)
	part.global_position = at
	return part


func _turned(part: MeshInstance3D, at: Vector3, yaw: float) -> MeshInstance3D:
	_put(part, at)
	part.rotation.y = yaw
	return part


## Yer izini zemine koyar.
func _lay(part: MeshInstance3D, at: Vector3, yaw: float) -> MeshInstance3D:
	add_child(part)
	_settle(part, at, yaw)
	return part


## Tekerin kenarı, sekiz yönde zeminin yüksekliğine iner ya da çıkar.
func _settle(part: MeshInstance3D, at: Vector3, yaw: float) -> void:
	var radius := part.scale.x
	if arena:
		# Havada patlayan, altındaki zemini boyar.
		var floor_height := arena.ground_height(at + Vector3.UP * 0.3)
		if at.y - floor_height < 2.5:
			at.y = floor_height
		var rises: PackedFloat32Array = []
		for i in 8:
			var spot := at + Vector3(0, 0.5, -radius).rotated(Vector3.UP, yaw - i * TAU / 8.0)
			rises.append(clampf(arena.ground_height(spot) - at.y, -0.7 * radius, 0.7 * radius))
		part.set_instance_shader_parameter(&"rise_a", Vector4(rises[0], rises[1], rises[2], rises[3]))
		part.set_instance_shader_parameter(&"rise_b", Vector4(rises[4], rises[5], rises[6], rises[7]))
	part.global_position = at
	part.rotation = Vector3(0, yaw, 0)


## Aynı büyünün dumanı ve ışık taneleri.
static func _smoky(look: MagicLook) -> MagicLook:
	return _with_grain(look, MagicKit.Grain.PUFF)


static func _dotted(look: MagicLook) -> MagicLook:
	return _with_grain(look, MagicKit.Grain.DOT)


static func _with_grain(look: MagicLook, grain: MagicKit.Grain) -> MagicLook:
	var other := MagicLook.new()
	other.element = look.element
	other.core = look.core
	other.rim = look.rim
	other.grain = grain
	if grain == MagicKit.Grain.PUFF:
		# Duman ışımaz.
		other.core = look.rim.lerp(Color(0.86, 0.82, 0.76), 0.75)
		other.rim = look.rim.lerp(Color(0.62, 0.59, 0.55), 0.7)
	return other


## Yarıçapı 1 olan, -Z'ye bakan yatay dilim.
static func slice(half_arc: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(6, ceili(half_arc * 16.0))
	for i in steps:
		var from := lerpf(-half_arc, half_arc, float(i) / steps)
		var to := lerpf(-half_arc, half_arc, float(i + 1) / steps)
		tool.add_vertex(Vector3.ZERO)
		tool.add_vertex(Vector3(sin(from), 0, -cos(from)))
		tool.add_vertex(Vector3(sin(to), 0, -cos(to)))
	return tool.commit()
