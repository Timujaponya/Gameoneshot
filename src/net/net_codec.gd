class_name NetCodec
extends RefCounted
## İletileri baytlara ve geri çevirir. Bozuk ya da eksik pakette null döner, hata yazmaz:
## ağdan gelen hiçbir şeye güvenilmez. İstemcinin sayıları tamsayı gelir; NaN veya sonsuz olamaz.

enum Kind { HELLO, INPUT, WELCOME, REJECT, SNAPSHOT, ACTION, BELONGINGS }
enum As { U8, U16, S16, U32, FLOAT, VECTOR2, VECTOR3, IDS, GEAR, WOUNDS }

const VERSION := 3
const TOKEN_SIZE := 16
const MAX_COMMANDS := 20
const MAX_EVENTS := 24
const COMMAND_SIZE := 12
const SEEN_SCALE := 16.0
## Oyuncunun basabileceği tuşlar; Press.SPECIAL yaratıklara özeldir.
const ALL_BUTTONS := 127 | CombatInput.Press.INTERACT | CombatInput.Press.FINISH

## FighterState.FIELDS'in her biri için biçim. Kendi karakteri için hepsi gider.
const OWN: Dictionary[StringName, As] = {
	&"id": As.U16, &"position": As.VECTOR3, &"velocity": As.VECTOR3, &"yaw": As.FLOAT,
	&"health": As.FLOAT, &"stamina": As.FLOAT, &"poise_taken": As.FLOAT,
	&"action": As.U8, &"action_tick": As.U16, &"action_length": As.U16, &"attack_index": As.S16, &"hit_ids": As.IDS,
	&"dodge_direction": As.VECTOR2, &"dodge_chain": As.U8, &"dodge_chain_ticks": As.U16,
	&"exhausted": As.U8, &"sprinting": As.U8, &"grounded": As.U8,
	&"pushed_ticks": As.U16, &"regen_delay": As.U16, &"combat_ticks": As.U16, &"poise_decay_delay": As.U16,
	&"stagger_grace": As.U16, &"held_buttons": As.U16, &"buffered_button": As.U16, &"buffered_ticks": As.U16,
	&"kind": As.U8, &"gear": As.GEAR, &"blood_ticks": As.U16, &"wounds": As.WOUNDS, &"fatigue_ticks": As.U16,
	&"channel_tick": As.U16, &"channel_length": As.U16,
}
## Rakip hakkında yalnızca görülebilen şeyler gider; staminası ve poise'ı gizlidir (B19: hedef çubuğu yok).
const OTHERS: Array[StringName] = [
	&"id", &"position", &"velocity", &"yaw", &"health", &"action", &"action_tick", &"action_length",
	&"attack_index", &"dodge_direction", &"sprinting", &"grounded",
	&"kind", &"gear", &"blood_ticks",
]
const BOOLEANS: Array[StringName] = [&"exhausted", &"sprinting", &"grounded"]


## Okuma sınırını aşınca hata yazmak yerine bozuk işaretler.
class Reader:
	var buffer := StreamPeerBuffer.new()
	var broken := false

	func _init(data: PackedByteArray) -> void:
		buffer.data_array = data

	func has(size: int) -> bool:
		if broken or buffer.get_size() - buffer.get_position() < size:
			broken = true
		return not broken

	func u8() -> int:
		return buffer.get_u8() if has(1) else 0

	func u16() -> int:
		return buffer.get_u16() if has(2) else 0

	func s16() -> int:
		return buffer.get_16() if has(2) else 0

	func u32() -> int:
		return buffer.get_u32() if has(4) else 0

	func real() -> float:
		var value := buffer.get_float() if has(4) else 0.0
		if not is_finite(value):
			broken = true
			return 0.0
		return value

	func vector3() -> Vector3:
		return Vector3(real(), real(), real())

	func is_done() -> bool:
		return not broken and buffer.get_position() == buffer.get_size()


