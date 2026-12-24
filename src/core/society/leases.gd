class_name Leases
extends RefCounted
## Şehirdeki kiralık lonca binaları (B15): lonca kasasından depozito ve günlük kirayla tutulur. Üyeler içerideki ortak
## sandığı kullanır; kapıda yerleşimin muhafızından güçlü bir bina muhafızı durur ve zorlanan kilit alarm verir.
## Tam güvenli değildir: muhafızı aşan ve bir süre kilitle uğraşan herkes sandığı bir süreliğine açar.

const DESK: Array[String] = ["lease"]
const Op := GameWorld.Op
const Note := WorldPlayer.Note
const SECOND := CombatRules.TICK_RATE
## Justice.raid anahtarı: yapılar artı, kuşatma araçları eksi numara kullanır; binalar onların çok altındadır.
const RAID_KEY := -1000000

class Lease:
	## Binanın iş yeri (RegionLayout.stations sırası).
	var station := -1
	## Kiracı lonca; boşsa 0.
	var guild := 0
	var chest: Inventory
	## Ödenmiş kiranın kalanı, adım; eksiye indiğinde borç süresi işler.
	var paid := 0
	var deposit := 0
	## Zorlanmış kilidin açık kalacağı süre, adım.
	var open_left := 0


class Forcing:
	## Kilitle uğraşan oyuncu.
	var station := -1
	var left := 0


## İş yeri -> bina.
var all: Dictionary[int, Lease] = {}
## Oyuncu -> kilidi zorlaması.
var forcing: Dictionary[int, Forcing] = {}

var _balance: Node
var _day := 0


func _init(balance: Node, layout: RegionLayout) -> void:
	_balance = balance
	_day = CombatRules.to_ticks(balance.num("climate.day_s"))
	for i in layout.stations.size():
		if DESK.has(layout.stations[i].kind):
			all[i] = Lease.new()
			all[i].station = i


func num(key: String) -> float:
	return _balance.num("lease." + key)


func of(guild: int) -> Lease:
	for lease: Lease in all.values():
		if guild != 0 and lease.guild == guild:
			return lease
	return null


## Sandık bu oyuncuya açık mı: kiracının üyesi ya da kilidi kırılmışken herkes.
func is_open_to(world: GameWorld, lease: Lease, player: WorldPlayer) -> bool:
	if lease.guild == 0:
		return false
	var guild := world.society.hall.guilds.of(player.account)
	return lease.open_left > 0 or (guild != null and guild.id == lease.guild)


## Bu iş yerinin oyuncuya açık sandığı; değilse null.
func chest_for(world: GameWorld, station: int, player: WorldPlayer) -> Inventory:
	var lease: Lease = all.get(station)
	return lease.chest if lease and is_open_to(world, lease, player) else null


func act(world: GameWorld, id: int, op: Op) -> bool:
	var station := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), DESK)
	if station < 0 or world.combat.fighters[id].is_down() or world.society.justice.is_barred(world, id, station):
		return false
	var lease := all[station]
	var player := world.players[id]
	var guilds := world.society.hall.guilds
	var guild := guilds.of(player.account)
	if op == Op.FORCE_HALL:
		return _begin_force(world, id, lease)
	if guild == null:
		player.tell(Note.NEEDS_GUILD)
		return false
	if not guilds.may(guild, player.account, guild.charter.build, world.combat.tick):
		player.tell(Note.NO_RIGHT)
		return false
	return _rent(world, player, guild, lease) if op == Op.RENT_HALL else _give_back(world, player, guild, lease)


## İlk günün kirası ve depozito kasadan çıkar. Lonca tek bina tutar.
func _rent(world: GameWorld, player: WorldPlayer, guild: Guilds.Guild, lease: Lease) -> bool:
	if lease.guild != 0:
		return false
	if of(guild.id) != null:
		player.tell(Note.LEASE_LIMIT)
		return false
	var price := int(num("deposit")) + int(num("rent"))
	if guild.purse < price:
		player.tell(Note.TOO_POOR, null, price)
		return false
	guild.purse -= price
	_settle(world, lease, guild.id, int(num("deposit")), _day)
	world.society.hall.tell_guild(world, guild.id, Note.LEASE_TAKEN)
	return true


