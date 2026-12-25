class_name Herds
extends RefCounted
## Sıradan yaratığın nüfusu (B18): yuvanın beslediği sayı bölgeye, avlanmaya, iklime ve mevsime göre değişir; kalabalık
## yuvadan boşalana göçülür. Göçen sürü dünyada gerçekten yürür, yolda görülür ve avlanır. Bosslar ve zindanlar buraya girmez:
## bossun doğuş penceresi sabittir, zindanı özü besler (Dungeons).

enum State { THIN, CROWDED, MOVING }
const SECOND := 60
## Göç yolunun geçilebilirliği bu aralıklarla sınanır, m.
const LOOK_AHEAD := 12.0
## Düz yol kapalıysa denenen kavisler: yolun ortası, boyunun bu katı kadar yana kayar.
const BENDS: Array[float] = [0.0, 0.2, -0.2, 0.4, -0.4]
## Sürünün önündeki nokta, yaratık bu kadar yaklaşmadan ilerlemez, m.
const LEAD := 4.0


class Herd:
	var nest := 0
	var creature := ""
	var home := Vector3.ZERO
	## Haritadaki yer sayısı.
	var slots := 0
	## Yuvanın beslediği yaratık; kesri büyüyen yavrudur.
	var stock := 0.0
	var zone := 0
	var place := ""
	## Tanıyanların en son duyduğu hâli; -1 olağan.
	var told := -1

	func wanted() -> int:
		return roundi(stock)

	func ratio() -> float:
		return stock / slots


class Trek:
	## Yoldaki yaratık. Creatures.Spot.home onunla yürür.
	var line: PackedVector3Array = []
	var walked := 0.0
	var length := 0.0
	var offset := Vector3.ZERO


## Yuva sırası (RegionLayout.camps) -> sürüsü.
var all: Dictionary[int, Herd] = {}

var _balance: Node
var _layout: RegionLayout
var _creatures: Creatures
var _climate: Climate
var _risk: RiskZones
var _random := RandomNumberGenerator.new()
var _kill_cost := 0.0
var _least := 0.0
var _crowd := 0.0
var _refill := 0.0
var _speed := 0.0
var _every := 0
var _zone_pace: PackedFloat32Array = []


func _init(balance: Node, layout: RegionLayout, creatures: Creatures, climate: Climate, risk: RiskZones, random_seed: int) -> void:
	_balance = balance
	_layout = layout
	_creatures = creatures
	_climate = climate
	_risk = risk
	_random.seed = random_seed + 611
	_kill_cost = num("kill_cost")
	_least = num("least")
	_crowd = num("crowd")
	_refill = num("refill_s")
	_speed = num("trek.speed")
	_every = CombatRules.to_ticks(num("trek.every_s"))
	for zone in RiskZones.KEYS:
		_zone_pace.append(num("zone_pace." + zone))
	creatures.herds = self
	for nest in layout.camps.size():
		if not creatures.is_free_nest(nest):
			continue
		var herd := Herd.new()
		herd.nest = nest
		herd.creature = layout.camps[nest].creature
		herd.home = layout.camps[nest].spots[0]
		herd.slots = layout.camps[nest].spots.size()
		herd.zone = risk.at(herd.home)
		herd.place = layout.place_name_at(herd.home)
		all[nest] = herd
	reset()


func num(key: String) -> float:
	return _balance.num("herds." + key)


## Her yuva bugünkü mevsimin beslediği sayıya gelir.
func reset() -> void:
	for herd: Herd in all.values():
		herd.stock = capacity(herd)
		_thin_out(herd)


## Yuvanın bu mevsim besleyebildiği yaratık. Türün sevdiği sıcaklıktan uzaklaştıkça azalır.
func capacity(herd: Herd) -> float:
	return maxf(_least, herd.slots * fit(herd.creature, herd.home))


func fit(creature: String, at: Vector3) -> float:
	if not _layout.has_climate() or not _balance.has_value("herds.likes." + creature):
		return 1.0
	var likes: Vector2 = _balance.num_range("herds.likes." + creature)
	var degrees := _climate.usual(_layout, at)
	var away := maxf(0.0, maxf(likes.x - degrees, degrees - likes.y))
	return lerpf(num("best_fit"), num("worst_fit"), minf(1.0, away / num("fit_span")))


## Yuvaya bir yaratık daha doğabilir mi. awaited: doğması beklenenler.
func has_room(nest: int, awaited: int = 0) -> bool:
	return not all.has(nest) or _creatures.living(nest) + awaited < all[nest].wanted()


## Öldürülen, yuvadan gider; ama her ölüm nüfusu yalnızca biraz düşürür, gerisini yavrular doldurur.
func lose(nest: int) -> void:
	if all.has(nest):
		all[nest].stock = maxf(minf(_least, all[nest].stock), all[nest].stock - _kill_cost)


