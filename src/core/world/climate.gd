class_name Climate
extends RefCounted
## Günün saati, sıcaklık ve üşüme (B17 Biyomlar, iklim ve zaman). İstemci aynı hesabı göstermek için kullanır.
## Üşüme can götürmez; stamina ve can yenilenmesini kademeli düşürür.

## 0 gece yarısı, 0.5 öğle.
var day := 0.0
## Dünya kurulalı geçen gün.
var days := 0

var _day_step := 0.0
var _by_biome: Dictionary[String, float] = {}
var _night_drop := 0.0
var _per_m := 0.0
var _comfort := 0.0
var _span := 1.0
var _cool_step := 0.0
var _warm_step := 0.0
var _shelter_range := 0.0


func _init(balance: Node) -> void:
	day = balance.num("climate.start")
	_day_step = CombatRules.DT / balance.num("climate.day_s")
	for biome in balance.keys("climate.day"):
		_by_biome[biome] = balance.num("climate.day." + biome)
	_night_drop = balance.num("climate.night_drop")
	_per_m = balance.num("climate.per_m")
	_comfort = balance.num("climate.comfort")
	_span = balance.num("climate.span")
	_cool_step = CombatRules.DT / balance.num("climate.cool_s")
	_warm_step = CombatRules.DT / balance.num("climate.warm_s")
	_shelter_range = balance.num("climate.shelter_range")


func advance(ticks: int = 1) -> void:
	var next := day + _day_step * ticks
	days += maxi(0, floori(next))
	day = fposmod(next, 1.0)


## 0 gündüz, 1 gece yarısı; şafak ve akşam yumuşak geçer.
func darkness() -> float:
	return smoothstep(-0.35, 0.6, cos(day * TAU))


func temperature(layout: RegionLayout, at: Vector3) -> float:
	return _by_biome[layout.biome_at(at)] - _night_drop * (0.5 + 0.5 * cos(day * TAU)) - _per_m * maxf(0.0, at.y)


## Yerleşimde ocaklar yanar; orada üşünmez.
func is_sheltered(layout: RegionLayout, at: Vector3) -> bool:
	return layout.station_near(at, _shelter_range) >= 0


static func warmth_of(worn: Array[Item]) -> float:
	var total := 0.0
	for item in worn:
		total += item.def.warmth if item else 0.0
	return total


## Bu sıcaklıkta ve bu giysiyle varılacak üşüme, [0, 1].
func chill_at(degrees: float, warmth: float) -> float:
	return clampf((_comfort - degrees - warmth) / _span, 0.0, 1.0)


## Üşüme hedefe yavaş yaklaşır, ısınma daha hızlıdır.
func apply(s: FighterState, goal: float) -> void:
	s.chill = move_toward(s.chill, goal, _cool_step if goal > s.chill else _warm_step)


func clock_text() -> String:
	var minutes := int(day * 24.0 * 60.0) / 10 * 10
	return "%02d:%02d" % [minutes / 60, minutes % 60]
