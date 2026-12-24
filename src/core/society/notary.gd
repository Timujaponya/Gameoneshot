class_name Notary
extends RefCounted
## Kâtipte yazılan sözleşmeler (12.5): teklif, imza, ödeme, dava ve borç. Kurallar Contracts'tadır; para ve haber
## buradan geçer. Teminatlıda ödül ve teminat baştan emanete alınır, güven esaslıda söz ödeme gününe kalır.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Kind := Contracts.Kind
const State := Contracts.State
const DESK: Array[String] = ["registry"]
const COURT: Array[String] = ["guard"]

var contracts: Contracts

var _balance: Node
var _hours: Array = []
var _guard_range := 0.0


func _init(balance: Node) -> void:
	_balance = balance
	contracts = Contracts.new(balance)
	_hours = balance.list("contracts.hours")
	_guard_range = contracts.num("guard_range")


## Teklifin tek sayıya sığan yanı: oyuncu | tür << 16 | teminatlı << 18 | süre sırası << 19 | adet << 21.
static func pack(worker: int, kind: Kind, is_secured: bool, hours: int, count: int) -> int:
	return worker & 0xffff | kind << 16 | int(is_secured) << 18 | hours << 19 | count << 21


func bond_for(pay: int) -> int:
	return ceili(pay * contracts.num("bond_share"))


func step(world: GameWorld) -> void:
	var tick := world.combat.tick
	for one in contracts.all:
		if one.kind == Kind.GUARD and one.state == State.SIGNED and _is_beside(world, one):
			one.ticks += 1
			if one.ticks >= 60 * CombatRules.TICK_RATE:
				one.ticks = 0
				one.done += 1
	if tick % CombatRules.TICK_RATE != 0:
		return
	for one: Contracts.Contract in contracts.all.duplicate():
		if one.state == State.SIGNED and one.kind != Kind.FREE and one.done >= one.count:
			_settle(world, one)
	for one in contracts.step(tick):
		_run_out(world, one)


func act(world: GameWorld, id: int, op: Op, amount: int, target: int, text: String) -> bool:
	var player := world.players[id]
	if op == Op.PAY_DEBT:
		return _pay_debts(world, id)
	if not world.economy.is_near(world, id, DESK):
		return false
	var is_done := false
	if op == Op.OFFER_CONTRACT:
		is_done = _offer(world, id, amount, target, text)
	else:
		var one := contracts.find(target)
		if one == null or not one.is_live() or not one.involves(player.account):
			player.tell(Note.CONTRACT_GONE)
			return false
		is_done = _work(world, player, op, one, amount)
	if is_done:
		_refresh(world)
	return is_done


func _offer(world: GameWorld, id: int, pay: int, code: int, text: String) -> bool:
	var player := world.players[id]
	var one := Contracts.Contract.new()
	var kind := code >> 16 & 3
	var hours := code >> 19 & 3
	one.worker = world.account_of(code & 0xffff)
	one.count = code >> 21
	if kind >= Kind.size() or hours >= _hours.size() or one.worker.is_empty() or one.worker == player.account \
			or pay <= 0 or pay > int(_balance.num("board.max_reward")):
		return false
	one.kind = kind as Kind
	one.issuer = player.account
	one.pay = pay
	one.is_secured = code >> 18 & 1 == 1 or one.kind == Kind.CRAFT
	one.bond = bond_for(pay) if one.is_secured else 0
	one.hours = int(_hours[hours])
	var authority := authority_at(world, id)
	one.authority = authority.key if authority else ""
	match one.kind:
		Kind.FREE:
			one.count = 1
			one.text = Society.clean(text, int(_balance.num("board.text_length")))
			if one.text.is_empty():
				return false
		Kind.GUARD:
			if one.count < 1 or one.count > one.hours * 60:
				player.tell(Note.CONTRACT_TOO_LONG)
				return false
		Kind.SERVE:
			var war := world.society.diplomacy.find(text.to_int())
			if war == null or war.state != Diplomacy.State.ACTIVE or one.count < 1 or one.count > int(contracts.num("max_felled")):
				return false
			one.war = war.id
			one.side = war.side_of(_guild_of(world, player.account))
			if one.side == Diplomacy.NOBODY:
				player.tell(Note.NO_RIGHT)
				return false
		Kind.CRAFT:
			var words := text.split(" ")
			if words.size() != 2 or RecipeBook.shared(_balance).for_item(words[0]) == null \
					or one.count < 1 or one.count > int(contracts.num("max_ordered")):
				return false
			one.item = words[0]
			one.quality = clampi(words[1].to_int(), 0, _balance.list("quality.names").size() - 1)
			one.town = _town_at(world, id)
	if not contracts.may_offer(player.account):
		player.tell(Note.JOB_LIMIT)
		return false
	if one.is_secured and not player.pay(pay):
		player.tell(Note.TOO_POOR, null, pay)
		return false
	contracts.add(one, world.combat.tick)
	player.tell(Note.CONTRACT_SENT)
	world.tell_account(one.worker, Note.CONTRACT_OFFERED, player.number)
	return true


