class_name Contracts
extends RefCounted
## İki kişi arasındaki yazılı sözleşmeler ve ihlal borçları (12.4, 12.5). Para Notary'de el değiştirir.

## CRAFT zanaat siparişidir (B12): korumalıdır, teslim edileni kâtip sayar. GUARD ve SERVE de nesneldir: yapılanı dünya sayar ve ödeme kendiliğinden olur. FREE'de bitti sözünü tarafların kararı,
## anlaşamazlarsa yargıç verir.
enum Kind { FREE, GUARD, SERVE, CRAFT }
## CLAIMED: ödeme bekliyor. REFUSED: ödenmedi, dava edilebilir. HEARING: yargıç delil bekliyor. PAID'den sonrası kapanmıştır.
enum State { OFFERED, SIGNED, CLAIMED, REFUSED, HEARING, PAID, LAPSED, BROKEN, JUDGED }

class Contract:
	var id := 0
	var kind := Kind.FREE
	var issuer := ""
	var worker := ""
	var text := ""
	var pay := 0
	## Yapacak olanın yatırdığı teminat; yalnızca teminatlı sözleşmede.
	var bond := 0
	var is_secured := false
	## GUARD'da dakika, SERVE'de devrilen düşman savaşçı, CRAFT'ta eşya.
	var count := 1
	var done := 0
	## GUARD'da dolmakta olan dakikanın adımları.
	var ticks := 0
	var hours := 1
	## SERVE'in savaşı ve tarafı.
	var war := 0
	var side := Diplomacy.NOBODY
	## CRAFT'ta istenen eşyanın anahtarı, en düşük kalitesi ve teslim edileceği yerleşim.
	var item := ""
	var quality := 0
	var town := ""
	## Yazıldığı ve davasının görüleceği otorite; yerleşim bağlı değilse boş.
	var authority := ""
	var state := State.OFFERED
	var taken_tick := 0
	var ends_tick := 0
	## Hak edilmiş para; CLAIMED ve sonrasında anlamlıdır.
	var due := 0
	## Yapıldığını dünya saydı; yargıç delil aramaz.
	var is_proven := false
	## Davada delilini sunan hesap -> delil geçerli mi.
	var proofs: Dictionary[String, bool] = {}
	## Yargıcın yapana verdiği pay.
	var share := 0.0
	## Devrilen hesap -> yeniden sayılacağı adım.
	var felled: Dictionary[String, int] = {}

	func is_live() -> bool:
		return state <= State.HEARING

	func involves(account: String) -> bool:
		return account != "" and (issuer == account or worker == account)

	func other_side(account: String) -> String:
		return worker if issuer == account else issuer

	func earned() -> int:
		return pay * done / count

	## Süre dolunca işini bitirmeyene dönen teminat: siparişte teslim ettiği kadarı, sayılan öteki işlerde hepsi.
	func bond_left() -> int:
		return bond * done / count if kind == Kind.CRAFT else bond


class Debt:
	## Yargıcın yazdığı borç: ödenene dek o otoritenin yerleşimleri hizmet vermez (12.8).
	var authority := ""
	var debtor := ""
	var creditor := ""
	var amount := 0
	var ends_tick := 0


var all: Array[Contract] = []
var debts: Array[Debt] = []

var _balance: Node
var _next_id := 1


func _init(balance: Node) -> void:
	_balance = balance


func find(id: int) -> Contract:
	for one in all:
		if one.id == id:
			return one
	return null


func may_offer(account: String) -> bool:
	return all.filter(func(one: Contract) -> bool: return one.is_live() and one.issuer == account).size() < int(num("max_offered"))


func add(one: Contract, tick: int) -> void:
	one.id = _next_id
	_next_id += 1
	one.ends_tick = tick + ticks("offer_s")
	all.append(one)


func sign_up(one: Contract, tick: int) -> void:
	one.state = State.SIGNED
	one.taken_tick = tick
	one.ends_tick = tick + one.hours * Law.HOUR


func move_to(one: Contract, state: State, tick: int) -> void:
	one.state = state
	one.ends_tick = tick + ticks("hearing_s" if state == State.HEARING else "closed_s" if state > State.HEARING else "answer_s")


