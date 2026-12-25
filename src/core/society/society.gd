class_name Society
extends RefCounted
## Oyuncuların birbirleriyle kurduğu düzen (B11 görev panosu, B13 bounty ve itibar). Paranın ve eşyanın el değiştirmesi
## buradadır; kuralların kendisi JobBoard, Bounties ve Reputation'dadır.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const BOARD: Array[String] = ["board"]
const GUIDE_EVERY := 30

var board: JobBoard
var bounties: Bounties
var reputation: Reputation
var justice: Justice
var hall: GuildHall
var diplomacy: Diplomacy
var notary: Notary
## Serbest işlerin şikâyetine karar verebilenlerin numaraları (B13 moderatör); sunucuyu açan belirler.
var moderators: PackedInt32Array = []

var _balance: Node
var _text_length := 0
var _evidence_range := 0.0
var _about := 0.0
var _raid_ticks := 0
## Yere düşen oyuncu -> düşüren; kan kaybından ölürse avcı odur.
var _felled: Dictionary[int, int] = {}
## (saldıran, korunan) -> saldırının sayıldığı son adım.
var _raids: Dictionary[Vector2i, int] = {}


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	justice = Justice.new(balance, layout, random_seed)
	hall = GuildHall.new(balance)
	diplomacy = Diplomacy.new(balance)
	notary = Notary.new(balance)
	board = JobBoard.new(balance)
	bounties = Bounties.new(balance)
	reputation = Reputation.new(balance)
	_text_length = int(balance.num("board.text_length"))
	_evidence_range = balance.num("reputation.evidence_range")
	_about = balance.num("bounty.about")
	_raid_ticks = CombatRules.to_ticks(balance.num("bounty.raid_s"))


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	var tick := world.combat.tick
	for event in events:
		_follow(world, event)
	justice.step(world, events)
	hall.step(world)
	notary.step(world)
	if tick % GUIDE_EVERY == 0:
		_check_guides(world)
	for job in board.step(tick):
		world.pay(job.issuer, job.reward, Note.JOB_LAPSED)
		if job.taker:
			reputation.count(job.taker, Reputation.Tally.FAILED)
		_refresh(world)
	var ended := bounties.step(tick)
	for account in ended:
		world.pay(account, ended[account], Note.PROTECTION_ENDED)
	for pair: Vector2i in _raids.keys():
		if _raids[pair] < tick:
			_raids.erase(pair)


func act(world: GameWorld, id: int, op: Op, amount: int, target: int, text: String) -> bool:
	var account := world.players[id].account
	if account.is_empty():
		return false
	if op == Op.EVIDENCE:
		return _take_evidence(world, id)
	if op >= Op.BUILD:
		return _build(world, id, op, amount, target)
	if op >= Op.OFFER_CONTRACT:
		return notary.act(world, id, op, amount, target, text)
	if op >= Op.FOUND_GUILD:
		return hall.act(world, id, op, amount, target, text)
	if op >= Op.SURRENDER:
		var is_heard := justice.act(world, id, op, amount, target)
		world.players[id].is_stall_changed = true
		return is_heard
	if not world.economy.is_near(world, id, BOARD):
		return false
	text = clean(text, _text_length)
	var is_done := false
	match op:
		Op.POST_JOB:
			is_done = _post(world, id, target, amount, text)
		Op.TAKE_JOB, Op.DROP_JOB, Op.HAND_IN, Op.APPROVE_JOB, Op.REFUSE_JOB, Op.CANCEL_JOB:
			var job := board.find(target)
			if job == null or not job.is_live():
				world.players[id].tell(Note.JOB_GONE)
				return false
			is_done = _work(world, id, op, job)
		Op.BOUNTY:
			is_done = _hunt(world, id, target, amount)
		Op.PROTECT:
			is_done = _protect(world, id, amount)
		Op.HIRE:
			is_done = bounties.hire(world.account_of(target), account)
			if is_done:
				world.players[id].tell(Note.HIRED, null, target)
		Op.COMPLAIN:
			is_done = _complain(world, id, target, amount, text)
		Op.EXPLAIN:
			var complaint := reputation.find(target)
			is_done = complaint != null and complaint.accused == account and not text.is_empty()
			if is_done:
				complaint.reply = text
		Op.JUDGE:
			var complaint := reputation.find(target)
			is_done = complaint != null and complaint.state == Reputation.State.WAITING and moderators.has(world.players[id].number) \
					and not [complaint.accuser, complaint.accused].has(account)
			if is_done:
				_settle(world, complaint, Reputation.State.UPHELD if amount == 1 else Reputation.State.REJECTED)
		Op.SET_MOTTO:
			is_done = _set_motto(world, id, text)
		Op.JUDGE_MOTTO:
			var maker := world.find_account(world.account_of(target))
			is_done = maker != null and moderators.has(world.players[id].number) and maker.account != account \
					and maker.motto_state in [WorldPlayer.Motto.WAITING, WorldPlayer.Motto.ALLOWED]
			if is_done:
				# Onaylı söz de geri alınabilir; yapılmış eşyadakine dokunulmaz.
				maker.motto_state = WorldPlayer.Motto.ALLOWED if amount == 1 else WorldPlayer.Motto.REFUSED
				world.tell_account(maker.account, Note.MOTTO_SET if amount == 1 else Note.MOTTO_REFUSED)
	if is_done:
		_refresh(world)
	return is_done


