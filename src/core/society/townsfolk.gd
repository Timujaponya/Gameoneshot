class_name Townsfolk
extends RefCounted
## Yerleşimlerin adı olan sakinleri (B18 NPC toplumu): vardiya, hafıza, söylenti, oyuncuyla ilişki, korku, çırak.
## Üç bilgi ayrıdır: dünyada olan (Law.deeds, WorldEvents), yerleşimin bildiği (Law.cases, pano) ve kişinin kendi
## hafızası. Kişi yalnızca gördüğünü ve kendisine anlatılanı bilir.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const FIRST_ID := 4200
const LAST_ID := 4299
const KIND := "townsman"
const SECOND := 60
const TRADES: Array[String] = ["elder", "trader", "smith", "healer", "hunter", "innkeeper"]
## Evindeyken dünyada bedeni yoktur; BEGGING teslim olmuştur.
enum State { HOME, WORK, SQUARE, HOMEWARD, FLEEING, BEGGING, DEAD }
enum About { CRIME, FIGHT, BEAST, HELP, DEATH, EVENT, HERD }
## Kırdaki yaratıkların hâlini bilenler.
const ROAMERS: Array[String] = ["hunter", "innkeeper"]
enum Source { SEEN, HEARD }


class Memory:
	var about := About.CRIME
	## Hakkında olduğu oyuncu; yoksa boş.
	var who := ""
	## Nerede: yerin adı.
	var place := ""
	## CRIME'da Law.Crime, EVENT'te WorldEvents.Kind, HERD'de Herds.State | FighterDef.KINDS sırası << 2.
	var detail := 0
	var day := 0
	## 1 kendi gözü; aktarıldıkça ve günler geçtikçe düşer.
	var trust := 1.0
	var source := Source.SEEN
	## Kimden duyduğu.
	var from := ""
	## Muhafıza anlattı mı.
	var is_told := false


class Need:
	var item: ItemDef
	var count := 0
	var reward := 0
	var ends_tick := 0


class Person:
	var id := 0
	var town := ""
	var trade := ""
	var name := ""
	var home := Vector3.ZERO
	var work := Vector3.ZERO
	var square := Vector3.ZERO
	var facing := 0.0
	## Kişilik, 0-1.
	var courage := 0.5
	var warmth := 0.5
	var gossip := 0.5
	## Ustasının yerine yeni geçmiş çırak mı.
	var is_novice := false
	var state := State.HOME
	var memory: Array[Memory] = []
	## Hesap -> ilişki, -100 düşman, 100 güvenilen dost.
	var bonds: Dictionary[String, float] = {}
	## Hesap -> küçük bir iyiliğin yeniden sayılacağı adım.
	var warm_at: Dictionary[String, int] = {}
	var need: Need
	var next_need := 0
	var back_at := 0
	var body_left := 0
	## Bu adıma dek saklanır.
	var hide_until := 0
	var fled_from := Vector3.ZERO
	var steering := Steering.new()

	## Evinin dışında mı. Bunu görecek oyuncu yoksa bedeni de yoktur (has_body), yalnızca yeri bellidir.
	func is_present() -> bool:
		return state != State.HOME and state != State.DEAD


var all: Array[Person] = []

var _balance: Node
var _def: FighterDef
var _random := RandomNumberGenerator.new()
var _names: Array = []
var _sight := 0.0
var _reach := 0.0
var _awake_range := 0.0
var _fear_range := 0.0
var _hide_ticks := 0


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed + 91
	_def = FighterDef.load_from(balance, KIND)
	_names = balance.list("townsfolk.names")
	_sight = num("sight")
	_reach = balance.num("stations.reach")
	_awake_range = num("awake_range")
	_fear_range = num("fear_range")
	_hide_ticks = CombatRules.to_ticks(num("hide_s"))
	for row in layout.residents:
		var one := Person.new()
		one.id = FIRST_ID + all.size()
		one.town = row.town
		one.trade = row.trade
		one.home = row.home
		one.work = row.work
		one.square = row.square
		one.facing = row.facing
		all.append(one)
		_be_born(one)


func num(key: String) -> float:
	return _balance.num("townsfolk." + key)


