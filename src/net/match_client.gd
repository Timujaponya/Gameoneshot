class_name MatchClient
extends RefCounted
## İstemci: kendi karakterini beklemeden ilerletir (tahmin), sunucudan gelen durumla düzeltir
## (uzlaşma) ve rakipleri kısa bir gecikmeyle iki kayıt arasında çizer (ara değer).
## shown, ekranda görünmesi gereken durumlardır; görünüm yalnızca onu okur.

signal joined
signal rejected(reason: NetMessages.Reject)
## Bu hesabın bu dünyada karakteri yok; create() beklenir. problem: son denemenin neden olmadığı.
signal character_needed(problem: CharacterSheet.Refusal)
## Ad ve parolayla ya da kodla giriş olmadı; create() ya da yeni bir deneme beklenir.
signal login_refused(problem: NetMessages.LoginProblem, wait_s: int)
## Parola ya da kod isteğinin sonucu.
signal secured(what: NetMessages.Secured)
## Anahtar değişti; saklanınca keep_token() çağrılmalıdır.
signal token_given(token: PackedByteArray)
signal profile_changed
signal story_changed
## Bir Inner Domain'e girildi; home onu anlatır.
signal home_changed
## Birinin adı ve görünüşü öğrenildi.
signal people_changed
signal disconnected
## Envanter veya ruh bağı değişti.
signal belongings_changed
## Açık iş yerinin içeriği ya da takas değişti.
signal stall_changed
signal trade_changed
signal chart_changed
signal ink_changed
signal party_changed
signal growth_changed
signal building_changed(id: int)
## Test dünyasının paneli (Admin.view); sıradan dünyada hiç gelmez.
signal admin_changed(view: Dictionary)
signal told(message: WorldPlayer.Message)

enum Phase { CONNECTING, CREATING, PLAYING, CLOSED }

const HELLO_REPEAT_S := 1.0
const MAX_UNANSWERED := 120
## Bu olayları istemci kendi karakteri için tahmin eder; sunucudan gelen kopyası yinelenmez.
const PREDICTED: Array[CombatEvent.Type] = [
	CombatEvent.Type.ATTACK_STARTED, CombatEvent.Type.SWING, CombatEvent.Type.DODGED,
	CombatEvent.Type.JUMPED, CombatEvent.Type.HIT_WALL, CombatEvent.Type.DENIED,
	CombatEvent.Type.CAST_STARTED, CombatEvent.Type.CAST, CombatEvent.Type.SHOT, CombatEvent.Type.SWAPPED,
	CombatEvent.Type.THROWN, CombatEvent.Type.LOADED,
]

class Pending:
	var command: NetMessages.Command
	var sent_at := 0.0
	var others: Array[FighterState] = []


var phase := Phase.CONNECTING
var id := 0
## Kendi grubunun numarası; grubu yoksa 0.
var party: int:
	get:
		return shown[id].party if shown.has(id) else 0
