class_name Climate
extends RefCounted
## Takvim, mevsim, hava, sıcaklık, üşüme ve bunalma (B17 Biyomlar, iklim ve zaman). Hava, tohumdan ve saatten hesaplanır: istemci
## aynı sayıları kendisi bulur, ağdan yalnızca başlangıç gider. Etkilerini Weathering uygular.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }
## Hafiften ağıra; bir cephe her biyomda bu sıradan bir yer seçer.
enum Kind { CLEAR, OVERCAST, FOG, RAIN, STORM, DUST, ASH }

const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES: Array[String] = ["İlkbahar", "Yaz", "Sonbahar", "Kış"]
const KINDS: Array[String] = ["clear", "overcast", "fog", "rain", "storm", "dust", "ash"]
const KIND_NAMES: Array[String] = ["açık", "kapalı", "sis", "yağmur", "fırtına", "toz fırtınası", "kül yağışı"]
const FREE := -1

## Bir biyomun gökyüzü; geçişte iki havanın arasıdır.
class Air:
	var kind := Kind.CLEAR
	## Yağmur ya da kar, 0..1.
	var rain := 0.0
	## Toz ve kül, 0..1.
	var grit := 0.0
	var sight := 1.0
	var hush := 0.0
	var cold := 0.0
	## Estiği yön ve hız, m/sn (x, z).
	var wind := Vector2.ZERO
	## Zeminin ıslaklığı; yağmur dinince yavaşça kurur.
	var mud := 0.0

	func harsh() -> float:
		return maxf(rain, grit)


## 0 gece yarısı, 0.5 öğle.
var day := 0.0
## Dünya kurulalı geçen gün.
var days := 0
## Havanın tohumu; dünyayla birlikte saklanır.
var weather_seed := 1
## Kind ya da FREE: deneme için sabitlenen hava.
var held := FREE

var _day_s := 1.0
var _day_step := 0.0
var _by_biome: Dictionary[String, float] = {}
var _night_drop := 0.0
var _per_m := 0.0
var _comfort := 0.0
var _span := 1.0
var _cool_step := 0.0
var _warm_step := 0.0
var _shelter_range := 0.0
var _hot_from := 0.0
var _hot_span := 1.0
var _clothes := 0.0
var _plate := 0.0
var _heat_step := 0.0
var _rest_step := 0.0
var _balance: Node
var _season_days := 1.0
var _season_blend := 0.0
var _season_warmth: Array = []
var _spell_s := 1.0
var _blend_s := 1.0
var _snow_below := 0.0
var _kinds: Array[Air] = []
var _winds: PackedFloat32Array = []
var _still := Air.new()
## Biyom -> gökyüzü; _stamp değişince boşalır.
var _skies: Dictionary[String, Air] = {}
var _stamp := Vector3i(-1, 0, 0)


func _init(balance: Node) -> void:
	_balance = balance
	day = balance.num("climate.start")
	_day_s = balance.num("climate.day_s")
	_day_step = CombatRules.DT / _day_s
	for biome in balance.keys("climate.day"):
		_by_biome[biome] = balance.num("climate.day." + biome)
	_night_drop = balance.num("climate.night_drop")
	_per_m = balance.num("climate.per_m")
	_comfort = balance.num("climate.comfort")
	_span = balance.num("climate.span")
	_cool_step = CombatRules.DT / balance.num("climate.cool_s")
	_warm_step = CombatRules.DT / balance.num("climate.warm_s")
	_shelter_range = balance.num("climate.shelter_range")
	for key: String in ["hot_from", "hot_span", "clothes", "plate"]:
		set("_" + key, balance.num("climate." + key))
	_heat_step = CombatRules.DT / balance.num("climate.heat_s")
	_rest_step = CombatRules.DT / balance.num("climate.rest_s")
	_season_days = balance.num("seasons.length_days")
	_season_blend = balance.num("seasons.blend")
	_season_warmth = balance.list("seasons.temperature")
	_spell_s = balance.num("weather.spell_s")
	_blend_s = balance.num("weather.blend_s")
	_snow_below = balance.num("weather.snow_below")
	for key in KINDS:
		var sky := Air.new()
		sky.kind = _kinds.size() as Kind
		for field: String in ["rain", "grit", "sight", "hush", "cold"]:
			sky.set(field, balance.num("weather.kinds.%s.%s" % [key, field]))
		_kinds.append(sky)
		_winds.append(balance.num("weather.kinds.%s.wind" % key))


