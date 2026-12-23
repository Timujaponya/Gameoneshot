class_name Diplomacy
extends RefCounted
## Bölgesel otoriteler, tanıdıkları savaşlar ve loncalar arası resmî ittifak (12.1–12.4, B15). Tanınmamış savaş da
## savaştır; tanınma yalnızca o otoritenin yasasında bazı eylemleri suç olmaktan çıkarır ve başka otoriteye geçmez.

## ASKED: otorite karşı tarafın da istemesini bekliyor. OVER: bitti, kaydı yeniden ilanı geciktirmek için duruyor.
enum State { ASKED, ACTIVE, OVER }
const ATTACKER := 0
const DEFENDER := 1
const NOBODY := -1

class Authority:
	var key := ""
	var name := ""
	var towns: Array[String] = []
	## Savaşan loncaların üyelerinden başka kimleri savaşçı sayar (12.4).
	var takes_allies := false
	var takes_mercenaries := false
	## Savaşan taraflar arasında suç saymadıkları.
	var excuses: Array[Law.Crime] = []
	## Yerleşimin içinde savaş tanınmaz.
	var keeps_town_peace := false
	var needs_consent := false
	var fee := 0


class War:
	var id := 0
	var authority := ""
	## [isteyen, karşısındaki] loncaların numaraları ve o günkü adları.
	var guilds: PackedInt32Array = [0, 0]
	var names: PackedStringArray = ["", ""]
	## Taraf başına katılan müttefik lonca -> savaşçı sayılmaya başladığı adım.
	var allies: Array[Dictionary] = [{}, {}]
	var state := State.ASKED
	var starts_tick := 0
	var ends_tick := 0
	## Barış isteyen taraflar.
	var peace: Array[bool] = [false, false]
	var is_announced := false

	func has(guild: int) -> bool:
		return guild != 0 and (guilds.has(guild) or allies[0].has(guild) or allies[1].has(guild))

	func side_of(guild: int) -> int:
		for side: int in [ATTACKER, DEFENDER]:
			if guild != 0 and (guilds[side] == guild or allies[side].has(guild)):
				return side
		return NOBODY

	func is_on(tick: int) -> bool:
		return state == State.ACTIVE and tick >= starts_tick


class Pact:
	var guilds: PackedInt32Array = [0, 0]
	var is_signed := false
	## İmzalanmamış teklifin düştüğü adım.
	var ends_tick := 0


var authorities: Dictionary[String, Authority] = {}
var wars: Array[War] = []
var pacts: Array[Pact] = []
## Lonca -> bozduğu ittifak sayısı; sonraki teklifini alanlar görür (B15 Diplomasi).
var broken: Dictionary[int, int] = {}

var _balance: Node
var _next_id := 1


func _init(balance: Node) -> void:
	_balance = balance
	for key in balance.keys("authorities"):
		var path := "authorities.%s." % key
		var one := Authority.new()
		one.key = key
		one.name = balance.text(path + "name")
		one.towns.assign(balance.list(path + "towns"))
		one.takes_allies = balance.list(path + "combatants").has("ally")
		one.takes_mercenaries = balance.list(path + "combatants").has("mercenary")
		for crime: String in balance.list(path + "excuses"):
			one.excuses.append(Law.KEYS.find(crime) as Law.Crime)
		one.keeps_town_peace = balance.num(path + "town_peace") > 0.0
		one.needs_consent = balance.num(path + "consent") > 0.0
		one.fee = int(balance.num(path + "fee"))
		authorities[key] = one


## Yerleşimin bağlı olduğu otorite; yoksa null.
func authority_of(town: String) -> Authority:
	for one: Authority in authorities.values():
		if one.towns.has(town):
			return one
	return null


func find(id: int) -> War:
	for war in wars:
		if war.id == id:
			return war
	return null


## Bitmemiş savaşlar; otorite boşsa hepsi.
func live(authority: String = "") -> Array[War]:
	return wars.filter(func(war: War) -> bool:
		return war.state != State.OVER and (authority.is_empty() or war.authority == authority))


