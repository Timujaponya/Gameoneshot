class_name MatchServer
extends RefCounted
## Yetkili sunucu: girdileri toplar, savaşı ilerletir, durumu yayınlar. Sahne ve düğüm bilmez.
## İsabet, hasar ve ölüm yalnızca burada kararlaştırılır.

## Bir oyuncudan adım başına işlenen en çok paket; fazlası atılır.
const PACKETS_PER_TICK := 12
const EVENT_KEEP_TICKS := 90
const RENEW_EVERY_S := 10.0

class Session:
	var fighter_id := 0
	## Bu bağlantıya haritanın tamamı gönderilmeye başladı mı; sıradaki parçalar.
	var has_chart := false
	var chart_parts: PackedInt32Array = []
	var had_party := false
	## Son bildirilen lonca arkadaşları.
	var mates: Dictionary[int, Vector2] = {}
	## Bu bağlantıya gönderilen yapılar -> sürümü; işaret, sahibinin gözünden mi gönderildiği.
	var buildings: Dictionary[int, int] = {}
	## Gördüğü savaşçılar -> gönderilmeye devam ettiği son adım (Sightlines).
	var seen: Dictionary[int, int] = {}
	## Bağlı değilse 0.
	var peer := 0
	var account := ""
	## Bu bağlantının girdiği anahtar.
	var token: PackedByteArray
	var commands := CommandQueue.new()
	var last_event := 0
	var linger_ticks := 0
	## Yenilenen ama istemcinin henüz sakladığını bildirmediği anahtar.
	var fresh_token: PackedByteArray
	var is_securing := false
	## Kodunu bundan önce bir daha yenileyemez, saniye.
	var renew_after := 0.0
	var packets := 0
	## Son paketin geldiği an, saniye.
	var heard_at := 0.0


var game: GameWorld
## Kısayol: game.combat.
var world: CombatWorld
var tick_events: Array[CombatEvent] = []
var accounts: Accounts
## Boş değilse yalnızca bunu bilen bağlanır.
var password := ""

var _transport: NetTransport
var _save: WorldStore
var _catalog: ItemCatalog
var _save_ticks := 0
var _takeover_s := 0.0
var _now := 0.0
var _map: RegionLayouts.Map
var _zone := 0
var _sessions: Array[Session] = []
## Karakterini yaratmakta olan bağlantı -> başladığı an.
var _newcomers: Dictionary[int, float] = {}
## Henüz kendini tanıtmamış ya da geri çevrilmiş bağlantı -> o an. Beklerse kesilir.
var _strangers: Dictionary[int, float] = {}
## Parolası sınanan bağlantı -> denediği ad.
var _checking: Dictionary[int, String] = {}
## Bağlantının HELLO'da verdiği profilin adı (anahtarın özeti).
var _profile_names: Dictionary[int, String] = {}
## Oyunda olmayan bağlantıların bu adımdaki paketleri.
var _loads: Dictionary[int, int] = {}
var _throttle: Throttle
var _same_party := false
var _events: Array[NetMessages.NumberedEvent] = []
var _event_number := 0

## Aynı anda en çok oyuncu.
var max_players := 0
var _snapshot_every := 1
var _repeat_ticks := 0
var _linger_ticks := 0
var _view_range := 0.0
var _object_range := 0.0
var _max_objects := 0
var _camp_range := 0.0
var _max_camps := 0
var _building_range := 0.0
var _create_wait_s := 0.0
var _greet_wait_s := 0.0
var _balance: Node
var _sight: Sightlines
var _site_cells: Dictionary[Vector2i, PackedInt32Array] = {}