## Açlık ve korku: kalabalık yuva açtır, uzaktan saldırır; kırılmış sürü ürkektir, dibine gelineni fark eder.
func mood(nest: int) -> float:
	if not all.has(nest):
		return 1.0
	var over := all[nest].ratio() - 1.0
	return 1.0 + over * (num("hungry") if over > 0.0 else num("wary"))


func step(world: GameWorld) -> void:
	for spot in _creatures.travellers():
		_walk(world, spot)
	if world.combat.tick % SECOND != 0:
		return
	for herd: Herd in all.values():
		var goal := capacity(herd)
		var pace := goal / _refill * _zone_pace[herd.zone] / _climate.factor("respawn")
		herd.stock = move_toward(herd.stock, goal, pace)
		_thin_out(herd)
		_tell(world, herd)
	if world.combat.tick % _every == 0:
		_migrate(world)


## Mevsimi geçen yuvanın fazlası dağılır; bunu yalnızca bakan yokken yapar.
func _thin_out(herd: Herd) -> void:
	for spot in _creatures.members(herd.nest, true):
		if _creatures.living(herd.nest) <= herd.wanted():
			return
		if spot.is_alive and not spot.is_awake and spot.trek == null:
			_creatures.withdraw(spot)


# ---- Göç

## Tür başına bir sürü: en kalabalık yuvadan en boş olana.
func _migrate(world: GameWorld) -> void:
	var pairs: Dictionary[String, Array] = {}
	for from: Herd in all.values():
		for to: Herd in all.values():
			var gap := from.stock / capacity(from) - to.stock / capacity(to)
			if from != to and from.creature == to.creature and gap >= num("trek.gap") and from.home.distance_to(to.home) < num("trek.range"):
				pairs.get_or_add(from.creature, []).append([gap, from, to])
	for creature in pairs:
		pairs[creature].sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for pair: Array in pairs[creature]:
			if set_out(world, pair[1], pair[2]):
				break


## Sürünün bir bölümünü yola çıkarır. Yol kapalıysa, kimse gidemiyorsa ya da orada yer yoksa false.
func set_out(world: GameWorld, from: Herd, to: Herd) -> bool:
	var leaving := _creatures.members(from.nest, true).filter(func(spot: Creatures.Spot) -> bool: return spot.is_alive and not spot.is_awake and spot.trek == null)
	var free := _creatures.members(to.nest, true).filter(func(spot: Creatures.Spot) -> bool: return not spot.is_alive and spot.body_until == 0)
	var count := mini(mini(leaving.size(), free.size()), int(num("trek.party")))
	count = mini(count, floori(from.stock - _least))
	count = mini(count, floori(to.slots * _crowd - to.stock))
	if count < 1:
		return false
	var line := way(from.home, to.home)
	if line.is_empty():
		return false
	from.stock -= count
	to.stock += count
	for i in count:
		_creatures.withdraw(leaving[i])
		var trek := _trek_on(line, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * (1.6 if count > 1 else 0.0))
		_creatures.send(free[i], trek, _on_way(trek))
	_spread_word(world, from, State.MOVING, to.place)
	return true


func _trek_on(line: PackedVector3Array, offset: Vector3) -> Trek:
	var trek := Trek.new()
	trek.line = line
	trek.offset = offset
	for i in range(1, line.size()):
		trek.length += _flat(line[i - 1]).distance_to(_flat(line[i]))
	return trek


## Yerleşimden, kendi bölgesinden yumuşak topraktan ve kapalı yerden geçmeyen yol; yoksa boş (B18: güç bölge temellidir).
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var zone := mini(_risk.at(from), _risk.at(to))
	var side := (to - from).cross(Vector3.UP)
	for bend in BENDS:
		var line: PackedVector3Array = [from]
		if bend != 0.0:
			line.append((from + to) * 0.5 + side * bend)
		line.append(to)
		if range(1, line.size()).all(func(i: int) -> bool: return _is_open(line[i - 1], line[i], zone)):
			return line
	return []


func _is_open(from: Vector3, to: Vector3, zone: int) -> bool:
	var arena := _layout.arena
	var parts := maxi(1, ceili(from.distance_to(to) / LOOK_AHEAD))
	for i in range(1, parts):
		var at := from.lerp(to, float(i) / parts)
		at.y = arena.base_height(at.x, at.z)
		if maxf(absf(at.x), absf(at.z)) > arena.half_extent - 8.0 or _risk.at(at) < zone or arena.enclosure_at(at + Vector3.UP * 0.5) \
				or _layout.station_near(at, num("trek.town_gap")) >= 0 \
				or _layout.bind_points.any(func(point: RegionLayout.BindPoint) -> bool: return point.position.distance_to(at) < num("trek.town_gap")):
			return false
	return true


