class_name MusicMood
extends RefCounted
## Oyuncunun hâline göre çalacak parçayı seçer (B20). Yalnızca oyuncunun zaten bildiğinden okur: nerede durduğu, saat ve
## kendisine değen vuruşlar. Çevredekilere hiç bakmaz; müzik gizlenen birini ele vermez (B17 Gizlilik).

const NONE := &""
const FIGHT := &"fight"
const BOSS := &"boss"
const TOWN := &"town"
const NIGHT := &"night"
const DEEP := &"deep"
const HOME := &"home"
## Vuruş olayı, dövüşte olunduğu bilgisinden önce gelebilir; bu kadar adım beklenir.
const GRACE := 60

## Kendisine değen ya da değdirdiği son vuruşun parçası; dövüş bitince NONE.
var battle := NONE

var _grace := 0

var _layout: RegionLayout
var _towns: Array[RegionLayout.Place] = []
var _harmless: Array
var _bosses: Array
var _night_from := 0.0
var _by_biome: Dictionary[String, StringName] = {}


func _init(balance: Node, layout: RegionLayout) -> void:
	_layout = layout
	_harmless = balance.list("music.harmless")
	_bosses = balance.list("music.bosses")
	_night_from = balance.num("music.night_from")
	for biome: String in balance.keys("music.biomes"):
		_by_biome[biome] = StringName(balance.text("music.biomes." + biome))
	var names: Dictionary[String, bool] = {}
	for station in layout.stations:
		names[station.town] = true
	_towns = layout.places.filter(func(place: RegionLayout.Place) -> bool: return names.has(place.name))


## defs'te olmayan taraf, görünmeyen bir saldırgandır: vurulan oyuncu dövüşte olduğunu bilir.
func hear(event: CombatEvent, player_id: int, defs: Dictionary[int, FighterDef]) -> void:
	if not event.type in [CombatEvent.Type.HIT, CombatEvent.Type.BLOCKED, CombatEvent.Type.PARRIED, CombatEvent.Type.GRABBED]:
		return
	if event.source == event.target or not player_id in [event.source, event.target]:
		return
	_grace = GRACE
	var other := event.target if event.source == player_id else event.source
	var kind := FighterDef.KINDS[defs[other].kind] if defs.has(other) else ""
	if _bosses.has(kind):
		battle = BOSS
	elif battle == NONE and not _harmless.has(kind):
		battle = FIGHT


func piece_for(me: FighterState, climate: Climate) -> StringName:
	_grace = maxi(0, _grace - 1)
	if me.is_down() or (not me.in_combat() and _grace == 0):
		battle = NONE
	if me.is_down():
		return NONE
	return battle if battle != NONE else place_piece(me.position, climate)


func place_piece(at: Vector3, climate: Climate) -> StringName:
	if _layout.arena.is_in_room(at):
		return HOME if _layout.arena.is_haven(at) else DEEP
	var shell := _layout.arena.enclosure_at(at)
	if (shell and shell.is_cave()) or _layout.lairs.any(func(lair: RegionLayout.Lair) -> bool:
			return not lair.is_closed() and _is_within(at, lair.position, lair.radius)):
		return DEEP
	if _towns.any(func(place: RegionLayout.Place) -> bool: return _is_within(at, place.position, place.radius)):
		return TOWN
	# Saati ve havası olmayan antrenman alanı hep alacakaranlıktır.
	if not _layout.has_climate() or climate.darkness() > _night_from:
		return NIGHT
	return _by_biome.get(_layout.biome_at(at), NIGHT)


static func _is_within(at: Vector3, middle: Vector3, radius: float) -> bool:
	return Vector2(at.x - middle.x, at.z - middle.z).length_squared() < radius * radius