func _build(world: GameWorld, id: int, op: Op, amount: int, target: int) -> bool:
	var player := world.players[id]
	var buildings := world.buildings
	match op:
		Op.BUILD:
			var kind := target & 0xf
			var stuff := target >> 4
			if kind >= Piece.KEYS.size() or stuff >= Piece.STUFFS.size():
				return false
			var refusal := buildings.build(world, id, kind as Piece.Kind, stuff as Piece.Stuff)
			var notes: Dictionary[Buildings.Refusal, Note] = {
				Buildings.Refusal.NO_GUILD: Note.NEEDS_GUILD, Buildings.Refusal.NO_RIGHT: Note.NO_RIGHT,
				Buildings.Refusal.BAD_GROUND: Note.BUILD_BAD_GROUND, Buildings.Refusal.NO_SUPPORT: Note.BUILD_NO_SUPPORT,
				Buildings.Refusal.TOO_MANY: Note.BUILD_LIMIT, Buildings.Refusal.NO_MATERIAL: Note.NO_MATERIAL,
			}
			if notes.has(refusal):
				player.tell(notes[refusal])
			return refusal == Buildings.Refusal.NONE
		Op.DISMANTLE:
			return world.engines.pack(world, id) or buildings.dismantle(world, id)
		Op.SWING_GATE:
			return buildings.swing_gate(world, id)
		Op.UPKEEP:
			player.is_stall_changed = true
			return buildings.pay_upkeep(world, id, amount, target == 1)
		Op.CLAIM:
			player.is_stall_changed = true
			return buildings.claim(world, id)
	return false


## Birinin yapısına zarar veren saldırgandır: gören muhafız işaretler, savunanın karşılığı suç olmaz (B15, 12.2).
func on_raid(world: GameWorld, id: int, building: Building, crime: Law.Crime = Law.Crime.SABOTAGE) -> void:
	var guild: Guilds.Guild = hall.guilds.all.get(building.guild)
	if guild:
		world.soldiers.anger(world, guild.id, id)
	if guild and justice.raid(world, id, building.id, crime, guild.leader()):
		hall.tell_guild(world, guild.id, Note.UNDER_ATTACK)


## Başkasının kuşatma aracına dokunan da öyle; ama saldıranın aracını bozmak savunmadır.
func on_tamper(world: GameWorld, id: int, engine: SiegeEngine, crime: Law.Crime = Law.Crime.SABOTAGE) -> void:
	var owner := world.find_account(engine.account)
	var owner_id: Variant = world.players.find_key(owner) if owner else null
	if owner_id != null and justice.is_aggressor(owner_id):
		return
	world.escorts.anger(world, engine.account, id)
	if justice.raid(world, id, -engine.id, crime, engine.account):
		world.tell_account(engine.account, Note.ENGINE_TAMPERED)


