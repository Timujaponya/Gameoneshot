class_name Reputation
extends RefCounted
## Oyuncu itibarı (B13 İtibar ve dolandırıcılığa karşı): oyun içi kanıt, şikâyet ve kalıcı kayıt. Oyun içi
## mahkemeden ayrıdır (12.9).

enum State { WAITING, UPHELD, REJECTED }

class Evidence:
	## Kanıt aracının çektiği an. Görüntü istemcide kalır; burada sunucunun kendi gördüğü yazılıdır, bu yüzden
	## oyun dışında değiştirilemez.
	var id := 0
	var owner := ""
	var tick := 0
	var day := 0
	var place := ""
	## Karede görünen oyuncuların hesapları.
	var people: Array[String] = []
	## Onlardan o sırada dövüşenler.
	var fighting: Array[String] = []


class Complaint:
	var id := 0
	var accuser := ""
	var accused := ""
	var job := 0
	## İşin o anki özeti; iş kaydı silinse de okunur.
	var about := ""
	var text := ""
	## Şikâyet edilenin açıklaması.
	var reply := ""
	var evidence := 0
	var place := ""
	var day := 0
	## Şikâyetin geçtiği dünya; profilde buna göre gruplanır.
	var world := ""
	var state := State.WAITING


var evidence: Array[Evidence] = []
var complaints: Array[Complaint] = []
## Hesap -> [ilan sahibi olarak ödediği, geri çevirdiği; üstlenen olarak bitirdiği, bıraktığı].
var record: Dictionary[String, PackedInt32Array] = {}
enum Tally { PAID, REFUSED, DONE, FAILED }

var _next_id := 1
var _max_evidence := 0


func _init(balance: Node) -> void:
	_max_evidence = int(balance.num("reputation.evidence_max"))


func count(account: String, tally: Tally) -> void:
	record_of(account)[tally] += 1


func record_of(account: String) -> PackedInt32Array:
	if not record.has(account):
		record[account] = PackedInt32Array([0, 0, 0, 0])
	return record[account]


func upheld_against(account: String) -> int:
	return complaints.filter(func(one: Complaint) -> bool: return one.accused == account and one.state == State.UPHELD).size()


## Oyuncunun en eski kanıtı yeni kanıta yer açar.
func keep(one: Evidence) -> void:
	one.id = _take_id()
	var mine := evidence_of(one.owner)
	if mine.size() >= _max_evidence:
		evidence.erase(mine[0])
	evidence.append(one)


func evidence_of(account: String) -> Array[Evidence]:
	return evidence.filter(func(one: Evidence) -> bool: return one.owner == account)


func find_evidence(id: int) -> Evidence:
	for one in evidence:
		if one.id == id:
			return one
	return null


func find(id: int) -> Complaint:
	for one in complaints:
		if one.id == id:
			return one
	return null


## Bir taraf aynı işten bir kez şikâyet eder.
func has_complained(account: String, job: int) -> bool:
	return complaints.any(func(one: Complaint) -> bool: return one.accuser == account and one.job == job)


func add(one: Complaint) -> void:
	one.id = _take_id()
	complaints.append(one)


## Sistemce doğrulanabilen işte karar (B13): ödeme emanetten kendiliğinden yapıldığı için ilan sahibi haksız olamaz;
## üstlenen, işi süresi dolana dek tutup bitirmediyse haksızdır. Bırakılan iş yeniden ilan olduğu için kimseyi yakmaz.
static func judge(job: JobBoard.Job, accused: String) -> State:
	return State.UPHELD if accused == job.taker and job.state == JobBoard.State.LAPSED else State.REJECTED


## Serbest işte ön inceleme: kanıt işin süresinde çekilmiş ve şikâyet edileni gösteriyor olmalıdır.
static func is_worth_a_look(job: JobBoard.Job, proof: Evidence, accused: String) -> bool:
	return proof.tick >= job.taken_tick and proof.people.has(accused)


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


func to_data(tick: int) -> Dictionary:
	return {
		"next": _next_id, "record": record,
		"evidence": evidence.map(func(one: Evidence) -> Dictionary:
			return {"id": one.id, "owner": one.owner, "ago": tick - one.tick, "day": one.day, "place": one.place, "people": one.people,
					"fighting": one.fighting}),
		"complaints": complaints.map(func(one: Complaint) -> Dictionary:
			return {"id": one.id, "accuser": one.accuser, "accused": one.accused, "job": one.job, "about": one.about, "text": one.text,
					"reply": one.reply, "evidence": one.evidence, "place": one.place, "day": one.day, "world": one.world, "state": one.state}),
	}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	record.clear()
	for account: String in data.record:
		record[account] = PackedInt32Array(data.record[account])
	evidence.clear()
	for row: Dictionary in data.evidence:
		var one := Evidence.new()
		one.id = int(row.id)
		one.owner = row.owner
		one.tick = tick - int(row.ago)
		one.day = int(row.day)
		one.place = row.place
		one.people.assign(row.people)
		one.fighting.assign(row.get("fighting", []))
		evidence.append(one)
	complaints.clear()
	for row: Dictionary in data.complaints:
		var one := Complaint.new()
		for field: StringName in [&"id", &"job", &"evidence", &"day", &"state"]:
			one.set(field, int(row[field]))
		for field: StringName in [&"accuser", &"accused", &"about", &"text", &"reply", &"place", &"world"]:
			one.set(field, row[field])
		complaints.append(one)