## Grubundakiler, öncü önce (10.17).
var companions: Array[Parties.Companion] = []
var _party_tick := -1
## Yakındaki lonca arkadaşları, numara -> yer; gruptakiler burada yoktur.
var guild_mates: Dictionary[int, Vector2] = {}
var token: PackedByteArray
## Global profilin bu sunucudaki anahtarı; boşsa profil birleşmez.
var profile_key: PackedByteArray
## Son gelen profil (Profiles.view).
var profile: Dictionary = {}
## Kişisel hikâye (B18): kuralları ve karakterin kaldığı yer.
var story: Story
var tale := Story.Tale.new()
## Son girilen Inner Domain (Domains.view).
var home: Dictionary = {}
## Sunucunun parolası.
var server_password := ""
## Dünyadaki karakterler, oyuncu numarasıyla.
var people: Dictionary[int, CharacterSheet] = {}
var layout: RegionLayout
var risk: RiskZones
var climate: Climate
## Kişisel keşif haritası; ilk keşifler chart_view içindedir.
var chart := Chart.new()
var chart_view := NetMessages.ChartView.new()
var chart_side := 0
## Kendi defteri (10.5) ve içeriği okunmuş haritalar: MapSheet.id -> harita.
var ink := MapInk.new()
var sheets: Dictionary[int, MapSheet] = {}
## Karşılama gelince kurulur.
var world: CombatWorld
var belongings := NetMessages.Belongings.new()
## Yakındaki yerde duran nesneler, son durum paketinden.
var objects: Dictionary[int, WorldObject] = {}
var veins: Dictionary[int, ResourceNodes.Vein] = {}
var tents: Dictionary[int, Campsites.Tent] = {}
var buildings: Buildings
var engines: Engines
var rigs: Rigs
## Seçebildiği izler (10.7) ve gönderildikleri adım.
var prints: Array[Tracks.Print] = []
var _prints_tick := -1
## Uçan mermiler view_tick anındaki yerleriyle, kurulu alanlar son bilinen hâlleriyle.
var shots: Dictionary[int, Projectile] = {}
var fields: Dictionary[int, Field] = {}
var growth: Growth
var lore := Lore.new()
## Yaptığı ilk adımlar; ilk haber gelene dek hepsi yapılmış sayılır.
var steps := FirstSteps.ALL
var stall := NetMessages.Stall.new()
var trade := NetMessages.TradeView.new()
var shown: Dictionary[int, FighterState] = {}
## Bir tuşun sunucuda işlenip geri görülme süresi, saniye (yumuşatılmış).
var response_time := 0.0
## Sunucu düzeltmesinin görüntüde henüz kapanmamış kısmı.
var correction := Vector3.ZERO
## Rakiplerin gösterildiği sunucu adımı.
var view_tick := 0.0

var _transport: NetTransport
var _balance: Node
var _catalog: ItemCatalog
var _book: AbilityBook
var _seen_shots: Array[Projectile] = []
var _shots_tick := 0
var _history := CombatHistory.new(120)
var _others: PackedInt32Array = []
var _pending: Array[Pending] = []
var _next_number := 1
var _last_event := 0
var _waiting_events: Array[NetMessages.NumberedEvent] = []
var _latest: NetMessages.Snapshot
var _hello_at := -INF
var _is_linked := false

var _ticks := 0
## climate.day hangi sunucu adımına ait.
var _climate_tick := 0
## Sunucu adımı ile yerel adım arasındaki fark ve geliş zamanındaki oynama.
var _clock_offset := 0.0
var _clock_spread := 0.0
var _has_clock := false

var _interpolation_min := 0.0
var _interpolation_max := 0.0
var _correction_decay := 0.0
var _correction_snap := 0.0


func _init(transport: NetTransport, balance: Node, resume_token: PackedByteArray = []) -> void:
	_transport = transport
	token = resume_token
	_balance = balance
	_catalog = ItemCatalog.shared(balance)
	_book = AbilityBook.shared(balance)
	growth = Growth.new(SkillBook.shared(balance))
	belongings.worn.resize(Inventory.SLOTS)
	_interpolation_min = balance.num("net.interpolation_min_ticks")
	_interpolation_max = balance.num("net.interpolation_max_ticks")
	_correction_decay = balance.num("net.correction_decay_per_s")
	_correction_snap = balance.num("net.correction_snap_m")
	transport.peer_joined.connect(_on_linked)
	transport.peer_left.connect(_on_unlinked)


## Ağdan gelenleri işler. Oynanıyorsa true döner; ardından advance çağrılır.
func receive(now: float) -> bool:
	_latest = null
	for packet in _transport.poll(now):
		_handle(packet.data)
	if phase == Phase.CONNECTING and _is_linked and now - _hello_at >= HELLO_REPEAT_S:
		_hello_at = now
		_transport.send(NetTransport.SERVER, NetCodec.hello(token, server_password, profile_key), true)
	if _latest:
		_reconcile(_latest, now)
	return phase == Phase.PLAYING and world.fighters.has(id)


