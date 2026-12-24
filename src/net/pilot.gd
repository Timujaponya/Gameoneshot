class_name Pilot
extends RefCounted
## Deneme botunun yol tarifi: sur ve duvar olan haritada hedefe giden yolun sıradaki noktası. Yol ağı olmayan eski
## haritalarda hedefin kendisini verir.

## Noktaya bu kadar yaklaşınca sonrakine geçilir.
const NEXT := 1.6
## Yoldan bu kadar kopunca ya da hedef bu kadar oynayınca yeniden aranır.
const LOST := 12.0
const MOVED := 3.0
## Yol bulunamayınca yeniden aramadan önce beklenen adım.
const PATIENCE := 300

var _land: Roads.Land
var _wish := Roads.Wish.new()
var _way: PackedVector2Array = []
var _leg := 0
var _goal := Vector3.INF
var _wait := 0


func _init(layout: RegionLayout, risk: RiskZones) -> void:
	_land = Roads.Land.new(layout, risk)
	_wish.margin = 0.5
	_wish.nest_gap = 16.0


func next(from: Vector3, goal: Vector3) -> Vector3:
	if _land.layout.roads == null:
		return goal
	_wait -= 1
	var at := Vector2(from.x, from.z)
	var is_lost := _leg < _way.size() and at.distance_to(_way[_leg]) > LOST
	if goal.distance_to(_goal) > MOVED or (_wait <= 0 and (is_lost or _way.is_empty())):
		_goal = goal
		_way = Roads.find(_land, from, goal, _wish)
		_leg = 0
		_wait = PATIENCE
	while _leg < _way.size() and at.distance_to(_way[_leg]) < NEXT:
		_leg += 1
	return goal if _leg >= _way.size() else Vector3(_way[_leg].x, 0, _way[_leg].y)
