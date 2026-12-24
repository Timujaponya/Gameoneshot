class_name GuildHall
extends RefCounted
## Oyuncuların kâtipte loncalarıyla yaptıkları (B15). Kurallar Guilds'tedir; para ve haber buradan geçer.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const DESK: Array[String] = ["registry"]

var guilds: Guilds

var _balance: Node
## Davet edilen hesap -> lonca numaraları.
var _invites: Dictionary[String, Array] = {}


func _init(balance: Node) -> void:
	_balance = balance
	guilds = Guilds.new(balance)


func step(world: GameWorld) -> void:
	if world.combat.tick % CombatRules.TICK_RATE == 0:
		var online: Array[String] = []
		online.assign(world.players.values().map(func(player: WorldPlayer) -> String: return player.account))
		guilds.step(world.combat.tick, online)
		for war in world.society.diplomacy.step(world.combat.tick):
			if war.ends_tick <= world.combat.tick:
				_end_war(world, war)
			else:
				war.is_announced = true
				_tell_war(world, war, Note.WAR_BEGUN)


func act(world: GameWorld, id: int, op: Op, amount: int, target: int, text: String) -> bool:
	if not world.economy.is_near(world, id, DESK):
		return false
	var is_done := _act(world, id, op, amount, target, text)
	if is_done:
		world.economy.refresh_stalls(world, "registry")
	return is_done


func _act(world: GameWorld, id: int, op: Op, amount: int, target: int, text: String) -> bool:
	var player := world.players[id]
	var account := player.account
	var tick := world.combat.tick
	var guild := guilds.of(account)
	if op == Op.FOUND_GUILD:
		return _found(world, player, Society.clean(text, int(_balance.num("guild.name_length"))))
	if op == Op.JOIN_GUILD:
		if guild or not _invites.get(account, []).has(target) or not guilds.all.has(target) or not guilds.join(guilds.all[target], account):
			return false
		_invites.erase(account)
		_tell_all(world, guilds.all[target], Note.GUILD_JOINED, player.number)
		return true
	if guild == null:
		return false
	match op:
		Op.CALL_TO_GUILD:
			var other := world.account_of(target)
			if other.is_empty() or guilds.of(other) or not guilds.may(guild, account, guild.charter.invite, tick):
				return false
			var known: Array = _invites.get_or_add(other, [])
			if not known.has(guild.id):
				known.append(guild.id)
			world.tell_account(other, Note.GUILD_INVITED, player.number)
			player.tell(Note.GUILD_INVITE_SENT, null, target)
			return true
		Op.LEAVE_GUILD:
			player.tell(Note.GUILD_LEFT)
			if guilds.leave(guild, account):
				# Son üye kasadakini alır; para yok olmaz.
				world.pay(account, guild.purse, Note.GUILD_PAID)
				world.leases.on_guild_gone(world, guild.id, account)
				world.society.on_guild_gone(world, guild.id)
			else:
				_review(world, guild)
			return true
		Op.GIVE_TO_GUILD:
			if amount <= 0 or not player.pay(amount):
				return false
			guild.purse += amount
			return true
		Op.MOTION:
			var motion := target & 0xf
			var number := target >> 4 & 0xffff
			var who := world.account_of(number)
			if motion >= Guilds.Motion.size():
				return false
			var foreign := _foreign(world, id, guild, motion as Guilds.Motion, amount, text)
			if motion >= Guilds.Motion.WAR and foreign.is_empty():
				return false
			var one := guilds.propose(guild, account, motion as Guilds.Motion, who, foreign.get("value", amount), tick)
			if one == null:
				player.tell(Note.NO_RIGHT)
				return false
			one.authority = foreign.get("authority", "")
			one.about = foreign.get("about", "")
			_decide(world, guild, one)
			return true
		Op.VOTE:
			for one in guild.proposals:
				if one.id == target:
					one.votes[account] = amount == 1
					_decide(world, guild, one)
					return true
	return false


func _found(world: GameWorld, player: WorldPlayer, name: String) -> bool:
	var fee := int(_balance.num("guild.fee"))
	if guilds.of(player.account) or player.account.is_empty() or name.length() < 3:
		return false
	if not guilds.is_name_free(name):
		player.tell(Note.NAME_TAKEN)
		return false
	if not player.pay(fee):
		player.tell(Note.TOO_POOR, null, fee)
		return false
	guilds.found(name, player.account, world.combat.tick)
	player.tell(Note.GUILD_FOUNDED)
	return true


