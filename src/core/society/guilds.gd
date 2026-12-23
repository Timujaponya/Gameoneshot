class_name Guilds
extends RefCounted
## Loncalar (B15 Yönetim ve depo): üyeler, tüzük, kasa, önergeler ve lider yokken halefiyet. Üyelik gizlidir (12.6):
## bir loncayı yalnızca kendi üyeleri görür.

enum Rank { MEMBER, COUNCIL, LEADER }
## Kararı kimin verdiği: lider tek başına, konsey çoğunluğu, üye çoğunluğu; karma: para ve kişilerde lider, düzende üyeler.
enum Style { LEADER, COUNCIL, VOTE, HYBRID }
## WAR'dan sonrası başka loncalarladır (Diplomacy): value karşı lonca, PEACE ve JOIN_WAR'da savaş numarasıdır.
enum Motion { SPEND, EXPEL, RANK, CHARTER, HEIR, WAR, PEACE, JOIN_WAR, ALLY, UNALLY }
const PERSONAL: Array[Motion] = [Motion.SPEND, Motion.EXPEL, Motion.RANK, Motion.HEIR]

class Charter:
	var style := Style.LEADER
	## Davet, inşa ve önerge için gereken en düşük rütbe.
	var invite := Rank.COUNCIL
	var build := Rank.MEMBER
	var move := Rank.COUNCIL
	## Lider bu kadar saat görünmezse yerine vekil geçer.
	var absence := 24

	## Ağda ve önergede tek sayı olarak gider.
	func to_code() -> int:
		return style | invite << 2 | build << 4 | move << 6 | absence << 8

	static func from_code(code: int) -> Charter:
		var one := Charter.new()
		one.style = code & 3 as Style
		one.invite = mini(code >> 2 & 3, Rank.LEADER) as Rank
		one.build = mini(code >> 4 & 3, Rank.LEADER) as Rank
		one.move = mini(code >> 6 & 3, Rank.LEADER) as Rank
		one.absence = clampi(code >> 8, 1, 720)
		return one


class Proposal:
	var id := 0
	var motion := Motion.SPEND
	var by := ""
	## İlgili üye ve sayı (para, rütbe ya da tüzük).
	var who := ""
	var value := 0
	## Savaş önergesinin sunulacağı otorite ve ekranda yazan karşı taraf.
	var authority := ""
	var about := ""
	## Hesap -> evet mi.
	var votes: Dictionary[String, bool] = {}
	var ends_tick := 0


class Guild:
	var id := 0
	var name := ""
	## Katılış sırasıyla; ilki en eskisidir.
	var members: Dictionary[String, Rank] = {}
	var charter := Charter.new()
	## Liderin seçtiği halef; boşsa en eski konsey üyesi, o da yoksa en eski üye.
	var heir := ""
	var purse := 0
	var proposals: Array[Proposal] = []
	var leader_seen := 0

	func leader() -> String:
		var found: Variant = members.find_key(Rank.LEADER)
		return found if found else ""

	func successor() -> String:
		if members.has(heir) and heir != leader():
			return heir
		for rank: Rank in [Rank.COUNCIL, Rank.MEMBER]:
			for account in members:
				if members[account] == rank:
					return account
		return ""


var all: Dictionary[int, Guild] = {}

var _next_id := 1
var _balance: Node
var _life := 0


func _init(balance: Node) -> void:
	_balance = balance
	_life = CombatRules.to_ticks(balance.num("guild.proposal_s"))


func step(tick: int, online: Array[String]) -> void:
	for guild: Guild in all.values():
		if online.has(guild.leader()):
			guild.leader_seen = tick
		for one: Proposal in guild.proposals.duplicate():
			if one.ends_tick <= tick:
				guild.proposals.erase(one)


func of(account: String) -> Guild:
	if account.is_empty():
		return null
	for guild: Guild in all.values():
		if guild.members.has(account):
			return guild
	return null


func by_name(name: String) -> Guild:
	for guild: Guild in all.values():
		if guild.name.to_lower() == name.strip_edges().to_lower():
			return guild
	return null


func is_name_free(name: String) -> bool:
	return by_name(name) == null


func found(name: String, leader: String, tick: int) -> Guild:
	var guild := Guild.new()
	guild.id = _next_id
	_next_id += 1
	guild.name = name
	guild.members[leader] = Rank.LEADER
	guild.leader_seen = tick
	all[guild.id] = guild
	return guild


## Lider uzun süredir yoksa halefi, dönene dek onun yetkisini kullanır.
func acting_leader(guild: Guild, tick: int) -> String:
	return guild.successor() if tick - guild.leader_seen > guild.charter.absence * Law.HOUR and guild.successor() else guild.leader()


func rank_of(guild: Guild, account: String, tick: int) -> Rank:
	return Rank.LEADER if acting_leader(guild, tick) == account else guild.members.get(account, Rank.MEMBER) as Rank