func _work(world: GameWorld, player: WorldPlayer, op: Op, one: Contracts.Contract, amount: int) -> bool:
	var tick := world.combat.tick
	var is_issuer := one.issuer == player.account
	match op:
		Op.SIGN_CONTRACT:
			return not is_issuer and one.state == State.OFFERED and _sign(world, player, one)
		Op.END_CONTRACT:
			if one.state == State.OFFERED:
				contracts.move_to(one, State.LAPSED, tick)
				_give_back(world, one, false)
				world.tell_account(one.other_side(player.account), Note.CONTRACT_OVER)
				return true
			if one.state != State.SIGNED or is_issuer:
				return false
			# Yarıda bırakan o ana kadarki hakkını alır, teminatını yitirir.
			contracts.move_to(one, State.BROKEN, tick)
			world.society.reputation.count(one.worker, Reputation.Tally.FAILED)
			if one.is_secured:
				world.pay(one.worker, one.earned(), Note.CONTRACT_PAID)
				world.pay(one.issuer, one.pay - one.earned() + one.bond, Note.CONTRACT_REFUND)
			world.tell_account(one.issuer, Note.CONTRACT_BROKEN, player.number)
			return true
		Op.CLAIM_CONTRACT:
			if is_issuer or one.kind != Kind.FREE or one.state != State.SIGNED:
				return false
			contracts.move_to(one, State.CLAIMED, tick)
			one.due = one.pay
			world.tell_account(one.issuer, Note.CONTRACT_CLAIMED, player.number)
			return true
		Op.PAY_CONTRACT:
			if not is_issuer or not one.state in [State.SIGNED, State.CLAIMED, State.REFUSED]:
				return false
			var price := one.pay if one.state == State.SIGNED else one.due
			if not one.is_secured and not player.pay(price):
				player.tell(Note.TOO_POOR, null, price)
				return false
			_pay_out(world, one, price)
			return true
		Op.REFUSE_CONTRACT:
			if not is_issuer or one.state != State.CLAIMED or one.is_proven:
				return false
			contracts.move_to(one, State.REFUSED, tick)
			world.tell_account(one.worker, Note.CONTRACT_REFUSED, player.number)
			return true
		Op.SUE:
			return _sue(world, player, one, amount)
	return false


func _sign(world: GameWorld, player: WorldPlayer, one: Contracts.Contract) -> bool:
	if one.kind == Kind.SERVE:
		var war := world.society.diplomacy.find(one.war)
		var hired := contracts.side_in(one.war, player.account)
		# İki tarafa birden asker olunmaz; loncası savaşta olan zaten taraftır.
		if war == null or war.state != Diplomacy.State.ACTIVE or war.has(_guild_of(world, player.account)) or hired != Diplomacy.NOBODY:
			player.tell(Note.CONTRACT_WRONG_SIDE)
			return false
	if not player.pay(one.bond):
		player.tell(Note.TOO_POOR, null, one.bond)
		return false
	contracts.sign_up(one, world.combat.tick)
	player.tell(Note.CONTRACT_SIGNED)
	world.tell_account(one.issuer, Note.CONTRACT_SIGNED)
	return true


