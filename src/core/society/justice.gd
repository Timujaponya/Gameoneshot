class_name Justice
extends RefCounted
## Suçun dünyadan yerleşime ulaşması (B14): kimin saldırdığı, muhafızın ne gördüğü, tanığın ne anlattığı, yakalama ve ceza.
## Yasa yalnızca kendi bölgesinde (yeşil ve sarı) işler; ötesinde kimse hesap sormaz.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const Crime := Law.Crime
const Mark := FighterState.Mark
const POST: Array[String] = ["guard"]
const MARK_EVERY := 10
## Teslim olan bu kadar uzaklaşırsa vazgeçmiş sayılır.
const SURRENDER_ROOM := 4.0
const CELL_ROOM := 1.1
## Sakine saldırının _raids'teki yeri; yapı ve araç numaralarıyla karışmaz.
const FOLK_RAID := 1000000
## Kasadan konan ödülün sahibi; oyuncu hesabı değildir.
const TOWN_PURSE := "yerleşim:"

class Fight:
	## İlk vuranın süren saldırısı. Karşılık verenin vuruşu buna dâhil değildir.
	var deed: Law.Deed
	var last := 0


var law: Law
var guards: Guards

var _balance: Node
var _lawful_zones := 0
var _defence := 0
var _fights: Dictionary[Vector2i, Fight] = {}
## Teslim olan -> teslim olduğu yer.
var _surrendered: Dictionary[int, Vector3] = {}
## (yağmacı, yapı) -> saldırının sayıldığı son adım.
var _raids: Dictionary[Vector2i, int] = {}
## Teslim olmuşa vurduğu için uyarılanlar.
var _warned: Dictionary[int, bool] = {}


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	law = Law.new(balance)
	guards = Guards.new(balance, layout, random_seed)
	_lawful_zones = int(balance.num("law.zones"))
	_defence = CombatRules.to_ticks(balance.num("law.defence_s"))


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	var tick := world.combat.tick
	for event in events.duplicate():
		_follow(world, event)
	guards.after_step(world, events)
	for pair: Vector2i in _fights.keys():
		if _fights[pair].last + _defence < tick:
			_fights.erase(pair)
	for pair: Vector2i in _raids.keys():
		if _raids[pair] < tick:
			_raids.erase(pair)
	for id: int in _surrendered.keys():
		if not world.players.has(id) or world.combat.fighters[id].position.distance_to(_surrendered[id]) > SURRENDER_ROOM:
			_surrendered.erase(id)
	for pair in guards.arrests(world):
		if not world.combat.held.has(pair.x):
			_arrest(world, pair.x, pair.y, events)
	for account in law.step(tick):
		_settle(world, account)
	_hold(world)
	if tick % MARK_EVERY == 0:
		for id in world.players:
			_mark(world, id)


func act(world: GameWorld, id: int, op: Op, amount: int, target: int) -> bool:
	var player := world.players[id]
	if op == Op.SURRENDER:
		if _surrendered.erase(id):
			_mark(world, id)
			return true
		if world.combat.fighters[id].mark & Mark.WANTED == 0:
			player.tell(Note.NOT_WANTED)
			return false
		_surrendered[id] = world.combat.fighters[id].position
		player.tell(Note.SURRENDERED)
		_mark(world, id)
		return true
	var station := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), POST)
	if station < 0:
		return false
	var town := world.layout.stations[station].town
	var sentence: Law.Sentence = law.sentences.get(player.account)
	match op:
		Op.REPORT:
			return sentence == null and _report(world, id, town, target & 0xffff, target >> 16, amount)
		Op.PAY_FINE:
			if sentence == null:
				return false
			if not player.pay(sentence.total()):
				player.tell(Note.TOO_POOR, null, sentence.total())
				return false
			for victim in sentence.owed:
				world.pay(victim, sentence.owed[victim], Note.COMPENSATED)
			law.coffers[town] = law.coffers.get(town, 0) + sentence.fine
			release(world, player.account)
			return true
		Op.EXILE:
			if sentence == null:
				return false
			law.exile(town, player.account, world.combat.tick)
			_settle(world, player.account)
			player.tell(Note.EXILED)
			return true
	return false


