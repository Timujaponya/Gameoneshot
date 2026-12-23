class_name Cartography
extends RefCounted
## Keşif kuralları (B16): haritanın açılması, adlı yerlerin aşamaları, tek seferlik XP ve dünyadaki ilk keşifler.

class First:
	## Keşfi yapan kişi ya da ekip (10.22). Kalıcı güç vermez.
	var accounts: Array[String] = []
	## Dünyanın kaçıncı günü.
	var day := 0


const EVERY_TICKS := 15

## RegionLayout.places sırası -> ilk araştıran.
var firsts: Dictionary[int, First] = {}
var side := 0

var _layout: RegionLayout
var _risk: RiskZones
var _cell := 1.0
var _reveal := 0.0
var _seen := 0.0
var _lookout := 0.0
var _share := 0.0
var _xp: Array = []
var _zone_xp: PackedFloat32Array = []


func _init(balance: Node, layout: RegionLayout, risk: RiskZones) -> void:
	_layout = layout
	_risk = risk
	_cell = balance.num("exploration.cell")
	side = side_of(layout, balance)
	_reveal = balance.num("exploration.reveal")
	_seen = balance.num("exploration.seen")
	_lookout = balance.num("exploration.lookout")
	_share = balance.num("exploration.share")
	_xp = balance.list("exploration.xp")
	for zone in RiskZones.KEYS:
		_zone_xp.append(balance.num("exploration.zone_xp." + zone))


## Haritanın bir kenarındaki kare sayısı.
static func side_of(layout: RegionLayout, balance: Node) -> int:
	return ceili(layout.arena.half_extent * 2.0 / balance.num("exploration.cell"))


## Karenin dünyadaki ortası (x, z).
func center_of(cell: int) -> Vector2:
	return Vector2(cell % side + 0.5, cell / side + 0.5) * _cell - Vector2.ONE * _layout.arena.half_extent


func new_chart() -> Chart:
	var chart := Chart.new()
	chart.cells.resize(side * side)
	chart.stages.resize(_layout.places.size())
	return chart


## Yürüyen oyuncunun çevresini açar; yeni ulaştığı yerleri bildirir.
func walk(player: WorldPlayer, at: Vector3) -> void:
	_open(player.chart, at, _reveal, Chart.Cell.WALKED)
	for i in _layout.places.size():
		var place := _layout.places[i]
		var distance := Vector2(at.x - place.position.x, at.z - place.position.z).length()
		if distance < place.radius:
			advance(player, i, Chart.Stage.REACHED)
		elif distance < _seen:
			advance(player, i, Chart.Stage.SEEN)


## Yeri bu aşamaya getirir; daha önce geldiyse false. Her aşamanın XP'si bir kez verilir (10.24).
func advance(player: WorldPlayer, place: int, stage: Chart.Stage) -> bool:
	if player.chart.stages[place] >= stage:
		return false
	player.chart.stages[place] = stage
	player.is_chart_changed = true
	var xp := xp_for(place, stage)
	player.chart.xp += xp
	if stage >= Chart.Stage.REACHED:
		var notes: Array[WorldPlayer.Note] = [WorldPlayer.Note.PLACE_REACHED, WorldPlayer.Note.PLACE_RESEARCHED, WorldPlayer.Note.SECRET_FOUND]
		player.tell_place(notes[stage - Chart.Stage.REACHED], place, xp)
	return true


func xp_for(place: int, stage: Chart.Stage) -> int:
	return roundi(_xp[stage] * _zone_xp[_risk.at(_layout.places[place].position)])


## Araştırmanın sonucu. finders: araştıran ve yanındaki grubu (10.21).
func research(place: int, finders: Array[WorldPlayer], day: int) -> bool:
	var stage: Chart.Stage = finders[0].chart.stages[place] + 1
	for finder in finders:
		# Grup arkadaşı yalnızca kendi ulaştığı yerin araştırmasından yararlanır.
		if finder.chart.stages[place] == stage - 1:
			advance(finder, place, stage)
			if stage == Chart.Stage.RESEARCHED and _layout.places[place].is_lookout:
				look_around(finder, _layout.places[place].position)
	if stage != Chart.Stage.RESEARCHED or firsts.has(place):
		return false
	var first := First.new()
	first.day = day
	for finder in finders:
		if finder.account:
			first.accounts.append(finder.account)
	firsts[place] = first
	return true


## Kule ve zirveden bakış: arazi kısmen açılır, yerler yalnızca görülmüş sayılır (10.11).
func look_around(player: WorldPlayer, at: Vector3) -> void:
	_open(player.chart, at, _lookout, Chart.Cell.FAR)
	for i in _layout.places.size():
		if _layout.places[i].position.distance_to(at) < _lookout:
			advance(player, i, Chart.Stage.SEEN)
	player.is_chart_changed = true


func shares(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < _share


func _open(chart: Chart, at: Vector3, radius: float, value: Chart.Cell) -> void:
	var half := _layout.arena.half_extent
	var center := Vector2(at.x + half, at.z + half) / _cell
	var reach := radius / _cell
	for z in range(maxi(0, floori(center.y - reach)), mini(side, ceili(center.y + reach))):
		for x in range(maxi(0, floori(center.x - reach)), mini(side, ceili(center.x + reach))):
			if Vector2(x + 0.5, z + 0.5).distance_to(center) < reach:
				chart.mark(x + z * side, value)
