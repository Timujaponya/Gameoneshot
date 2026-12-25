class_name Law
extends RefCounted
## Yerleşimlerin bildiği suçlar ve cezaları (B14, 12.2, 12.7–12.9). Dünyada gerçekte olan (Deed) ile yerleşimin bildiği
## (Case) ayrıdır: tanık yoksa dosya açılmaz, dosya olması da doğru olduğunu göstermez.

enum Crime { ASSAULT, MURDER, THEFT, SABOTAGE, DEFIANCE, FALSE_WITNESS }
enum State { OPEN, CONVICTED, DISMISSED, LAPSED }

const KEYS: Array[String] = ["assault", "murder", "theft", "sabotage", "defiance", "false_witness"]
## Tanığın bildirebilecekleri; ötekileri yalnızca muhafızın kendisi bilir.
const REPORTABLE: Array[Crime] = [Crime.ASSAULT, Crime.MURDER, Crime.THEFT, Crime.SABOTAGE]
const HOUR := 3600 * CombatRules.TICK_RATE

class Deed:
	## Dünyada gerçekten olan. Yalnızca yalanı anlayabilen kutsal muhafız buna bakar.
	var crime := Crime.ASSAULT
	var culprit := ""
	var victim := ""
	var tick := 0


class Case:
	var id := 0
	var town := ""
	var crime := Crime.ASSAULT
	var accused := ""
	var victim := ""
	var place := ""
	var day := 0
	## Bildirenlerin hesapları.
	var witnesses: Array[String] = []
	var was_seen := false
	## Görüntü ya da kutsal muhafızın doğrulaması gibi ek dayanak.
	var support := 0.0
	var state := State.OPEN
	var ends_tick := 0


class Sentence:
	var town := ""
	var fine := 0
	## Mağdurun hesabı -> tazminat.
	var owed: Dictionary[String, int] = {}
	var ends_tick := 0

	func total() -> int:
		var sum := fine
		for amount: int in owed.values():
			sum += amount
		return sum


var deeds: Array[Deed] = []
var cases: Array[Case] = []
## Hesap -> nezaret. Süre oyuncu bağlı değilken de işler (12.8 gerçek zaman).
var sentences: Dictionary[String, Sentence] = {}
## Yerleşim -> {hesap: sürgünün bittiği adım}; hizmet kısıtı budur.
var exiles: Dictionary[String, Dictionary] = {}
## Yerleşimde biriken cezalar; kaçan katillerin başına konan ödül yalnızca buradan çıkar.
var coffers: Dictionary[String, int] = {}

var _balance: Node
var _next_id := 1
var _memory := 0
var _life := 0
var _mark_at := 0.0


func _init(balance: Node) -> void:
	_balance = balance
	_memory = CombatRules.to_ticks(balance.num("law.memory_s"))
	_life = CombatRules.to_ticks(balance.num("law.case_s"))
	_mark_at = balance.num("law.mark_at")


## Süresi dolanları kapatır; biten nezaretlerin hesaplarını döndürür.
func step(tick: int) -> Array[String]:
	while not deeds.is_empty() and deeds[0].tick < tick - _memory:
		deeds.pop_front()
	for one: Case in cases.duplicate():
		if one.ends_tick <= tick:
			if one.state == State.OPEN:
				one.state = State.LAPSED
			cases.erase(one)
	for town in exiles:
		for account: String in exiles[town].keys():
			if exiles[town][account] <= tick:
				exiles[town].erase(account)
	var free: Array[String] = []
	for account in sentences:
		if sentences[account].ends_tick <= tick:
			free.append(account)
	return free


func remember(crime: Crime, culprit: String, victim: String, tick: int) -> Deed:
	var deed := Deed.new()
	deed.crime = crime
	deed.culprit = culprit
	deed.victim = victim
	deed.tick = tick
	deeds.append(deed)
	return deed


func is_true(crime: Crime, accused: String) -> bool:
	return deeds.any(func(deed: Deed) -> bool: return deed.crime == crime and deed.culprit == accused)


## Muhafız gözüyle gördü: kimlik ve olay kesindir.
func witness(town: String, crime: Crime, accused: String, victim: String, place: String, day: int, tick: int) -> Case:
	var one := _case_for(town, crime, accused, victim, place, day, tick)
	one.was_seen = true
	if one.victim.is_empty():
		one.victim = victim
	return one


## Oyuncunun anlattığı. Aynı kişi aynı olayı ikinci kez anlatamaz; o zaman null döner.
func report(town: String, crime: Crime, accused: String, witness_account: String, victim: String, support: float, place: String,
		day: int, tick: int) -> Case:
	var known := find_open(town, crime, accused)
	if known and known.witnesses.has(witness_account):
		return null
	var one := _case_for(town, crime, accused, victim, place, day, tick)
	one.witnesses.append(witness_account)
	one.support = maxf(one.support, support)
	return one


## Dosyanın inandırıcılığı, 0..1: her ek tanık biraz artırır ama anlatı hiçbir zaman görülmüş kadar kesin olmaz.
func credibility(one: Case) -> float:
	if one.was_seen:
		return 1.0
	if one.witnesses.is_empty():
		return 0.0
	return minf(_num("told_max"), _num("told") + _num("told_more") * (one.witnesses.size() - 1) + one.support)


func find_open(town: String, crime: Crime, accused: String) -> Case:
	for one in cases:
		if one.state == State.OPEN and one.town == town and one.crime == crime and one.accused == accused:
			return one
	return null


func open_cases(town: String, accused: String) -> Array[Case]:
	return cases.filter(func(one: Case) -> bool: return one.state == State.OPEN and one.town == town and one.accused == accused)