func on_guild_gone(world: GameWorld, guild: int) -> void:
	world.buildings.orphan(guild)
	hall.on_guild_gone(world, guild)


## Hesabın savaştaki tarafı (12.4); savaşçı sayılmıyorsa Diplomacy.NOBODY.
func side_in(world: GameWorld, war: Diplomacy.War, account: String) -> int:
	var guild := hall.guilds.of(account)
	return diplomacy.side_of(war, guild.id if guild else 0, notary.contracts.side_in(war.id, account), world.combat.tick)


## Bu yerleşimin otoritesi, tanıdığı bir savaşın karşı tarafları arasındaki bu eylemi suç saymıyor mu (12.1). Kayıtlar
## kâtiptedir; muhafız kimin hangi loncadan olduğunu açıklamaz (12.6). at: olay yeri, bilinmiyorsa INF.
func is_war_act(world: GameWorld, town: String, crime: Law.Crime, culprit: String, victim: String, at: Vector3 = Vector3.INF) -> bool:
	var authority := diplomacy.authority_of(town)
	if authority == null or culprit.is_empty() or victim.is_empty() or not authority.excuses.has(crime) \
			or (authority.keeps_town_peace and at != Vector3.INF and authority.towns.has(world.layout.place_name_at(at))):
		return false
	return diplomacy.live(authority.key).any(func(war: Diplomacy.War) -> bool:
		var side := side_in(world, war, culprit)
		var other := side_in(world, war, victim)
		return side != Diplomacy.NOBODY and other != Diplomacy.NOBODY and side != other)