## Suç işlendi. Gören muhafız varsa yerleşimi öğrenir; yoksa yalnızca dünyada olmuş olur.
func commit(world: GameWorld, crime: Crime, id: int, victim: String) -> Law.Deed:
	var s := world.combat.fighters[id]
	if not _is_lawful(world, s.position):
		return null
	var deed := law.remember(crime, world.players[id].account, victim, world.combat.tick)
	_show(world, id, deed)
	return deed


## Yapıya süren saldırı tek suçtur; yeni başladıysa true.
func raid(world: GameWorld, id: int, building: int, crime: Crime, victim: String) -> bool:
	var pair := Vector2i(id, building)
	var is_new := not _raids.has(pair)
	_raids[pair] = world.combat.tick + CombatRules.to_ticks(_balance.num("law.raid_s"))
	if is_new or crime == Crime.THEFT:
		commit(world, crime, id, victim)
	return is_new


## Bu yerleşimin muhafızı bu oyuncuyu arıyor mu.
func is_wanted(world: GameWorld, town: String, id: int) -> bool:
	return law.is_wanted(town, world.players[id].account) and not world.combat.held.has(id)


## Yakındaki iş yerleri bu oyuncuya kapalı mı (12.8 hizmet kısıtı).
func is_barred(world: GameWorld, id: int, station: int) -> bool:
	var one := world.layout.stations[station]
	return one.town != "" and not POST.has(one.kind) and (law.is_barred(one.town, world.players[id].account)
			or world.society.notary.is_barred(world, one.town, world.players[id].account))


## Vuruşların anlamı: ilk vuran saldırgandır, saldırgana ve arananlara vurmak suç değildir (12.2).
func _follow(world: GameWorld, event: CombatEvent) -> void:
	var source := world.combat.lord_of(event.source)
	var target := event.target
	if [Type.ATTACK_STARTED, Type.CAST_STARTED, Type.SHOT].has(event.type):
		_surrendered.erase(source)
		return
	if not world.players.has(source) or source == target or not [Type.HIT, Type.BLOCKED, Type.DIED].has(event.type):
		return
	var guard := guards.by_id(target)
	if guard:
		_defy(world, source, guard, event.type == Type.DIED)
		return
	if world.guides.by_id(target) and event.type == Type.DIED and _is_lawful(world, event.position):
		# Rehberi öldürmek de cinayettir; davacısı yoktur.
		_show(world, source, law.remember(Crime.MURDER, world.players[source].account, "", world.combat.tick))
		return
	if world.folk.by_id(target):
		if _is_lawful(world, event.position):
			if event.type == Type.DIED:
				_show(world, source, law.remember(Crime.MURDER, world.players[source].account, "", world.combat.tick))
			else:
				raid(world, source, -FOLK_RAID - target, Crime.ASSAULT, "")
		return
	if world.workers.all.has(target) and event.type == Type.DIED:
		var employer := world.workers.all[target].account
		if _is_lawful(world, event.position) and employer != world.players[source].account:
			_show(world, source, law.remember(Crime.MURDER, world.players[source].account, employer, world.combat.tick))
		return
	target = world.combat.lord_of(target)
	if not world.players.has(target) or target == source or world.combat.is_ally(source, target) \
			or not _is_lawful(world, event.position):
		return
	var pair := Vector2i(source, target)
	if event.type == Type.DIED:
		if _fights.has(pair) and event.target == target:
			_fights[pair].deed.crime = Crime.MURDER
			_show(world, source, _fights[pair].deed)
		return
	var is_surrendered := _surrendered.has(target)
	if not is_surrendered and _is_fair_game(world, source, target, event.position):
		return
	if not _fights.has(pair):
		_fights[pair] = Fight.new()
		_fights[pair].deed = law.remember(Crime.ASSAULT, world.players[source].account, world.players[target].account, world.combat.tick)
	_fights[pair].last = world.combat.tick
	_show(world, source, _fights[pair].deed, target if is_surrendered else -1)