## Nesnel koşul bitti ya da süresi doldu: yapılan kadarı ödenir, teminat döner.
func _settle(world: GameWorld, one: Contracts.Contract) -> void:
	var tick := world.combat.tick
	one.done = mini(one.done, one.count)
	one.due = one.earned()
	if one.due <= 0:
		contracts.move_to(one, State.LAPSED, tick)
		_give_back(world, one, true)
		if one.kind == Kind.CRAFT:
			world.society.reputation.count(one.worker, Reputation.Tally.FAILED)
		_tell_both(world, one, Note.CONTRACT_OVER)
	elif one.is_secured:
		_pay_out(world, one, one.due, one.bond_left())
	else:
		one.is_proven = true
		contracts.move_to(one, State.CLAIMED, tick)
		world.tell_account(one.issuer, Note.CONTRACT_DUE, one.due)
	_refresh(world)


## Siparişteki eşyayı sözleşmenin yazıldığı yerleşimin kâtibine bırakır; sahibini oranın terminalinde bekler (B12, 4.1-1).
## Kâtip yalnızca türe, kaliteye ve yeniliğe bakar: eşyayı kimin yaptığını imza söyler.
func deliver(world: GameWorld, id: int, bag_index: int, target: int) -> bool:
	var player := world.players[id]
	var one := contracts.find(target)
	if one == null or one.kind != Kind.CRAFT or one.state != State.SIGNED or one.worker != player.account:
		player.tell(Note.CONTRACT_GONE)
		return false
	var item := player.inventory.in_bag(bag_index)
	if not world.economy.is_near(world, id, DESK) or _town_at(world, id) != one.town:
		return false
	if not fits_order(item, one.item, one.quality):
		player.tell(Note.ORDER_ONLY_NEW)
		return false
	var part := player.inventory.remove_from_bag(bag_index, mini(item.count, one.count - one.done))
	part.is_insured = false
	one.done += part.count
	var customer := world.find_account(one.issuer)
	world.economy.deliver(customer, part, one.town, world.combat.tick)
	customer.tell(Note.ORDER_ARRIVED, part.def, part.count)
	player.tell(Note.ORDER_DELIVERED, part.def, part.count)
	world.sync_gear(id)
	if one.done >= one.count:
		_settle(world, one)
	_refresh(world)
	return true


## İstemci de teslim düğmesini bununla gösterir.
static func fits_order(item: Item, key: String, quality: int) -> bool:
	return item.def.key == key and item.quality >= quality and not item.is_starter and not item.has_legend() \
			and (not item.def.wears_out() or item.durability >= 1.0 and item.ceiling >= 1.0)


## Ödemeyi yapar. Teminatlıda para emanetten çıkar; güven esaslıda çağıran onu ödeyenden almıştır.
## bond: yapana dönen teminat; kalanı yaptıranındır.
func _pay_out(world: GameWorld, one: Contracts.Contract, price: int, bond: int = one.bond) -> void:
	one.due = price
	contracts.move_to(one, State.PAID, world.combat.tick)
	world.society.reputation.count(one.issuer, Reputation.Tally.PAID)
	if price == one.pay:
		world.society.reputation.count(one.worker, Reputation.Tally.DONE)
	elif one.kind == Kind.CRAFT:
		world.society.reputation.count(one.worker, Reputation.Tally.FAILED)
	world.pay(one.worker, price + bond, Note.CONTRACT_PAID)
	if one.is_secured:
		world.pay(one.issuer, one.pay - price + one.bond - bond, Note.CONTRACT_REFUND)
	world.tell_account(one.issuer, Note.CONTRACT_OVER)


func _give_back(world: GameWorld, one: Contracts.Contract, was_signed: bool) -> void:
	if one.is_secured:
		var bond := one.bond_left() if was_signed else 0
		world.pay(one.issuer, one.pay + (one.bond - bond if was_signed else 0), Note.CONTRACT_REFUND)
		world.pay(one.worker, bond, Note.CONTRACT_REFUND)