## Kâtipte ve muhafız masasında görünen: yerel yasa ve tanınan savaşlar. Tanınan savaşın tarafları ilan edilir, üyeleri
## edilmez; bekleyen isteği yalnızca iki tarafı görür (12.6).
func view_war(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var town := world.layout.stations[player.open_station].town if player.open_station >= 0 else ""
	var authority := diplomacy.authority_of(town)
	if authority == null:
		return {}
	var tick := world.combat.tick
	var mine := hall.guilds.of(player.account)
	var me := mine.id if mine else 0
	var seconds := func(until: int) -> int: return _seconds(until - tick)
	var name_of := func(guild: int) -> String: return hall.guilds.all[guild].name if hall.guilds.all.has(guild) else "dağılmış lonca"
	return {
		"authority": {"name": authority.name, "allies": authority.takes_allies, "mercenaries": authority.takes_mercenaries,
				"excuses": authority.excuses, "peace": authority.keeps_town_peace, "consent": authority.needs_consent, "fee": authority.fee},
		"wars": diplomacy.live(authority.key).filter(func(war: Diplomacy.War) -> bool:
			return war.state == Diplomacy.State.ACTIVE or war.guilds.has(me)).map(func(war: Diplomacy.War) -> Dictionary:
				return {"id": war.id, "names": Array(war.names), "allies": war.allies.map(func(side: Dictionary) -> Array: return side.keys().map(name_of)),
						"asked": war.state == Diplomacy.State.ASKED, "starts": seconds.call(war.starts_tick), "left": seconds.call(war.ends_tick),
						"side": war.side_of(me), "main": war.guilds.has(me), "peace": war.peace,
						"may_join": me != 0 and authority.takes_allies and not war.has(me) and diplomacy.side_open_to(war, me) != Diplomacy.NOBODY}),
		"pacts": diplomacy.pacts.filter(func(one: Diplomacy.Pact) -> bool: return one.guilds.has(me)).map(func(one: Diplomacy.Pact) -> Dictionary:
			var other := one.guilds[1] if one.guilds[0] == me else one.guilds[0]
			return {"name": name_of.call(other), "signed": one.is_signed, "asked": one.guilds[0] == me, "broken": diplomacy.broken.get(other, 0)}),
	}


## Loncanın yapıları: [yer, parça sayısı, bakımı ödenmiş gün].
func places_of(world: GameWorld, guild: int) -> Array:
	return world.buildings.all.values().filter(func(one: Building) -> bool: return one.guild == guild).map(func(one: Building) -> Array:
		return [world.layout.place_name_at(one.origin), one.pieces.size(), one.funds / maxf(1.0, world.buildings.upkeep(one))])


## Tek satır, denetim karaktersiz ve sınırlı uzunlukta oyuncu yazısı.
static func clean(text: String, length: int) -> String:
	var kept := ""
	for letter in text:
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	return kept.strip_edges().left(length)


## Üstadın imza sözü (B12). Moderatörü olan sunucuda onaylanana dek eşyaya yazılmaz; boş söz öncekini kaldırır.
func _set_motto(world: GameWorld, id: int, text: String) -> bool:
	var player := world.players[id]
	if not MakerMark.is_any_master(player, world.experience.book, _balance):
		return false
	player.motto = clean(text, int(_balance.num("signature.words_length")))
	if player.motto.is_empty():
		player.motto_state = WorldPlayer.Motto.NONE
	else:
		player.motto_state = WorldPlayer.Motto.ALLOWED if moderators.is_empty() else WorldPlayer.Motto.WAITING
		player.tell(Note.MOTTO_SET if moderators.is_empty() else Note.MOTTO_WAITING)
	return true


func _post(world: GameWorld, id: int, code: int, reward: int, text: String) -> bool:
	var player := world.players[id]
	var job := JobBoard.Job.new()
	var kind := code & 0xff
	var what := code >> 8 & 0xff
	if kind >= JobBoard.Kind.size() or reward <= 0 or reward > int(_balance.num("board.max_reward")):
		return false
	job.kind = kind as JobBoard.Kind
	job.count = clampi(code >> 16, 1, int(_balance.num("board.max_count")))
	match job.kind:
		JobBoard.Kind.DELIVERY:
			var def := ItemCatalog.shared(_balance).by_id(what)
			if def == null or def.value <= 0:
				return false
			job.what = def.key
		JobBoard.Kind.HUNT:
			if what >= board.prey.size():
				return false
			job.what = board.prey[what]
		JobBoard.Kind.GUIDE:
			job.count = 1
			if not places_to_ask(world, player).has(what):
				return false
			job.what = world.layout.places[what].name
		JobBoard.Kind.FREE:
			job.count = 1
			if text.is_empty():
				return false
	if not board.may_post(player.account):
		player.tell(Note.JOB_LIMIT)
		return false
	if not player.pay(reward + board.fee):
		player.tell(Note.TOO_POOR, null, reward + board.fee)
		return false
	job.reward = reward
	job.text = text
	job.issuer = player.account
	job.town = world.layout.stations[world.layout.station_near(world.combat.fighters[id].position, INF, BOARD)].town
	board.add(job, world.combat.tick)
	player.tell(Note.JOB_POSTED, null, reward)
	return true


func _work(world: GameWorld, id: int, op: Op, job: JobBoard.Job) -> bool:
	var player := world.players[id]
	var tick := world.combat.tick
	var is_mine := job.issuer == player.account
	match op:
		Op.TAKE_JOB:
			if not board.take(job, player.account, tick):
				player.tell(Note.JOB_LIMIT)
				return false
			player.tell(Note.JOB_TAKEN)
			return true
		Op.CANCEL_JOB:
			if not is_mine or job.state != JobBoard.State.OPEN:
				return false
			board.close(job, JobBoard.State.WITHDRAWN, tick)
			world.pay(job.issuer, job.reward, Note.JOB_LAPSED)
			return true
		Op.DROP_JOB:
			if job.taker != player.account:
				return false
			board.drop(job, tick)
			_tell(world, job.issuer, Note.JOB_DROPPED)
			return true
		Op.HAND_IN:
			if job.taker != player.account or job.state != JobBoard.State.TAKEN:
				return false
			if job.kind == JobBoard.Kind.DELIVERY:
				return _hand_over(world, id, job)
			if job.kind == JobBoard.Kind.FREE:
				job.state = JobBoard.State.CLAIMED
				_tell(world, job.issuer, Note.JOB_CLAIMED)
				return true
		Op.APPROVE_JOB:
			if is_mine and job.kind == JobBoard.Kind.FREE and job.taker != "":
				_pay_out(world, job)
				return true
		Op.REFUSE_JOB:
			if is_mine and job.state == JobBoard.State.CLAIMED:
				job.state = JobBoard.State.TAKEN
				job.was_refused = true
				reputation.count(job.issuer, Reputation.Tally.REFUSED)
				_tell(world, job.taker, Note.JOB_REFUSED)
				return true
	return false


## Oyuncunun rehber arayabileceği yerler: uzaktan gördükleri ve kasabada adı bilinenler; bulunduğu yerleşim hariç.
func places_to_ask(world: GameWorld, player: WorldPlayer) -> Array[int]:
	var found: Array[int] = []
	var id: Variant = world.players.find_key(player)
	var desk := world.layout.station_near(world.combat.fighters[id].position, INF, BOARD) if id != null else -1
	if desk < 0:
		return found
	var town := world.layout.stations[desk].town
	var known := world.guides.heard_of(world, town)
	for i in world.layout.places.size():
		if world.layout.places[i].name != town and (known.has(i) or player.chart.stages[i] >= Chart.Stage.SEEN):
			found.append(i)
	return found


## Rehberlik işi, ilan sahibi üstlenenle birlikte yere varınca biter: yol yürünmüş olmalıdır (10.16).
func _check_guides(world: GameWorld) -> void:
	for job in board.all:
		if job.kind != JobBoard.Kind.GUIDE or job.state != JobBoard.State.TAKEN:
			continue
		var issuer: Variant = world.players.find_key(world.find_account(job.issuer))
		var taker: Variant = world.players.find_key(world.find_account(job.taker))
		if issuer == null or taker == null:
			continue
		var a := world.combat.fighters[issuer]
		var b := world.combat.fighters[taker]
		if a.is_down() or b.is_down() or a.position.distance_to(b.position) > _balance.num("board.guide_range"):
			continue
		for place in world.layout.places:
			if place.name == job.what and Vector2(a.position.x - place.position.x, a.position.z - place.position.z).length() < place.radius:
				_pay_out(world, job)
				world.tell_account(job.issuer, Note.JOB_GUIDED)
				_refresh(world)
				break


## Bütün mal bir kerede teslim edilir ve ilan sahibinin terminaline gider. Kırık ya da ücretsiz eşya sayılmaz.
func _hand_over(world: GameWorld, id: int, job: JobBoard.Job) -> bool:
	var player := world.players[id]
	var given: Array[Item] = []
	var trial := player.inventory.copy()
	var left := job.count
	for i in range(trial.bag.size() - 1, -1, -1):
		var item := trial.bag[i]
		if left > 0 and item.def.key == job.what and not item.is_starter and not item.has_legend() and item.durability > 0.0:
			var part := trial.remove_from_bag(i, mini(left, item.count))
			part.is_insured = false
			left -= part.count
			given.append(part)
	if left > 0:
		player.tell(Note.NO_MATERIAL)
		return false
	player.inventory.become(trial)
	world.sync_gear(id)
	var issuer := world.find_account(job.issuer)
	if issuer:
		for item in given:
			world.economy.deliver(issuer, item, job.town, world.combat.tick)
	job.done = job.count
	_pay_out(world, job)
	return true


func _pay_out(world: GameWorld, job: JobBoard.Job) -> void:
	board.close(job, JobBoard.State.PAID, world.combat.tick)
	job.done = job.count
	reputation.count(job.issuer, Reputation.Tally.PAID)
	reputation.count(job.taker, Reputation.Tally.DONE)
	world.pay(job.taker, job.reward, Note.JOB_PAID)


func _hunt(world: GameWorld, id: int, target: int, amount: int) -> bool:
	var player := world.players[id]
	var prey := world.account_of(target)
	if prey.is_empty() or prey == player.account or amount < int(_balance.num("bounty.min")):
		return false
	if not player.pay(amount):
		player.tell(Note.TOO_POOR, null, amount)
		return false
	bounties.place(prey, player.account, amount)
	player.tell(Note.BOUNTY_PLACED, null, amount)
	_tell(world, prey, Note.BOUNTY_ON_YOU, bounties.total_on(prey))
	return true


func _protect(world: GameWorld, id: int, amount: int) -> bool:
	var player := world.players[id]
	if not bounties.may_protect(player.account, amount):
		player.tell(Note.NOT_ENOUGH_PROTECTION, null, bounties.total_on(player.account))
		return false
	if not player.pay(amount):
		player.tell(Note.TOO_POOR, null, amount)
		return false
	bounties.protect(player.account, amount, world.combat.tick)
	player.tell(Note.PROTECTED, null, amount)
	return true


## Avı, korunana saldırıyı ve ölümü izler. Çağrının vuruşu efendisinindir.
func _follow(world: GameWorld, event: CombatEvent) -> void:
	var source := world.combat.lord_of(event.source)
	var target := event.target
	match event.type:
		Type.HIT:
			if world.players.has(source) and world.players.has(target) and bounties.protections.has(world.players[target].account):
				_raids[Vector2i(source, target)] = world.combat.tick + _raid_ticks
		Type.DOWNED:
			if world.players.has(target):
				_felled[target] = source
		Type.REVIVED:
			_felled.erase(target)
		Type.DIED:
			var hunter := source if world.players.has(source) and source != target else _felled.get(target, -1) as int
			_felled.erase(target)
			if world.players.has(target):
				notary.on_fall(world, hunter, target)
			if not world.players.has(hunter) or hunter == target:
				return
			if world.players.has(target):
				_collect(world, hunter, target)
			else:
				_count_prey(world, hunter, target)


## Bağlayan, esirin düşürücüsü sayılır: vazgeçerse ödül onundur (B9, B13).
func claim_fall(target: int, hunter: int) -> void:
	_felled[target] = hunter


## Canlı teslim de avdır: hedefteki ödüller avcıya geçer (B13).
func collect_alive(world: GameWorld, hunter: int, target: int) -> void:
	_felled.erase(target)
	_collect(world, hunter, target)


func _count_prey(world: GameWorld, hunter: int, target: int) -> void:
	var place := target - Creatures.FIRST_ID
	if place < 0 or place >= world.creatures.spots.size():
		return
	for job in board.hunted(world.players[hunter].account, world.creatures.spots[place].creature):
		_pay_out(world, job)
	_refresh(world)


func _collect(world: GameWorld, hunter: int, target: int) -> void:
	var account := world.players[hunter].account
	var prey := world.account_of(target)
	if account.is_empty() or prey.is_empty():
		return
	world.pay(account, bounties.claim(prey, account), Note.BOUNTY_EARNED)
	for pair: Vector2i in _raids.keys():
		if pair.x == target:
			world.pay(account, bounties.defend(world.account_of(pair.y), account), Note.DEFENCE_PAID)
			_raids.erase(pair)
	_refresh(world)


## Kanıt aracı (B13): karakterin baktığı yönde, önü açık olan oyuncular kareye girer.
func _take_evidence(world: GameWorld, id: int) -> bool:
	var me := world.combat.fighters[id]
	var one := Reputation.Evidence.new()
	one.owner = world.players[id].account
	one.tick = world.combat.tick
	one.day = world.climate.days
	one.place = world.layout.place_name_at(me.position)
	for other in world.players:
		var s := world.combat.fighters[other]
		if other != id and world.players[other].account and s.position.distance_to(me.position) < _evidence_range \
				and me.angle_to_point(s.position) < PI * 0.5 and not world.combat.is_hidden(s) \
				and world.layout.arena.first_hit(me.position + Vector3.UP * BodyZones.EYE_HEIGHT, s.position + Vector3.UP, true) == null:
			one.people.append(world.players[other].account)
			if s.in_combat():
				one.fighting.append(world.players[other].account)
	reputation.keep(one)
	world.players[id].tell(Note.EVIDENCE_KEPT, null, one.id)
	return true


func _complain(world: GameWorld, id: int, job_id: int, evidence_id: int, text: String) -> bool:
	var player := world.players[id]
	var job := board.find(job_id)
	var proof := reputation.find_evidence(evidence_id)
	if job == null or not job.involves(player.account) or job.taker.is_empty() or proof == null or proof.owner != player.account \
			or text.is_empty() or reputation.has_complained(player.account, job_id):
		return false
	var one := Reputation.Complaint.new()
	one.accuser = player.account
	one.accused = job.other_side(player.account)
	one.job = job_id
	one.about = describe(job)
	one.text = text
	one.evidence = evidence_id
	one.place = proof.place
	one.day = world.climate.days
	one.world = world.layout.name
	reputation.add(one)
	if job.kind != JobBoard.Kind.FREE:
		_settle(world, one, Reputation.judge(job, one.accused))
	elif not Reputation.is_worth_a_look(job, proof, one.accused):
		_settle(world, one, Reputation.State.REJECTED)
	else:
		player.tell(Note.COMPLAINT_WAITING)
		_tell(world, one.accused, Note.ACCUSED)
	return true


func _settle(world: GameWorld, complaint: Reputation.Complaint, state: Reputation.State) -> void:
	complaint.state = state
	var note := Note.COMPLAINT_UPHELD if state == Reputation.State.UPHELD else Note.COMPLAINT_REJECTED
	_tell(world, complaint.accuser, note)
	_tell(world, complaint.accused, note)


## İşin tek satırlık adı.
func describe(job: JobBoard.Job) -> String:
	match job.kind:
		JobBoard.Kind.DELIVERY:
			return "Teslimat: %d %s" % [job.count, ItemCatalog.shared(_balance).by_key(job.what).name]
		JobBoard.Kind.HUNT:
			return "Av: %d %s" % [job.count, _balance.text("board.prey." + job.what)]
		JobBoard.Kind.GUIDE:
			return "Rehberlik: %s" % job.what
	return job.text


## Hedefin panoda görünen yaklaşık yeri (B13).
func about(world: GameWorld, account: String) -> String:
	var player := world.find_account(account)
	var id: Variant = world.players.find_key(player)
	var at := Vector3.INF
	if id != null:
		at = player.outside if player.room >= 0 else world.combat.fighters[id].position
	elif player and player.left_as:
		at = player.left_as.position
	if at == Vector3.INF:
		return "yeri bilinmiyor"
	at = (at / _about).round() * _about
	var nearest: RegionLayout.Place = null
	for place in world.layout.places:
		if nearest == null or place.position.distance_to(at) < nearest.position.distance_to(at):
			nearest = place
	var where := "%s yakınları" % nearest.name if nearest else world.layout.name
	return where if id != null else "son görüldüğü yer: " + where


## Yazı ağırlıklı iş yerinin (NetCodec.WRITTEN) bu oyuncuya görünen hâli.
func view_at(kind: String, world: GameWorld, player: WorldPlayer) -> Dictionary:
	match kind:
		"guard":
			return justice.view(world, player)
		"registry":
			return hall.view(world, player)
		"lease":
			return world.leases.view(world, player)
		"banner":
			return world.buildings.view(world, player)
		"rift", "descent":
			return world.dungeons.view(world, player)
		"garden":
			return world.garden.view(world, player)
		"echo":
			return {}
		"memory":
			return world.domains.memories(world, player)
		"guide":
			return world.guides.view(world, player)
		"stable":
			return world.mounts.view(world, player)
		"grandmaster":
			return world.grandmaster.view(world, player)
		"forge", "bench", "cauldron":
			return world.workshops.view(world, player)
	return view(world, player)


## Panonun bir oyuncuya görünen hâli; hesaplar yerine numaralar gider.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var me := player.account
	var tick := world.combat.tick
	var jobs := board.all.filter(func(job: JobBoard.Job) -> bool: return job.state == JobBoard.State.OPEN or job.involves(me))
	var hunted: Array = []
	for target in bounties.prices:
		var row := {"who": world.number_of(target), "sum": bounties.total_on(target), "about": about(world, target)}
		if target == me:
			# Karşı bounty koyabilmesi için hedef, koyanları görür.
			row["by"] = bounties.prices[target].keys().map(world.number_of)  # yerleşimin ödülünde 0
		hunted.append(row)
	var protections: Array = []
	for target in bounties.protections:
		var one := bounties.protections[target]
		protections.append({"who": world.number_of(target), "pot": one.pot, "share": one.share, "men": one.mercenaries.size(),
				"mine": one.mercenaries.has(me), "left": _seconds(one.ends_tick - tick)})
	var is_moderator := moderators.has(player.number)
	var complaints := reputation.complaints.filter(func(one: Reputation.Complaint) -> bool:
		return one.accuser == me or one.accused == me or (is_moderator and one.state == Reputation.State.WAITING))
	var mottos: Array = []
	if is_moderator:
		for one: WorldPlayer in world.players.values() + world.away.values():
			if one != player and one.motto_state in [WorldPlayer.Motto.WAITING, WorldPlayer.Motto.ALLOWED]:
				mottos.append({"who": one.number, "text": one.motto, "state": one.motto_state})
	return {
		"master": MakerMark.is_any_master(player, world.experience.book, _balance), "motto": player.motto, "motto_state": player.motto_state,
		"mottos": mottos,
		"jobs": jobs.map(func(job: JobBoard.Job) -> Dictionary:
			return {"id": job.id, "kind": job.kind, "name": describe(job), "text": job.text, "reward": job.reward, "state": job.state,
					"done": job.done, "count": job.count, "left": _seconds(job.ends_tick - tick), "from": world.number_of(job.issuer), "to": world.number_of(job.taker),
					"mine": job.issuer == me, "taken": job.taker == me, "refused": job.was_refused,
					"complained": reputation.has_complained(me, job.id), "record": _profile(world, job.issuer)}),
		"events": world.world_events.view(world, player, world.layout.stations[player.open_station].town if player.open_station >= 0 else ""),
		"places": places_to_ask(world, player), "bounties": hunted, "protections": protections, "me": _profile(world, me),
		"evidence": reputation.evidence_of(me).map(func(one: Reputation.Evidence) -> Dictionary: return _describe_evidence(one, world)),
		"complaints": complaints.map(func(one: Reputation.Complaint) -> Dictionary:
			var proof := reputation.find_evidence(one.evidence)
			return {"id": one.id, "from": world.number_of(one.accuser), "to": world.number_of(one.accused), "about": one.about, "text": one.text,
					"reply": one.reply, "state": one.state, "world": one.world, "proof": _describe_evidence(proof, world) if proof else {},
					"judge": is_moderator and one.state == Reputation.State.WAITING and one.accuser != me and one.accused != me,
					"mine": one.accused == me}),
	}


func _describe_evidence(one: Reputation.Evidence, world: GameWorld) -> Dictionary:
	return {"id": one.id, "day": one.day, "place": one.place, "people": one.people.map(world.number_of)}


## [ödediği, geri çevirdiği, bitirdiği, bitirmediği, onaylanan şikâyet, öteki dünyalarda onaylanan].
func _profile(world: GameWorld, account: String) -> Array:
	var owner := world.find_account(account)
	return Array(reputation.record_of(account)) + [reputation.upheld_against(account),
			world.profiles.upheld_elsewhere(owner) if owner else 0]


func _refresh(world: GameWorld) -> void:
	world.economy.refresh_stalls(world, "board")


func _tell(world: GameWorld, account: String, note: Note, amount: int = 0) -> void:
	world.tell_account(account, note, amount)


static func _seconds(ticks: int) -> int:
	return maxi(0, ceili(ticks * CombatRules.DT))


func to_data(tick: int) -> Dictionary:
	return {"board": board.to_data(tick), "bounties": bounties.to_data(tick), "reputation": reputation.to_data(tick),
			"law": justice.law.to_data(tick),
			"guilds": hall.guilds.to_data(tick), "diplomacy": diplomacy.to_data(tick), "contracts": notary.contracts.to_data(tick)}


func apply_data(data: Dictionary, tick: int) -> void:
	board.apply_data(data.board, tick)
	bounties.apply_data(data.bounties, tick)
	reputation.apply_data(data.reputation, tick)
	if data.has("law"):
		justice.law.apply_data(data.law, tick)
	if data.has("guilds"):
		hall.guilds.apply_data(data.guilds, tick)
	if data.has("diplomacy"):
		diplomacy.apply_data(data.diplomacy, tick)
		notary.contracts.apply_data(data.contracts, tick)
