class_name Senses
extends RefCounted
## Yaratıkların ve muhafızların algısı (B17 Gizlilik ve farkındalık, B14): mesafe, ışık, hareket, ekipman sesi, örtü ve hava.
## Görünürlük bir çarpandır; bakanın kendi fark etme uzaklığıyla çarpılır.

const MOVING := 0.6

var _combat: CombatWorld
var _climate: Climate
var _camps: Campsites
var _layout: RegionLayout
var _dark := 1.0
## Mağaranın gündüz de süren karanlığı, 0..1.
var _cave := 0.0
var _still := 1.0
var _sprint := 1.0
var _noise := 0.0
var _behind := 1.0
var _shelter := 0.0
## Mounts.KEYS sırasıyla bineğin görünürlük çarpanı (B17: katır uzaktan göze çarpar).
var _mounts: PackedFloat32Array = []


func _init(balance: Node, combat: CombatWorld, climate: Climate, camps: Campsites, layout: RegionLayout) -> void:
	_combat = combat
	_climate = climate
	_camps = camps
	_layout = layout
	for key: String in ["dark", "cave", "still", "sprint", "noise", "behind"]:
		set("_" + key, balance.num("senses." + key))
	_shelter = balance.num("climate.shelter_range")
	for key in Mounts.KEYS:
		_mounts.append(balance.num("mounts.kinds.%s.seen" % key))


## Koşma payı dışındaki görünürlük. sprint: bakanın koşana verdiği pay.
func visibility(s: FighterState, sprint: float = _sprint) -> float:
	return measure(s, _combat.defs.get(s.id), 0.0 if _camps.is_warm(s.position) else gloom(_layout, _climate, s.position), sprint, _climate.sky_at(_layout, s.position))


## Işıksız yerin karanlığı, 0..1: ocaklı yapı ve yerleşim aydınlık, mağara gündüz de loştur.
func gloom(layout: RegionLayout, climate: Climate, at: Vector3) -> float:
	var shell := layout.arena.enclosure_at(at)
	if shell and shell.has_hearth or layout.station_near(at, _shelter) >= 0:
		return 0.0
	return maxf(climate.darkness(), _cave) if shell and shell.is_cave() else climate.darkness()


## İstemci kendi görünürlüğünü göstermek için de bunu kullanır.
func measure(s: FighterState, def: FighterDef, darkness: float, sprint: float = _sprint, sky: Climate.Air = null) -> float:
	# Sis, yağış ve toz görüntüyü örter; yağmurun ve rüzgârın sesi de zırhınkini bastırır.
	var seen := lerpf(1.0, _dark, darkness) * (sky.sight if sky else 1.0)
	var steed := s.mount - 1 if s.mount != 0 else (Mounts.KEYS.find(FighterDef.KINDS[s.kind]) if Mounts.is_beast(s.id) else -1)
	if steed >= 0:
		seen *= _mounts[steed]
	var noise := _noise * (1.0 - sky.hush if sky else 1.0)
	if Vector2(s.velocity.x, s.velocity.z).length() < MOVING:
		return seen * (1.0 if s.in_combat() else _still)
	# Ses karanlıkta da duyulur.
	return seen * (sprint if s.sprinting else 1.0) + (noise * def.armor_weight if def else 0.0)


## Bakan, s'yi fark eder mi. reach: iyi ışıkta yürüyen birini gördüğü uzaklık.
func notices(me: FighterState, s: FighterState, reach: float, behind: float = _behind, sprint: float = _sprint) -> bool:
	reach *= visibility(s, sprint)
	if me.angle_to_point(s.position) > deg_to_rad(100.0):
		reach *= behind
	return me.position.distance_to(s.position) <= reach and not _combat.is_hidden(s) and has_line(me.position, s.position)


func has_line(from: Vector3, to: Vector3) -> bool:
	var eye := Vector3.UP * BodyZones.EYE_HEIGHT
	return _layout.arena.first_hit(from + eye, to + eye, true) == null
