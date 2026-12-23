class_name ResourceNodes
extends RefCounted
## Toplanan kaynaklar: maden damarı, kereste, bitki (B12 Toplama). Tükenen damar bir süre sonra başka bir uygun yerde
## açılır (B17 Kaynaklar). Açık damar sayısı risk bölgesi başına sabittir, bu da para girişini sınırlar (B11).

class Vein:
	var left := 0
	var is_rich := false


## Açık damarlar: RegionLayout.sites sırası -> damar.
var active: Dictionary[int, Vein] = {}

## Yeniden açılma süresi mevsime uyar (B17); verilmezse uymaz.
var climate: Climate

var _balance: Node
var _sites: Array[RegionLayout.Site] = []
## Yerlerin RiskZones.KEYS sırası.
var _zones: PackedInt32Array = []
var _random: RandomNumberGenerator
## Açılmayı bekleyenler: [tür, adım, tükenen yer].
var _waiting: Array[Array] = []
var _absence := 0.0


func _init(balance: Node, layout: RegionLayout, risk: RiskZones, random: RandomNumberGenerator) -> void:
	_balance = balance
	_sites = layout.sites
	_random = random
	_absence = balance.num("nodes.absence")
	for site in _sites:
		_zones.append(risk.at(site.position))
	for zone in RiskZones.KEYS.size():
		if _zones.has(zone):
			for kind in kinds():
				for i in active_count(balance, kind, zone):
					_open(kind, zone, -1, [])


## Bölgede aynı anda açık duran damar sayısı.
static func active_count(balance: Node, kind: String, zone: int) -> int:
	return int(balance.num("nodes.%s.active.%s" % [kind, RiskZones.KEYS[zone]]))


func kinds() -> Array[String]:
	var found: Array[String] = []
	for site in _sites:
		if not found.has(site.kind):
			found.append(site.kind)
	return found


func step(tick: int, people: Array[FighterState]) -> void:
	for entry: Array in _waiting.duplicate():
		if entry[1] <= tick and _open(entry[0], _zones[entry[2]], entry[2], people):
			_waiting.erase(entry)


## Damardan çıkacak eşya; damar değişmez.
func peek(site: int) -> Item:
	if not active.has(site):
		return null
	var item := Item.create(ItemCatalog.shared(_balance).by_key(_balance.text("nodes.%s.item" % _sites[site].kind)))
	item.quality = int(active[site].is_rich)
	return item


## Bir birim alındı.
func take(site: int, tick: int) -> void:
	active[site].left -= 1
	if active[site].left <= 0:
		active.erase(site)
		var kind := _sites[site].kind
		var window: Vector2 = _balance.num_range("nodes.%s.regrow_s" % kind)
		var pace := climate.factor("regrow." + kind) if climate else 1.0
		_waiting.append([kind, tick + CombatRules.to_ticks(_random.randf_range(window.x, window.y) * pace), site])


func gather_ticks(site: int, has_tool: bool) -> int:
	var seconds: float = _balance.num("nodes.%s.gather_s" % _sites[site].kind)
	return CombatRules.to_ticks(seconds * (_balance.num("nodes.tool_speed") if has_tool else 1.0))


func tool_for(site: int) -> String:
	return _balance.text("nodes.%s.tool" % _sites[site].kind)


func to_data(tick: int) -> Dictionary:
	var veins: Array = []
	for site in active:
		veins.append([site, active[site].left, active[site].is_rich])
	return {"active": veins, "waiting": _waiting.map(func(e: Array) -> Array: return [e[0], e[1] - tick, e[2]])}


func apply_data(data: Dictionary, tick: int) -> void:
	active.clear()
	_waiting.clear()
	for entry: Array in data.active:
		if int(entry[0]) < _sites.size():
			active[int(entry[0])] = _vein(int(entry[1]), entry[2])
	for entry: Array in data.waiting:
		if int(entry[2]) < _sites.size():
			_waiting.append([entry[0], tick + int(entry[1]), int(entry[2])])


## Aynı risk bölgesinde, tükenen yerden başka, boş ve kimsenin yanında durmadığı bir yer açar.
func _open(kind: String, zone: int, last: int, people: Array[FighterState]) -> bool:
	var free: Array[int] = []
	for i in _sites.size():
		var at := _sites[i].position
		if _sites[i].kind == kind and _zones[i] == zone and i != last and not active.has(i) \
				and not people.any(func(s: FighterState) -> bool: return s.position.distance_to(at) < _absence):
			free.append(i)
	if free.is_empty():
		return false
	var path := "nodes.%s." % kind
	var amount: Vector2 = _balance.num_range(path + "amount")
	active[free[_random.randi_range(0, free.size() - 1)]] = _vein(_random.randi_range(int(amount.x), int(amount.y)),
			_random.randf() < _balance.num("nodes.rich_chance." + RiskZones.KEYS[zone]))
	return true


static func _vein(left: int, is_rich: bool) -> Vein:
	var vein := Vein.new()
	vein.left = left
	vein.is_rich = is_rich
	return vein