## save: okunmuş kayıt dosyası; yoksa dünya sunucuyla birlikte biter. zone: tek bölgeli haritanın B17 bölgesi. same_party: bütün oyuncular tek partide mi.
func _init(transport: NetTransport, balance: Node, map: RegionLayouts.Map, zone: String = "red",
		same_party: bool = false, random_seed: int = 1, save: WorldStore = null) -> void:
	_transport = transport
	_balance = balance
	_create_wait_s = balance.num("character.create_wait_s")
	_greet_wait_s = balance.num("net.greet_wait_s")
	accounts = Accounts.new(balance)
	_throttle = Throttle.new(balance)
	_map = map
	_zone = RiskZones.KEYS.find(zone)
	_same_party = same_party
	max_players = int(balance.num("net.max_players"))
	_snapshot_every = int(balance.num("net.snapshot_every_ticks"))
	_repeat_ticks = CombatRules.to_ticks(balance.num("net.input_repeat_s"))
	_linger_ticks = CombatRules.to_ticks(balance.num("net.linger_s"))
	_view_range = balance.num("net.view_range")
	_object_range = balance.num("net.object_range")
	_max_objects = int(balance.num("net.max_objects"))
	_camp_range = balance.num("camp.seen_range")
	_max_camps = int(balance.num("camp.max_seen"))
	_building_range = balance.num("building.seen_range")
	game = GameWorld.new(balance, RegionLayouts.build(map), zone, random_seed)
	world = game.combat
	_sight = Sightlines.new(game.layout.arena, CombatRules.to_ticks(balance.num("net.sight_keep_s")))
	_save = save
	_catalog = ItemCatalog.shared(balance)
	_save_ticks = CombatRules.to_ticks(balance.num("save.every_s"))
	_takeover_s = balance.num("net.takeover_s")
	if save and save.state == WorldStore.Load.OK:
		WorldSave.apply(game, save.data, balance)
		accounts.apply_data(save.data.get("accounts", {}))
	world.history = CombatHistory.new(CombatRules.to_ticks(balance.num("net.max_rewind_s")))
	transport.peer_joined.connect(_on_peer_joined)
	transport.peer_left.connect(_on_peer_left)


## Bir 60 Hz sunucu adımı. now: saniye.
func tick(now: float) -> void:
	_now = now
	for session in _sessions:
		session.packets = 0
	_loads.clear()
	accounts.poll()
	for packet in _transport.poll(now):
		_receive(packet)

	var inputs: Dictionary[int, CombatInput] = {}
	var seen: Dictionary[int, float] = {}
	for session in _sessions:
		var command := session.commands.take() if session.peer != 0 else null
		if command == null or session.commands.starved_ticks > _repeat_ticks:
			inputs[session.fighter_id] = PassiveDefence.think(world.fighters[session.fighter_id])
		else:
			inputs[session.fighter_id] = command.input
			seen[session.fighter_id] = command.seen_tick
	tick_events = game.step(inputs, seen)
	for event in tick_events:
		_log(event)
	_remove_lingering()
	_drop_idle()
	if world.tick % _snapshot_every == 0:
		_broadcast()
	if world.tick % _save_ticks == 0 and _save:
		if not _save.finish():
			push_warning("Dünya kaydedilemedi: %s" % _save.path)
		_save.begin(_saved_world())


## Dünyayı hemen kaydeder: yeni karakter ve hesap değişikliği, haberi istemciye gitmeden diske iner.
## Yazılamazsa false; oyun sürer, eski kayıt durur.
func store() -> bool:
	if _save == null:
		return true
	var is_stored := _save.write(_saved_world())
	if not is_stored:
		push_warning("Dünya kaydedilemedi: %s" % _save.path)
	return is_stored


func _saved_world() -> Dictionary:
	# Profil dünyayla birlikte yazılır; ayrılmış oyuncununki de.
	game.profiles.publish(game)
	var data := WorldSave.write(game)
	data.accounts = accounts.to_data()
	return data


## Adımın yanıtlarını, taşıyıcı biriktiriyorsa hemen yola çıkarır.
func flush() -> void:
	_transport.flush()


func player_count() -> int:
	return _sessions.filter(func(s: Session) -> bool: return s.peer != 0).size()


func close() -> void:
	accounts.close()
	store()
	_transport.close()


