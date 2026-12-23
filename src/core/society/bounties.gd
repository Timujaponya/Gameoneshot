class_name Bounties
extends RefCounted
## Üç katmanlı bounty zinciri (B13). Karşı bounty ayrı bir kural değildir: hedef, kendisine koyana bounty koyar.
## Konan paranın tamamı avcınındır; ödül avcı sayısıyla büyümez.

class Protection:
	## Hedefin kendi cebinden kurduğu koruma havuzu.
	var pot := 0
	## Korunana saldıran birini öldürmenin karşılığı.
	var share := 0
	var mercenaries: Array[String] = []
	var ends_tick := 0


## Hedefin hesabı -> {koyanın hesabı: para}.
var prices: Dictionary[String, Dictionary] = {}
var protections: Dictionary[String, Protection] = {}

var _share := 0.0
var _life := 0
var _max_mercenaries := 0


func _init(balance: Node) -> void:
	_share = balance.num("bounty.protection_share")
	_life = CombatRules.to_ticks(balance.num("bounty.protection_s"))
	_max_mercenaries = int(balance.num("bounty.max_mercenaries"))


func total_on(target: String) -> int:
	var total := 0
	for amount: int in prices.get(target, {}).values():
		total += amount
	return total


func place(target: String, placer: String, amount: int) -> void:
	var rows: Dictionary = prices.get_or_add(target, {})
	rows[placer] = rows.get(placer, 0) + amount


## Hedefi öldürenin aldığı; hedefteki bütün bounty'ler kapanır. Hedefin sözleşmeli koruması ödülü alamaz.
func claim(target: String, hunter: String) -> int:
	if protections.has(target) and protections[target].mercenaries.has(hunter):
		return 0
	var total := total_on(target)
	prices.erase(target)
	return total


## Koruma ödülü, hedefteki toplam bounty'den yüksek olmalıdır.
func may_protect(target: String, amount: int) -> bool:
	return not protections.has(target) and total_on(target) > 0 and amount > total_on(target)


func protect(target: String, amount: int, tick: int) -> void:
	var protection := Protection.new()
	protection.pot = amount
	protection.share = maxi(1, ceili(amount * _share))
	protection.ends_tick = tick + _life
	protections[target] = protection


func hire(target: String, mercenary: String) -> bool:
	var protection: Protection = protections.get(target)
	if protection == null or target == mercenary or protection.mercenaries.has(mercenary) \
			or protection.mercenaries.size() >= _max_mercenaries:
		return false
	protection.mercenaries.append(mercenary)
	return true


## Korunana saldıranı öldüren paralı askerin payı; havuzdan düşer.
func defend(target: String, mercenary: String) -> int:
	var protection: Protection = protections.get(target)
	if protection == null or not protection.mercenaries.has(mercenary):
		return 0
	var paid := mini(protection.share, protection.pot)
	protection.pot -= paid
	return paid


## Biten korumalar: hesap -> sahibine dönecek para.
func step(tick: int) -> Dictionary[String, int]:
	var ended: Dictionary[String, int] = {}
	for target: String in protections.keys():
		if protections[target].ends_tick <= tick or protections[target].pot <= 0:
			ended[target] = protections[target].pot
			protections.erase(target)
	return ended


func to_data(tick: int) -> Dictionary:
	var rows := {}
	for target in protections:
		var one := protections[target]
		rows[target] = {"pot": one.pot, "share": one.share, "by": one.mercenaries, "left": one.ends_tick - tick}
	return {"prices": prices, "protections": rows}


func apply_data(data: Dictionary, tick: int) -> void:
	prices.clear()
	for target: String in data.prices:
		for placer: String in data.prices[target]:
			place(target, placer, int(data.prices[target][placer]))
	protections.clear()
	for target: String in data.protections:
		var row: Dictionary = data.protections[target]
		var one := Protection.new()
		one.pot = int(row.pot)
		one.share = int(row.share)
		one.mercenaries.assign(row.by)
		one.ends_tick = tick + int(row.left)
		protections[target] = one
