extends SceneTree
## Tek süreçte çok sayıda hafif oyuncu (tools/crowd_try.sh): gerçek şifreli bağlantıyla girer, yürür ve vurur, ama gördüğünü
## tahmin etmez. Sunucunun kaç oyuncuyu zamanında taşıdığını ölçer.
##   godot --headless --path . -s res://tests/crowd.gd -- --port=24560 --count=16 --seconds=30 --seed=1

const TICK := 1.0 / CombatRules.TICK_RATE
## Bundan uzun sessizlik oyunda takılma olarak görünür.
const GAP_S := 0.15
## Durumların kaçta biri çözülür.
const READ_EVERY := 3

class Player:
	var transport: PinnedTransport
	var token := Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
	var is_linked := false
	var is_in := false
	var falls := 0
	var number := 1
	var last_event := 0
	var tick := 0.0
	var heard_at := 0.0
	var hello_at := 0.0
	var called_at := 0.0
	var snapshots := 0
	var gaps := 0
	var bytes := 0


var _players: Array[Player] = []
var _options: Dictionary[String, int] = {"port": 24560, "count": 16, "seconds": 30, "seed": 1}
var _dice := RandomNumberGenerator.new()
var _balance: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		_options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1).to_int()
	_dice.seed = _options.seed
	_play()


func _play() -> void:
	await process_frame
	_balance = root.get_node("Balance")
	var began := _now()
	while _now() - began < _options.seconds:
		await physics_frame
		# Herkes aynı anda değil, saniyede on kişi girer.
		if _players.size() < mini(_options.count, int((_now() - began) * 10.0) + 1):
			_players.append(Player.new())
		for player in _players:
			_step(player)
	var inside := _players.filter(func(p: Player) -> bool: return p.is_in)
	var sum := func(field: String) -> int: return inside.reduce(func(total: int, p: Player) -> int: return total + p.get(field), 0)
	print("KALABALIK içeride=%d/%d durum=%d boşluk=%d kopma=%d gelen=%d KB" % [inside.size(), _options.count, sum.call("snapshots"),
			sum.call("gaps"), _players.reduce(func(total: int, p: Player) -> int: return total + p.falls, 0), sum.call("bytes") / 1024])
	for player in _players:
		player.transport.close()
	quit(0 if inside.size() == _options.count else 1)


func _step(player: Player) -> void:
	var now := _now()
	if player.transport and not player.is_linked and now - player.called_at > _balance.num("net.timeout_s"):
		# Oyunun istemcisi de yanıtsız kalan bağlantıyı baştan kurar.
		player.transport.close()
		player.transport = null
	if player.transport == null:
		player.called_at = now
		player.transport = PinnedTransport.join("127.0.0.1", _options.port, _balance.num("net.timeout_s"), ServerPin.new())
		player.transport.peer_joined.connect(func(_peer: int) -> void:
			player.is_linked = true
			player.hello_at = 0.0)
		player.transport.peer_left.connect(func(_peer: int) -> void:
			player.falls += 1
			player.is_linked = false
			player.is_in = false
			player.transport = null)
	if player.transport == null:
		return
	for packet in player.transport.poll(now):
		_hear(player, packet.data, now)
	if player.transport == null or not player.is_linked:
		return
	if not player.is_in:
		if now - player.hello_at > 1.0:
			player.hello_at = now
			player.transport.send(NetTransport.SERVER, NetCodec.hello(player.token), true)
		return
	player.tick += 1.0
	var command := NetMessages.Command.new()
	command.number = player.number
	command.seen_tick = player.tick - 6.0
	command.input.move = Vector2.from_angle(player.number * 0.02 + _players.find(player))
	command.input.aim_yaw = player.number * 0.02
	command.input.buttons = CombatInput.Press.LIGHT if player.number % 50 == 0 else 0
	player.number += 1
	player.transport.send(NetTransport.SERVER, NetCodec.input_batch(player.last_event, [command]), false)


func _hear(player: Player, data: PackedByteArray, now: float) -> void:
	player.bytes += data.size()
	match NetCodec.kind_of(data):
		NetCodec.Kind.NEWCOMER:
			var sheet := CharacterSheet.random(_balance, _dice)
			sheet.name = "K%s" % char(97 + _options.seed % 26)
			for i in 6:
				sheet.name += char(97 + _dice.randi() % 26)
			player.transport.send(NetTransport.SERVER, NetCodec.create(player.token, sheet), true)
		NetCodec.Kind.WELCOME:
			var welcome := NetCodec.read_welcome(data)
			player.is_in = true
			player.tick = welcome.tick
			player.last_event = welcome.last_event
			player.heard_at = now
		NetCodec.Kind.SNAPSHOT:
			player.snapshots += 1
			if now - player.heard_at > GAP_S:
				player.gaps += 1
			player.heard_at = now
			# Aldığı olayları bildirmeyen istemciye sunucu hepsini yineler. Her durumu çözmek bu süreci tıkardı.
			if player.snapshots % READ_EVERY == 0:
				var message := NetCodec.read_snapshot(data, ItemCatalog.shared(_balance), AbilityBook.shared(_balance))
				if message:
					player.tick = message.tick
					for one in message.events:
						player.last_event = maxi(player.last_event, one.number)


func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0
