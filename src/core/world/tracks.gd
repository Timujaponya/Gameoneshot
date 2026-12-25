class_name Tracks
extends RefCounted
## Yürüyenlerin bıraktığı izler (10.7), iz gizleme ve yanıltma (10.8). Yumuşak zemin iz tutar; kaya, köprü ve yerleşim
## tutmaz. Kimin izi olduğu hiçbir zaman söylenmez; okuyan, becerisi kadar bilgi alır.

const Type := CombatEvent.Type
const Note := WorldPlayer.Note
enum Mark { FOOT, PAW, BLOOD, STRUGGLE, ASHES }
enum Gait { NORMAL, SWEEPING, REVERSED }
## İzi bırakanın o andaki hâli.
enum Trait { RUNNING = 1, HEAVY = 2, HURT = 4 }
## İzi okuyanın öğrendikleri (Print.reading bitleri); üst bitlerde tür, yön ve yaş durur.
enum Known { AGE = 1, STATE = 2, TRICK = 4, SWEPT = 8, REVERSED = 16 }

const PEOPLE: Array[String] = ["player", "guard", "holy_guard", "guide", "crewman", "laborer", "townsman", "raider", "raider_archer", "raid_chief", "escort", "soldier", "house_guard",
		"ash_soldier", "black_regent", "keep_lord"]
const CELL := 16.0
const SEND_EVERY := 30
const SWEEP_EVERY := 120
const WASH_EVERY := 60

class Ground:
	## Bir biyomda yağış ve tozun izlere eklediği yaş, adım (10.7 hava).
	var washed := 0.0


class Print:
	var id := 0
	## İzi bırakan; istemciye gitmez.
	var owner := 0
	## Aynı yürüyüşün izleri aynı sayıyı taşır.
	var trail := 0
	var mark := Mark.FOOT
	var at := Vector2.ZERO
	## Ayak izinin gösterdiği yön; ters basılmışsa gidilenin tersidir.
	var yaw := 0.0
	var tick := 0
	var life := 1
	## Bırakıldığı zemin ve o sırada yağışın oradan sildiği süre; istemcide yoktur.
	var ground: Ground
	var washed := 0.0
	## Tazeyken belirginliği, 0..1.
	var clarity := 1.0
	var gait := Gait.NORMAL
	var traits := 0
	## FighterDef.KINDS sırası.
	var species := 0
	## İstemcide: gönderildiği andaki belirginlik; izlenen izden mi; tutarsızlığı görüldü mü.
	var is_followed := false
	var is_strange := false


var _cells: Dictionary[Vector2i, Array] = {}
var _order: Array[Print] = []
## Savaşçı -> son izin yeri ve izin sayısı.
var _last: Dictionary[int, Vector2] = {}
var _trails: Dictionary[int, int] = {}
## Yakın zamanda kan ya da boğuşma izi bırakılan kareler -> adım.
var _stained: Dictionary[Vector3i, int] = {}
var _tents: Dictionary[int, Vector3] = {}
var _next_id := 1
var _next_trail := 1
var _balance: Node
## Biyom -> [belirginlik, ömür adımı].
var _grounds: Dictionary[String, Vector2] = {}
var _stride := 0.0
var _limit := 0
var _range := 0.0
var _need := Vector2.ZERO
var _master := 0
var _kit := 0
var _focus := 0.0
var _dark := 0.0
var _followed := 0.0
var _swept := 0.0
var _heavy := 0.0
var _stain_life := 0
var _ash_life := 0
var _knows: Dictionary[Known, int] = {}
var _max_sent := 0
var _soils: Dictionary[String, Ground] = {}
var _wash := 0.0
var _wet_print := 0.0


func _init(balance: Node) -> void:
	_balance = balance
	for biome: String in balance.keys("tracks.grounds"):
		var entry: Array = balance.list("tracks.grounds." + biome)
		_grounds[biome] = Vector2(entry[0], CombatRules.to_ticks(entry[1]))
	_stride = balance.num("tracks.stride")
	_limit = int(balance.num("tracks.limit"))
	_range = balance.num("tracks.range")
	_need = balance.num_range("tracks.need")
	_master = int(balance.num("tracks.master"))
	_kit = int(balance.num("tracks.kit_levels"))
	_focus = balance.num("tracks.focus")
	_dark = balance.num("tracks.dark")
	_followed = balance.num("tracks.followed")
	_swept = balance.num("tracks.swept")
	_heavy = balance.num("tracks.heavy_load")
	_stain_life = CombatRules.to_ticks(balance.num("tracks.stain_s"))
	_ash_life = CombatRules.to_ticks(balance.num("tracks.ashes_s"))
	_knows = {Known.AGE: int(balance.num("tracks.know_age")), Known.STATE: int(balance.num("tracks.know_state")),
			Known.TRICK: int(balance.num("tracks.know_trick"))}
	_max_sent = int(balance.num("tracks.max_sent"))
	_wash = balance.num("exposure.wash")
	_wet_print = balance.num("exposure.print")


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.HIT and world.combat.fighters.has(event.target):
			_stain(world, event)
	for id: int in world.combat.fighters:
		_walk(world, world.combat.fighters[id])
	_watch_camps(world)
	if world.combat.tick % WASH_EVERY == 0 and world.layout.has_climate():
		for biome in _soils:
			_soils[biome].washed += world.climate.sky_of(biome).harsh() * _wash * WASH_EVERY
	if world.combat.tick % SWEEP_EVERY == 0:
		_forget(world)


