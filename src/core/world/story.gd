class_name Story
extends RefCounted
## Kişisel hikâye (B18): karakterin özündeki yabancının, Yankı'nın anlattıkları. Adımlar data/balance/story.json'dadır,
## sırayla yaşanır, süresi yoktur ve karakter başına bir kezdir (B8). Yalnızca sahibi görür; güç vermez, hiçbir işi kilitlemez.
## Sunucu karar verir, istemci aynı sınıftan yalnızca okur.

const Note := WorldPlayer.Note
const ECHO: Array[String] = ["echo"]
const KINDS: Array[String] = ["listen", "visit", "talk", "bring", "slay"]
const NONE := -1
const TRY_RADIUS := 12.0

class Step:
	var index := 0
	var id := ""
	var chapter := 0
	var kind := ""
	var name := ""
	var goal := ""
	var text := ""
	## Yeri haritada yokken Yankı'nın söylediği.
	var wait := ""
	## Yalnızca bu seçimi yapana gelir: seçimin adı ve cevabı; boşsa herkese.
	var branch := ""
	var branch_answer := 0
	var choice := ""
	var answers: Array[String] = []
	var ends_chapter := false
	var place := ""
	## Geçtiği kapalı mekân (RegionLayout.Lair.is_tale) ve visit ise izin plandaki adı.
	var hall := ""
	var spot := ""
	## slay: yaratığı ancak bu adıma gelince belirir.
	var rises := false
	## Yaşanınca hall aydınlanır.
	var lights := false
	var offset := Vector2.ZERO
	var only_at_night := false
	var town := ""
	var trade := ""
	var ask := ""
	var item := ""
	var count := 0
	var creature := ""


class Tale:
	## Bir karakterin hikâyesi. at: sıradaki adım; bittiyse Story.steps.size().
	var at := 0
	## Seçimin adı -> cevabın sırası.
	var choices: Dictionary[String, int] = {}
	## Hikâye başladığındaki sınıfı; sınıf sonradan değişse de açılış aynı kalır.
	var path := 0
	## Son yaşanan adım; konuşma ekranı cevabı buradan gösterir.
	var last := NONE


var steps: Array[Step] = []

var _balance: Node
var _layout: RegionLayout
var _night := 0.0
var _near := 0.0
var _company := 0.0
## Adım -> izin yeri; haritada yoksa INF.
var _traces: Dictionary[int, Vector3] = {}


func _init(balance: Node, layout: RegionLayout) -> void:
	_balance = balance
	_layout = layout
	_night = balance.num("story.night_from")
	_near = balance.num("story.near")
	_company = balance.num("story.company_range")
	for row: Dictionary in balance.list("story.steps"):
		var one := Step.new()
		one.index = steps.size()
		for field: String in ["id", "kind", "name", "goal", "text", "wait", "choice", "place", "hall", "spot", "town", "trade", "ask", "item", "creature"]:
			one.set(field, row.get(field, ""))
		one.chapter = int(row.chapter)
		one.count = int(row.get("count", 0))
		one.ends_chapter = row.get("ends", false)
		one.only_at_night = row.get("night", false)
		one.rises = row.get("rises", false)
		one.lights = row.get("lights", false)
		one.answers.assign(row.get("answers", []))
		if row.has("if"):
			one.branch = row["if"][0]
			one.branch_answer = int(row["if"][1])
		if row.has("offset"):
			one.offset = Vector2(row.offset[0], row.offset[1])
		steps.append(one)
		if one.kind == "visit" and one.hall.is_empty():
			_traces[one.index] = _find_trace(one)


## Sıradaki adım; hikâye bittiyse null.
func current(tale: Tale) -> Step:
	return steps[tale.at] if tale.at < steps.size() else null


## Adımın geçtiği yer henüz haritada mı; değilse hikâye orada bekler.
func is_open(step: Step) -> bool:
	var where := step.hall if step.hall else step.place
	if where and _place(where) == null:
		return false
	return step.town.is_empty() or _layout.residents.any(func(one: RegionLayout.Resident) -> bool: return one.town == step.town and one.trade == step.trade)


## Yaşanmış adımlar, sırayla. Seçilmeyen kol görünmez.
func lived(tale: Tale) -> Array[Step]:
	return steps.slice(0, tale.at).filter(func(one: Step) -> bool: return _is_mine(tale, one))


func chapters_done(tale: Tale) -> int:
	return lived(tale).filter(func(one: Step) -> bool: return one.ends_chapter).size()


func chapter_count() -> int:
	return _balance.list("story.chapters").size()


func chapter_name(chapter: int) -> String:
	return _balance.list("story.chapters")[chapter].name


## Adımın okunan metni; ilki karakterin sınıfıyla başlar.
func passage(tale: Tale, step: Step) -> String:
	if step.index > 0:
		return step.text
	var path := AbilityBook.shared(_balance).path_of(tale.path)
	var key := "story.opening.%s" % (path.key if path else "")
	return "%s\n%s" % [_balance.text(key) if path and _balance.has_value(key) else _balance.text("story.opening_any"), step.text]