## Bir adım: girdiyi yollar, kendi karakterini tahmin eder ve şimdi gösterilecek olayları döndürür.
func advance(input: CombatInput, now: float) -> Array[CombatEvent]:
	_ticks += 1
	_move_view()
	var others := _show_others()
	var events := _due_events()

	var pending := Pending.new()
	pending.sent_at = now
	pending.others = others
	pending.command = NetMessages.Command.new()
	pending.command.number = _next_number
	pending.command.seen_tick = view_tick
	pending.command.input = NetCodec.quantized(input)
	_next_number += 1
	_pending.append(pending)
	if _pending.size() > MAX_UNANSWERED:
		_pending.pop_front()
	_transport.send(NetTransport.SERVER, NetCodec.input_batch(_last_event, _unanswered_commands()), false)

	_move_shots()
	for event in world.predict(id, pending.command.input, others):
		# Kesilmeyi sunucu bildirir; kestiren çoğunlukla başkasının darbesidir.
		if event.type != CombatEvent.Type.INTERRUPTED:
			events.append(event)
	correction *= exp(-_correction_decay * CombatRules.DT)
	var own := world.fighters[id].copy()
	own.position += correction
	shown[id] = own
	return events


## Etkileşimin gördüğü çevre (Interaction).
func scene(reach: float) -> Interaction.Scene:
	var seen := Interaction.Scene.new()
	seen.fighters = shown
	seen.defs = world.defs
	seen.objects = objects
	seen.veins = veins
	seen.tents = tents
	seen.buildings = buildings
	seen.engines = engines
	seen.rigs = rigs
	seen.prints = prints
	seen.owns = func(engine: SiegeEngine) -> bool: return engine.is_mine
	seen.opens = func(building: Building, piece: Piece) -> bool: return building.is_mine or building.is_abandoned or piece.is_forced
	seen.layout = layout
	seen.trace = trace()
	seen.stages = chart.stages
	seen.reach = reach
	return seen


## Hikâyenin şu an yerde görünen izi; yoksa INF.
func trace() -> Vector3:
	return story.trace_of(tale, climate.darkness(), shown[id].position) if story and climate and shown.has(id) else Vector3.INF


func def_of(fighter_id: int) -> FighterDef:
	return world.defs.get(fighter_id)


## İstek yollar; sonucu sunucu bildirir. bag_index verilirse o sıradaki eşyayla ilgilidir.
func request(op: GameWorld.Op, bag_index: int = -1, amount: int = 0, target: int = 0, text: String = "") -> void:
	var message := NetMessages.Action.new()
	message.op = op
	message.amount = maxi(0, amount)
	message.target = maxi(0, target)
	message.text = text
	if bag_index >= 0:
		if bag_index >= belongings.bag.size():
			return
		message.bag_index = bag_index
		message.item_id = belongings.bag[bag_index].def.id
		message.cell = NetCodec.cell_code(belongings.bag[bag_index])
	_transport.send(NetTransport.SERVER, NetCodec.action(message), true)


## Test dünyasındaki emir; yetkisizse sunucu reddeder.
func command(order: Admin.Order, amount: int = 0, target: int = 0, text: String = "") -> void:
	_transport.send(NetTransport.SERVER, NetCodec.admin(order, amount, target, text), true)


## Hesabı değiştirip yeniden selam verir; karakteri olmayan istemci başka bir hesap koduyla girer (V-41).
func log_in(new_token: PackedByteArray) -> void:
	if phase == Phase.CREATING:
		token = new_token
		phase = Phase.CONNECTING
		_hello_at = -INF


## Karakterinin adı ve parolasıyla girer.
func log_in_by_name(name: String, password: String) -> void:
	if phase == Phase.CREATING:
		_transport.send(NetTransport.SERVER, NetCodec.login(name, password), true)


func set_password(password: String) -> void:
	_transport.send(NetTransport.SERVER, NetCodec.secure(NetMessages.Secure.PASSWORD, password), true)


## Yeni hesap kodu ister; eskisi ve öteki bilgisayarlarınki geçersiz olur.
func renew_code() -> void:
	_transport.send(NetTransport.SERVER, NetCodec.secure(NetMessages.Secure.RENEW), true)


## token_given ile gelen anahtar diske yazıldı.
func keep_token(kept: PackedByteArray) -> void:
	token = kept
	_transport.send(NetTransport.SERVER, NetCodec.secure(NetMessages.Secure.CONFIRM, "", kept), true)