func may(guild: Guild, account: String, needed: Rank, tick: int) -> bool:
	return guild.members.has(account) and rank_of(guild, account, tick) >= needed


func join(guild: Guild, account: String) -> bool:
	if of(account) or guild.members.size() >= int(_balance.num("guild.max_members")):
		return false
	guild.members[account] = Rank.MEMBER
	return true


## Ayrılan liderin yerine halefi geçer. Üyesi kalmayan lonca dağılır; dağıldıysa true.
func leave(guild: Guild, account: String) -> bool:
	if guild.members.get(account) == Rank.LEADER and guild.successor():
		guild.members[guild.successor()] = Rank.LEADER
	guild.members.erase(account)
	if guild.heir == account:
		guild.heir = ""
	for one in guild.proposals:
		one.votes.erase(account)
	if guild.members.is_empty():
		all.erase(guild.id)
		return true
	return false


## Önerge verir; verenin oyu evettir. Geçersizse null.
func propose(guild: Guild, by: String, motion: Motion, who: String, value: int, tick: int) -> Proposal:
	if not may(guild, by, guild.charter.move, tick) or guild.proposals.size() >= int(_balance.num("guild.max_proposals")):
		return null
	if (PERSONAL.has(motion) and not guild.members.has(who)) or (motion == Motion.SPEND and value <= 0) \
			or (motion == Motion.EXPEL and who == guild.leader()) or (motion == Motion.RANK and (value < 0 or value >= Rank.size())):
		return null
	var one := Proposal.new()
	one.id = _next_id
	_next_id += 1
	one.motion = motion
	one.by = by
	one.who = who
	one.value = value
	one.votes[by] = true
	one.ends_tick = tick + _life
	guild.proposals.append(one)
	return one


## Tüzüğe göre karara varıldı mı: 1 kabul, -1 ret, 0 henüz değil.
func verdict(guild: Guild, one: Proposal, tick: int) -> int:
	var style := guild.charter.style
	if style == Style.HYBRID:
		style = Style.VOTE if one.motion >= Motion.RANK else Style.LEADER
	var voters: Array = guild.members.keys()
	if style == Style.LEADER:
		voters = [acting_leader(guild, tick)]
	elif style == Style.COUNCIL:
		voters = voters.filter(func(account: String) -> bool: return rank_of(guild, account, tick) >= Rank.COUNCIL)
	var yes := voters.filter(func(account: String) -> bool: return one.votes.get(account, false)).size()
	var no := voters.filter(func(account: String) -> bool: return one.votes.has(account) and not one.votes[account]).size()
	if yes * 2 > voters.size():
		return 1
	return -1 if no * 2 >= voters.size() else 0


## Kabul edilen önergeyi uygular; para çıkışını çağıran öder. Kasa yetmezse false.
func carry_out(guild: Guild, one: Proposal) -> bool:
	guild.proposals.erase(one)
	if PERSONAL.has(one.motion) and not guild.members.has(one.who):
		return false
	match one.motion:
		Motion.SPEND:
			if one.value > guild.purse:
				return false
			guild.purse -= one.value
		Motion.EXPEL:
			leave(guild, one.who)
		Motion.RANK:
			if one.value == Rank.LEADER:
				guild.members[guild.leader()] = Rank.COUNCIL
			elif one.who == guild.leader():
				return false
			guild.members[one.who] = one.value as Rank
		Motion.CHARTER:
			guild.charter = Charter.from_code(one.value)
		Motion.HEIR:
			guild.heir = one.who
	return true


func to_data(tick: int) -> Dictionary:
	return {"next": _next_id, "all": all.values().map(func(guild: Guild) -> Dictionary:
		return {"id": guild.id, "name": guild.name, "members": guild.members, "charter": guild.charter.to_code(), "heir": guild.heir,
				"purse": guild.purse, "unseen": tick - guild.leader_seen,
				"proposals": guild.proposals.map(func(one: Proposal) -> Dictionary:
					return {"id": one.id, "motion": one.motion, "by": one.by, "who": one.who, "value": one.value, "votes": one.votes, "authority": one.authority, "about": one.about,
							"left": one.ends_tick - tick})})}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	for row: Dictionary in data.all:
		var guild := Guild.new()
		guild.id = int(row.id)
		guild.name = row.name
		for account: String in row.members:
			guild.members[account] = int(row.members[account]) as Rank
		guild.charter = Charter.from_code(int(row.charter))
		guild.heir = row.heir
		guild.purse = int(row.purse)
		guild.leader_seen = tick - int(row.unseen)
		for line: Dictionary in row.proposals:
			var one := Proposal.new()
			one.id = int(line.id)
			one.motion = int(line.motion) as Motion
			one.by = line.by
			one.who = line.who
			one.value = int(line.value)
			one.authority = line.get("authority", "")
			one.about = line.get("about", "")
			one.ends_tick = tick + int(line.left)
			for account: String in line.votes:
				one.votes[account] = line.votes[account]
			guild.proposals.append(one)
		all[guild.id] = guild