func between(authority: String, a: int, b: int) -> War:
	for war in wars:
		if war.authority == authority and war.guilds.has(a) and war.guilds.has(b):
			return war
	return null


## Karşı tarafın aynı otoritede bekleyen isteği; varsa savaş istemek onu kabul etmektir.
func asked_by(authority: String, foe: int, guild: int) -> War:
	var war := between(authority, foe, guild)
	return war if war and war.state == State.ASKED and war.guilds[ATTACKER] == foe else null


## Yeni bitmiş savaşın ardından aynı iki lonca bir süre yeniden savaş istemez; müttefikler de isteyemez.
func may_ask(authority: Authority, guild: int, foe: int) -> bool:
	if guild == foe or are_allied(guild, foe):
		return false
	if asked_by(authority.key, foe, guild):
		return true
	return between(authority.key, guild, foe) == null and live(authority.key).filter(func(war: War) -> bool:
		return war.guilds[ATTACKER] == guild).size() < int(_balance.num("war.max_asked"))


## Savaşı ister ya da bekleyen isteği kabul eder. Tanınan savaş ihbar süresinden sonra başlar.
func ask(authority: Authority, guild: Guilds.Guild, foe: Guilds.Guild, tick: int) -> War:
	var war := asked_by(authority.key, foe.id, guild.id)
	if war == null:
		war = War.new()
		war.id = _next_id
		_next_id += 1
		war.authority = authority.key
		war.guilds = [guild.id, foe.id]
		war.names = [guild.name, foe.name]
		war.ends_tick = tick + _ticks("ask_s")
		wars.append(war)
		if authority.needs_consent:
			return war
	war.state = State.ACTIVE
	war.starts_tick = tick + _ticks("notice_s")
	war.ends_tick = war.starts_tick + _ticks("length_s")
	return war


func end(war: War, tick: int) -> void:
	war.state = State.OVER
	war.ends_tick = tick + _ticks("truce_s")


## Müttefik lonca kendi kararıyla katılır; o da ihbar süresi bekler. Katılamazsa false.
func join(war: War, guild: int, tick: int) -> bool:
	if war.state != State.ACTIVE or war.has(guild) or not authorities[war.authority].takes_allies:
		return false
	var side := side_open_to(war, guild)
	if side == NOBODY:
		return false
	war.allies[side][guild] = maxi(war.starts_tick, tick + _ticks("notice_s"))
	return true


## Loncanın müttefiki olduğu taraf; iki tarafın da müttefikiyse ya da hiçbirinin değilse NOBODY.
func side_open_to(war: War, guild: int) -> int:
	var with_first := are_allied(guild, war.guilds[ATTACKER])
	if with_first == are_allied(guild, war.guilds[DEFENDER]):
		return NOBODY
	return ATTACKER if with_first else DEFENDER


func pact_of(a: int, b: int) -> Pact:
	for one in pacts:
		if one.guilds.has(a) and one.guilds.has(b) and a != b:
			return one
	return null


func are_allied(a: int, b: int) -> bool:
	var one := pact_of(a, b)
	return one != null and one.is_signed


func are_at_war(a: int, b: int) -> bool:
	return live().any(func(war: War) -> bool:
		return war.has(a) and war.has(b) and war.side_of(a) != war.side_of(b))


## İttifak teklif eder ya da bekleyen teklifi imzalar.
func offer_pact(guild: int, other: int, tick: int) -> Pact:
	var one := pact_of(guild, other)
	if one == null:
		one = Pact.new()
		one.guilds = [guild, other]
		one.ends_tick = tick + _ticks("ask_s")
		pacts.append(one)
	elif one.guilds[0] != guild:
		one.is_signed = true
	return one