## at'te duran karakterin şu an görebileceği iz; yoksa INF. Kapalı mekândaki iz, içinde bulunulan kopyadadır.
func trace_of(tale: Tale, darkness: float, at: Vector3) -> Vector3:
	var step := current(tale)
	if step == null or step.kind != "visit" or (step.only_at_night and darkness < _night):
		return Vector3.INF
	if step.hall.is_empty():
		return _traces[step.index]
	var hall := _layout.hall_at(at)
	return hall.center + hall.spots[step.spot] if hall and hall.is_tale and hall.name == step.hall else Vector3.INF


## Sıradaki adım bu kapalı mekânda mı geçiyor.
func leads_into(tale: Tale, hall: String) -> bool:
	var step := current(tale)
	return step != null and step.hall == hall


## Bu mekânın aydınlandığı adım yaşandı mı.
func is_lit(tale: Tale, hall: String) -> bool:
	return lived(tale).any(func(one: Step) -> bool: return one.lights and one.hall == hall)


## Mekâna şimdi inen oyuncuyu bekleyen yaratıklar: devirdikleri dönmez, adımı gelmemiş olan belirmez.
func foes_in(tale: Tale, hall: String) -> Array[String]:
	var found: Array[String] = []
	for step: Step in steps.slice(tale.at):
		if step.kind == "slay" and step.hall == hall and _is_mine(tale, step) and (not step.rises or step.index == tale.at):
			found.append(step.creature)
	return found


## Sıradaki işin yapılacağı yer; kabaca yön söylemek içindir. Belli bir yeri yoksa ya da harita açılmadıysa null.
func target(tale: Tale) -> Variant:
	var step := current(tale)
	if step == null or not is_open(step):
		return null
	if step.hall:
		return _place(step.hall).position
	if step.kind == "visit":
		return _traces[step.index]
	if step.place:
		return _place(step.place).position
	for one in _layout.residents:
		if step.town and one.town == step.town and one.trade == step.trade:
			return one.work
	return null


# ---- Sunucu

## Yankı'yı dinler, cevap verir, eşyayı uzatır ya da konuşulan sakine sorar. answer: seçimin sırası.
func act(world: GameWorld, id: int, answer: int) -> bool:
	var player := world.players[id]
	var step := current(player.tale)
	if step == null or not is_open(step):
		return false
	if step.kind == "talk":
		var person := world.folk.opened_by(world, id)
		if person == null or not is_asked(player, person) or world.folk.bond(person, player.account) <= world.folk.num("hostile"):
			return false
	elif not step.kind in ["listen", "bring"] or not is_at_echo(world, id):
		return false
	elif step.kind == "bring":
		var wanted := ItemCatalog.shared(_balance).by_key(step.item)
		if player.inventory.count_of(wanted) < step.count:
			player.tell(Note.NO_MATERIAL, wanted)
			return false
		player.inventory.consume(wanted, step.count)
		player.is_changed = true
		world.sync_gear(id)
	if step.choice:
		if answer < 0 or answer >= step.answers.size():
			return false
		player.tale.choices[step.choice] = answer
	_advance(world, id)
	return true