func _walk(world: GameWorld, spot: Creatures.Spot) -> void:
	var trek := spot.trek
	if spot.is_awake:
		# Dövüşen ya da geride kalan beklenir; görünen sürü sıçramaz.
		var me := world.combat.fighters[spot.id]
		if spot.brain.target_id >= 0 or _flat(me.position).distance_to(_flat(spot.home)) > LEAD:
			return
	trek.walked += _speed * CombatRules.DT
	if trek.walked >= trek.length:
		_creatures.settle(spot)
	else:
		_creatures.move_home(spot, _on_way(trek))


func _on_way(trek: Trek) -> Vector3:
	var left := trek.walked
	var at := trek.line[-1]
	for i in range(1, trek.line.size()):
		var part := _flat(trek.line[i - 1]).distance_to(_flat(trek.line[i]))
		if left < part:
			at = trek.line[i - 1].lerp(trek.line[i], left / part)
			break
		left -= part
	at += trek.offset
	at.y = _layout.arena.base_height(at.x, at.z)
	return _layout.arena.push_out(at, 0.7, 2.0)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


# ---- Haber

func _tell(world: GameWorld, herd: Herd) -> void:
	var now := -1
	if herd.slots > 1 and herd.ratio() <= num("thin_below"):
		now = State.THIN
	elif herd.ratio() >= num("crowded_from"):
		now = State.CROWDED
	if now != herd.told:
		herd.told = now
		if now >= 0:
			_spread_word(world, herd, now as State, herd.place)


## Sürünün hâlini ekranda bir gösterge değil, yakın yerleşimin avcısı ve hancısı söyler (B17 Bilgi dünyadan gelir).
func _spread_word(world: GameWorld, herd: Herd, news: State, place: String) -> void:
	world.folk.hear_herd(world, herd.home, place, news | FighterDef.KINDS.find(herd.creature) << 2)


# ---- Deneme (Admin)

func nearest(at: Vector3) -> Herd:
	var best: Herd = null
	for herd: Herd in all.values():
		if best == null or herd.home.distance_to(at) < best.home.distance_to(at):
			best = herd
	return best


## Sürüyü seyreltir ya da kalabalıklaştırır; görünür olması için bekletmez.
func force(herd: Herd, share: float) -> void:
	herd.stock = maxf(_least, herd.slots * share)
	for spot in _creatures.members(herd.nest):
		if spot.trek:
			continue
		if spot.is_alive and _creatures.living(herd.nest) > herd.wanted():
			_creatures.withdraw(spot)
		elif not spot.is_alive and has_room(herd.nest):
			_creatures.revive(spot)


## En yakın, yolu açık iki yuva arasında göçü hemen başlatır; yola çıkanlardan birini döndürür.
func force_trek(world: GameWorld, at: Vector3) -> Creatures.Spot:
	var herds := all.values()
	herds.sort_custom(func(a: Herd, b: Herd) -> bool: return a.home.distance_to(at) < b.home.distance_to(at))
	for from: Herd in herds:
		for to: Herd in herds:
			if from == to or from.creature != to.creature or way(from.home, to.home).is_empty():
				continue
			force(from, _crowd)
			force(to, 0.0)
			for spot in _creatures.members(from.nest):
				_creatures.lull(spot)
			if set_out(world, from, to):
				return _creatures.travellers()[-1]
	return null


# ---- Kayıt

## Yuvalar türü ve yeriyle yazılır; dünya büyüyünce sıraları kayar.
static func _key(herd: Herd) -> String:
	return "%s %d %d" % [herd.creature, roundi(herd.home.x), roundi(herd.home.z)]


func to_data() -> Dictionary:
	var rows := {}
	for herd: Herd in all.values():
		rows[_key(herd)] = [herd.stock, herd.told]
	var treks: Array = []
	for spot in _creatures.travellers():
		var line: Array = []
		for at in spot.trek.line:
			line.append([at.x, at.y, at.z])
		treks.append([_key(all[spot.nest]), _creatures.members(spot.nest).find(spot), spot.trek.walked, spot.trek.offset.x, spot.trek.offset.z, line])
	return {"nests": rows, "treks": treks}


## Eski kayıtta sürü yoktur; yuvalar mevsimin sayısıyla başlar.
func apply_data(data: Dictionary) -> void:
	var rows: Dictionary = data.get("nests", {})
	var treks: Array = data.get("treks", [])
	for herd: Herd in all.values():
		var row: Array = rows.get(_key(herd), [])
		herd.stock = clampf(row[0], minf(_least, herd.slots), herd.slots * _crowd) if row else capacity(herd)
		herd.told = int(row[1]) if row else -1
		for one: Array in treks:
			var spots := _creatures.members(herd.nest)
			if one[0] == _key(herd) and int(one[1]) < spots.size():
				var line: PackedVector3Array = []
				for at: Array in one[5]:
					line.append(Vector3(at[0], at[1], at[2]))
				var trek := _trek_on(line, Vector3(one[3], 0, one[4]))
				trek.walked = one[2]
				_creatures.withdraw(spots[int(one[1])])
				_creatures.send(spots[int(one[1])], trek, _on_way(trek))
		_thin_out(herd)