## Süren bir saldırının başlatanı mı; ona vurmak savunmadır.
func is_aggressor(id: int) -> bool:
	return _fights.keys().any(func(pair: Vector2i) -> bool: return pair.x == id) \
			or _raids.keys().any(func(pair: Vector2i) -> bool: return pair.x == id)


## Saldırana karşılık vermek ve başkasını ondan korumak savunmadır. Tanınan savaşın dışından gelen ise tarafların
## birbirine yaptığını bahane edemez (12.1, 12.2).
func _is_fair_game(world: GameWorld, source: int, target: int, at: Vector3) -> bool:
	if _raids.keys().any(func(pair: Vector2i) -> bool: return pair.x == target):
		return true
	var town := _nearest_town(world, at)
	return _fights.keys().any(func(pair: Vector2i) -> bool:
		return pair.x == target and (pair.y == source or not world.society.is_war_act(world, town, _fights[pair].deed.crime,
				_fights[pair].deed.culprit, _fights[pair].deed.victim, at)))


## O an gören her yerleşimin dosyasına yazar. surrendered: vurulan teslim olmuşsa numarası; ilkinde uyarılır.
func _show(world: GameWorld, id: int, deed: Law.Deed, surrendered: int = -1) -> void:
	var s := world.combat.fighters[id]
	if surrendered < 0:
		world.folk.witness_crime(world, id, deed)
	var victim := world.find_account(deed.victim) if deed.victim else null
	var victim_id: Variant = world.players.find_key(victim) if victim else null
	for town in guards.towns_seeing(world, s):
		if surrendered >= 0:
			if not _warned.has(id):
				_warned[id] = true
				world.players[id].tell(Note.WARNED)
				continue
		elif victim_id != null and law.is_wanted(town, deed.victim):
			continue
		elif world.society.is_war_act(world, town, deed.crime, deed.culprit, deed.victim, s.position):
			continue
		_accuse(world, town, deed.crime, id, deed.victim)


func _accuse(world: GameWorld, town: String, crime: Crime, id: int, victim: String) -> void:
	var account := world.players[id].account
	var was_wanted := law.is_wanted(town, account)
	var one := law.witness(town, crime, account, victim, world.layout.place_name_at(world.combat.fighters[id].position),
			world.climate.days, world.combat.tick)
	_announce(world, town, account, was_wanted, one)


## Sakinin muhafıza anlattığı, bir tanığın sözü kadar inandırıcıdır (B18 tanıklık).
func hear_townsman(world: GameWorld, town: String, crime: Crime, accused: String, witness: String, place: String) -> void:
	var was_wanted := law.is_wanted(town, accused)
	var one := law.report(town, crime, accused, witness, "", 0.0, place, world.climate.days, world.combat.tick)
	if one:
		_announce(world, town, accused, was_wanted, one)


## Yeni aranan haber alır; katilin başına yerleşimin kasasından ödül konur.
func _announce(world: GameWorld, town: String, account: String, was_wanted: bool, one: Law.Case) -> void:
	if not law.is_wanted(town, account):
		return
	if not was_wanted:
		world.tell_account(account, Note.WANTED)
	if one.crime == Crime.MURDER and not world.society.bounties.prices.get(account, {}).has(TOWN_PURSE + town):
		var reward := law.draw_reward(town)
		if reward > 0:
			world.society.bounties.place(account, TOWN_PURSE + town, reward)
	world.economy.refresh_stalls(world, "guard")


## Muhafıza karşı gelmek kendiliğinden bilinir: gören odur.
func _defy(world: GameWorld, id: int, guard: Guards.Guard, is_dead: bool) -> void:
	if world.players[id].account.is_empty():
		return
	var crime := Crime.MURDER if is_dead else Crime.DEFIANCE
	if law.find_open(guard.town, crime, world.players[id].account) == null:
		law.remember(crime, world.players[id].account, "", world.combat.tick)
		_accuse(world, guard.town, crime, id, "")