func _decide(world: GameWorld, guild: Guilds.Guild, one: Guilds.Proposal) -> void:
	var verdict := guilds.verdict(guild, one, world.combat.tick)
	if verdict == 0:
		_tell_all(world, guild, Note.MOTION_OPEN)
	elif verdict < 0:
		guild.proposals.erase(one)
		_tell_all(world, guild, Note.MOTION_FAILED)
	else:
		var is_done := guilds.carry_out(guild, one) and (one.motion < Guilds.Motion.WAR or _treat(world, guild, one))
		_tell_all(world, guild, Note.MOTION_PASSED if is_done else Note.MOTION_FAILED)
		if is_done and one.motion == Guilds.Motion.SPEND:
			world.pay(one.who, one.value, Note.GUILD_PAID)
		if one.motion in [Guilds.Motion.EXPEL, Guilds.Motion.RANK, Guilds.Motion.CHARTER]:
			_review(world, guild)


## Başka loncayı ilgilendiren önergenin karşı tarafı; geçersizse nedenini söyler ve boş döner. Savaşı, önünde durulan
## kâtibin bağlı olduğu otorite tanır (12.3).
func _foreign(world: GameWorld, id: int, guild: Guilds.Guild, motion: Guilds.Motion, value: int, name: String) -> Dictionary:
	var player := world.players[id]
	var diplomacy := world.society.diplomacy
	var authority := world.society.notary.authority_at(world, id)
	match motion:
		Guilds.Motion.WAR, Guilds.Motion.ALLY, Guilds.Motion.UNALLY:
			var other: Guilds.Guild = guilds.by_name(name)
			if other == null or other == guild:
				player.tell(Note.NO_SUCH_GUILD)
				return {}
			var is_open := diplomacy.pact_of(guild.id, other.id) != null
			if motion == Guilds.Motion.WAR:
				is_open = authority != null and diplomacy.may_ask(authority, guild.id, other.id)
			elif motion == Guilds.Motion.ALLY:
				is_open = not diplomacy.are_allied(guild.id, other.id) and not diplomacy.are_at_war(guild.id, other.id)
			if not is_open:
				player.tell(Note.WAR_NOT_NOW)
				return {}
			return {"value": other.id, "authority": authority.key if authority else "", "about": other.name}
		Guilds.Motion.PEACE, Guilds.Motion.JOIN_WAR:
			var war := diplomacy.find(value)
			if war == null or war.state == Diplomacy.State.OVER or war.has(guild.id) != (motion == Guilds.Motion.PEACE) \
					or (motion == Guilds.Motion.JOIN_WAR and diplomacy.side_open_to(war, guild.id) == Diplomacy.NOBODY):
				player.tell(Note.WAR_NOT_NOW)
				return {}
			return {"value": war.id, "authority": war.authority, "about": " – ".join(war.names)}
	return {}


## Kabul edilen savaş, barış ve ittifak önergesini uygular. Oylama sürerken koşul bozulduysa false.
func _treat(world: GameWorld, guild: Guilds.Guild, one: Guilds.Proposal) -> bool:
	var diplomacy := world.society.diplomacy
	var tick := world.combat.tick
	var other: Guilds.Guild = guilds.all.get(one.value)
	match one.motion:
		Guilds.Motion.WAR:
			var authority: Diplomacy.Authority = diplomacy.authorities.get(one.authority)
			if other == null or authority == null or not diplomacy.may_ask(authority, guild.id, other.id):
				return false
			if diplomacy.asked_by(authority.key, other.id, guild.id) == null:
				if guild.purse < authority.fee:
					return false
				guild.purse -= authority.fee
			var war := diplomacy.ask(authority, guild, other, tick)
			if war.state == Diplomacy.State.ASKED:
				_tell_all(world, other, Note.WAR_ASKED)
			else:
				_tell_war(world, war, Note.WAR_RECOGNISED, ceili(_balance.num("war.notice_s") / 60.0))
			return true
		Guilds.Motion.PEACE:
			var war := diplomacy.find(one.value)
			if war == null or war.state == Diplomacy.State.OVER or not war.has(guild.id):
				return false
			var side := war.side_of(guild.id)
			if not war.guilds.has(guild.id):
				war.allies[side].erase(guild.id)
				return true
			war.peace[side] = true
			if war.state == Diplomacy.State.ASKED or war.peace[1 - side]:
				_end_war(world, war)
			else:
				tell_guild(world, war.guilds[1 - side], Note.PEACE_OFFERED)
			return true
		Guilds.Motion.JOIN_WAR:
			var war := diplomacy.find(one.value)
			if war == null or not diplomacy.join(war, guild.id, tick):
				return false
			_tell_war(world, war, Note.WAR_JOINED)
			return true
		Guilds.Motion.ALLY:
			if other == null or diplomacy.are_allied(guild.id, other.id) or diplomacy.are_at_war(guild.id, other.id):
				return false
			var pact := diplomacy.offer_pact(guild.id, other.id, tick)
			_tell_all(world, other, Note.PACT_SIGNED if pact.is_signed else Note.PACT_OFFERED)
			return true
		Guilds.Motion.UNALLY:
			if other == null or diplomacy.pact_of(guild.id, other.id) == null:
				return false
			if diplomacy.drop_pact(guild.id, other.id):
				_tell_all(world, other, Note.PACT_BROKEN)
			return true
	return false