## Süresi dolan sözleşme.
func _run_out(world: GameWorld, one: Contracts.Contract) -> void:
	var tick := world.combat.tick
	match one.state:
		State.OFFERED:
			contracts.move_to(one, State.LAPSED, tick)
			_give_back(world, one, false)
			world.tell_account(one.issuer, Note.CONTRACT_OVER)
		State.SIGNED:
			if one.kind != Kind.FREE:
				_settle(world, one)
				return
			# Bittiğini hiç söylemeyen işi yapmamıştır.
			contracts.move_to(one, State.LAPSED, tick)
			world.society.reputation.count(one.worker, Reputation.Tally.FAILED)
			if one.is_secured:
				world.pay(one.issuer, one.pay + one.bond, Note.CONTRACT_REFUND)
			_tell_both(world, one, Note.CONTRACT_OVER)
		State.CLAIMED:
			if one.is_secured:
				# Emanetteki paraya itiraz etmeyen onaylamış sayılır.
				_pay_out(world, one, one.due)
			else:
				if one.is_proven:
					world.society.reputation.count(one.issuer, Reputation.Tally.REFUSED)
				contracts.move_to(one, State.REFUSED, tick)
				world.tell_account(one.worker, Note.CONTRACT_REFUSED, world.number_of(one.issuer))
		State.REFUSED:
			contracts.move_to(one, State.LAPSED, tick)
			_give_back(world, one, true)
			_tell_both(world, one, Note.CONTRACT_OVER)
		State.HEARING:
			_judge(world, one)
	_refresh(world)


## Davayı açar ya da açılmış davaya delil sunar. evidence 0: delili yok. İki taraf da konuşunca karar hemen çıkar.
func _sue(world: GameWorld, player: WorldPlayer, one: Contracts.Contract, evidence: int) -> bool:
	if one.authority.is_empty() or not one.state in [State.REFUSED, State.HEARING] or one.proofs.has(player.account):
		return false
	var other := one.other_side(player.account)
	var proof := world.society.reputation.find_evidence(evidence)
	one.proofs[player.account] = proof != null and proof.owner == player.account and proof.tick >= one.taken_tick and proof.people.has(other)
	if one.state == State.REFUSED:
		contracts.move_to(one, State.HEARING, world.combat.tick)
		world.tell_account(other, Note.CONTRACT_SUED, player.number)
	if one.is_proven or one.proofs.has(other):
		_judge(world, one)
	return true


func _judge(world: GameWorld, one: Contracts.Contract) -> void:
	var book := world.society.reputation
	var rate := func(account: String) -> float: return Contracts.standing(book.record_of(account), book.upheld_against(account))
	one.share = contracts.judge(one, rate.call(one.worker), rate.call(one.issuer))
	var won := floori(one.due * one.share)
	contracts.move_to(one, State.JUDGED, world.combat.tick)
	if one.share == 1.0:
		book.count(one.worker, Reputation.Tally.DONE)
		if not one.is_proven:
			book.count(one.issuer, Reputation.Tally.REFUSED)
	elif one.share == 0.0:
		book.count(one.worker, Reputation.Tally.FAILED)
	if one.is_secured:
		# Haksız çıkanın teminatı karşı tarafa geçer.
		var bond := one.bond if one.share > 0.0 else 0
		world.pay(one.worker, won + bond, Note.CONTRACT_PAID)
		world.pay(one.issuer, one.pay - won + one.bond - bond, Note.CONTRACT_REFUND)
	elif won > 0:
		contracts.owe(one.authority, one.issuer, one.worker, won, world.combat.tick)
		world.tell_account(one.issuer, Note.DEBT_SET, won)
	_tell_both(world, one, Note.CONTRACT_JUDGED)


func _pay_debts(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var station := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), COURT)
	var authority := world.society.diplomacy.authority_of(world.layout.stations[station].town) if station >= 0 else null
	var total := contracts.in_debt(authority.key, player.account) if authority else 0
	if total == 0:
		return false
	if not player.pay(total):
		player.tell(Note.TOO_POOR, null, total)
		return false
	for one: Contracts.Debt in contracts.debts.duplicate():
		if one.authority == authority.key and one.debtor == player.account:
			contracts.debts.erase(one)
			world.pay(one.creditor, one.amount, Note.DEBT_PAID)
	player.is_stall_changed = true
	return true


## Borçluya otoritenin hiçbir yerleşimi hizmet vermez; muhafız masası açıktır, borç orada ödenir.
func is_barred(world: GameWorld, town: String, account: String) -> bool:
	if contracts.debts.is_empty():
		return false
	var authority := world.society.diplomacy.authority_of(town)
	return authority != null and contracts.in_debt(authority.key, account) > 0