static func kind_of(data: PackedByteArray) -> int:
	return data[0] if not data.is_empty() else -1


static func is_reliable(data: PackedByteArray) -> bool:
	return kind_of(data) != Kind.INPUT and kind_of(data) != Kind.SNAPSHOT


static func hello(token: PackedByteArray) -> PackedByteArray:
	var out := _start(Kind.HELLO)
	out.put_u16(VERSION)
	out.put_data(token)
	return out.data_array


## [sürüm, anahtar]; anahtar yeni oyuncuda boştur.
static func read_hello(data: PackedByteArray) -> Array:
	if data.size() != 3 and data.size() != 3 + TOKEN_SIZE:
		return []
	return [data.decode_u16(1), data.slice(3)]


static func reject(reason: NetMessages.Reject) -> PackedByteArray:
	return PackedByteArray([Kind.REJECT, reason])


static func welcome(message: NetMessages.Welcome) -> PackedByteArray:
	var out := _start(Kind.WELCOME)
	out.put_u16(message.id)
	out.put_u32(message.tick)
	out.put_u32(message.last_event)
	out.put_u16(message.party)
	out.put_u8(message.map)
	out.put_u8(message.zone)
	out.put_float(message.friendly_fire)
	out.put_data(message.token)
	return out.data_array


static func read_welcome(data: PackedByteArray) -> NetMessages.Welcome:
	var reader := _reader(data)
	var message := NetMessages.Welcome.new()
	message.id = reader.u16()
	message.tick = reader.u32()
	message.last_event = reader.u32()
	message.party = reader.u16()
	message.map = reader.u8() as RegionLayouts.Map
	message.zone = reader.u8()
	message.friendly_fire = reader.real()
	message.token = data.slice(reader.buffer.get_position())
	return message if not reader.broken and message.token.size() == TOKEN_SIZE else null


## Girdinin ağdan geçince alacağı değer. İstemci tahmini de bunu kullanır ki sunucuyla aynı sayıyı görsün.
static func quantized(input: CombatInput) -> CombatInput:
	var result := CombatInput.new()
	var move := input.move.limit_length(1.0)
	result.move = Vector2(roundi(move.x * 32767.0), roundi(move.y * 32767.0)) / 32767.0
	result.aim_yaw = _angle(_angle_code(input.aim_yaw))
	result.buttons = input.buttons & ALL_BUTTONS
	return result


## Yanıtlanmamış son girdiler tek pakette yinelenir; tek tük kayıp girdiyi düşürmez.
static func input_batch(last_event: int, commands: Array[NetMessages.Command]) -> PackedByteArray:
	var out := _start(Kind.INPUT)
	var first := maxi(0, commands.size() - MAX_COMMANDS)
	out.put_u32(last_event)
	out.put_u32(commands[first].number)
	for i in range(first, commands.size()):
		var command := commands[i]
		var move := command.input.move.limit_length(1.0)
		out.put_16(roundi(move.x * 32767.0))
		out.put_16(roundi(move.y * 32767.0))
		out.put_u16(_angle_code(command.input.aim_yaw))
		out.put_u16(command.input.buttons & ALL_BUTTONS)
		out.put_u32(maxi(0, int(command.seen_tick * SEEN_SCALE)))
	return out.data_array


static func read_input_batch(data: PackedByteArray) -> NetMessages.InputBatch:
	var body := data.size() - 9
	if body < COMMAND_SIZE or body % COMMAND_SIZE != 0 or body > COMMAND_SIZE * MAX_COMMANDS:
		return null
	var reader := _reader(data)
	var batch := NetMessages.InputBatch.new()
	batch.last_event = reader.u32()
	var number := reader.u32()
	for i in body / COMMAND_SIZE:
		var command := NetMessages.Command.new()
		command.number = number + i
		command.input.move = Vector2(reader.s16(), reader.s16()) / 32767.0
		command.input.aim_yaw = _angle(reader.u16())
		command.input.buttons = reader.u16() & ALL_BUTTONS
		command.seen_tick = reader.u32() / SEEN_SCALE
		batch.commands.append(command)
	return batch