## Karakter yaratır. Anahtarı istemci üretir: bağlantı tam o anda koparsa karakterin anahtarı elinde kalsın.
func create(sheet: CharacterSheet) -> void:
	if phase != Phase.CREATING:
		return
	if token.is_empty():
		token = Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
	_transport.send(NetTransport.SERVER, NetCodec.create(token, sheet), true)


func close() -> void:
	_transport.close()
	phase = Phase.CLOSED


func _handle(data: PackedByteArray) -> void:
	match NetCodec.kind_of(data):
		NetCodec.Kind.WELCOME:
			var welcome := NetCodec.read_welcome(data)
			if welcome and phase in [Phase.CONNECTING, Phase.CREATING]:
				id = welcome.id
				layout = RegionLayouts.build(welcome.map)
				home = {}
				if layout == null:
					phase = Phase.CLOSED
					rejected.emit(NetMessages.Reject.VERSION)
					return
				world = CombatWorld.new(CombatRules.load_from(_balance), layout.arena)
				buildings = Buildings.new(_balance, layout.arena)
				engines = Engines.new(_balance, layout.arena)
				rigs = Rigs.new(_balance, layout.arena)
				risk = RiskZones.new(_balance, layout.slices_or(RiskZones.KEYS[mini(welcome.zone, RiskZones.KEYS.size() - 1)]), layout)
				story = Story.new(_balance, layout)
				chart_side = Cartography.side_of(layout, _balance)
				chart.cells.resize(chart_side * chart_side)
				chart.cells.fill(Chart.Cell.UNKNOWN)
				climate = Climate.new(_balance)
				climate.day = welcome.day
				climate.days = welcome.days
				climate.weather_seed = welcome.weather_seed
				climate.hold(welcome.held_weather)
				_climate_tick = welcome.tick
				token = welcome.token
				_last_event = welcome.last_event
				phase = Phase.PLAYING
				joined.emit()
		NetCodec.Kind.REJECT:
			if data.size() == 2 and phase in [Phase.CONNECTING, Phase.CREATING]:
				phase = Phase.CLOSED
				rejected.emit(data[1])
		NetCodec.Kind.NEWCOMER:
			# Yinelenen selamın ikinci yanıtı, yazılmakta olanı bozmasın.
			if data.size() == 2 and (phase == Phase.CONNECTING or (phase == Phase.CREATING and data[1] != 0)):
				phase = Phase.CREATING
				character_needed.emit(data[1])
		NetCodec.Kind.LOGIN_REFUSED:
			var refusal := NetCodec.read_login_refused(data)
			if not refusal.is_empty() and phase == Phase.CREATING:
				if refusal[0] == NetMessages.LoginProblem.REVOKED:
					token = PackedByteArray()
				login_refused.emit(refusal[0], refusal[1])
		NetCodec.Kind.SECURED:
			var result := NetCodec.read_secured(data)
			if result.is_empty() or phase != Phase.PLAYING:
				return
			if result[0] == NetMessages.Secured.NEW_KEY and not result[1].is_empty():
				token_given.emit(result[1])
			else:
				secured.emit(result[0])
		NetCodec.Kind.PEOPLE:
			people.merge(NetCodec.read_people(data), true)
			people_changed.emit()
		NetCodec.Kind.SNAPSHOT:
			var message := NetCodec.read_snapshot(data, _catalog, _book)
			if message and phase == Phase.PLAYING:
				_accept(message)
		NetCodec.Kind.BELONGINGS:
			var message := NetCodec.read_belongings(data, _catalog)
			if message:
				belongings = message
				belongings_changed.emit()
		NetCodec.Kind.STALL:
			var message := NetCodec.read_stall(data, layout, _catalog) if layout else null
			if message:
				stall = message
				stall_changed.emit()
		NetCodec.Kind.BUILDING:
			var message := NetCodec.read_building(data) if layout else null
			if message:
				buildings.accept(message)
				building_changed.emit(message.id)
		NetCodec.Kind.TRADE:
			var message := NetCodec.read_trade(data, _catalog)
			if message:
				trade = message
				trade_changed.emit()
		NetCodec.Kind.CHART:
			var message := NetCodec.read_chart(data, chart.cells.size(), layout.places.size()) if layout else null
			if message:
				_take_chart(message)
		NetCodec.Kind.INK:
			var message := NetCodec.read_ink(data)
			if message:
				ink = message
				ink_changed.emit()
		NetCodec.Kind.CHART_PART:
			var part := NetCodec.read_chart_part(data, chart.cells.size())
			if not part.is_empty():
				chart.cells = chart.cells.slice(0, part[0]) + part[1] + chart.cells.slice(part[0] + part[1].size())
				chart_changed.emit()
		NetCodec.Kind.TRACKS:
			var message := NetCodec.read_tracks(data)
			if not message.is_empty() and message[0] > _prints_tick:
				_prints_tick = message[0]
				prints = message[1]
		NetCodec.Kind.PARTY:
			var message := NetCodec.read_party(data)
			if not message.is_empty() and message[0] > _party_tick:
				_party_tick = message[0]
				companions = message[1]
				party_changed.emit()
		NetCodec.Kind.MATES:
			var near: Variant = NetCodec.read_mates(data)
			if near != null:
				guild_mates = near
		NetCodec.Kind.SHEET:
			var message := NetCodec.read_sheet(data, layout, chart.cells.size()) if layout else null
			if message:
				sheets[message.id] = message
				ink_changed.emit()
		NetCodec.Kind.GROWTH:
			var message := NetCodec.read_growth(data, SkillBook.shared(_balance), RecipeBook.shared(_balance))
			if not message.is_empty():
				growth = message[0]
				lore = message[2]
				steps = message[1]
				growth_changed.emit()
		NetCodec.Kind.ADMIN_VIEW:
			var view := NetCodec.read_admin_view(data)
			if not view.is_empty():
				admin_changed.emit(view)
		NetCodec.Kind.STORY:
			var view := NetCodec.read_story(data)
			if not view.is_empty() and story:
				tale = story.from_data(view)
				story_changed.emit()
		NetCodec.Kind.HOME:
			var view := NetCodec.read_home(data, layout) if layout else {}
			if not view.is_empty():
				home = view
				layout.furnish(view.room, view.tier)
				home_changed.emit()
		NetCodec.Kind.PROFILE:
			var view := NetCodec.read_profile_view(data)
			if not view.is_empty():
				profile = view
				profile_changed.emit()
		NetCodec.Kind.SKY:
			var message := NetCodec.read_sky(data)
			if not message.is_empty() and climate:
				climate.day = message[1]
				climate.days = message[2]
				climate.hold(message[3])
				_climate_tick = message[0]
		NetCodec.Kind.NOTES:
			for message in NetCodec.read_notes(data):
				if message.note == WorldPlayer.Note.WORK_STANDS and message.amount < layout.works.size():
					# Ortak yapı istemcinin tahmininde de engeldir.
					layout.raise_work(message.amount)
				told.emit(message)