## İmzalı ittifakı bozan bunu sicilinde taşır ve o tarafta katıldığı savaşlardan çıkar; bozulduysa true.
func drop_pact(guild: int, other: int) -> bool:
	var one := pact_of(guild, other)
	if one == null:
		return false
	pacts.erase(one)
	if one.is_signed:
		broken[guild] = broken.get(guild, 0) + 1
		for war in live():
			for side: int in [ATTACKER, DEFENDER]:
				for pair: Array in [[guild, other], [other, guild]]:
					if war.guilds[side] == pair[0]:
						war.allies[side].erase(pair[1])
	return one.is_signed


## Dağılan loncanın bıraktığı savaşlar; kapatmak çağırana kalır.
func forget(guild: int) -> Array[War]:
	for one: Pact in pacts.duplicate():
		if one.guilds.has(guild):
			pacts.erase(one)
	broken.erase(guild)
	for war in wars:
		war.allies[ATTACKER].erase(guild)
		war.allies[DEFENDER].erase(guild)
	return live().filter(func(war: War) -> bool: return war.guilds.has(guild))


## Oyuncunun bu savaştaki yasal tarafı (12.4): lonca üyesi, katılan müttefikin üyesi ya da savaş için imza atmış
## asker. Sonuncuları her otorite savaşçı saymaz. hired: sözleşmesinin tarafı, yoksa NOBODY.
func side_of(war: War, guild: int, hired: int, tick: int) -> int:
	if not war.is_on(tick):
		return NOBODY
	var side := war.side_of(guild)
	if side != NOBODY:
		return side if war.guilds.has(guild) or tick >= war.allies[side][guild] else NOBODY
	return hired if authorities[war.authority].takes_mercenaries else NOBODY


## Süresi dolan istekler, teklifler ve savaşlar. Dönen savaşların kapanışını ve başlayanların haberini çağıran yapar.
func step(tick: int) -> Array[War]:
	for one: Pact in pacts.duplicate():
		if not one.is_signed and one.ends_tick <= tick:
			pacts.erase(one)
	var due: Array[War] = []
	for war: War in wars.duplicate():
		if war.state == State.OVER:
			if war.ends_tick <= tick:
				wars.erase(war)
		elif war.ends_tick <= tick or (war.is_on(tick) and not war.is_announced):
			due.append(war)
	return due


func _ticks(key: String) -> int:
	return CombatRules.to_ticks(_balance.num("war." + key))


func to_data(tick: int) -> Dictionary:
	return {
		"next": _next_id,
		"broken": broken.keys().map(func(guild: int) -> Array: return [guild, broken[guild]]),
		"pacts": pacts.map(func(one: Pact) -> Dictionary:
			return {"guilds": Array(one.guilds), "signed": one.is_signed, "left": one.ends_tick - tick}),
		"wars": wars.map(func(war: War) -> Dictionary:
			return {"id": war.id, "authority": war.authority, "guilds": Array(war.guilds), "names": Array(war.names), "state": war.state,
					"allies": war.allies.map(func(side: Dictionary) -> Array:
						return side.keys().map(func(guild: int) -> Array: return [guild, side[guild] - tick])),
					"starts": war.starts_tick - tick, "left": war.ends_tick - tick, "peace": war.peace, "announced": war.is_announced}),
	}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	for row: Array in data.broken:
		broken[int(row[0])] = int(row[1])
	for row: Dictionary in data.pacts:
		var one := Pact.new()
		one.guilds = PackedInt32Array(row.guilds)
		one.is_signed = row.signed
		one.ends_tick = tick + int(row.left)
		pacts.append(one)
	for row: Dictionary in data.wars:
		if not authorities.has(row.authority):
			continue
		var war := War.new()
		war.id = int(row.id)
		war.authority = row.authority
		war.guilds = PackedInt32Array(row.guilds)
		war.names = PackedStringArray(row.names)
		war.state = int(row.state) as State
		war.starts_tick = tick + int(row.starts)
		war.ends_tick = tick + int(row.left)
		war.is_announced = row.announced
		war.peace.assign(row.peace)
		for side: int in [ATTACKER, DEFENDER]:
			for entry: Array in row.allies[side]:
				war.allies[side][int(entry[0])] = tick + int(entry[1])
		wars.append(war)