static func is_one(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


func by_id(id: int) -> Person:
	return all[id - FIRST_ID] if id >= FIRST_ID and id < FIRST_ID + all.size() else null


static func has_body(world: GameWorld, one: Person) -> bool:
	return one.is_present() and world.combat.fighters.has(one.id)


## Şu an durduğu ya da bedeni olsa duracağı yer.
static func _place_of(world: GameWorld, one: Person) -> Vector3:
	return world.combat.fighters[one.id].position if has_body(world, one) else one.work if one.state == State.WORK else one.square


## Yaratıklar onları da görür.
func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for one in all:
		if has_body(world, one):
			found.append(world.combat.fighters[one.id])
	return found


func _be_born(one: Person) -> void:
	# Kalabalık dünyada adlar yetmeyince başka yerleşimde yaşayanın adı yinelenir.
	var free := _names.filter(func(name: String) -> bool: return not all.any(func(other: Person) -> bool: return other.name == name))
	if free.is_empty():
		free = _names.filter(func(name: String) -> bool:
			return not all.any(func(other: Person) -> bool: return other.name == name and other.town == one.town))
	one.name = free[_random.randi_range(0, free.size() - 1)]
	one.courage = _random.randf_range(0.15, 1.0)
	one.warmth = _random.randf_range(0.3, 1.0)
	one.gossip = _random.randf_range(0.3, 1.0)
	one.next_need = CombatRules.to_ticks(_random.randf_range(0.1, 1.0) * num("need_every_s"))


# ---- Günlük yaşam

## Bu saatte nerede olması gerektiği: vardiya mesleğe, meydan havaya bağlıdır.
func _routine(world: GameWorld, one: Person) -> State:
	var shift: Array = _balance.list("townsfolk.shifts." + one.trade)
	var hour := world.climate.day * 24.0
	if world.combat.tick < one.hide_until or world.world_events.is_town_in_danger(one.town):
		return State.HOME
	if hour >= shift[0] and hour < shift[1]:
		return State.WORK
	if hour >= shift[1] and hour < shift[2] and world.climate.sky_at(world.layout, one.square).harsh() < 0.3:
		return State.SQUARE
	return State.HOME


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for one in all:
		if not has_body(world, one):
			continue
		var me := world.combat.fighters[one.id]
		var input := CombatInput.new()
		input.aim_yaw = me.yaw
		inputs[one.id] = input
		if me.is_down() or one.state == State.BEGGING:
			continue
		var goal := one.home
		match one.state:
			State.WORK:
				goal = one.work
			State.SQUARE:
				goal = one.square
			State.FLEEING:
				input.buttons = CombatInput.Press.SPRINT
		var speaker := _speaker(world, one)
		if speaker:
			# Konuşulan kişi durur ve yüzünü döner; işine konuşma bitince gider.
			var away := speaker.position - me.position
			input.aim_yaw = atan2(-away.x, -away.z)
		elif me.position.distance_to(goal) > 0.8:
			one.steering.walk(input, me, goal, 0.4, 1.0 if one.state == State.FLEEING else 0.55, world.layout.arena)
		elif one.state == State.WORK:
			input.aim_yaw = one.facing


func _speaker(world: GameWorld, one: Person) -> FighterState:
	for id in world.players:
		if world.players[id].open_worker == one.id and _may_talk(world, id, one):
			return world.combat.fighters[id]
	return null


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		var one := by_id(event.target)
		if one and one.state != State.DEAD:
			if event.type == Type.DIED:
				_die(world, one, event)
				continue
			if event.type == Type.HIT:
				_be_hurt(world, one, event)
		if event.type == Type.HIT:
			_frighten(world, event)
		elif event.type == Type.DIED:
			_notice_death(world, event)
	for one in all:
		if (world.combat.tick + one.id) % SECOND == 0:
			_tend(world, one)


## Saniyede bir: rutin, ihtiyaç, dedikodu, tanıklık.
func _tend(world: GameWorld, one: Person) -> void:
	var tick := world.combat.tick
	if one.state == State.DEAD:
		if one.body_left > 0:
			one.body_left -= SECOND
			if one.body_left <= 0:
				world.combat.remove_fighter(one.id)
		elif tick >= one.back_at:
			_take_over(one)
		return
	if one.state == State.BEGGING:
		if tick >= one.hide_until:
			one.state = State.FLEEING
			one.hide_until = tick + _hide_ticks
		return
	_forget(world, one)
	_want_something(world, one)
	var wanted := _routine(world, one)
	if one.state == State.FLEEING:
		wanted = State.FLEEING if has_body(world, one) and not _is_home(world, one) else State.HOME
	if one.trade == "elder" and _is_threatened(world, one):
		# Yerleşimin ileri geleni tehlikeyi beklemez, muhafızların arkasından eve çekilir.
		one.hide_until = tick + _hide_ticks
		wanted = State.HOME if _is_home(world, one) or not has_body(world, one) else State.FLEEING
	if wanted == State.HOME:
		if one.is_present() and (_is_home(world, one) or not has_body(world, one) or not _is_watched(world, one)):
			world.combat.remove_fighter(one.id)
			one.state = State.HOME
		elif one.is_present():
			# Akşam olunca acele etmeden, tehlikede koşarak döner; kapıya varınca içeri girer.
			one.state = State.FLEEING if tick < one.hide_until or world.world_events.is_town_in_danger(one.town) else State.HOMEWARD
	elif not one.is_present():
		_step_out(world, one, wanted)
	elif has_body(world, one):
		one.state = wanted
		if not _is_watched(world, one):
			world.combat.remove_fighter(one.id)
	else:
		one.state = wanted
		if _is_watched(world, one):
			world.combat.add_fighter(one.id, _def, _place_of(world, one), one.facing)
	if one.is_present():
		_chat(world, one)
	_testify(world, one)


func _step_out(world: GameWorld, one: Person, wanted: State) -> void:
	one.state = wanted
	if _is_watched(world, one):
		world.combat.add_fighter(one.id, _def, one.home, one.facing)


func _is_home(world: GameWorld, one: Person) -> bool:
	return has_body(world, one) and world.combat.fighters[one.id].position.distance_to(one.home) < 1.2


## Meydanda ya da kendisini görebilecek yakınlıkta oyuncu var mı.
func _is_watched(world: GameWorld, one: Person) -> bool:
	var at := _place_of(world, one)
	return world.players.keys().any(func(id: int) -> bool:
		var from := world.combat.fighters[id].position
		return from.distance_to(one.square) < _awake_range or from.distance_to(at) < _awake_range)


# ---- Korku ve ölüm

func _is_threatened(world: GameWorld, one: Person) -> bool:
	for id in world.players:
		var s := world.combat.fighters[id]
		if not s.is_down() and s.position.distance_to(one.square) < _fear_range * 1.5 \
				and (world.society.justice.is_wanted(world, one.town, id) or bond(one, world.players[id].account) <= num("hostile")):
			return true
	return false


## Yakındaki dövüşten kaçar; yürekli olan yerinde kalıp muhafız çağırır.
func _frighten(world: GameWorld, event: CombatEvent) -> void:
	for one in all:
		if not has_body(world, one) or one.state == State.BEGGING or world.combat.fighters[one.id].is_down():
			continue
		var distance := world.combat.fighters[one.id].position.distance_to(event.position)
		if distance > _fear_range:
			continue
		if distance < _fear_range * (1.2 - one.courage):
			one.state = State.FLEEING
			one.fled_from = event.position
			one.hide_until = world.combat.tick + _hide_ticks
		world.society.justice.guards.call_to(world, one.town, event.position)


func _be_hurt(world: GameWorld, one: Person, event: CombatEvent) -> void:
	var culprit := world.combat.lord_of(event.source)
	world.society.justice.guards.call_to(world, one.town, event.position)
	if not world.players.has(culprit):
		return
	var s := world.combat.fighters[one.id]
	change_bond(one, world.players[culprit].account, num("hurt_bond"))
	if not s.is_down() and s.health < _def.health * 0.5 and one.state != State.BEGGING and one.courage < num("beg_below"):
		# Köşeye sıkışan teslim olur, canı için yalvarır; rahat bırakılırsa kaçar.
		one.state = State.BEGGING
		one.hide_until = world.combat.tick + CombatRules.to_ticks(num("beg_s"))
		world.players[culprit].tell(Note.FOLK_BEGS, null, one.id)


func _die(world: GameWorld, one: Person, event: CombatEvent) -> void:
	one.state = State.DEAD
	one.need = null
	one.body_left = CombatRules.to_ticks(num("body_s"))
	one.back_at = world.combat.tick + CombatRules.to_ticks(num("replace_s"))
	world.world_events.history.append_line(world.climate.days, WorldEvents.Tale.FOLK_DIED, one.name, one.town)
	_notice_death(world, event)


## Ölenin işini çırağı üstlenir: ustasının dostlarını adıyla bilir, gerisini baştan öğrenir (B18 Nüfus).
func _take_over(one: Person) -> void:
	_be_born(one)
	one.is_novice = true
	one.state = State.HOME
	one.memory.clear()
	one.warm_at.clear()
	one.hide_until = 0
	for account: String in one.bonds.keys():
		one.bonds[account] *= num("inherited_bond")


# ---- Hafıza ve söylenti

func remember(one: Person, about: About, who: String, place: String, detail: int, day: int, trust: float = 1.0,
		from: String = "") -> void:
	for old in one.memory:
		if old.about == about and old.who == who and old.place == place and old.detail == detail and old.day == day:
			if trust > old.trust:
				old.trust = trust
				old.source = Source.HEARD if from else Source.SEEN
				old.from = from
			return
	var memory := Memory.new()
	memory.about = about
	memory.who = who
	memory.place = place
	memory.detail = detail
	memory.day = day
	memory.trust = trust
	memory.source = Source.HEARD if from else Source.SEEN
	memory.from = from
	one.memory.push_front(memory)
	if one.memory.size() > int(num("memory_max")):
		var weakest := 0
		for i in one.memory.size():
			if one.memory[i].trust < one.memory[weakest].trust:
				weakest = i
		one.memory.remove_at(weakest)
	if who:
		match about:
			About.CRIME:
				change_bond(one, who, num("crime_bond") * trust * (2.0 if detail == Law.Crime.MURDER else 1.0))
			About.HELP:
				change_bond(one, who, num("help_bond") * trust)


## İşlenen suçu gören sakinler. Muhafızın gördüğü ayrıdır (Justice). Tanınan savaş ve arananı yakalamak suç değildir.
func witness_crime(world: GameWorld, culprit: int, deed: Law.Deed) -> void:
	for one in _who_see(world, world.combat.fighters[culprit]):
		if world.society.is_war_act(world, one.town, deed.crime, deed.culprit, deed.victim, world.combat.fighters[culprit].position) \
				or (deed.victim and world.society.justice.law.is_wanted(one.town, deed.victim)):
			continue
		remember(one, About.CRIME, world.players[culprit].account, world.layout.place_name_at(world.combat.fighters[culprit].position),
				deed.crime, world.climate.days)


func _notice_death(world: GameWorld, event: CombatEvent) -> void:
	if not world.combat.fighters.has(event.target):
		return
	var dead := world.combat.fighters[event.target]
	var killer := world.combat.lord_of(event.source)
	var is_beast := dead.party < 0
	if not is_beast and by_id(event.target) == null and not world.players.has(event.target):
		return
	for one in _who_see(world, dead):
		var place := world.layout.place_name_at(dead.position)
		if is_beast and world.players.has(killer):
			remember(one, About.HELP, world.players[killer].account, place, 0, world.climate.days)
		elif not is_beast:
			remember(one, About.DEATH, "", place, 0, world.climate.days)


func _who_see(world: GameWorld, s: FighterState) -> Array[Person]:
	var found: Array[Person] = []
	for one in all:
		if has_body(world, one) and not world.combat.fighters[one.id].is_down() and one.id != s.id \
				and world.senses.notices(world.combat.fighters[one.id], s, _sight):
			found.append(one)
	return found


## Yerleşimdekilere duyurulan olay; herkes haberin kendisini bilir.
func hear_event(world: GameWorld, town: String, kind: int, place: String, trust: float) -> void:
	for one in all:
		if one.state != State.DEAD and (town.is_empty() or one.town == town):
			remember(one, About.EVENT, "", place, kind, world.climate.days, trust, "haberci")


## Yuvanın değişen hâlini en yakın yerleşimin avcısı ve hancısı duyar; eskisinin yerine geçer (B18).
func hear_herd(world: GameWorld, at: Vector3, place: String, detail: int) -> void:
	var town := ""
	var nearest := _balance.num("herds.heard_from") as float
	for one in all:
		if ROAMERS.has(one.trade) and one.square.distance_to(at) < nearest:
			nearest = one.square.distance_to(at)
			town = one.town
	for one in all:
		if town and one.town == town and ROAMERS.has(one.trade) and one.state != State.DEAD:
			one.memory = one.memory.filter(func(old: Memory) -> bool: return old.about != About.HERD or old.place != place)
			remember(one, About.HERD, "", place, detail, world.climate.days, 0.9)


## Yerleşimine olayda emek vereni herkes duyar.
func thank(town: String, account: String, day: int) -> void:
	for one in all:
		if one.town == town and one.state != State.DEAD:
			remember(one, About.HELP, account, town, 1, day)


## Kıtlıkta bir sakin göç eder; işini bir süre sonra başkası üstlenir (B18 Nüfus).
func lose_one(world: GameWorld, town: String) -> void:
	var left := all.filter(func(one: Person) -> bool: return one.town == town and one.trade != "elder" and one.state != State.DEAD)
	if left.is_empty():
		return
	var one: Person = left[_random.randi_range(0, left.size() - 1)]
	if one.is_present():
		world.combat.remove_fighter(one.id)
	one.state = State.DEAD
	one.need = null
	one.body_left = 0
	one.back_at = world.combat.tick + CombatRules.to_ticks(num("replace_s"))


## Yan yana duranlar bildiklerini aktarır; her aktarımda güven azalır.
func _chat(world: GameWorld, one: Person) -> void:
	if one.memory.is_empty() or _random.randf() > one.gossip * num("chat_chance"):
		return
	for other in all:
		if other == one or other.town != one.town or not other.is_present() \
				or _place_of(world, other).distance_to(_place_of(world, one)) > num("chat_range"):
			continue
		var told := one.memory[_random.randi_range(0, one.memory.size() - 1)]
		if told.trust * num("retold") >= num("forgotten"):
			remember(other, told.about, told.who, told.place, told.detail, told.day, told.trust * num("retold"), one.name)
		return


func _forget(world: GameWorld, one: Person) -> void:
	var fade: float = 1.0 / (num("fade_days") * _balance.num("climate.day_s"))
	for memory in one.memory:
		memory.trust -= fade
	one.memory = one.memory.filter(func(memory: Memory) -> bool: return memory.trust >= num("forgotten"))


## Güvendeyken gördüğü suçu yerleşimin muhafızına anlatır. Dostunu ele vermez (bilgi saklama).
func _testify(world: GameWorld, one: Person) -> void:
	if one.state == State.FLEEING or one.state == State.BEGGING:
		return
	for memory in one.memory:
		if memory.about != About.CRIME or memory.is_told or memory.source != Source.SEEN \
				or bond(one, memory.who) >= num("shields_from"):
			continue
		memory.is_told = true
		world.society.justice.hear_townsman(world, one.town, memory.detail as Law.Crime, memory.who, "sakin:%s:%s" % [one.town, one.name], memory.place)


# ---- İlişki

func bond(one: Person, account: String) -> float:
	return one.bonds.get(account, 0.0)


func change_bond(one: Person, account: String, amount: float) -> void:
	if account:
		one.bonds[account] = clampf(bond(one, account) + (amount * lerpf(0.6, 1.4, one.warmth) if amount > 0.0 else amount), -100.0, 100.0)


## Dostluğun tüccar fiyatındaki payı: yalnızca o yerleşimin tüccarının tanıdığı (B18 indirim).
func discount(town: String, account: String) -> float:
	for one in all:
		if one.town == town and one.trade == "trader" and one.state != State.DEAD:
			var steps: Array = _balance.list("townsfolk.discounts")
			var best := 0.0
			for step: Array in steps:
				if bond(one, account) >= step[0]:
					best = step[1]
			return best
	return 0.0


## Yakında başlayacak tehlikeyi yalnızca dostlarına, haberin ulaşabileceği yakınlıkta söyler.
func warn_friends(world: GameWorld, town: String, minutes: int) -> void:
	for id in world.players:
		var friends := all.filter(func(one: Person) -> bool:
			return one.town == town and one.state != State.DEAD and bond(one, world.players[id].account) >= num("friend"))
		if not friends.is_empty() and world.combat.fighters[id].position.distance_to(friends[0].square) < num("warn_range"):
			world.players[id].tell(Note.FOLK_WARNS, null, friends[0].id | minutes << 16)


func _want_something(world: GameWorld, one: Person) -> void:
	var tick := world.combat.tick
	if one.need:
		if tick >= one.need.ends_tick:
			one.need = null
			one.next_need = tick + _need_gap()
		return
	if tick < one.next_need:
		return
	var wants: Array = _balance.list("townsfolk.wants." + one.trade)
	var pick: Array = wants[_random.randi_range(0, wants.size() - 1)]
	one.need = Need.new()
	one.need.item = ItemCatalog.shared(_balance).by_key(pick[0])
	one.need.count = pick[1]
	one.need.reward = roundi(one.need.item.value * one.need.count * num("need_price"))
	one.need.ends_tick = tick + CombatRules.to_ticks(num("need_life_s"))


func _need_gap() -> int:
	return CombatRules.to_ticks(_random.randf_range(0.5, 1.5) * num("need_every_s"))


# ---- Konuşma

func open(world: GameWorld, id: int, person: int) -> bool:
	var one := by_id(person)
	if one == null or not _may_talk(world, id, one):
		return false
	var player := world.players[id]
	player.open_worker = person
	player.is_stall_changed = true
	_warm(world, one, player.account, num("talk_bond"))
	return true


func opened_by(world: GameWorld, id: int) -> Person:
	var one := by_id(world.players[id].open_worker)
	return one if one and _may_talk(world, id, one) else null


func _may_talk(world: GameWorld, id: int, one: Person) -> bool:
	return one.state in [State.WORK, State.SQUARE] and not world.combat.fighters[one.id].is_down() \
			and world.combat.fighters[id].position.distance_to(world.combat.fighters[one.id].position) <= _reach


## Küçük iyilik ancak arada bir sayılır; art arda selam dostluk değildir.
func _warm(world: GameWorld, one: Person, account: String, amount: float) -> void:
	if bond(one, account) > num("hostile") and world.combat.tick >= one.warm_at.get(account, 0):
		one.warm_at[account] = world.combat.tick + CombatRules.to_ticks(num("warm_every_s"))
		change_bond(one, account, amount)


func act(world: GameWorld, id: int, op: Op, bag_index: int) -> bool:
	var one := opened_by(world, id)
	var player := world.players[id]
	if one == null or world.combat.fighters[id].in_combat() or bond(one, player.account) <= num("hostile"):
		return false
	match op:
		Op.FOLK_GIFT:
			var item := player.inventory.in_bag(bag_index)
			if item == null or item.is_starter or item.def.value <= 0 or item.has_legend() or world.combat.tick < one.warm_at.get(player.account, 0):
				player.tell(Note.FOLK_ENOUGH, null, one.id)
				return false
			player.inventory.remove_from_bag(bag_index, 1)
			_warm(world, one, player.account, clampf(Worth.of(item, _balance) * num("gift_bond"), 1.0, num("gift_max")))
			player.tell(Note.FOLK_THANKS, item.def, one.id)
		Op.FOLK_NEED:
			if one.need == null or player.inventory.count_of(one.need.item) < one.need.count:
				player.tell(Note.NO_MATERIAL)
				return false
			player.inventory.consume(one.need.item, one.need.count)
			player.money += one.need.reward
			change_bond(one, player.account, num("need_bond"))
			player.tell(Note.FOLK_PAID, one.need.item, one.need.reward)
			one.need = null
			one.next_need = world.combat.tick + _need_gap()
		Op.FOLK_AID:
			if not _may_aid(world, one, id):
				return false
			one.warm_at[player.account] = world.combat.tick + CombatRules.to_ticks(num("aid_every_s"))
			var s := world.combat.fighters[id]
			for zone in s.wounds.size():
				s.wounds[zone] = maxf(0.0, s.wounds[zone] - num("aid_wound"))
			player.tell(Note.FOLK_AIDED, null, one.id)
		_:
			return false
	world.sync_gear(id)
	player.is_stall_changed = true
	return true


## Şifacı, dostunun yarasına ara sıra karşılıksız bakar (B18 sınırlı yardım).
func _may_aid(world: GameWorld, one: Person, id: int) -> bool:
	return one.trade == "healer" and bond(one, world.players[id].account) >= num("friend") \
			and world.combat.fighters[id].worst_wound() > 0.0 and world.combat.tick >= one.warm_at.get(world.players[id].account, 0)


## Oyuncuya görünen hâli. Dost olmayan her bildiğini söylemez; düşman hiç konuşmaz.
func view(world: GameWorld, id: int, one: Person) -> Dictionary:
	var account := world.players[id].account
	var mine := bond(one, account)
	var is_hostile := mine <= num("hostile")
	var shown: Array = []
	if not is_hostile:
		for memory in one.memory:
			var is_secret := memory.about == About.CRIME and mine < num("tells_secrets")
			if not is_secret and shown.size() < int(num("told_at_once")):
				shown.append({"about": memory.about, "who": world.number_of(memory.who), "place": memory.place, "detail": memory.detail,
						"age": world.climate.days - memory.day, "sure": memory.trust, "from": memory.from, "me": memory.who == account})
	return {"name": one.name, "trade": one.trade, "bond": roundi(mine), "novice": one.is_novice, "hostile": is_hostile,
			"news": shown, "holds_back": not is_hostile and mine < num("tells_secrets")
					and one.memory.any(func(memory: Memory) -> bool: return memory.about == About.CRIME),
			"need": {} if one.need == null or is_hostile else {"item": one.need.item.key, "count": one.need.count, "reward": one.need.reward,
					"left": ceili((one.need.ends_tick - world.combat.tick) * CombatRules.DT)},
			"lessons": {"recipes": world.workshops.lessons(world.players[id], one.trade), "open": mine >= num("friend")},
			"aid": _may_aid(world, one, id), "gift": world.combat.tick >= one.warm_at.get(account, 0),
			"story": world.story.talk_view(world.players[id], one),
			"discount": discount(one.town, account) if one.trade == "trader" else 0.0}


# ---- Kayıt

func to_data(tick: int) -> Array:
	return all.map(func(one: Person) -> Dictionary:
		return {"town": one.town, "trade": one.trade, "name": one.name, "kind": [one.courage, one.warmth, one.gossip],
				"novice": one.is_novice, "bonds": one.bonds, "dead": maxi(1, one.back_at - tick) if one.state == State.DEAD else 0,
				"need": [] if one.need == null else [one.need.item.key, one.need.count, one.need.reward, one.need.ends_tick - tick],
				"next": one.next_need - tick,
				"memory": one.memory.map(func(m: Memory) -> Array:
					return [m.about, m.who, m.place, m.detail, m.day, m.trust, m.source, m.from, m.is_told])})


func apply_data(rows: Array, tick: int) -> void:
	for row: Dictionary in rows:
		var found := all.filter(func(one: Person) -> bool: return one.town == row.town and one.trade == row.trade)
		if found.is_empty():
			continue
		var one: Person = found[0]
		one.name = row.name
		one.courage = row.kind[0]
		one.warmth = row.kind[1]
		one.gossip = row.kind[2]
		one.is_novice = row.novice
		for account: String in row.bonds:
			one.bonds[account] = row.bonds[account]
		if row.dead > 0:
			one.state = State.DEAD
			one.back_at = tick + int(row.dead)
		one.next_need = tick + int(row.next)
		if row.need.size() > 0 and ItemCatalog.shared(_balance).has_key(row.need[0]):
			one.need = Need.new()
			one.need.item = ItemCatalog.shared(_balance).by_key(row.need[0])
			one.need.count = int(row.need[1])
			one.need.reward = int(row.need[2])
			one.need.ends_tick = tick + int(row.need[3])
		for old: Array in row.memory:
			var memory := Memory.new()
			memory.about = int(old[0]) as About
			memory.who = old[1]
			memory.place = old[2]
			memory.detail = int(old[3])
			memory.day = int(old[4])
			memory.trust = old[5]
			memory.source = int(old[6]) as Source
			memory.from = old[7]
			memory.is_told = old[8]
			one.memory.append(memory)
