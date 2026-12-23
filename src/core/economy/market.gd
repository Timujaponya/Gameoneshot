class_name Market
extends RefCounted
## Küresel oyuncu pazarı: ilanlar, komisyon, ağırlığa göre teslimat, ortalama fiyat (4.1-1, B11).

class Listing:
	var id := 0
	## Satıcının hesabı (WorldPlayer.account); çevrimdışıyken de satar.
	var seller := ""
	var item: Item
	var price := 0
	## İlanın açıldığı yerleşim.
	var town := ""
	var ends_tick := 0


var listings: Array[Listing] = []
## Eşya anahtarı -> satışların temel değere oranının kayan ortalaması.
var averages: Dictionary[String, float] = {}

var _balance: Node
var _next_id := 1


func _init(balance: Node) -> void:
	_balance = balance


func listing_fee(price: int) -> int:
	return maxi(1, ceili(price * _balance.num("market_rules.listing_fee")))


## Satıcının eline geçen; aradaki fark ekonomiden silinir (B11 Para giderleri).
func proceeds(price: int) -> int:
	return price - ceili(price * _balance.num("market.sales_commission"))


## Ağır yük pahalıya gelir; hafif ve değerli eşya ucuza (4.1-1).
func delivery_fee(item: Item) -> int:
	return ceili(_balance.num("market_rules.delivery_base") + _balance.num("market_rules.delivery_per_kg")
			* pow(item.kg(), _balance.num("market_rules.delivery_power")))


func add(seller: String, item: Item, price: int, tick: int) -> Listing:
	var listing := Listing.new()
	listing.id = _next_id
	_next_id += 1
	listing.seller = seller
	listing.item = item
	listing.price = price
	listing.ends_tick = tick + CombatRules.to_ticks(_balance.num("market_rules.life_s"))
	listings.append(listing)
	return listing


func find(id: int) -> Listing:
	for listing in listings:
		if listing.id == id:
			return listing
	return null


func count_of(seller: String) -> int:
	return listings.filter(func(l: Listing) -> bool: return l.seller == seller).size()


## Satış ortalamayı günceller. Tek bir uç fiyat ortalamayı sürükleyemesin diye oran sınırlıdır.
func record_sale(listing: Listing) -> void:
	var worth := Worth.of(listing.item, _balance) * listing.item.count
	if worth > 0.0:
		var ratio := clampf(listing.price / worth, 0.25, 4.0)
		var key := listing.item.def.key
		averages[key] = lerpf(averages.get(key, 1.0), ratio, _balance.num("market_rules.average_weight"))


## Eşyanın pazar ortalama değeri (B9 Sigorta); hiç satılmadıysa temel değeri.
func average_value(item: Item) -> float:
	return Worth.of(item, _balance) * averages.get(item.def.key, 1.0)


func insurance_fee(item: Item) -> int:
	return maxi(1, ceili(average_value(item) * _balance.num("insurance.fee_fraction")))


func to_data(tick: int) -> Dictionary:
	var rows: Array = []
	for one in listings:
		rows.append({"id": one.id, "seller": one.seller, "item": ItemData.write(one.item), "price": one.price, "town": one.town, "left": one.ends_tick - tick})
	return {"next": _next_id, "listings": rows, "averages": averages}


func apply_data(data: Dictionary, tick: int, catalog: ItemCatalog) -> void:
	_next_id = int(data.next)
	listings.clear()
	for row: Dictionary in data.listings:
		var item := ItemData.read(row.item, catalog)
		if item:
			var listing := add(row.seller, item, int(row.price), tick)
			listing.id = int(row.id)
			listing.town = row.get("town", "")
			listing.ends_tick = tick + int(row.left)
	_next_id = int(data.next)
	averages.clear()
	for key: String in data.averages:
		averages[key] = data.averages[key]