func _take_chart(message: NetMessages.ChartView) -> void:
	for i in range(0, message.changes.size(), 2):
		chart.cells[message.changes[i]] = message.changes[i + 1]
	chart.xp = message.xp
	chart.stages = message.stages
	chart_view = message
	chart_changed.emit()


func _accept(message: NetMessages.Snapshot) -> void:
	for numbered in message.events:
		if numbered.number > _last_event:
			_last_event = numbered.number
			_waiting_events.append(numbered)
	if message.tick <= _history.newest_tick():
		return
	_history.record(message.tick, message.others)
	_others = message.others.map(func(s: FighterState) -> int: return s.id)
	_others.append_array(message.held)
	_latest = message
	veins = message.veins
	climate.advance(message.tick - _climate_tick)
	_climate_tick = message.tick
	tents.clear()
	for tent in message.tents:
		tents[tent.id] = tent
	engines.accept(message.engines)
	rigs.accept(message.rigs)
	_seen_shots = message.shots
	_shots_tick = message.tick
	fields.clear()
	for field in message.fields:
		fields[field.id] = field
	objects.clear()
	for object in message.objects:
		objects[object.id] = object
	var offset := float(message.tick - _ticks)
	if not _has_clock:
		_has_clock = true
		_clock_offset = offset
		view_tick = message.tick - _interpolation_min
	var difference := offset - _clock_offset
	_clock_offset += difference * 0.05
	_clock_spread = lerpf(_clock_spread, absf(difference), 0.05)