func _receive(packet: NetTransport.Packet) -> void:
	var session := _session_of(packet.peer)
	if session:
		session.heard_at = _now
	else:
		_loads[packet.peer] = _loads.get(packet.peer, 0) + 1
		if _loads[packet.peer] > PACKETS_PER_TICK:
			return
	match NetCodec.kind_of(packet.data):
		NetCodec.Kind.HELLO:
			if session == null and not _checking.has(packet.peer):
				_greet(packet.peer, NetCodec.read_hello(packet.data))
		NetCodec.Kind.LOGIN:
			if session == null and _newcomers.has(packet.peer) and not _checking.has(packet.peer):
				var given := NetCodec.read_login(packet.data)
				if not given.is_empty():
					_log_in(packet.peer, given[0], given[1])
		NetCodec.Kind.SECURE:
			if session == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var wish := NetCodec.read_secure(packet.data)
			if not wish.is_empty():
				_secure(session, wish[0], wish[1], wish[2])
		NetCodec.Kind.CREATE:
			if session == null and _newcomers.has(packet.peer) and not _checking.has(packet.peer):
				var asked := NetCodec.read_create(packet.data)
				if not asked.is_empty():
					_create(packet.peer, asked[0], asked[1])
		NetCodec.Kind.INPUT:
			if session == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var batch := NetCodec.read_input_batch(packet.data)
			if batch:
				session.last_event = clampi(batch.last_event, session.last_event, _event_number)
				session.commands.add(batch.commands)
		NetCodec.Kind.ACTION:
			if session == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var request := NetCodec.read_action(packet.data)
			if request and _is_current(session.fighter_id, request):
				game.act(session.fighter_id, request.op, request.bag_index, request.item_id, request.amount, request.target,
						request.text)
		NetCodec.Kind.ADMIN:
			if session == null or game.admin == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var order := NetCodec.read_admin(packet.data)
			if not order.is_empty():
				var answer := game.admin.act(game, session.fighter_id, order[0], order[1], order[2], order[3])
				_transport.send(session.peer, NetCodec.admin_view(game.admin.view(game, session.fighter_id, answer)), true)


## Eşya isteğinde o sıradaki eşya hâlâ istemcinin gördüğü karedeyse; aynı türden başka bir eşya satılmasın.
func _is_current(id: int, request: NetMessages.Action) -> bool:
	if request.item_id == GameWorld.ANY_ITEM:
		return true
	var item := game.players[id].inventory.in_bag(request.bag_index)
	return item != null and NetCodec.cell_code(item) == request.cell


## Hesabın kalıcı numarası (WorldPlayer.number); yeni oyuncuya boş bir numara. Yaratık numaralarına taşmadan yer
## kalmadıysa 0.
func _id_for(account: String) -> int:
	var known := game.number_of(account)
	if known != 0:
		return known
	var taken: Dictionary[int, bool] = {}
	for player: WorldPlayer in game.players.values() + game.away.values():
		taken[player.number] = true
	for id in range(1, Creatures.FIRST_ID):
		if not taken.has(id):
			return id
	return 0


func _greet(peer: int, hello: Array) -> void:
	if hello.is_empty() or hello[0] != NetCodec.VERSION:
		_refuse(peer, NetMessages.Reject.VERSION)
		return
	if password:
		var address := _transport.address_of(peer)
		if _throttle.wait_s("sunucu " + address, _now) > 0.0 or not _is_same(hello[2], password):
			_throttle.fail("sunucu " + address, _now)
			_refuse(peer, NetMessages.Reject.PASSWORD)
			return
	_profile_names[peer] = Accounts.digest_of(hello[3])
	var account := accounts.account_of(hello[1])
	_admit(peer, account, hello[1], null)
	if accounts.is_revoked(hello[1]):
		_transport.send(peer, NetCodec.login_refused(NetMessages.LoginProblem.REVOKED), true)


## Sürenin uzunluğu parolanın ne kadarının doğru olduğunu ele vermesin.
static func _is_same(given: String, wanted: String) -> bool:
	return Accounts.digest_of(given.to_utf8_buffer()) == Accounts.digest_of(wanted.to_utf8_buffer())


## Geri çevrilen bağlantı kendisi kapatmazsa kısa süre sonra kesilir.
func _refuse(peer: int, reason: NetMessages.Reject) -> void:
	_newcomers.erase(peer)
	_strangers[peer] = _now
	_transport.send(peer, NetCodec.reject(reason), true)