## Birinin ölümü: korunan öldüyse iş biter, düşman savaşçıysa sayılır. hunter oyuncu olmayabilir.
func on_fall(world: GameWorld, hunter: int, target: int) -> void:
	var fallen := world.players[target].account
	if fallen.is_empty():
		return
	var killer := world.players[hunter].account if world.players.has(hunter) else ""
	for one: Contracts.Contract in contracts.all.duplicate():
		if one.state != State.SIGNED:
			continue
		if one.kind == Kind.GUARD and one.issuer == fallen:
			_settle(world, one)
		elif one.kind == Kind.SERVE and one.worker == killer and killer != "":
			var war := world.society.diplomacy.find(one.war)
			var side := world.society.side_in(world, war, fallen) if war else Diplomacy.NOBODY
			# Aynı kişi art arda sayılmaz; anlaşmalı ölümle emanet boşaltılmasın.
			if side != Diplomacy.NOBODY and side != one.side and one.felled.get(fallen, 0) <= world.combat.tick:
				one.felled[fallen] = world.combat.tick + contracts.ticks("repeat_s")
				one.done += 1
				world.tell_account(one.worker, Note.CONTRACT_COUNTED, one.done)
				_refresh(world)


## Savaş bitince askerlerinin hesabı kesilir.
func on_war_over(world: GameWorld, war: int) -> void:
	for one: Contracts.Contract in contracts.all.duplicate():
		if one.kind == Kind.SERVE and one.war == war:
			if one.state == State.SIGNED:
				_settle(world, one)
			elif one.state == State.OFFERED:
				_run_out(world, one)


func _is_beside(world: GameWorld, one: Contracts.Contract) -> bool:
	var ward: Variant = world.players.find_key(world.find_account(one.issuer))
	var guard: Variant = world.players.find_key(world.find_account(one.worker))
	if ward == null or guard == null:
		return false
	var a := world.combat.fighters[ward]
	var b := world.combat.fighters[guard]
	return not a.is_down() and not b.is_down() and a.position.distance_to(b.position) < _guard_range


func authority_at(world: GameWorld, id: int) -> Diplomacy.Authority:
	var desk := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), DESK)
	return world.society.diplomacy.authority_of(world.layout.stations[desk].town) if desk >= 0 else null


func _town_at(world: GameWorld, id: int) -> String:
	return world.layout.stations[world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), DESK)].town


func _guild_of(world: GameWorld, account: String) -> int:
	var guild := world.society.hall.guilds.of(account)
	return guild.id if guild else 0


func _tell_both(world: GameWorld, one: Contracts.Contract, note: Note) -> void:
	world.tell_account(one.issuer, note)
	world.tell_account(one.worker, note)


func _refresh(world: GameWorld) -> void:
	world.economy.refresh_stalls(world, "registry")


## Kâtipte oyuncunun kendi sözleşmeleri; başkasınınki görünmez.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var me := player.account
	var tick := world.combat.tick
	return {
		"mine": contracts.all.filter(func(one: Contracts.Contract) -> bool: return one.involves(me)).map(func(one: Contracts.Contract) -> Dictionary:
			var war := world.society.diplomacy.find(one.war)
			return {"id": one.id, "kind": one.kind, "state": one.state, "text": one.text, "pay": one.pay, "bond": one.bond, "secured": one.is_secured,
					"done": one.done, "count": one.count, "hours": one.hours, "due": one.due, "proven": one.is_proven, "share": one.share,
					"issuer": one.issuer == me, "other": world.number_of(one.other_side(me)), "spoke": one.proofs.has(me),
					"item": one.item, "quality": one.quality, "town": one.town,
					"foe": war.names[1 - one.side] if war and one.side >= 0 else "", "court": one.authority != "",
					"record": Contracts.standing(world.society.reputation.record_of(one.other_side(me)),
							world.society.reputation.upheld_against(one.other_side(me))),
					"left": maxi(0, ceili((one.ends_tick - tick) * CombatRules.DT))}),
		"evidence": world.society.reputation.evidence_of(me).map(func(one: Reputation.Evidence) -> Dictionary:
			return {"id": one.id, "place": one.place, "day": one.day, "people": one.people.map(world.number_of)}),
	}