## Sunucunun bildiği duruma döner ve yanıtlanmamış girdileri yeniden oynatır.
func _reconcile(message: NetMessages.Snapshot, now: float) -> void:
	while not _pending.is_empty() and _pending[0].command.number <= message.last_command:
		var answered: Pending = _pending.pop_front()
		if answered.command.number == message.last_command:
			var measured := now - answered.sent_at
			response_time = measured if response_time == 0.0 else lerpf(response_time, measured, 0.1)
	var def := FighterDef.for_gear(_balance, message.own.kind, message.own.gear)
	if def == null:
		return
	world.defs[id] = def
	if not world.fighters.has(id):
		world.add_fighter(id, def, message.own.position, message.own.yaw)
		world.fighters[id].apply_array(message.own.to_array())
		return
	var s := world.fighters[id]
	var before := s.position
	s.apply_array(message.own.to_array())
	for pending in _pending:
		world.predict(id, pending.command.input, pending.others)
	correction += before - s.position
	if correction.length() > _correction_snap:
		correction = Vector3.ZERO


## Rakiplerin gösterildiği an, sunucunun gerisinde sabit bir payla akar. Bağlantı dalgalıysa pay büyür.
func _move_view() -> void:
	var delay := clampf(_interpolation_min + _clock_spread * 2.5, _interpolation_min, _interpolation_max)
	var goal := _ticks + _clock_offset - delay
	var error := goal - view_tick
	if absf(error) > 30.0:
		view_tick = goal
	else:
		view_tick += 1.0 + clampf(error * 0.05, -0.2, 0.2)


## Mermi yolu bellidir: iki kayıt arası hesapla doldurulur.
func _move_shots() -> void:
	shots.clear()
	var ahead := clampf(view_tick - _shots_tick, -12.0, 12.0) * CombatRules.DT
	for seen in _seen_shots:
		var shot := Projectile.new()
		shot.id = seen.id
		shot.source = seen.source
		shot.ability = seen.ability
		shot.engine = seen.engine
		shot.item = seen.item
		shot.gravity = seen.gravity
		shot.velocity = seen.velocity + Vector3.DOWN * seen.gravity * ahead
		shot.position = seen.position + (seen.velocity + shot.velocity) * 0.5 * ahead
		shots[shot.id] = shot


func _show_others() -> Array[FighterState]:
	var others: Array[FighterState] = []
	for other in shown.keys():
		if other != id and not _others.has(other):
			shown.erase(other)
			world.defs.erase(other)
	for other in _others:
		var s := _history.sample(other, view_tick, 6.0)
		var def := FighterDef.for_gear(_balance, s.kind, s.gear) if s else null
		if def:
			world.defs[other] = def
			shown[other] = s
			others.append(s)
	return others


## Kendi vuruşunun sonucu gelir gelmez, gerisi rakibin gösterildiği anda oynatılır.
func _due_events() -> Array[CombatEvent]:
	var due: Array[CombatEvent] = []
	var later: Array[NetMessages.NumberedEvent] = []
	for numbered in _waiting_events:
		var is_mine := numbered.event.source == id
		if is_mine and PREDICTED.has(numbered.event.type) \
				and not (numbered.event.type == CombatEvent.Type.DENIED and numbered.event.zone == CombatEvent.Lack.NO_BODY):
			continue
		if is_mine or numbered.tick <= view_tick:
			due.append(numbered.event)
		else:
			later.append(numbered)
	_waiting_events = later
	return due


func _unanswered_commands() -> Array[NetMessages.Command]:
	var commands: Array[NetMessages.Command] = []
	for i in range(maxi(0, _pending.size() - NetCodec.MAX_COMMANDS), _pending.size()):
		commands.append(_pending[i].command)
	return commands


func _on_linked(_peer: int) -> void:
	_is_linked = true


func _on_unlinked(_peer: int) -> void:
	if phase != Phase.CLOSED:
		phase = Phase.CLOSED
		disconnected.emit()
