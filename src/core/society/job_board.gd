class_name JobBoard
extends RefCounted
## Oyuncular arası görev panosu (B11): ilan, üstlenme, teslim ve ömür. Ödül ilan verilirken emanete alınmıştır; para
## burada değil Society'de el değiştirir.

## DELIVERY, HUNT ve GUIDE'ı sistem doğrular ve ödülü kendisi aktarır; GUIDE'da ilan sahibi yere yürüyerek varınca (10.16). FREE her şey olabilir; doğrulaması ilan sahibinindir.
enum Kind { DELIVERY, HUNT, FREE, GUIDE }
## CLAIMED: serbest işi yapan bitirdiğini bildirdi. PAID'den sonrası kapanmış iştir.
enum State { OPEN, TAKEN, CLAIMED, PAID, LAPSED, DROPPED, WITHDRAWN }

class Job:
	var id := 0
	var kind := Kind.FREE
	## Eşya ya da yaratık anahtarı, rehberlikte yerin adı; serbest işte boş.
	var what := ""
	var count := 1
	var done := 0
	var reward := 0
	var text := ""
	var issuer := ""
	var taker := ""
	## İlanın verildiği yerleşim; teslim edilen mal oranın terminaline gider.
	var town := ""
	var state := State.OPEN
	## İlan sahibi bitti denen işi en az bir kez geri çevirdi.
	var was_refused := false
	var taken_tick := 0
	## Açıkken ilanın, kapandıktan sonra kaydın bittiği adım.
	var ends_tick := 0

	func is_live() -> bool:
		return state <= State.CLAIMED

	func involves(account: String) -> bool:
		return account != "" and (issuer == account or taker == account)

	func other_side(account: String) -> String:
		return taker if issuer == account else issuer


var all: Array[Job] = []
var fee := 0
## Av ilanında seçilebilen yaratıklar; sıra ağda numara olur.
var prey: PackedStringArray = []

var _next_id := 1
var _life := 0
var _closed := 0
var _max_posted := 0
var _max_taken := 0


func _init(balance: Node) -> void:
	fee = int(balance.num("board.fee"))
	prey = balance.keys("board.prey")
	_life = CombatRules.to_ticks(balance.num("board.life_s"))
	_closed = CombatRules.to_ticks(balance.num("board.closed_s"))
	_max_posted = int(balance.num("board.max_posted"))
	_max_taken = int(balance.num("board.max_taken"))


func find(id: int) -> Job:
	for job in all:
		if job.id == id:
			return job
	return null


func may_post(account: String) -> bool:
	return all.filter(func(job: Job) -> bool: return job.is_live() and job.issuer == account).size() < _max_posted


func add(job: Job, tick: int) -> Job:
	job.id = _next_id
	_next_id += 1
	job.ends_tick = tick + _life
	all.append(job)
	return job


func take(job: Job, account: String, tick: int) -> bool:
	if job.state != State.OPEN or job.issuer == account \
			or all.filter(func(one: Job) -> bool: return one.is_live() and one.taker == account).size() >= _max_taken:
		return false
	job.taker = account
	job.state = State.TAKEN
	job.taken_tick = tick
	return true


func close(job: Job, state: State, tick: int) -> void:
	job.state = state
	job.ends_tick = tick + _closed


## Üstlenen bırakınca kaydı şikâyet için kapanır, aynı iş yeniden ilan olur.
func drop(job: Job, tick: int) -> void:
	close(job, State.DROPPED, tick)
	var again := Job.new()
	for field: StringName in [&"kind", &"what", &"count", &"reward", &"text", &"issuer", &"town"]:
		again.set(field, job.get(field))
	add(again, tick)


## Süresi dolanlar. Dönenler emaneti sahibine verilecek ilanlardır.
func step(tick: int) -> Array[Job]:
	var lapsed: Array[Job] = []
	for job: Job in all.duplicate():
		if job.ends_tick > tick:
			continue
		if job.is_live():
			lapsed.append(job)
			close(job, State.LAPSED, tick)
		else:
			all.erase(job)
	return lapsed


## Yaratığı öldürenin av işlerini ilerletir; bitenleri döndürür.
func hunted(account: String, creature: String) -> Array[Job]:
	var finished: Array[Job] = []
	for job in all:
		if job.kind == Kind.HUNT and job.state == State.TAKEN and job.taker == account and job.what == creature:
			job.done += 1
			if job.done >= job.count:
				finished.append(job)
	return finished


func to_data(tick: int) -> Dictionary:
	return {"next": _next_id, "jobs": all.map(func(job: Job) -> Dictionary:
		return {"id": job.id, "kind": job.kind, "what": job.what, "count": job.count, "done": job.done, "reward": job.reward,
				"text": job.text, "issuer": job.issuer, "taker": job.taker, "town": job.town, "state": job.state,
				"refused": job.was_refused, "taken": tick - job.taken_tick, "left": job.ends_tick - tick})}


func apply_data(data: Dictionary, tick: int) -> void:
	_next_id = int(data.next)
	all.clear()
	for row: Dictionary in data.jobs:
		var job := Job.new()
		for field: StringName in [&"id", &"kind", &"count", &"done", &"reward", &"state"]:
			job.set(field, int(row[field]))
		for field: StringName in [&"what", &"text", &"issuer", &"taker", &"town"]:
			job.set(field, row[field])
		job.was_refused = row.refused
		job.taken_tick = tick - int(row.taken)
		job.ends_tick = tick + int(row.left)
		all.append(job)
