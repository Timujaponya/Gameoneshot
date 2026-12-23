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
			var number := target >> 4 & 0xfff
			var who := world.account_of(number)
			if motion >= Guilds.Motion.size():
				return false
			var one := guilds.propose(guild, account, motion as Guilds.Motion, who, amount, tick)
			if one == null:
				player.tell(Note.NO_RIGHT)
				return false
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
		var is_done := guilds.carry_out(guild, one)
		_tell_all(world, guild, Note.MOTION_PASSED if is_done else Note.MOTION_FAILED)
		if is_done and one.motion == Guilds.Motion.SPEND:
			world.pay(one.who, one.value, Note.GUILD_PAID)
		if one.motion in [Guilds.Motion.EXPEL, Guilds.Motion.RANK, Guilds.Motion.CHARTER]:
			_review(world, guild)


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


## Kâtipte görünen: yalnızca kendi loncası (12.6).
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var shown := _view_guild(world, player)
	shown.crew = {"price": int(world.crews.num("price")), "minutes": roundi(world.crews.num("contract_s") / 60.0),
			"mine": world.crews.count_of(player.account), "most": int(world.crews.num("per_player"))}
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
			return {"id": one.id, "motion": one.motion, "by": world.number_of(one.by), "who": world.number_of(one.who), "value": one.value,
					"yes": one.votes.values().count(true), "no": one.votes.values().count(false), "voted": one.votes.has(player.account)}),
		"places": world.society.places_of(world, guild.id),
	}