## Karakterinin adı ve parolasıyla dönen oyuncu (V-41). Ad mı parola mı yanlış, söylenmez.
func _log_in(peer: int, name: String, given: String) -> void:
	var keys: Array[String] = ["ad " + CharacterSheet.alike(name), "ağ " + _transport.address_of(peer)]
	var wait := maxf(_throttle.wait_s(keys[0], _now), _throttle.wait_s(keys[1], _now))
	if wait > 0.0:
		_transport.send(peer, NetCodec.login_refused(NetMessages.LoginProblem.WAIT, wait), true)
		return
	var owner := Census.named(game, name)
	var account := owner.account if owner else ""
	var is_queued := accounts.check_password(account, given, func(is_right: bool) -> void:
		if is_right:
			_throttle.succeed(keys[0])
		else:
			for key in keys:
				_throttle.fail(key, _now)
		if not _checking.erase(peer):
			return
		if is_right:
			_admit(peer, account, PackedByteArray(), null)
		else:
			_transport.send(peer, NetCodec.login_refused(NetMessages.LoginProblem.WRONG), true))
	if is_queued:
		_checking[peer] = name
	else:
		_transport.send(peer, NetCodec.login_refused(NetMessages.LoginProblem.BUSY), true)


## Oyundaki oyuncu parolasını koyar ya da kodunu yeniler. Yenilemede eski kod, istemci yenisini sakladığını bildirene
## dek geçerlidir: bağlantı arada koparsa kimse karakterini yitirmez.
func _secure(session: Session, what: int, given: String, token: PackedByteArray) -> void:
	var peer := session.peer
	match what:
		NetMessages.Secure.PASSWORD:
			if not Accounts.is_good_password(given):
				_transport.send(peer, NetCodec.secured(NetMessages.Secured.BAD_PASSWORD), true)
			elif session.is_securing or not accounts.set_password(session.account, given, func() -> void:
					session.is_securing = false
					store()
					if session.peer != 0:
						_transport.send(session.peer, NetCodec.secured(NetMessages.Secured.PASSWORD_SET), true)):
				_transport.send(peer, NetCodec.secured(NetMessages.Secured.BUSY), true)
			else:
				session.is_securing = true
		NetMessages.Secure.RENEW:
			if session.fresh_token.is_empty():
				# Her yenileme diske yazar; arka arkaya istenip sunucu yorulmasın.
				if _now < session.renew_after:
					_transport.send(peer, NetCodec.secured(NetMessages.Secured.BUSY), true)
					return
				session.renew_after = _now + RENEW_EVERY_S
				session.fresh_token = accounts.issue_key(session.account)
				store()
			_transport.send(peer, NetCodec.secured(NetMessages.Secured.NEW_KEY, session.fresh_token), true)
		NetMessages.Secure.CONFIRM:
			if not session.fresh_token.is_empty() and token == session.fresh_token and accounts.keep_only(session.account, token):
				session.token = token
				session.fresh_token = PackedByteArray()
				store()
				_transport.send(peer, NetCodec.secured(NetMessages.Secured.RENEWED), true)


## Kural sunucudadır: ad başkasınınsa ya da görünüş geçersizse istemci yeniden seçer.
func _create(peer: int, token: PackedByteArray, sheet: CharacterSheet) -> void:
	var account := accounts.account_of(token)
	if account.is_empty():
		_transport.send(peer, NetCodec.login_refused(NetMessages.LoginProblem.REVOKED), true)
		return
	if not Census.has_character(game, account):
		var problem := Census.refusal(game, account, sheet, _balance)
		if problem != CharacterSheet.Refusal.NONE:
			_transport.send(peer, NetCodec.newcomer(problem), true)
			return
	# Kozmetik yaratımda seçilmez; yalnızca kazanılınca sunucu takar (V-120).
	sheet.worn = CharacterSheet.bare()
	_admit(peer, account, token, sheet)