func _report(world: GameWorld, id: int, town: String, number: int, crime: int, evidence_id: int) -> bool:
	var player := world.players[id]
	var accused := world.account_of(number)
	if accused.is_empty() or accused == player.account or player.account.is_empty() or not Law.REPORTABLE.has(crime):
		return false
	if world.society.is_war_act(world, town, crime as Crime, accused, player.account):
		player.tell(Note.WAR_ACT)
		return false
	var is_holy := guards.is_holy(town)
	if is_holy and not law.is_true(crime as Crime, accused):
		_accuse(world, town, Crime.FALSE_WITNESS, id, accused)
		player.tell(Note.LIE_CAUGHT)
		return false
	var support: float = _balance.num("law.holy_support") if is_holy else 0.0
	var proof := world.society.reputation.find_evidence(evidence_id)
	var has_proof := proof != null and proof.owner == player.account and proof.fighting.has(accused)
	if has_proof:
		support += _balance.num("law.proof_support")
	# İncelenen bir ceset ölümün yaşandığını gösterir; faili değil (B14).
	if crime == Crime.MURDER and world.custody.has_proof(player.account, world.combat.tick):
		support += _balance.num("custody.proof_support")
	var was_wanted := law.is_wanted(town, accused)
	# Tazminat ancak kavgayı gösteren bir görüntüyle istenir; yoksa iftira para kazandırırdı.
	var one := law.report(town, crime as Crime, accused, player.account, player.account if has_proof else "", support,
			world.layout.name, world.climate.days, world.combat.tick)
	if one == null:
		player.tell(Note.REPORT_KNOWN)
		return false
	player.tell(Note.REPORT_TAKEN)
	_announce(world, town, accused, was_wanted, one)
	return true


## Yakalanan hemen yargılanır; tutuklanmak suçlu bulunmak değildir (12.7).
func take_in(world: GameWorld, id: int, town: String, events: Array[CombatEvent]) -> void:
	_jail(world, id, town, id, events)


func _arrest(world: GameWorld, id: int, guard_id: int, events: Array[CombatEvent]) -> void:
	_jail(world, id, guards.by_id(guard_id).town, guard_id, events)


## Masaya bağlı getirilen aranan da aynı yargıdan geçer (B9 canlı yakalama).
func _jail(world: GameWorld, id: int, town: String, guard_id: int, events: Array[CombatEvent]) -> void:
	var player := world.players[id]
	if world.combat.fighters[id].is_down():
		world.custody.release(world, id)
		events.append(world.combat.revive(id, guard_id))
	_surrendered.erase(id)
	for pair: Vector2i in _fights.keys():
		if pair.x == id:
			_fights.erase(pair)
	var sentence := law.judge(town, player.account, world.combat.tick)
	var prices: Dictionary = world.society.bounties.prices.get(player.account, {})
	if prices.has(TOWN_PURSE + town):
		# Yakalanan için ödül ödenmez; para kasaya döner.
		law.coffers[town] = law.coffers.get(town, 0) + prices[TOWN_PURSE + town]
		prices.erase(TOWN_PURSE + town)
		if prices.is_empty():
			world.society.bounties.prices.erase(player.account)
	_mark(world, id)
	if sentence == null:
		player.tell(Note.ACQUITTED)
		return
	player.tell(Note.ARRESTED, null, sentence.total())
	var cell: Variant = _cell(world, town)
	if cell != null:
		world.combat.fighters[id].position = cell
		world.combat.fighters[id].velocity = Vector3.ZERO
		if world.combat.history:
			world.combat.history.forget(id)
	_hold(world)


## Nezaret bitti ya da sürgün seçildi: para cezası silinir, mağdurun hakkı oyuncunun parası yettiğince alınır.
func _settle(world: GameWorld, account: String) -> void:
	var player := world.find_account(account)
	if player:
		for victim in law.sentences[account].owed:
			var amount := mini(player.money, law.sentences[account].owed[victim])
			if player.pay(amount):
				world.pay(victim, amount, Note.COMPENSATED)
	release(world, account)