## Muhafızların işaretlediği mi: yeterince inandırıcı açık bir dosyası var.
func is_wanted(town: String, account: String) -> bool:
	for one in cases:
		if one.accused == account and one.town == town and one.state == State.OPEN and credibility(one) >= _mark_at:
			return true
	return false


## Bu yerleşimin aradıklarının hepsi; çok kişiye birden bakan muhafız dosyaları bir kez okusun.
func wanted_in(town: String) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for one in cases:
		if one.town == town and one.state == State.OPEN and not found.has(one.accused) and credibility(one) >= _mark_at:
			found[one.accused] = true
	return found


func is_exiled(town: String, account: String) -> bool:
	return exiles.get(town, {}).has(account)


## Yerleşimin tüccar, pazar ve atölyeleri kapalı mı.
func is_barred(town: String, account: String) -> bool:
	return is_exiled(town, account) or is_wanted(town, account)


## Yakalananın bütün dosyalarını karara bağlar (12.7). Ağır suçta delil yetmezse düşer. Cezası yoksa null döner.
func judge(town: String, account: String, tick: int) -> Sentence:
	var sentence := Sentence.new()
	sentence.town = town
	var hours := 0.0
	for one in open_cases(town, account):
		if credibility(one) < _num("%s.proof" % KEYS[one.crime]):
			one.state = State.DISMISSED
			continue
		one.state = State.CONVICTED
		sentence.fine += int(_num("%s.fine" % KEYS[one.crime]))
		hours += _num("%s.hours" % KEYS[one.crime])
		var damages := int(_num("%s.damages" % KEYS[one.crime]))
		if one.victim and damages > 0:
			sentence.owed[one.victim] = sentence.owed.get(one.victim, 0) + damages
	if sentence.total() == 0:
		return null
	var limits: Vector2 = _balance.num_range("law.hours")
	sentence.ends_tick = tick + int(clampf(hours, limits.x, limits.y) * HOUR)
	sentences[account] = sentence
	return sentence


func exile(town: String, account: String, tick: int) -> void:
	exiles.get_or_add(town, {})[account] = tick + int(_num("exile_hours") * HOUR)


## Kaçak katilin başına konacak para; kasada yoksa 0.
func draw_reward(town: String) -> int:
	var amount := mini(coffers.get(town, 0), int(_num("reward")))
	if amount < int(_balance.num("bounty.min")):
		return 0
	coffers[town] -= amount
	return amount


func _case_for(town: String, crime: Crime, accused: String, victim: String, place: String, day: int, tick: int) -> Case:
	var one := find_open(town, crime, accused)
	# Tanığı olan saldırı ölümle bitince aynı olayın dosyası ağırlaşır.
	if one == null and crime == Crime.MURDER:
		var assault := find_open(town, Crime.ASSAULT, accused)
		if assault and assault.victim == victim and assault.was_seen:
			one = assault
			one.crime = crime
	if one == null:
		one = Case.new()
		one.id = _next_id
		_next_id += 1
		one.town = town
		one.crime = crime
		one.accused = accused
		one.victim = victim
		one.place = place
		one.day = day
		cases.append(one)
	one.ends_tick = tick + _life
	return one


func _num(key: String) -> float:
	return _balance.num("law." + key)


func to_data(tick: int) -> Dictionary:
	var held := {}
	for account in sentences:
		var one := sentences[account]
		held[account] = {"town": one.town, "fine": one.fine, "owed": one.owed, "left": one.ends_tick - tick}
	var banned := {}
	for town in exiles:
		banned[town] = {}
		for account: String in exiles[town]:
			banned[town][account] = exiles[town][account] - tick
	return {
		"next": _next_id, "coffers": coffers, "sentences": held, "exiles": banned,
		"deeds": deeds.map(func(one: Deed) -> Dictionary:
			return {"crime": KEYS[one.crime], "culprit": one.culprit, "victim": one.victim, "age": tick - one.tick}),
		"cases": cases.map(func(one: Case) -> Dictionary:
			return {"id": one.id, "town": one.town, "crime": KEYS[one.crime], "accused": one.accused, "victim": one.victim,
					"place": one.place, "day": one.day, "witnesses": one.witnesses, "seen": one.was_seen, "support": one.support,
					"state": one.state, "left": one.ends_tick - tick}),
	}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	for town: String in data.coffers:
		coffers[town] = int(data.coffers[town])
	for account: String in data.sentences:
		var row: Dictionary = data.sentences[account]
		var one := Sentence.new()
		one.town = row.town
		one.fine = int(row.fine)
		for victim: String in row.owed:
			one.owed[victim] = int(row.owed[victim])
		one.ends_tick = tick + int(row.left)
		sentences[account] = one
	for town: String in data.exiles:
		exiles[town] = {}
		for account: String in data.exiles[town]:
			exiles[town][account] = tick + int(data.exiles[town][account])
	for row: Dictionary in data.deeds:
		remember(KEYS.find(row.crime) as Crime, row.culprit, row.victim, tick - int(row.age))
	for row: Dictionary in data.cases:
		var one := Case.new()
		one.id = int(row.id)
		one.town = row.town
		one.crime = KEYS.find(row.crime) as Crime
		one.accused = row.accused
		one.victim = row.victim
		one.place = row.place
		one.day = int(row.day)
		one.witnesses.assign(row.witnesses)
		one.was_seen = row.seen
		one.support = row.support
		one.state = int(row.state) as State
		one.ends_tick = tick + int(row.left)
		cases.append(one)