static func snapshot(message: NetMessages.Snapshot) -> PackedByteArray:
	var out := _start(Kind.SNAPSHOT)
	out.put_u32(message.tick)
	out.put_u32(message.last_command)
	_put_state(out, message.own, OWN.keys())
	out.put_u8(message.others.size())
	for other in message.others:
		_put_state(out, other, OTHERS)
	var count := mini(message.events.size(), MAX_EVENTS)
	out.put_u8(count)
	for i in count:
		_put_event(out, message.events[i])
	out.put_u8(message.objects.size())
	for object in message.objects:
		_put_object(out, object)
	return out.data_array


static func action(message: NetMessages.Action) -> PackedByteArray:
	return PackedByteArray([Kind.ACTION, message.op, message.bag_index, message.item_id])


static func read_action(data: PackedByteArray) -> NetMessages.Action:
	if data.size() != 4 or data[1] >= GameWorld.Op.size():
		return null
	var message := NetMessages.Action.new()
	message.op = data[1] as GameWorld.Op
	message.bag_index = data[2]
	message.item_id = data[3]
	return message


static func belongings(inventory: Inventory, bound: int) -> PackedByteArray:
	var out := _start(Kind.BELONGINGS)
	out.put_u8(bound)
	for item in inventory.worn:
		_put_item(out, item)
	out.put_u8(inventory.bag.size())
	for item in inventory.bag:
		_put_item(out, item)
	return out.data_array


static func read_belongings(data: PackedByteArray, catalog: ItemCatalog) -> NetMessages.Belongings:
	var reader := _reader(data)
	var message := NetMessages.Belongings.new()
	message.bound = reader.u8()
	for slot in Inventory.SLOTS:
		message.worn.append(_read_item(reader, catalog))
	for i in reader.u8():
		var item := _read_item(reader, catalog)
		if item == null:
			return null
		message.bag.append(item)
	return message if reader.is_done() else null


static func read_snapshot(data: PackedByteArray, catalog: ItemCatalog) -> NetMessages.Snapshot:
	var reader := _reader(data)
	var message := NetMessages.Snapshot.new()
	message.tick = reader.u32()
	message.last_command = reader.u32()
	message.own = _read_state(reader, OWN.keys())
	for i in reader.u8():
		message.others.append(_read_state(reader, OTHERS))
	for i in reader.u8():
		message.events.append(_read_event(reader))
	for i in reader.u8():
		message.objects.append(_read_object(reader, catalog))
	return message if reader.is_done() else null


static func _start(kind: Kind) -> StreamPeerBuffer:
	var out := StreamPeerBuffer.new()
	out.put_u8(kind)
	return out


static func _reader(data: PackedByteArray) -> Reader:
	var reader := Reader.new(data)
	reader.u8()
	return reader


static func _angle_code(angle: float) -> int:
	return roundi(fposmod(angle, TAU) / TAU * 65536.0) % 65536


static func _angle(code: int) -> float:
	return wrapf(code / 65536.0 * TAU, -PI, PI)


static func _put_state(out: StreamPeerBuffer, s: FighterState, fields: Array) -> void:
	for field: StringName in fields:
		var value: Variant = s.get(field)
		match OWN[field]:
			As.U8:
				out.put_u8(int(value))
			As.U16:
				out.put_u16(clampi(value, 0, 65535))
			As.S16:
				out.put_16(value)
			As.U32:
				out.put_u32(value)
			As.FLOAT:
				out.put_float(value)
			As.VECTOR2:
				out.put_float(value.x)
				out.put_float(value.y)
			As.VECTOR3:
				_put_vector3(out, value)
			As.IDS:
				out.put_u8(value.size())
				for id: int in value:
					out.put_u16(id)
			As.GEAR:
				for id: int in value:
					out.put_u8(id)
			As.WOUNDS:
				for wound: float in value:
					out.put_u8(roundi(clampf(wound, 0.0, 1.0) * 255.0))