## Ücretsiz tutar (test dünyası): en yakın boş bina.
func grant(world: GameWorld, guild: Guilds.Guild, at: Vector3) -> bool:
	var nearest: Lease = null
	for lease: Lease in all.values():
		if lease.guild == 0 and (nearest == null or world.layout.stations[lease.station].position.distance_to(at)
				< world.layout.stations[nearest.station].position.distance_to(at)):
			nearest = lease
	if nearest == null or of(guild.id) != null:
		return false
	guild.purse += int(num("rent")) * 2
	_settle(world, nearest, guild.id, int(num("deposit")), _day)
	return true


func _settle(world: GameWorld, lease: Lease, guild: int, deposit: int, paid: int) -> void:
	lease.guild = guild
	lease.deposit = deposit
	lease.paid = paid
	lease.open_left = 0
	lease.chest = world.new_chest("lease.chest")
	world.society.justice.guards.hire(world, lease.station)
	world.economy.refresh_stalls(world, "lease")


## Boş sandıkla bırakılan binanın depozitosu kasaya döner.
func _give_back(world: GameWorld, player: WorldPlayer, guild: Guilds.Guild, lease: Lease) -> bool:
	if lease.guild != guild.id:
		return false
	if not lease.chest.bag.is_empty():
		player.tell(Note.LEASE_NOT_EMPTY)
		return false
	guild.purse += lease.deposit
	world.society.hall.tell_guild(world, guild.id, Note.LEASE_ENDED)
	_vacate(world, lease)
	return true


func _vacate(world: GameWorld, lease: Lease) -> void:
	lease.guild = 0
	lease.chest = null
	lease.deposit = 0
	lease.open_left = 0
	for id: int in forcing.keys():
		if forcing[id].station == lease.station:
			forcing.erase(id)
	world.society.justice.guards.dismiss(world, lease.station)
	world.economy.refresh_stalls(world, "lease")


## Kilitle uğraşmaya başlamak alarmı çaldırır: loncaya haber gider, muhafızlar oraya gelir, gören tanık olur (B14).
func _begin_force(world: GameWorld, id: int, lease: Lease) -> bool:
	var player := world.players[id]
	if lease.guild == 0 or is_open_to(world, lease, player) or forcing.has(id):
		return false
	var one := Forcing.new()
	one.station = lease.station
	one.left = CombatRules.to_ticks(num("force_s"))
	forcing[id] = one
	var station := world.layout.stations[lease.station]
	var guild := world.society.hall.guilds.all[lease.guild]
	world.society.justice.guards.call_to(world, station.town, station.position + station.facing)
	world.society.justice.guards.resist(world, lease.station, id)
	if world.society.justice.raid(world, id, RAID_KEY - lease.station, Law.Crime.SABOTAGE, guild.leader()):
		world.society.hall.tell_guild(world, lease.guild, Note.LEASE_ALARM)
	player.is_stall_changed = true
	return true


## Zorla açılmış sandıktan alınan her şey hırsızlıktır.
func on_taken(world: GameWorld, id: int) -> void:
	var lease: Lease = all.get(world.players[id].open_station)
	if lease == null or lease.guild == 0:
		return
	var guild := world.society.hall.guilds.of(world.players[id].account)
	if guild == null or guild.id != lease.guild:
		world.society.justice.raid(world, id, RAID_KEY - lease.station, Law.Crime.THEFT, world.society.hall.guilds.all[lease.guild].leader())


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if (event.type == CombatEvent.Type.HIT or event.type == CombatEvent.Type.BLOCKED) and forcing.has(event.target):
			_stop(world, event.target)
	for id: int in forcing.keys():
		_force(world, id)
	if world.combat.tick % SECOND != 0:
		return
	for lease: Lease in all.values():
		if lease.guild == 0:
			continue
		if lease.open_left > 0:
			lease.open_left = maxi(0, lease.open_left - SECOND)
			if lease.open_left == 0:
				world.economy.refresh_stalls(world, "lease")
		_charge(world, lease)


func _stop(world: GameWorld, id: int) -> void:
	forcing.erase(id)
	if world.players.has(id):
		world.players[id].tell(Note.LEASE_FORCE_STOPPED)
		world.players[id].is_stall_changed = true


func _force(world: GameWorld, id: int) -> void:
	var one := forcing[id]
	if not world.players.has(id):
		forcing.erase(id)
		return
	var s := world.combat.fighters[id]
	if s.is_down() or world.combat.held.has(id) or not world.layout.is_same_side(s.position, one.station) \
			or s.position.distance_to(world.layout.stations[one.station].position) > _balance.num("stations.reach"):
		_stop(world, id)
		return
	one.left -= 1
	if one.left > 0:
		return
	forcing.erase(id)
	var lease := all[one.station]
	lease.open_left = CombatRules.to_ticks(num("open_s"))
	world.players[id].tell(Note.LOCK_BROKEN)
	world.society.hall.tell_guild(world, lease.guild, Note.LEASE_BROKEN)
	world.economy.refresh_stalls(world, "lease")


