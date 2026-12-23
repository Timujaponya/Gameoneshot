class_name Merchant
extends RefCounted
## Yerel NPC işletmesi: bütçe, stok, stoğa göre fiyat (4.1-1). Para yalnızca kasabalının satın aldığı mal karşılığında
## girer; tüccar bütçesinden fazlasını ödeyemez.

class Good:
	var target := 1
	var make := 0
	var use := 0
	var key := ""
	var stock := 0


var budget := 0
## Eşya anahtarı -> stok kaydı. Listede olmayan eşya ilk alışta eklenir.
var goods: Dictionary[String, Good] = {}
var next_tick := 0
## Stok hedefi mevsimin ihtiyacına uyar (B17); verilmezse uymaz.
var climate: Climate

var _balance: Node
var _budget_max := 0
var _interval := 0


func _init(balance: Node) -> void:
	_balance = balance
	budget = int(balance.num("merchant.budget"))
	_budget_max = int(balance.num("merchant.budget_max"))
	_interval = CombatRules.to_ticks(balance.num("merchant.interval_s"))
	next_tick = _interval
	for key: String in balance.keys("merchant.goods"):
		_good(key).stock = _good(key).target


## Kasabanın kendi alışverişi (4.1-1: bütçe ve stoklar aralıklarla yenilenir). Değişiklik olduysa true.
func step(tick: int) -> bool:
	if tick < next_tick:
		return false
	next_tick = tick + _interval
	for key in goods:
		var good := goods[key]
		if good.stock < _target(good):
			good.stock += good.make
		var used := mini(good.use, good.stock)
		good.stock -= used
		budget = mini(maxi(_budget_max, budget), budget + used * _def(key).value)
	return true


## Oyuncunun sattığı yığına ödenecek para; tüccar bu maldan artık almıyorsa -1.
func offer_for(item: Item, amount: int) -> int:
	var good := _good(item.def.key, false)
	var limit: float = _balance.num("merchant.refuse_at") * _target(good)
	if item.def.value <= 0 or good.stock + amount > ceili(limit):
		return -1
	var total := 0.0
	for i in amount:
		total += Worth.of(item, _balance) * _balance.num("merchant.buy_ratio") * _factor(good, good.stock + i)
	return floori(total + 0.0001)


## Tüccarın istediği para; stok yetmiyorsa -1. discount: tanıdığın indirimi, 0-1.
func price_of(key: String, amount: int, discount: float = 0.0) -> int:
	if not goods.has(key) or goods[key].stock < amount or amount <= 0:
		return -1
	var total := 0.0
	for i in amount:
		total += _def(key).value * _balance.num("merchant.sell_ratio") * _factor(goods[key], goods[key].stock - 1 - i)
	return ceili(total * (1.0 - discount) - 0.0001)


func buy(item: Item, amount: int, price: int) -> void:
	_good(item.def.key).stock += amount
	budget -= price


func sell(key: String, amount: int, price: int) -> void:
	goods[key].stock -= amount
	budget += price


func to_data() -> Dictionary:
	var stocks := {}
	for key in goods:
		stocks[key] = goods[key].stock
	return {"budget": budget, "stock": stocks}


func apply_data(data: Dictionary) -> void:
	budget = int(data.budget)
	for key: String in data.stock:
		if ItemCatalog.shared(_balance).has_key(key):
			_good(key).stock = int(data.stock[key])


## Stok azken pahalı, çokken ucuz. Aynı birim için alış ve satış aynı basamaktan okunur: al-sat ile para basılamaz.
func _factor(good: Good, stock: int) -> float:
	var empty: float = _balance.num("merchant.price_empty")
	var double: float = _balance.num("merchant.price_double")
	return lerpf(empty, double, clampf(stock / (2.0 * _target(good)), 0.0, 1.0))


func _target(good: Good) -> int:
	return maxi(1, roundi(good.target * climate.factor("demand." + good.key))) if climate else good.target


func _good(key: String, keep: bool = true) -> Good:
	if goods.has(key):
		return goods[key]
	var path := "merchant.goods." + key if _balance.has_value("merchant.goods." + key) else "merchant.other"
	var good := Good.new()
	good.key = key
	for field: String in ["target", "make", "use"]:
		good.set(field, int(_balance.num("%s.%s" % [path, field])))
	if keep:
		goods[key] = good
	return good


func _def(key: String) -> ItemDef:
	return ItemCatalog.shared(_balance).by_key(key)