## Savaşı kapatır. Hiç tanınmamış isteğin harcı geri döner.
func _end_war(world: GameWorld, war: Diplomacy.War) -> void:
	_tell_war(world, war, Note.WAR_OVER)
	if war.state == Diplomacy.State.ASKED:
		if guilds.all.has(war.guilds[Diplomacy.ATTACKER]):
			guilds.all[war.guilds[Diplomacy.ATTACKER]].purse += world.society.diplomacy.authorities[war.authority].fee
		world.society.diplomacy.wars.erase(war)
	else:
		world.society.diplomacy.end(war, world.combat.tick)
	world.society.notary.on_war_over(world, war.id)
	world.economy.refresh_stalls(world, "registry")


func on_guild_gone(world: GameWorld, guild: int) -> void:
	for war in world.society.diplomacy.forget(guild):
		_end_war(world, war)


func _tell_war(world: GameWorld, war: Diplomacy.War, note: Note, amount: int = 0) -> void:
	for guild: int in Array(war.guilds) + war.allies[0].keys() + war.allies[1].keys():
		tell_guild(world, guild, note, amount)


## Seçmen sayısı değişince bekleyen önergeler sonuca varmış olabilir.
func _review(world: GameWorld, guild: Guilds.Guild) -> void:
	for one: Guilds.Proposal in guild.proposals.duplicate():
		if guild.proposals.has(one) and guilds.verdict(guild, one, world.combat.tick) != 0:
			_decide(world, guild, one)


func _tell_all(world: GameWorld, guild: Guilds.Guild, note: Note, amount: int = 0) -> void:
	for account in guild.members:
		world.tell_account(account, note, amount)


func tell_guild(world: GameWorld, id: int, note: Note, amount: int = 0) -> void:
	if guilds.all.has(id):
		_tell_all(world, guilds.all[id], note, amount)


## Oyundaki lonca arkadaşlarından haber menzilindekiler, numara -> yer (B19 Mini harita). Gruptakiler zaten bilinir.
func mates_near(world: GameWorld, id: int) -> Dictionary[int, Vector2]:
	var near: Dictionary[int, Vector2] = {}
	var guild := guilds.of(world.players[id].account)
	if guild == null:
		return near
	var party := world.parties.of(id)
	for other in world.players:
		if other == id or not guild.members.has(world.players[other].account) or (party and party.members.has(other)):
			continue
		if world.parties.is_in_touch(world, id, other):
			var at := world.combat.fighters[other].position
			near[other] = Vector2(at.x, at.z).round()
	return near


## Kâtipte görünen: yalnızca kendi loncası (12.6).
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var shown := _view_guild(world, player)
	shown.merge(world.society.view_war(world, player))
	shown.contracts = world.society.notary.view(world, player)
	shown.crew = {"price": int(world.crews.num("price")), "minutes": roundi(world.crews.num("contract_s") / 60.0),
			"mine": world.crews.count_of(player.account), "most": int(world.crews.num("per_player"))}
	shown.workers = world.workers.view_hire(world, player, false)
	shown.soldiers = world.soldiers.view(world, player)
	return shown


func _view_guild(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var tick := world.combat.tick
	var guild := guilds.of(player.account)
	if guild == null:
		return {"fee": int(_balance.num("guild.fee")), "invites": _invites.get(player.account, []).filter(
				func(id: int) -> bool: return guilds.all.has(id)).map(func(id: int) -> Dictionary: return {"id": id, "name": guilds.all[id].name})}
	return {
		"name": guild.name, "purse": guild.purse, "charter": guild.charter.to_code(), "heir": world.number_of(guild.successor()),
		"me": player.number, "rank": guilds.rank_of(guild, player.account, tick), "acting": world.number_of(guilds.acting_leader(guild, tick)),
		"members": guild.members.keys().map(func(account: String) -> Array: return [world.number_of(account), guild.members[account]]),
		"motions": guild.proposals.map(func(one: Guilds.Proposal) -> Dictionary:
			return {"id": one.id, "motion": one.motion, "by": world.number_of(one.by), "who": world.number_of(one.who), "value": one.value, "about": one.about,
					"yes": one.votes.values().count(true), "no": one.votes.values().count(false), "voted": one.votes.has(player.account)}),
		"places": world.society.places_of(world, guild.id),
	}