## Gün dolunca kira kasadan ödenir. Kasa yetmezse borç süresi işler; o da dolarsa bina boşaltılır, depozito borca sayılır.
func _charge(world: GameWorld, lease: Lease) -> void:
	lease.paid -= SECOND
	if lease.paid > 0:
		return
	var guild := world.society.hall.guilds.all[lease.guild]
	var rent := int(num("rent"))
	if guild.purse >= rent:
		guild.purse -= rent
		lease.paid = _day
		world.economy.refresh_stalls(world, "lease")
	elif lease.paid <= -CombatRules.to_ticks(num("grace_s")):
		world.society.hall.tell_guild(world, guild.id, Note.LEASE_EVICTED)
		_send_home(world, lease, guild.leader())
		_vacate(world, lease)
	elif lease.paid > -SECOND:
		world.society.hall.tell_guild(world, guild.id, Note.LEASE_UNPAID, ceili(num("grace_s") / 60.0))
		world.economy.refresh_stalls(world, "lease")


## Sandıktakiler yok olmaz: yerleşimin terminalinden teslim alınır (B12).
func _send_home(world: GameWorld, lease: Lease, account: String) -> void:
	var player := world.find_account(account)
	if player:
		for item in lease.chest.bag:
			world.economy.deliver(player, item, world.layout.stations[lease.station].town, world.combat.tick)


## Dağılan loncanın malı ve depozitosu son üyesinindir.
func on_guild_gone(world: GameWorld, guild: int, account: String) -> void:
	var lease := of(guild)
	if lease:
		_send_home(world, lease, account)
		world.pay(account, lease.deposit, Note.GUILD_PAID)
		_vacate(world, lease)


func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var lease := all[player.open_station]
	var guilds := world.society.hall.guilds
	var own := guilds.of(player.account)
	var id: int = world.players.find_key(player)
	var shown := {
		"rent": int(num("rent")), "deposit": int(num("deposit")), "day": roundi(num_day() / 60.0), "tenant": "", "mine": false,
		"may": own != null and guilds.may(own, player.account, own.charter.build, world.combat.tick),
		"purse": own.purse if own else 0, "guild": own != null, "has": own != null and of(own.id) != null,
		"open": is_open_to(world, lease, player), "force": roundi(num("force_s")), "forcing": forcing.has(id),
	}
	if lease.guild != 0:
		shown.tenant = guilds.all[lease.guild].name
		shown.mine = own != null and own.id == lease.guild
		shown.broken = lease.open_left > 0
		if shown.mine:
			shown.left = ceili(lease.paid * CombatRules.DT / 60.0)
			shown.grace = ceili((lease.paid * CombatRules.DT + num("grace_s")) / 60.0)
	return shown


func num_day() -> float:
	return _day * CombatRules.DT


func to_data(layout: RegionLayout) -> Array:
	return all.values().filter(func(lease: Lease) -> bool: return lease.guild != 0).map(func(lease: Lease) -> Dictionary:
		return {"town": layout.stations[lease.station].town, "name": layout.stations[lease.station].name, "guild": lease.guild,
				"paid": lease.paid, "deposit": lease.deposit, "open": lease.open_left, "items": ItemData.write_all(lease.chest.bag)})


## Loncalardan sonra çağrılır. Binası artık haritada olmayanın malı liderine döner.
func apply_data(rows: Array, world: GameWorld, catalog: ItemCatalog) -> void:
	for row: Dictionary in rows:
		var guild: Guilds.Guild = world.society.hall.guilds.all.get(int(row.guild))
		if guild == null:
			continue
		var items := ItemData.read_all(row.items, catalog)
		var home: Lease = null
		for lease: Lease in all.values():
			var station := world.layout.stations[lease.station]
			if station.town == row.town and station.name == row.name and lease.guild == 0:
				home = lease
		if home:
			_settle(world, home, guild.id, int(row.deposit), int(row.paid))
			home.open_left = int(row.open)
		else:
			guild.purse += int(row.deposit)
		var leader := world.find_account(guild.leader())
		for item: Item in items:
			if item and not (home and home.chest.take(item, false)) and leader:
				world.economy.deliver(leader, item, row.town, world.combat.tick)
