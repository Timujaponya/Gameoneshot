class_name TraderBot
extends RefCounted
## Üretim döngüsünü oynayan deneme oyuncusu (--bot=trader): toplar, üretir, tüccara satar, pazara ilan verir, başkasının
## ilanını alır. Oyuncunun elindekinden fazlasını bilmez; istekleri de aynı iletilerle yollar. Kavga ve ölümde ExplorerBot oynar.

const Op := GameWorld.Op
const FOE_RANGE := 9.0
## Bir istekten sonra yanıtı beklediği adım.
const PAUSE := 40
## Bu yakınlıkta görünmeyen damar boştur.
const SEEN_RANGE := 20.0
## Yuvaya bu kadar yakın damara gitmez.
const CAMP_RANGE := 16.0
const UNSEEN_COST := 200.0
## Bir damara varmak ve toplamak için tanınan adım; engele takılınca başka yere gider.
const GIVE_UP := 60 * 25
const STUCK := 100

## Toplama: [damar türü, eşya, adet]. İş yeri: [iş yeri, istekler]; istek: [iş, eşya, adet ya da bedel].
const ROUND: Array[Array] = [
	["herb", "herb", 6], ["timber", "wood", 4], ["iron", "iron_ore", 4],
	["cauldron", [["craft", "small_potion", 2]]],
	["forge", [["craft", "iron_ingot", 2], ["craft", "iron_axe", 1]]],
	["merchant", [["sell", "iron_ingot", 1], ["sell", "small_potion", 1]]],
	["terminal", [["list", "iron_axe", 12], ["wait", "", 1200], ["buy", "", 1], ["wait", "", 1000], ["collect", "", 1]]],
]

var rounds := 0

var _balance: Node
var _fighter: ExplorerBot
var _steering := Steering.new()
var _pilot: Pilot
var _task := 0
## Bu iş yerinde yapılacak kalan istekler.
var _orders: Array = []
var _is_opened := false
var _wait := 0
## Gidilen kaynak yeri; -1 ise seçilmedi.
var _site := -1
var _walked := 0
## Son bakılan yer ve ne zamandır orada; kaya arkasında kalınca yana açılmak için.
var _last_at := Vector3.ZERO
var _still := 0
var _detour := 0
var _side := 1.0
## Boş bulunan kaynak yerleri; başka yere bakılsın diye.
var _visited: Dictionary[int, bool] = {}


func _init(balance: Node, fighter: ExplorerBot) -> void:
	_balance = balance
	_fighter = fighter


func think(client: MatchClient) -> CombatInput:
	var me := client.shown.get(client.id, client.world.fighters[client.id]) as FighterState
	var is_threatened := client.shown.values().any(func(s: FighterState) -> bool:
		return s.party < 0 and not Wildlife.is_one(s.id) and not s.is_down() and s.position.distance_to(me.position) < FOE_RANGE)
	if me.is_down():
		# Çanta yerde kaldı; döngü baştan başlar.
		_task = 0
		_site = -1
		_visited.clear()
	if me.is_down() or is_threatened:
		_is_opened = false
		return _fighter.think(me, client.shown, client.world.defs, {}, client.layout.arena)
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	_wait -= 1
	if _wait > 0:
		return input
	var task: Array = ROUND[_task]
	if task.size() == 3:
		_gather(client, me, input, task)
	else:
		_visit(client, me, input, task)
	return input


func _gather(client: MatchClient, me: FighterState, input: CombatInput, task: Array) -> void:
	if _amount(client, task[1]) >= task[2]:
		_next()
		return
	# Bir yer seçince boş çıkana dek onu bırakmaz; yoksa görüşe giren damarlar arasında gidip gelir.
	_walked += 1
	if _site >= 0 and not client.veins.has(_site) and me.position.distance_to(client.layout.sites[_site].position) < SEEN_RANGE \
			or _walked > GIVE_UP:
		_visited[_site] = true
		_site = -1
	if _site < 0:
		_site = _choose_site(client, me, task[0])
		_walked = 0
		if _site < 0:
			_visited.clear()
			return
	var goal := client.layout.sites[_site].position
	if me.position.distance_to(goal) > 1.2:
		_walk(client, me, input, goal, 0.9)
	else:
		input.buttons = CombatInput.Press.INTERACT


## Görülen açık damar, görülmeyen yerden önce gelir.
func _choose_site(client: MatchClient, me: FighterState, kind: String) -> int:
	var best := -1
	var best_score := INF
	for i in client.layout.sites.size():
		var site := client.layout.sites[i]
		if site.kind != kind or _visited.has(i) or client.layout.camps.any(func(camp: RegionLayout.Camp) -> bool:
				return camp.spots[0].distance_to(site.position) < CAMP_RANGE):
			continue
		var score := me.position.distance_to(site.position) + (0.0 if client.veins.has(i) else UNSEEN_COST)
		if score < best_score:
			best = i
			best_score = score
	return best


