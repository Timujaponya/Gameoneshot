class_name Danger
extends RefCounted
## Tehlikenin çevreden sezilmesi (10.9): canlı bir yuvaya yaklaşana belirsiz bir belirti gider, beceri ve deneyim onu
## netleştirir. Başkasının kurduğu tuzak yalnızca yakından seçilir. Tam teşhis yoktur.

const EVERY_TICKS := 60
enum Known { DIRECTION = 1, KIND = 2 }

var _range := 0.0
var _forget := 0.0
var _direction := 0
var _kind := 0
var _trap := 0.0
var _trap_level := 0.0
var _trap_focus := 0.0


func _init(balance: Node) -> void:
	_range = balance.num("danger.range")
	_forget = balance.num("danger.forget_range")
	_direction = int(balance.num("danger.know_direction"))
	_kind = int(balance.num("danger.know_kind"))
	_trap = balance.num("danger.trap_range")
	_trap_level = balance.num("danger.trap_per_level")
	_trap_focus = balance.num("danger.trap_focus")


func step(world: GameWorld) -> void:
	if world.combat.tick % EVERY_TICKS != 0:
		return
	for id in world.players:
		var player := world.players[id]
		var s := world.combat.fighters[id]
		if s.is_down() or player.room >= 0:
			continue
		for nest in world.layout.camps.size():
			var home := world.layout.camps[nest].spots[0]
			var away := Vector2(home.x - s.position.x, home.z - s.position.z)
			if away.length() > _forget:
				player.sensed_nests.erase(nest)
			elif away.length() < _range and not player.sensed_nests.has(nest) and not s.in_combat() \
					and world.creatures.is_nest_alive(nest):
				player.sensed_nests[nest] = true
				_warn(world, id, nest, away)


## Deneyim: daha önce ulaşılmış yuvanın sahibi, orayı bilen için bellidir.
func _warn(world: GameWorld, id: int, nest: int, away: Vector2) -> void:
	var player := world.players[id]
	var level := world.tracks.skill_of(world, id)
	var home := world.layout.camps[nest].spots[0]
	var is_known := range(world.layout.places.size()).any(func(i: int) -> bool:
		return player.chart.stages[i] >= Chart.Stage.REACHED and world.layout.places[i].position.distance_to(home) < 12.0)
	var known := (Known.DIRECTION if level >= _direction or is_known else 0) | (Known.KIND if level >= _kind or is_known else 0)
	var direction := posmod(roundi(atan2(away.x, -away.y) / (TAU / 8.0)), 8)
	var kind := FighterDef.KINDS.find(world.layout.camps[nest].creature)
	player.tell(WorldPlayer.Note.DANGER_NEAR, null, known | (direction if known & Known.DIRECTION else 0) << 2
			| (kind if known & Known.KIND else 0) << 5 | (nest % 3) << 13)


## Alan bu oyuncuya görünür mü: başkasının tuzağı yalnızca yakından seçilir.
func is_field_seen(world: GameWorld, id: int, field: Field) -> bool:
	if not field.ability.triggers:
		return true
	var owner := world.combat.lord_of(field.source)
	if owner == id or not world.combat.fighters.has(owner) or Relations.is_friend(world.combat.fighters[id], world.combat.fighters[owner]):
		return true
	var s := world.combat.fighters[id]
	var reach := _trap + _trap_level * world.tracks.skill_of(world, id) + (_trap_focus if s.focusing else 0.0)
	return field.position.distance_to(s.position) < reach