func _walk(world: GameWorld, s: FighterState) -> void:
	var here := Vector2(s.position.x, s.position.z)
	var last: Vector2 = _last.get(s.id, Vector2.INF)
	var moved := here.distance_to(last)
	if moved < _stride:
		return
	_last[s.id] = here
	if not _trails.has(s.id) or moved > _stride * 4.0:
		# Işınlanan, ölüp dönen ya da yeni gelen yeni bir iz başlatır.
		_trails[s.id] = _next_trail
		_next_trail += 1
		return
	var def := world.combat.defs[s.id]
	if s.is_down() or def.is_fixed or not is_soft(world, s):
		return
	var ground: Vector2 = _grounds.get(world.layout.biome_at(s.position), Vector2.ZERO)
	var print := Print.new()
	print.owner = s.id
	print.trail = _trails[s.id]
	print.mark = Mark.FOOT if FighterDef.KINDS[def.kind] in PEOPLE else Mark.PAW
	print.species = def.kind
	print.yaw = atan2(last.x - here.x, last.y - here.y)
	print.clarity = minf(1.0, ground.x * (1.0 + _wet_print * world.climate.sky_at(world.layout, s.position).mud))
	print.life = int(ground.y)
	print.gait = s.gait as Gait
	if s.gait == Gait.REVERSED:
		print.yaw = wrapf(print.yaw + PI, -PI, PI)
	elif s.gait == Gait.SWEEPING:
		print.clarity *= _swept
	if s.sprinting:
		print.traits |= Trait.RUNNING
	if s.load > _heavy:
		print.traits |= Trait.HEAVY
		print.clarity = minf(1.0, print.clarity * 1.25)
	if s.worst_wound() >= world.combat.rules.heavy_wound:
		print.traits |= Trait.HURT
	_add(world, print, here)


## Kapalı yerin döşemesine, kayaya, köprüye, tırmanırken ve sıkışmış yerleşim toprağına iz çıkmaz (10.8 çevreyle gizlenme).
func is_soft(world: GameWorld, s: FighterState) -> bool:
	return s.grounded and not world.layout.arena.is_in_room(s.position) and not world.layout.arena.enclosure_at(s.position) and not world.is_in_town(s.position) \
			and s.position.y < world.layout.arena.base_height(s.position.x, s.position.z) + 0.2


## Vuruş kan, karşılıklı dövüş ezilmiş zemin bırakır; aynı yerde yinelenmez.
func _stain(world: GameWorld, event: CombatEvent) -> void:
	var victim := world.combat.fighters[event.target]
	if not is_soft(world, victim):
		return
	var is_fight := world.combat.fighters.has(event.source) and world.combat.fighters[event.source].in_combat() and victim.in_combat()
	for mark: Mark in ([Mark.BLOOD, Mark.STRUGGLE] if is_fight else [Mark.BLOOD]):
		if mark == Mark.BLOOD and not world.combat.defs[victim.id].bleeds and world.combat.defs[victim.id].kind == 0:
			continue
		var spread := 3.0 if mark == Mark.BLOOD else 7.0
		var key := Vector3i(floori(victim.position.x / spread), floori(victim.position.z / spread), mark)
		if world.combat.tick < _stained.get(key, 0):
			continue
		_stained[key] = world.combat.tick + _stain_life / 4
		var print := Print.new()
		print.owner = victim.id
		print.trail = _trails.get(victim.id, 0)
		print.mark = mark
		print.species = world.combat.defs[victim.id].kind
		print.life = _stain_life
		_add(world, print, Vector2(victim.position.x, victim.position.z))


## Toplanan, dağılan ya da yerine yenisi kurulan kampın külü kalır.
func _watch_camps(world: GameWorld) -> void:
	for id: int in _tents.keys():
		if not world.camps.all.has(id):
			var print := Print.new()
			print.mark = Mark.ASHES
			print.life = _ash_life
			_add(world, print, Vector2(_tents[id].x, _tents[id].z))
			_tents.erase(id)
	for id in world.camps.all:
		_tents[id] = world.camps.all[id].position