## Oyuncuyu dünyaya alır. sheet yalnızca karakteri olmayan hesapta kullanılır: karakter bir kez yaratılır (B8).
## token boşsa hesaba yeni bir anahtar verilir (parolayla giriş).
func _admit(peer: int, account: String, token: PackedByteArray, sheet: CharacterSheet) -> void:
	_strangers.erase(peer)
	var session := _session_with_account(account)
	if session and session.peer != 0 and _now - session.heard_at < _takeover_s:
		_refuse(peer, NetMessages.Reject.IN_USE)
		return
	if session:
		# Kopan oyuncu karakterine döner; eski bağlantı hâlâ açık görünüyorsa kapatılır.
		var old := session.peer
		session.peer = peer
		session.commands = CommandQueue.new()
		if old != 0:
			_transport.drop(old)
	elif _sessions.size() >= max_players or _id_for(account) == 0:
		_refuse(peer, NetMessages.Reject.FULL)
		return
	elif sheet == null and not Census.has_character(game, account):
		if not _newcomers.has(peer):
			_newcomers[peer] = _now
		_transport.send(peer, NetCodec.newcomer(CharacterSheet.Refusal.NONE), true)
		return
	else:
		session = Session.new()
		session.peer = peer
		# Tanınan anahtar önceki karakterini geri alır. Tanınmayan da kabul edilir: istemci aynı adresteki başka bir
		# dünyaya girince eski dünyadaki karakterinin anahtarını yitirmesin.
		session.account = account
		session.fighter_id = _id_for(account)
		_sessions.append(session)
		game.add_player(session.fighter_id, account)
		if game.players[session.fighter_id].sheet == null:
			game.players[session.fighter_id].sheet = sheet
			_introduce(game.players[session.fighter_id], peer)
			# Karakter bir kez yaratılır; sunucu hemen sonra çökse de ad sahibinde kalsın.
			store()
		if _same_party:
			game.parties.join_everyone(game, session.fighter_id)
	_newcomers.erase(peer)
	if token.is_empty():
		token = accounts.issue_key(account)
		store()
	session.token = token
	session.fresh_token = PackedByteArray()
	session.has_chart = false
	session.buildings.clear()
	session.last_event = _event_number
	session.heard_at = _now
	var player := game.players[session.fighter_id]
	# İlk bağlanan profil kalır: parolayla başka bilgisayardan giren de aynı profili sürdürür.
	if player.profile.is_empty():
		player.profile = _profile_names.get(peer, "")
	game.profiles.forget(player.profile)
	player.is_changed = true
	player.is_growth_changed = true
	player.is_ink_changed = true
	player.is_trade_changed = game.economy.trade_of(session.fighter_id) != null
	player.open_station = -1
	player.open_tent = 0
	player.open_worker = 0
	player.open_piece = null
	game.world_events.tell_works(player)

	var welcome := NetMessages.Welcome.new()
	welcome.id = session.fighter_id
	welcome.tick = world.tick
	welcome.last_event = _event_number
	welcome.map = _map
	welcome.zone = _zone
	welcome.day = game.climate.day
	welcome.days = game.climate.days
	welcome.weather_seed = game.climate.weather_seed
	welcome.held_weather = game.climate.held
	welcome.token = session.token
	_transport.send(peer, NetCodec.welcome(welcome), true)
	var known := Census.everyone(game).filter(func(one: WorldPlayer) -> bool: return one.sheet != null)
	for i in range(0, known.size(), NetCodec.MAX_PEOPLE):
		_transport.send(peer, NetCodec.people(known.slice(i, i + NetCodec.MAX_PEOPLE)), true)


## Yeni karakteri, oynayan herkese tanıtır; kendisi herkesi karşılamayla birlikte öğrenir.
func _introduce(player: WorldPlayer, peer: int) -> void:
	for session in _sessions:
		if session.peer != 0 and session.peer != peer:
			_transport.send(session.peer, NetCodec.people([player]), true)


func _drop_idle() -> void:
	for peer: int in _newcomers.keys():
		if _now - _newcomers[peer] > _create_wait_s:
			_refuse(peer, NetMessages.Reject.SLOW)
	for peer: int in _strangers.keys():
		if _now - _strangers[peer] > _greet_wait_s:
			_strangers.erase(peer)
			_transport.drop(peer)