func advance(ticks: int = 1) -> void:
	var next := day + _day_step * ticks
	days += maxi(0, floori(next))
	day = fposmod(next, 1.0)


## 0 gündüz, 1 gece yarısı; şafak ve akşam yumuşak geçer.
func darkness() -> float:
	return smoothstep(-0.35, 0.6, cos(day * TAU))


func season() -> Season:
	return (floori(days / _season_days) % SEASONS.size()) as Season


## Takvimi o mevsimin ortasına alır (deneme için).
func set_season(wanted: Season) -> void:
	days = floori((wanted + 0.5) * _season_days)


## Mevsim sırasıyla yazılmış değerin bugünkü karşılığı; mevsim sonunda sonrakine yaklaşır.
func seasonal(values: Array) -> float:
	var at := (days + day) / _season_days
	var now := floori(at)
	return lerpf(values[now % values.size()], values[(now + 1) % values.size()], smoothstep(1.0 - _season_blend, 1.0, at - now))


## Dengedeki mevsim çarpanı; o şey mevsimden etkilenmiyorsa 1.
func factor(path: String) -> float:
	return seasonal(_balance.list("seasons." + path)) if _balance.has_value("seasons." + path) else 1.0


## Havayı sabitler; FREE bırakır.
func hold(kind: int) -> void:
	held = kind if kind >= 0 and kind < KINDS.size() else FREE


## O yerin havası. Biyomu olmayan harita (antrenman alanı), Inner Domain ve kapalı yerin içi havasızdır.
func sky_at(layout: RegionLayout, at: Vector3) -> Air:
	if not layout.has_climate() or layout.arena.is_in_room(at) or layout.arena.enclosure_at(at):
		return _still
	return sky_of(layout.biome_at(at))


## O yerin üstündeki gök; altında dam olsa da.
func sky_over(layout: RegionLayout, at: Vector3) -> Air:
	return sky_of(layout.biome_at(at)) if layout.has_climate() else _still


func sky_of(biome: String) -> Air:
	var stamp := Vector3i(floori((days + day) * _day_s), weather_seed, held)
	if stamp != _stamp:
		_stamp = stamp
		_skies.clear()
	if not _skies.has(biome):
		_skies[biome] = _make_sky(biome)
	return _skies[biome]


func _make_sky(biome: String) -> Air:
	var seconds := (days + day) * _day_s
	var spell := floori(seconds / _spell_s)
	var into := seconds - spell * _spell_s
	var share := smoothstep(0.0, _blend_s, into)
	var old_kind := kind_in(biome, spell - 1)
	var new_kind := kind_in(biome, spell)
	var old := _kinds[old_kind]
	var new := _kinds[new_kind]
	var sky := Air.new()
	sky.kind = new.kind if share >= 0.5 else old.kind
	for field: StringName in [&"rain", &"grit", &"sight", &"hush", &"cold"]:
		sky.set(field, lerpf(old.get(field), new.get(field), share))
	sky.wind = _wind_in(spell - 1, old_kind).lerp(_wind_in(spell, new_kind), share)
	sky.mud = maxf(sky.rain, old.rain * (1.0 - into / _spell_s))
	return sky