## Oyuncunun bu savaş için imzaladığı taraf.
func side_in(war: int, account: String) -> int:
	for one in all:
		if one.kind == Kind.SERVE and one.state == State.SIGNED and one.war == war and one.worker == account:
			return one.side
	return Diplomacy.NOBODY


func in_debt(authority: String, account: String) -> int:
	var total := 0
	for one in debts:
		if one.authority == authority and one.debtor == account:
			total += one.amount
	return total


func owe(authority: String, debtor: String, creditor: String, amount: int, tick: int) -> void:
	var one := Debt.new()
	one.authority = authority
	one.debtor = debtor
	one.creditor = creditor
	one.amount = amount
	one.ends_tick = tick + ticks("debt_s")
	debts.append(one)


## NPC yargıcın kararı (12.5): yapana düşen pay 1, 0,5 ya da 0. Dünyanın saydığı iş tartışılmaz; ötekinde geçerli delil
## ağır basar, sicil tartıyı tamamlar, yakın kalırsa ortadan bölünür. Şans yoktur.
func judge(one: Contract, worker_standing: float, issuer_standing: float) -> float:
	if one.is_proven:
		return 1.0
	var weight := num("proof_weight")
	var lean := (float(one.proofs.get(one.worker, false)) - float(one.proofs.get(one.issuer, false))) * weight \
			+ (worker_standing - issuer_standing) * (1.0 - weight)
	return 0.5 if absf(lean) < num("margin") else float(lean > 0.0)


## Sicilin inandırıcılığı, 0..1; hiç kaydı olmayan ortadadır.
static func standing(record: PackedInt32Array, upheld: int) -> float:
	var good := record[Reputation.Tally.PAID] + record[Reputation.Tally.DONE]
	var bad := record[Reputation.Tally.REFUSED] + record[Reputation.Tally.FAILED] + upheld * 2
	return (good + 1.0) / (good + bad + 2.0)


## Süresi dolan canlı sözleşmeler; ne olacağına Notary karar verir. Kapanmışların kaydı ve eski borçlar silinir.
func step(tick: int) -> Array[Contract]:
	debts.assign(debts.filter(func(one: Debt) -> bool: return one.ends_tick > tick))
	var due: Array[Contract] = []
	for one: Contract in all.duplicate():
		if one.ends_tick <= tick:
			if one.is_live():
				due.append(one)
			else:
				all.erase(one)
	return due


func num(key: String) -> float:
	return _balance.num("contracts." + key)


func ticks(key: String) -> int:
	return CombatRules.to_ticks(num(key))


const NUMBERS: Array[StringName] = [&"id", &"kind", &"pay", &"bond", &"count", &"done", &"ticks", &"hours", &"war", &"side", &"state", &"due", &"quality"]
const WORDS: Array[StringName] = [&"issuer", &"worker", &"text", &"authority", &"is_secured", &"is_proven", &"share", &"item", &"town"]


func to_data(tick: int) -> Dictionary:
	return {
		"next": _next_id,
		"debts": debts.map(func(one: Debt) -> Dictionary:
			return {"authority": one.authority, "debtor": one.debtor, "creditor": one.creditor, "amount": one.amount, "left": one.ends_tick - tick}),
		"all": all.map(func(one: Contract) -> Dictionary:
			var row := {"taken": tick - one.taken_tick, "left": one.ends_tick - tick, "proofs": one.proofs, "felled": {}}
			for account in one.felled:
				row.felled[account] = one.felled[account] - tick
			for field: StringName in NUMBERS + WORDS:
				row[String(field)] = one.get(field)
			return row),
	}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	for row: Dictionary in data.debts:
		owe(row.authority, row.debtor, row.creditor, int(row.amount), tick)
		debts[-1].ends_tick = tick + int(row.left)
	for row: Dictionary in data.all:
		var one := Contract.new()
		for field in NUMBERS:
			one.set(field, int(row.get(String(field), 0)))
		for field in WORDS:
			# Sürüm 16 ve öncesinde sipariş alanları yoktu.
			one.set(field, row.get(String(field), one.get(field)))
		one.taken_tick = tick - int(row.taken)
		one.ends_tick = tick + int(row.left)
		for account: String in row.proofs:
			one.proofs[account] = row.proofs[account]
		for account: String in row.felled:
			one.felled[account] = tick + int(row.felled[account])
		all.append(one)