func _on_peer_joined(peer: int) -> void:
	_strangers[peer] = _now


func _on_peer_left(peer: int) -> void:
	_profile_names.erase(peer)
	_newcomers.erase(peer)
	_strangers.erase(peer)
	_checking.erase(peer)
	var session := _session_of(peer)
	if session:
		session.peer = 0
		# Savaşta güvenli çıkış yoktur; savaş dışında karakter hemen ayrılır (B9).
		var s := world.fighters[session.fighter_id]
		session.linger_ticks = _linger_ticks if s.in_combat() or s.is_down() else 0


func _remove_lingering() -> void:
	for session: Session in _sessions.duplicate():
		if session.peer != 0:
			continue
		session.linger_ticks -= 1
		if session.linger_ticks <= 0:
			game.remove_player(session.fighter_id)
			_sessions.erase(session)


func _log(event: CombatEvent) -> void:
	_event_number += 1
	var numbered := NetMessages.NumberedEvent.new()
	numbered.number = _event_number
	numbered.tick = world.tick
	numbered.event = event
	_events.append(numbered)
	while _events[0].tick < world.tick - EVENT_KEEP_TICKS:
		_events.pop_front()


func _broadcast() -> void:
	var written: Dictionary[RefCounted, PackedByteArray] = {}
	if game.admin:
		_send_admin()
	# Herkesin kapalı yeri bir kez bulunur; her bakan için yeniden aranmaz.
	var inside: Dictionary[int, Enclosure] = {}
	for id in world.fighters:
		inside[id] = game.layout.arena.enclosure_at(world.fighters[id].position)
	for session in _sessions:
		if session.peer == 0:
			continue
		var message := NetMessages.Snapshot.new()
		message.tick = world.tick
		message.last_command = session.commands.last_number
		message.own = world.fighters[session.fighter_id]
		var here := message.own.position
		for id in world.fighters:
			var there := world.fighters[id].position
			if id != session.fighter_id and there.distance_to(here) < _view_range \
					and _sight.keeps_seeing(session.seen, id, here, there, inside[session.fighter_id], inside[id], world.tick):
				message.others.append(world.fighters[id])
		# Numaralar ardışıktır: istemcinin bildiklerine hiç bakılmaz.
		for i in range(maxi(0, session.last_event + 1 - _events[0].number) if not _events.is_empty() else 0, _events.size()):
			var numbered := _events[i]
			# Reddedilen tuş rakibin staminasını ele verir; yalnızca sahibine gider.
			var is_private := numbered.event.type == CombatEvent.Type.DENIED \
					and numbered.event.source != session.fighter_id
			var is_near := numbered.event.position.distance_to(here) < _view_range
			if not is_private and is_near and _is_witnessed(session, numbered.event, here):
				message.events.append(numbered)
		message.objects = _near_objects(here)
		for site in _sites_near(here):
			if game.nodes.active.has(site) and game.nodes.active[site].is_open_to(session.fighter_id) \
					and game.layout.sites[site].position.distance_to(here) < _object_range and _sight.is_open(here, game.layout.sites[site].position):
				message.veins[site] = game.nodes.active[site]
		message.tents = _near_tents(here)
		for engine: SiegeEngine in game.engines.all.values():
			if message.engines.size() < 16 and engine.position.distance_to(here) < _camp_range:
				message.engines.append(engine)
				message.owned_engines.append(game.engines.is_owner(game, engine, session.fighter_id))
		for rig: Rigs.Rig in game.rigs.all.values():
			if message.rigs.size() < 24 and rig.position.distance_to(here) < _object_range and _sight.is_open(here, rig.position):
				message.rigs.append(rig)
		for shot: Projectile in world.projectiles.values():
			if message.shots.size() < NetCodec.MAX_SHOTS and shot.position.distance_to(here) < _view_range \
					and (shot.source == session.fighter_id or _sight.is_open(here, shot.position - Vector3.UP * Sightlines.EYE)):
				message.shots.append(shot)
		for field: Field in world.fields.values():
			if message.fields.size() < NetCodec.MAX_FIELDS and field.position.distance_to(here) < _object_range and _sight.is_open(here, field.position) \
					and game.danger.is_field_seen(game, session.fighter_id, field):
				message.fields.append(field)
		_transport.send(session.peer, NetCodec.snapshot(message, written), false)
		_send_buildings(session, here)
		_send_news(session)
		if world.tick % Tracks.SEND_EVERY == 0:
			_send_tracks(session)
			_send_party(session)
			_send_mates(session)