static func _read_state(reader: Reader, fields: Array) -> FighterState:
	var s := FighterState.new()
	for field: StringName in fields:
		match OWN[field]:
			As.U8:
				var value := reader.u8()
				s.set(field, value != 0 if BOOLEANS.has(field) else value)
			As.U16:
				s.set(field, reader.u16())
			As.S16:
				s.set(field, reader.s16())
			As.U32:
				s.set(field, reader.u32())
			As.FLOAT:
				s.set(field, reader.real())
			As.VECTOR2:
				s.set(field, Vector2(reader.real(), reader.real()))
			As.VECTOR3:
				s.set(field, reader.vector3())
			As.IDS:
				var ids: PackedInt32Array = []
				for i in reader.u8():
					ids.append(reader.u16())
				s.set(field, ids)
			As.GEAR:
				for slot in s.gear.size():
					s.gear[slot] = reader.u8()
			As.WOUNDS:
				for zone in s.wounds.size():
					s.wounds[zone] = reader.u8() / 255.0
	return s


static func _put_event(out: StreamPeerBuffer, numbered: NetMessages.NumberedEvent) -> void:
	var event := numbered.event
	out.put_u32(numbered.number)
	out.put_u32(numbered.tick)
	out.put_u8(event.type)
	out.put_16(event.source)
	out.put_16(event.target)
	_put_vector3(out, event.position)
	out.put_float(event.damage)
	out.put_16(event.zone)
	out.put_16(event.band)
	out.put_u8(event.item)
	out.put_u8(int(event.critical))
	out.put_float(event.power)


static func _read_event(reader: Reader) -> NetMessages.NumberedEvent:
	var numbered := NetMessages.NumberedEvent.new()
	numbered.number = reader.u32()
	numbered.tick = reader.u32()
	var event := CombatEvent.new()
	event.type = reader.u8() as CombatEvent.Type
	event.source = reader.s16()
	event.target = reader.s16()
	event.position = reader.vector3()
	event.damage = reader.real()
	event.zone = reader.s16()
	event.band = reader.s16()
	event.item = reader.u8()
	event.critical = reader.u8() != 0
	event.power = reader.real()
	numbered.event = event
	return numbered


static func _put_item(out: StreamPeerBuffer, item: Item) -> void:
	out.put_u8(item.def.id if item else 0)
	out.put_u8(roundi(item.durability * 255.0) if item else 0)


static func _read_item(reader: Reader, catalog: ItemCatalog) -> Item:
	var def := catalog.by_id(reader.u8())
	var durability := reader.u8() / 255.0
	return Item.create(def, durability) if def else null


## Cesedin içindekilerden yalnızca sıradaki eşya ve sayı gider.
static func _put_object(out: StreamPeerBuffer, object: WorldObject) -> void:
	out.put_u16(object.id)
	out.put_u8(object.kind)
	out.put_u16(object.owner_id)
	_put_vector3(out, object.position)
	out.put_float(object.yaw)
	out.put_u8(mini(object.items.size(), 255))
	_put_item(out, object.items[0] if not object.items.is_empty() else null)


static func _read_object(reader: Reader, catalog: ItemCatalog) -> WorldObject:
	var object := WorldObject.new()
	object.id = reader.u16()
	object.kind = reader.u8() as WorldObject.Kind
	object.owner_id = reader.u16()
	object.position = reader.vector3()
	object.yaw = reader.real()
	var count := reader.u8()
	var item := _read_item(reader, catalog)
	if item:
		for i in count:
			object.items.append(item)
	return object


static func _put_vector3(out: StreamPeerBuffer, v: Vector3) -> void:
	out.put_float(v.x)
	out.put_float(v.y)
	out.put_float(v.z)