## Alanın sahibi Yankı'nın yanında mı; konuk duymaz (B7).
func is_at_echo(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	return world.is_home(player) and world.domains.owners[player.room] == id and world.economy.is_near(world, id, ECHO)


## Sıradaki adım bu sakine mi soruluyor.
func is_asked(player: WorldPlayer, person: Townsfolk.Person) -> bool:
	var step := current(player.tale)
	return step != null and step.kind == "talk" and step.town == person.town and step.trade == person.trade


## Konuşma ekranındaki payı: sorulacak adım ya da az önce alınan cevap; yoksa NONE.
func talk_view(player: WorldPlayer, person: Townsfolk.Person) -> Dictionary:
	var last := steps[player.tale.last] if player.tale.last >= 0 else null
	return {"ask": player.tale.at if is_asked(player, person) else NONE,
			"said": last.index if last and last.kind == "talk" and last.town == person.town and last.trade == person.trade else NONE}


func read_trace(world: GameWorld, id: int) -> void:
	if trace_of(world.players[id].tale, world.climate.darkness(), world.combat.fighters[id].position) != Vector3.INF:
		_advance(world, id)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type != CombatEvent.Type.DIED or not world.combat.fighters.has(event.target) or world.players.has(event.target):
			continue
		var hall := _layout.hall_at(event.position)
		if hall and hall.is_tale:
			for id in world.players:
				if world.players[id].room == hall.room:
					_search_hall(world, id)
			continue
		var killer := world.combat.lord_of(event.source)
		if not world.players.has(killer):
			continue
		for id in world.players:
			if id == killer or (world.combat.is_ally(id, killer) and not world.combat.fighters[id].is_down()
					and world.combat.fighters[id].position.distance_to(event.position) < _company):
				_note_kill(world, id, event)


func _note_kill(world: GameWorld, id: int, event: CombatEvent) -> void:
	var step := current(world.players[id].tale)
	if step == null or step.kind != "slay" or step.hall or FighterDef.KINDS[world.combat.defs[event.target].kind] != step.creature or not is_open(step):
		return
	var place := _place(step.place)
	if Vector2(event.position.x - place.position.x, event.position.z - place.position.z).length() < place.radius * _near:
		_advance(world, id)


## Kapalı mekânda devirme adımı: hepsi yerdeyse yaşanmıştır; kimin vurduğuna ve adıma sonradan gelindiğine bakılmaz.
func _search_hall(world: GameWorld, id: int) -> void:
	var step := current(world.players[id].tale)
	var lair := world.dungeons.tale_around(world.players[id])
	if step == null or step.kind != "slay" or lair < 0 or _layout.lairs[lair].name != step.hall:
		return
	if step.rises:
		world.creatures.call_up(lair, [step.creature])
	if world.creatures.are_fallen(lair, step.creature):
		_advance(world, id)


func _advance(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	var tale := player.tale
	var done := steps[tale.at]
	if tale.at == 0:
		tale.path = player.growth.path
	tale.last = done.index
	_go_on(tale, done.index + 1)
	player.is_story_changed = true
	player.is_stall_changed = true
	player.tell(Note.STORY_STEP, null, done.index)
	if done.ends_chapter:
		player.tell(Note.STORY_CHAPTER, null, done.chapter)
		world.experience.lived(world, id, _balance.list("story.chapters")[done.chapter].xp)
	_search_hall(world, id)


func _go_on(tale: Tale, from: int) -> void:
	tale.at = from
	while tale.at < steps.size() and not _is_mine(tale, steps[tale.at]):
		tale.at += 1


static func _is_mine(tale: Tale, step: Step) -> bool:
	return step.branch.is_empty() or tale.choices.get(step.branch, NONE) == step.branch_answer


## Deneme için: başa alır, sıradaki adımı yaşanmış sayar (answer: adım seçimse cevabı) ya da sıradaki kapalı mekâna
## dünyadaki ağzına uğramadan indirir (Admin).
func restart(player: WorldPlayer) -> void:
	player.tale = Tale.new()
	player.is_story_changed = true


func skip(world: GameWorld, id: int, answer: int = 0) -> bool:
	var tale := world.players[id].tale
	if tale.at >= steps.size():
		return false
	if steps[tale.at].choice:
		tale.choices[steps[tale.at].choice] = clampi(answer, 0, steps[tale.at].answers.size() - 1)
	_advance(world, id)
	return true


func go_inside(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	if player.room >= 0 or not Domains.may_travel(world.combat.fighters[id]):
		return false
	var next := steps.find_custom(func(one: Step) -> bool: return one.index >= player.tale.at and one.hall and _is_mine(player.tale, one))
	if next < 0 or not _layout.lairs.any(func(one: RegionLayout.Lair) -> bool: return one.is_tale):
		return false
	while player.tale.at < next:
		skip(world, id)
	return world.dungeons.descend(world, id, current(player.tale).hall)


# ---- Kayıt ve ağ. Adım kimliğiyle yazılır; araya yeni adım girince kayıt kaymaz.

func to_data(tale: Tale) -> Dictionary:
	return {"at": steps[tale.at].id if tale.at < steps.size() else "", "done": tale.at >= steps.size(), "choices": tale.choices, "path": tale.path,
			"last": steps[tale.last].id if tale.last >= 0 else ""}


## Bozuk ya da tanınmayan veri hikâyeyi başa alır.
func from_data(data: Dictionary) -> Tale:
	var tale := Tale.new()
	var choices: Variant = data.get("choices", {})
	if choices is Dictionary:
		for key: String in choices:
			tale.choices[key] = int(choices[key])
	tale.path = int(data.get("path", 0))
	tale.at = steps.size() if data.get("done", false) else maxi(0, _index_of(str(data.get("at", ""))))
	tale.last = _index_of(str(data.get("last", "")))
	return tale


func _index_of(id: String) -> int:
	return steps.find_custom(func(one: Step) -> bool: return one.id == id)


func _place(name: String) -> RegionLayout.Place:
	var found := _layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == name)
	return _layout.places[found] if found >= 0 else null


## Yerin ortasına en yakın, durulabilen nokta. Hesap iki tarafta da aynıdır.
func _find_trace(step: Step) -> Vector3:
	var place := _place(step.place)
	if place == null:
		return Vector3.INF
	var middle := place.position + (Vector3(step.offset.x, 0, step.offset.y) if step.offset.length() < place.radius else Vector3.ZERO)
	for i in 160:
		var at := middle + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * (TRY_RADIUS * sqrt(i / 160.0))
		at.y = _layout.arena.base_height(at.x, at.z)
		if _layout.arena.push_out(at, 0.9, 1.8).distance_to(at) < 0.01:
			return at
	return Vector3.INF