## Kapalı yerin içindeki olay dışarıdan duyulmaz; oyuncunun kendi yaptığı ve kendine yapılan hep gider.
func _is_witnessed(session: Session, event: CombatEvent, here: Vector3) -> bool:
	return event.source == session.fighter_id or event.target == session.fighter_id \
			or session.seen.get(event.target, -1) >= world.tick or _sight.is_open(here, event.position)


## Test dünyasında: panelden değişen gökyüzü herkese, panelin durumu saniyede bir yetkililere gider.
func _send_admin() -> void:
	var is_due := world.tick % CombatRules.TICK_RATE < _snapshot_every
	for session in _sessions:
		if session.peer == 0:
			continue
		if game.admin.is_sky_changed:
			_transport.send(session.peer, NetCodec.sky(game.climate, world.tick), true)
		if game.admin.charted.erase(session.fighter_id):
			session.has_chart = false
		if is_due and game.admin.is_trusted(game, session.fighter_id):
			_transport.send(session.peer, NetCodec.admin_view(game.admin.view(game, session.fighter_id)), true)
	game.admin.is_sky_changed = false


## Grup bitince bir kez boş liste gider; o paket kaybolsa da istemci grubu olmadığını durumundan bilir.
func _send_party(session: Session) -> void:
	var party := game.parties.of(session.fighter_id)
	if party or session.had_party:
		var members: PackedInt32Array = party.members if party else PackedInt32Array()
		_transport.send(session.peer, NetCodec.party(members, game.players[session.fighter_id].companions, world.tick), false)
	session.had_party = party != null


## Yalnızca değişince gider; onun için kaybolmaz.
func _send_mates(session: Session) -> void:
	var near := game.society.hall.mates_near(game, session.fighter_id)
	if near != session.mates:
		session.mates = near
		_transport.send(session.peer, NetCodec.mates(near), true)


## Sık yenilendiği için kayıp paket yinelenmez.
func _send_tracks(session: Session) -> void:
	var player := game.players[session.fighter_id]
	var had := not player.prints.is_empty()
	player.prints = game.tracks.seen_by(game, session.fighter_id)
	if had or not player.prints.is_empty():
		_transport.send(session.peer, NetCodec.tracks(player.prints, world.tick, world.fighters[session.fighter_id].position, player.followed_trail,
				func(one: Tracks.Print) -> bool: return game.tracks.is_trick_seen(game, session.fighter_id, one)), false)


## Yakındaki değişmiş yapılar. Uzaklaşan oyuncunun bildiği eski hâli durur, dönünce yenilenir.
func _send_buildings(session: Session, at: Vector3) -> void:
	var mine := game.buildings.guild_id(game, session.fighter_id)
	for building: Building in game.buildings.all.values():
		if building.origin.distance_to(at) > _building_range:
			continue
		var is_mine := mine != 0 and building.guild == mine
		var version := building.revision * 2 + int(is_mine)
		if session.buildings.get(building.id, -1) != version:
			session.buildings[building.id] = version
			_transport.send(session.peer, NetCodec.building(building, is_mine), true)
	for id: int in session.buildings.keys():
		if not game.buildings.all.has(id):
			session.buildings.erase(id)
			var gone := Building.new()
			gone.id = id
			_transport.send(session.peer, NetCodec.building(gone, false), true)