## Hava döneminin o biyomdaki türü. Zar bütün biyomlarda aynıdır; fırtına komşu biyomda açık havaya denk gelmez.
func kind_in(biome: String, spell: int) -> Kind:
	if held != FREE:
		return held as Kind
	var now := floori(maxf(0.0, spell * _spell_s / _day_s) / _season_days) % SEASONS.size()
	var chances: Array = (_balance.list("weather.chances." + biome) as Array)[now]
	var total := 0.0
	for chance: float in chances:
		total += chance
	var roll := _roll(spell, "tur") * total
	for i in chances.size():
		roll -= chances[i]
		if roll < 0.0:
			return i as Kind
	return Kind.CLEAR


func _wind_in(spell: int, kind: Kind) -> Vector2:
	return Vector2.from_angle(_roll(spell, "ruzgar") * TAU) * _winds[kind]


func _roll(spell: int, what: String) -> float:
	return rand_from_seed(hash("%d %s %d" % [weather_seed, what, spell]))[0] / 4294967296.0


func temperature(layout: RegionLayout, at: Vector3) -> float:
	return _by_biome[layout.biome_at(at)] - _night_drop * (0.5 + 0.5 * cos(day * TAU)) - _per_m * maxf(0.0, at.y) \
			+ seasonal(_season_warmth) - sky_at(layout, at).cold


## Yerin bu mevsimdeki ortalaması; saat ve hava katılmaz (yaratıkların yerleştiği iklim, B18).
func usual(layout: RegionLayout, at: Vector3) -> float:
	return _by_biome[layout.biome_at(at)] - _night_drop * 0.5 - _per_m * maxf(0.0, at.y) + seasonal(_season_warmth)


## Kar yalnızca dağlara yağar (B17); ovada kışın da yağmurdur.
func is_snow(layout: RegionLayout, at: Vector3) -> bool:
	return layout.biome_at(at) == "mountain" and temperature(layout, at) < _snow_below


## Gecenin ve havanın birlikte kapattığı görüş, 0..1.
func murk(layout: RegionLayout, at: Vector3) -> float:
	return 1.0 - (1.0 - darkness()) * sky_at(layout, at).sight


## Yerleşimde ocaklar yanar; orada üşünmez.
func is_sheltered(layout: RegionLayout, at: Vector3) -> bool:
	return layout.station_near(at, _shelter_range) >= 0


static func warmth_of(worn: Array[Item], balance: Node) -> float:
	var total := 0.0
	for item in worn:
		total += item.def.warmth if item else 0.0
	return total + Imbuement.sum(worn.map(func(item: Item) -> int: return item.code(0.0) if item else 0), &"warmth", balance)


## Bu sıcaklıkta ve bu giysiyle varılacak üşüme, [0, 1].
func chill_at(degrees: float, warmth: float) -> float:
	return clampf((_comfort - degrees - warmth) / _span, 0.0, 1.0)


## Bu sıcaklıkta varılacak bunalma, [0, 1]. Kürk ve ağır zırh burada yüktür; armor_weight tam ağır takımda 1'dir.
func heat_at(degrees: float, warmth: float, armor_weight: float) -> float:
	return clampf((degrees + warmth * _clothes + armor_weight * _plate - _hot_from) / _hot_span, 0.0, 1.0)


## Üşüme hedefe yavaş yaklaşır, ısınma daha hızlıdır; bunalma ve serinleme de öyle.
func apply(s: FighterState, chill: float, heat: float) -> void:
	s.chill = move_toward(s.chill, chill, _cool_step if chill > s.chill else _warm_step)
	s.heat = move_toward(s.heat, heat, _heat_step if heat > s.heat else _rest_step)


func clock_text() -> String:
	var minutes := int(day * 24.0 * 60.0) / 10 * 10
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func sky_text(layout: RegionLayout, at: Vector3) -> String:
	var sky := sky_at(layout, at)
	if sky.rain > 0.0 and sky.kind in [Kind.RAIN, Kind.STORM] and is_snow(layout, at):
		return "kar" if sky.kind == Kind.RAIN else "tipi"
	return KIND_NAMES[sky.kind]
