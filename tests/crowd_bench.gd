extends Node
## Dünya sürecinin tek başına yükü: gerçek MatchServer, bellek içi oyuncular, soket ve şifreleme yok. Kapasite burada
## makinenin öteki işlerinden etkilenmeden ölçülür; gerçek hattı tools/crowd_try.sh dener.
##   godot --headless --path . res://tests/crowd_bench.tscn -- --count=64 --spread=0 --ticks=600
## door=1: herkes bir evin kapısında, içeride ve dışarıda; kimin kimi gördüğü en çok orada hesaplanır.
## İki sürüm aynı "özet"i basıyorsa giden her bayt aynıdır: hızlandırma oyunu değiştirmemiştir.
## spread: oyuncuların kaç ayrı yerde toplandığı; 0 herkes aynı yerde.

class Wire:
	extends NetTransport
	var waiting: Array[Packet] = []
	var bytes := 0
	var biggest := 0
	var sent := 0
	var digest := 0

	func poll(_now: float) -> Array[Packet]:
		var packets := waiting
		waiting = []
		return packets

	func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
		sent += 1
		digest = hash([digest, peer, data, reliable])
		bytes += data.size()
		if not reliable:
			biggest = maxi(biggest, data.size())


var _options: Dictionary[String, int] = {"count": 64, "spread": 0, "ticks": 600, "atlas": 0, "door": 0}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1).to_int()
	_measure.call_deferred()


func _measure() -> void:
	var balance: Node = Balance
	var wire := Wire.new()
	var server := MatchServer.new(wire, balance, RegionLayouts.Map.ATLAS if _options.atlas else RegionLayouts.Map.WORLD, "yellow")
	server.max_players = _options.count
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var now := 0.0
	for i in _options.count:
		var token := PackedByteArray()
		token.resize(NetCodec.TOKEN_SIZE)
		token.encode_u32(0, i + 1)
		wire.peer_joined.emit(i + 1)
		wire.waiting.append(NetTransport.Packet.new(i + 1, NetCodec.hello(token)))
		var sheet := CharacterSheet.random(balance, dice)
		sheet.name = "K" + char(97 + i / 26) + char(97 + i % 26)
		wire.waiting.append(NetTransport.Packet.new(i + 1, NetCodec.create(token, sheet)))
	server.tick(now)
	# Yerler haritanın iş yerlerinden seçilir: arazide, zeminde ve erişilebilir.
	var ids := server.game.players.keys()
	for i in ids.size():
		if _options.spread > 0:
			var points := server.game.layout.bind_points
			var spot := i % _options.spread
			var around := points[spot % points.size()].spawns[0].origin + Vector3(40.0 * (spot / points.size()), 0, 0).rotated(Vector3.UP, spot)
			around += Vector3(dice.randf_range(-8, 8), 0, dice.randf_range(-8, 8))
			around.y = server.game.layout.arena.ground_height(Vector3(around.x, 100, around.z))
			server.world.reset_fighter(ids[i], around, 0.0)
	if _options.door:
		var arena := server.game.layout.arena
		var door := arena.enclosures.filter(func(e: Enclosure) -> bool: return not e.is_cave() and e.level < 50.0)[0].doors[0] as Enclosure.Door
		for id in ids:
			var spot := door.position + Vector3(dice.randf_range(-7, 7), 0.2, dice.randf_range(-7, 7))
			server.world.reset_fighter(id, arena.push_out(spot, 0.4, 1.8), 0.0)
	var took: PackedFloat32Array = []
	var quiet: PackedFloat32Array = []
	var hits := 0
	wire.bytes = 0
	wire.biggest = 0
	for t in _options.ticks + 120:
		now += CombatRules.DT
		for i in _options.count:
			var command := NetMessages.Command.new()
			command.number = t + 1
			command.seen_tick = server.world.tick - 6.0
			command.input.move = Vector2.from_angle(t * 0.02 + i)
			command.input.aim_yaw = t * 0.02 + i
			command.input.buttons = CombatInput.Press.LIGHT if (t + i * 7) % 50 == 0 else 0
			wire.waiting.append(NetTransport.Packet.new(i + 1, NetCodec.input_batch(server._event_number, [command])))
		var began := Time.get_ticks_usec()
		server.tick(now)
		if t >= 120:
			(took if server.world.tick % server._snapshot_every == 0 else quiet).append((Time.get_ticks_usec() - began) / 1000.0)
			hits += server.tick_events.filter(func(e: CombatEvent) -> bool: return e.type == CombatEvent.Type.HIT).size()
	var all := took + quiet
	for list: PackedFloat32Array in [took, quiet, all]:
		list.sort()
	took.sort(); quiet.sort(); all.sort()
	print("oyuncu=%d yer=%d savaşçı=%d vuruş=%d | adım ortanca=%.1f %%99=%.1f | yayınlı=%.1f yayınsız=%.1f ms | kişi başı %.0f KB/sn, en büyük %d bayt" % [
			_options.count, _options.spread, server.world.fighters.size(), hits, all[all.size() / 2], all[all.size() * 99 / 100],
			took[took.size() / 2], quiet[quiet.size() / 2],
			wire.bytes / 1024.0 / ((_options.ticks + 120) * CombatRules.DT) / _options.count, wire.biggest])
	var began := Time.get_ticks_usec()
	var world := server._saved_world()
	var written := Time.get_ticks_usec()
	var size := JSON.stringify(world).length()
	print("giden baytların özeti=%x" % wire.digest)
	print("kaydın hazırlanması=%.1f ms, metne dökülmesi=%.1f ms, %d KB" % [(written - began) / 1000.0, (Time.get_ticks_usec() - written) / 1000.0, size / 1024])
	get_tree().quit()