func _add(world: GameWorld, print: Print, at: Vector2) -> void:
	print.id = _next_id
	_next_id += 1
	print.at = at
	print.tick = world.combat.tick
	print.ground = _soils.get_or_add(world.layout.biome_at(Vector3(at.x, 0, at.y)), Ground.new())
	print.washed = print.ground.washed
	_order.append(print)
	_cells.get_or_add(_cell(at), []).append(print)
	if _order.size() > _limit:
		_cells[_cell(_order[0].at)].erase(_order[0])
		_order.pop_front()


func _forget(world: GameWorld) -> void:
	var tick := world.combat.tick
	var kept: Array[Print] = []
	for print in _order:
		if age_of(print, tick) < print.life:
			kept.append(print)
		else:
			_cells[_cell(print.at)].erase(print)
	_order = kept
	for id: int in _last.keys():
		if not world.combat.fighters.has(id):
			_last.erase(id)
			_trails.erase(id)
	for key: Vector3i in _stained.keys():
		if tick >= _stained[key]:
			_stained.erase(key)


## İz sürme becerisi; iz takımı taşımak birkaç seviye yerine geçer (10.9 ekipman).
func skill_of(world: GameWorld, id: int) -> int:
	var player := world.players[id]
	var level := player.growth.level(world.experience.book.by_key("tracking"), world.experience.book)
	return level + (_kit if player.inventory.find_in_bag(func(item: Item) -> bool: return item.def.hides_trail) >= 0 else 0)


## Görünen yaş, adım: yağış ve toz izi eskitir.
static func age_of(print: Print, tick: int) -> float:
	return tick - print.tick + (print.ground.washed - print.washed if print.ground else 0.0)


## Kalan belirginlik; zamanla ve havayla silinir.
static func freshness(print: Print, tick: int) -> float:
	return print.clarity * clampf(1.0 - age_of(print, tick) / print.life, 0.0, 1.0)


## Oyuncunun şu anda seçebildiği izler, en yakından. Kendi izi gösterilmez.
func seen_by(world: GameWorld, id: int) -> Array[Print]:
	var s := world.combat.fighters[id]
	var found: Array[Print] = []
	if s.is_down() or world.players[id].room >= 0:
		return found
	var need := lerpf(_need.y, _need.x, minf(1.0, float(skill_of(world, id)) / _master))
	need += _dark * world.climate.darkness() * float(not world.camps.is_warm(s.position)) - (_focus if s.focusing else 0.0)
	var followed := world.players[id].followed_trail
	var here := Vector2(s.position.x, s.position.z)
	var low := _cell(here - Vector2.ONE * _range)
	var high := _cell(here + Vector2.ONE * _range)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for print: Print in _cells.get(Vector2i(x, y), []):
				if print.owner != id and print.at.distance_to(here) < _range \
						and freshness(print, world.combat.tick) >= need * (_followed if print.trail == followed and followed != 0 else 1.0):
					found.append(print)
	found.sort_custom(func(a: Print, b: Print) -> bool: return a.at.distance_squared_to(here) < b.at.distance_squared_to(here))
	return found.slice(0, _max_sent)


func is_trick_seen(world: GameWorld, id: int, print: Print) -> bool:
	return print.gait != Gait.NORMAL and skill_of(world, id) >= _knows[Known.TRICK]


## İzi okur: tür ve yön herkese, yaş, hâl ve hile beceriye göre (10.7, 10.8). Okunan iz izlenmeye başlar.
func read(world: GameWorld, id: int, print_id: int) -> bool:
	var player := world.players[id]
	var index := player.prints.find_custom(func(one: Print) -> bool: return one.id == print_id)
	if index < 0:
		return false
	var print := player.prints[index]
	var level := skill_of(world, id)
	var known := 0
	for one: Known in _knows:
		known |= one if level >= _knows[one] else 0
	if not known & Known.TRICK:
		known &= ~(Known.SWEPT | Known.REVERSED)
	elif print.gait != Gait.NORMAL:
		known |= Known.SWEPT if print.gait == Gait.SWEEPING else Known.REVERSED
	var heading := print.yaw + (PI if known & Known.REVERSED else 0.0)
	var direction := posmod(roundi(-heading / (TAU / 8.0)), 8)
	var age := clampi(floori(4.0 * age_of(print, world.combat.tick) / print.life), 0, 3)
	var is_step := print.mark == Mark.FOOT or print.mark == Mark.PAW
	player.tell(Note.TRACK_READ, null, known | (print.traits if known & Known.STATE else 0) << 5 | direction << 8
			| (age if known & Known.AGE else 0) << 11 | print.mark << 13 | print.species << 16)
	if is_step:
		player.followed_trail = print.trail
	if print.trail != 0 and not player.read_trails.has(print.trail):
		player.read_trails[print.trail] = true
		world.experience.tracked(world, id)
	return true


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))