func _visit(client: MatchClient, me: FighterState, input: CombatInput, task: Array) -> void:
	var index := client.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == task[0])
	var at := client.layout.stations[index].position
	if me.position.distance_to(at) > _balance.num("stations.reach") - 0.4:
		_is_opened = false
		_walk(client, me, input, at, 0.5)
		return
	if not _is_opened:
		_is_opened = true
		_orders = task[1].duplicate(true)
		client.request(Op.OPEN, -1, 0, index)
		_wait = PAUSE
		return
	if _orders.is_empty():
		client.request(Op.CLOSE)
		_next()
		return
	var order: Array = _orders[0]
	_wait = PAUSE
	var in_bag := client.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.key == order[1] and not item.is_starter)
	match order[0]:
		"craft":
			client.request(Op.CRAFT, -1, 0, RecipeBook.shared(_balance).for_item(order[1]).id)
			order[2] -= 1
			if order[2] > 0:
				return
		"sell":
			if in_bag >= 0:
				client.request(Op.SELL, in_bag, order[2])
		"list":
			if in_bag >= 0:
				client.request(Op.LIST, in_bag, order[2], 1)
		"buy":
			for listing in client.stall.listings:
				if not listing.is_mine and listing.price <= client.belongings.money:
					client.request(Op.PURCHASE, -1, listing.price, listing.id)
					break
		"wait":
			_wait = order[2]
		"collect":
			if not client.stall.parcels.is_empty():
				client.request(Op.COLLECT, -1, 0, maxi(0, client.stall.parcel_stations.find(client.stall.station)))
	_orders.pop_front()


func _next() -> void:
	_task += 1
	_is_opened = false
	_visited.clear()
	_site = -1
	if _task >= ROUND.size():
		_task = 0
		rounds += 1


func _walk(client: MatchClient, me: FighterState, input: CombatInput, goal: Vector3, stop_at: float) -> void:
	var way := goal
	if client.layout.roads:
		if _pilot == null:
			_pilot = Pilot.new(client.layout, client.risk)
		way = _pilot.next(me.position, goal)
	else:
		way = _around_camps(client.layout, me.position, _through_gate(client.layout, me.position, goal))
	_still += 1
	if me.position.distance_to(_last_at) > 1.5:
		_last_at = me.position
		_still = 0
	if _still > STUCK:
		_still = 0
		_detour = STUCK
		_side = -_side
	if _detour > 0:
		_detour -= 1
		way = me.position + (way - me.position).normalized().rotated(Vector3.UP, _side * PI * 0.6) * 5.0
	_steering.walk(input, me, way, stop_at if way == goal else 0.3, 1.0, client.layout.arena)
	if me.stamina > 40.0:
		input.buttons |= CombatInput.Press.SPRINT


## Yolu yuvanın yanından geçiyorsa açıktan dolanır; tek başına toplayan biri sürünün içinden yürümez.
func _around_camps(layout: RegionLayout, from: Vector3, goal: Vector3) -> Vector3:
	var a := Vector2(from.x, from.z)
	var b := Vector2(goal.x, goal.z)
	for camp in layout.camps:
		var nest := Vector2(camp.spots[0].x, camp.spots[0].z)
		var near := Geometry2D.get_closest_point_to_segment(nest, a, b)
		if near.distance_to(nest) >= CAMP_RANGE or near.is_equal_approx(a) or near.is_equal_approx(b):
			continue
		var out := (near - nest).normalized() if near.distance_to(nest) > 0.1 else (b - a).normalized().orthogonal()
		var aside := nest + out * (CAMP_RANGE + 3.0)
		return Vector3(aside.x, 0, aside.y)
	return goal


## Eski haritalarda yerleşimin çiti yalnızca doğuda açıktır; Steering yol aramadığı için kapı ayrıca verilir.
func _through_gate(layout: RegionLayout, from: Vector3, goal: Vector3) -> Vector3:
	var town := layout.places[0]
	var is_inside := from.distance_to(town.position) < town.radius
	if is_inside == (goal.distance_to(town.position) < town.radius):
		return goal
	var is_at_gate := from.x > town.position.x + town.radius and absf(from.z - town.position.z) < 2.0
	return town.position + Vector3(town.radius + (-3.0 if is_at_gate and not is_inside else 4.0), 0, 0)


func _amount(client: MatchClient, key: String) -> int:
	var total := 0
	for item in client.belongings.bag:
		total += item.count if item.def.key == key else 0
	return total
