class_name Slumber
extends RefCounted
## Yakınında oyuncu kalmadığı için savaşçısı kaldırılan yaralının hâli (docs/WORLD.md D.2). Uyanınca geri konur; yarası
## uykuda da kapanır, yoksa uzaklaşıp dönen, yanında bekleyenden kârlı çıkardı.

var _since := 0
var _health := 0.0
var _wounds: PackedFloat32Array = []
## Bölgelerine almış olduğu hasar: ganimetin sağlamlığı buna bakar (B10).
var _zones: PackedFloat32Array = []


## Savaşçıyı kaldırır; canı tamsa null döner.
static func begin(combat: CombatWorld, id: int) -> Slumber:
	var s := combat.fighters[id]
	var made: Slumber = null
	if s.health < combat.defs[id].health:
		made = Slumber.new()
		made._since = combat.tick
		made._health = s.health
		made._wounds = s.wounds
		made._zones = combat.zone_damage[id]
	combat.remove_fighter(id)
	return made


## Yeni kurulmuş savaşçıya yarasını geri verir.
func end(combat: CombatWorld, id: int) -> void:
	var s := combat.fighters[id]
	var ticks := combat.tick - _since
	s.wounds = _wounds
	FighterStep.recover(s, ticks, 0, combat.rules)
	s.health = minf(s.health, _health + s.health * combat.rules.rest_health_fraction * CombatRules.DT * ticks)
	combat.zone_damage[id] = _zones