## Yalnızca sahibini ilgilendirenler, değiştikçe. Sıra önemlidir: takas ve iş yeri çantadaki sıralara bakar.
func _send_news(session: Session) -> void:
	var player := game.players[session.fighter_id]
	if player.is_changed:
		player.is_changed = false
		_transport.send(session.peer, NetCodec.belongings(player), true)
		# Sigorta ücretleri kuşanılana bağlıdır.
		player.is_stall_changed = player.is_stall_changed or player.open_station >= 0 or player.open_worker != 0
	if not session.has_chart or player.is_chart_changed or not player.chart.news.is_empty():
		if not session.has_chart:
			session.has_chart = true
			session.chart_parts = NetCodec.chart_parts(player.chart.cells)
			player.chart.news.clear()
		player.is_chart_changed = false
		_transport.send(session.peer, NetCodec.chart(player, game.maps), true)
	if not session.chart_parts.is_empty():
		# Yayın başına bir parça: giriş, oyunun geri kalanını bekletmez.
		_transport.send(session.peer, NetCodec.chart_part(player.chart.cells, session.chart_parts[0]), true)
		session.chart_parts.remove_at(0)
	if player.is_ink_changed:
		player.is_ink_changed = false
		_transport.send(session.peer, NetCodec.ink(player.ink), true)
	if player.reading:
		_transport.send(session.peer, NetCodec.sheet(player.reading, game.layout), true)
		player.reading = null
	if player.is_growth_changed:
		player.is_growth_changed = false
		_transport.send(session.peer, NetCodec.growth(player, RecipeBook.shared(_balance)), true)
	if player.is_profile_changed:
		player.is_profile_changed = false
		_transport.send(session.peer, NetCodec.profile_view(game.profiles.view(game, player)), true)
	if player.is_sheet_changed:
		player.is_sheet_changed = false
		for one in _sessions:
			if one.peer != 0:
				_transport.send(one.peer, NetCodec.people([player]), true)
	if player.is_stall_changed:
		player.is_stall_changed = false
		_transport.send(session.peer, NetCodec.stall(player, game, _catalog), true)
	if player.is_trade_changed:
		player.is_trade_changed = false
		var trade := game.economy.trade_of(session.fighter_id)
		_transport.send(session.peer, NetCodec.trade(trade, session.fighter_id, player.inventory), true)
	if not player.messages.is_empty():
		_transport.send(session.peer, NetCodec.notes(player.messages), true)
		player.messages.clear()


## Yatakların yeri değişmez: büyük haritada her oyuncu için hepsi değil, çevresindeki dokuz karedekiler bakılır.
func _sites_near(at: Vector3) -> PackedInt32Array:
	if _site_cells.is_empty():
		for i in game.layout.sites.size():
			var of := _site_cell(game.layout.sites[i].position)
			if not _site_cells.has(of):
				_site_cells[of] = PackedInt32Array()
			_site_cells[of].append(i)
	var near := PackedInt32Array()
	var middle := _site_cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			near.append_array(_site_cells.get(middle + Vector2i(x, z), PackedInt32Array()))
	return near


func _site_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / _object_range), floori(at.z / _object_range))


func _near_objects(at: Vector3) -> Array[WorldObject]:
	var near: Array[WorldObject] = []
	for object: WorldObject in game.objects.all.values():
		if object.position.distance_to(at) < _object_range and _sight.is_open(at, object.position):
			near.append(object)
	near.sort_custom(func(a: WorldObject, b: WorldObject) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return near.slice(0, _max_objects)


## Yanan ateş ve dumanı uzaktan görünür (B17 Sıcaklık: ateş konumu ele verir).
func _near_tents(at: Vector3) -> Array[Campsites.Tent]:
	var near: Array[Campsites.Tent] = []
	for tent: Campsites.Tent in game.camps.all.values():
		if tent.position.distance_to(at) < (maxf(_object_range, _camp_range * game.climate.sky_at(game.layout, tent.position).sight) if tent.is_burning() else _object_range) \
				and _sight.is_open(at, tent.position):
			near.append(tent)
	near.sort_custom(func(a: Campsites.Tent, b: Campsites.Tent) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return near.slice(0, _max_camps)


func _session_of(peer: int) -> Session:
	for session in _sessions:
		if session.peer == peer:
			return session
	return null


func _session_with_account(account: String) -> Session:
	for session in _sessions:
		if account and session.account == account:
			return session
	return null