func release(world: GameWorld, account: String) -> void:
	law.sentences.erase(account)
	world.tell_account(account, Note.RELEASED)
	for id in world.players:
		if world.players[id].account == account:
			world.combat.held.erase(id)
			world.players[id].is_stall_changed = true
			_mark(world, id)


## Tutuklu, muhafız masasının önünden ayrılamaz ve kimse ona dokunamaz.
func _hold(world: GameWorld) -> void:
	world.combat.held.clear()
	if law.sentences.is_empty():
		return
	for id in world.players:
		var sentence: Law.Sentence = law.sentences.get(world.players[id].account)
		var cell: Variant = _cell(world, sentence.town) if sentence else null
		if cell == null:
			continue
		world.combat.held[id] = true
		var s := world.combat.fighters[id]
		s.mark |= Mark.HELD
		var offset := s.position - cell as Vector3
		var flat := Vector2(offset.x, offset.z)
		if flat.length() > CELL_ROOM:
			flat = flat.limit_length(CELL_ROOM)
			s.position = Vector3(cell.x + flat.x, s.position.y, cell.z + flat.y)


## Nezaret yeri: muhafız masasının yerleşimin ortasına bakan yanı.
func _cell(world: GameWorld, town: String) -> Variant:
	for i in world.layout.stations.size():
		var station := world.layout.stations[i]
		if station.kind == "guard" and station.town == town:
			return station.position + station.facing * 1.6
	return null


func _mark(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	var town := _nearest_town(world, s.position)
	var is_held := law.sentences.has(world.players[id].account)
	var is_wanted_here := town != "" and not is_held and law.is_wanted(town, world.players[id].account)
	if not is_wanted_here:
		_surrendered.erase(id)
	s.mark = (Mark.WANTED if is_wanted_here else 0) | (Mark.SURRENDERED if _surrendered.has(id) else 0) | (Mark.HELD if is_held else 0) \
			| (s.mark & Mark.BOUND)


func _nearest_town(world: GameWorld, at: Vector3) -> String:
	var station := world.layout.station_near(at, INF, POST)
	return world.layout.stations[station].town if station >= 0 and _is_lawful(world, at) else ""


func _is_lawful(world: GameWorld, at: Vector3) -> bool:
	return world.risk.at(at) < _lawful_zones and not world.layout.arena.is_in_room(at)


## Muhafız masasında görünen. Hakkındaki söylentiyi değil, yalnızca neden arandığını öğrenir.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var town := world.layout.stations[player.open_station].town
	var tick := world.combat.tick
	var sentence: Law.Sentence = law.sentences.get(player.account)
	var shown := law.open_cases(town, player.account).filter(func(one: Law.Case) -> bool:
		return law.credibility(one) >= _balance.num("law.mark_at"))
	var authority := world.society.diplomacy.authority_of(town)
	var picture := {
		"debt": world.society.notary.contracts.in_debt(authority.key, player.account) if authority else 0,
		"town": town, "holy": guards.is_holy(town), "wanted": law.is_wanted(town, player.account),
		"exile": maxi(0, ceili((law.exiles.get(town, {}).get(player.account, tick) - tick) * CombatRules.DT)),
		"held": {} if sentence == null else {"fine": sentence.fine, "owed": sentence.total() - sentence.fine,
				"left": ceili((sentence.ends_tick - tick) * CombatRules.DT)},
		"cases": shown.map(func(one: Law.Case) -> Dictionary:
			return {"crime": one.crime, "place": one.place, "day": one.day, "seen": one.was_seen, "told": one.witnesses.size()}),
		"evidence": world.society.reputation.evidence_of(player.account).map(func(one: Reputation.Evidence) -> Dictionary:
			return {"id": one.id, "place": one.place, "day": one.day, "fighting": one.fighting.map(world.number_of)}),
	}
	picture.merge(world.society.view_war(world, player))
	return picture
