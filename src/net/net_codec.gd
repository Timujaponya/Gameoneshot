class_name NetCodec
extends RefCounted
## İletileri baytlara ve geri çevirir. Bozuk ya da eksik pakette null döner, hata yazmaz:
## ağdan gelen hiçbir şeye güvenilmez. İstemcinin sayıları tamsayı gelir; NaN veya sonsuz olamaz.

enum Kind { HELLO, INPUT, WELCOME, REJECT, SNAPSHOT, ACTION, BELONGINGS, STALL, TRADE, NOTES, CHART, GROWTH, BUILDING, NEWCOMER, CREATE, PEOPLE, INK, SHEET, TRACKS, PARTY, LOGIN, LOGIN_REFUSED, SECURE, SECURED, WHO, GO, MATES, ADMIN, ADMIN_VIEW, SKY, CHART_PART, PROFILE, STORY, HOME }
enum As { U8, U16, S16, U32, FLOAT, VECTOR2, VECTOR3, IDS, GEAR, WOUNDS, TIMERS, EDGES }

const VERSION := 51
const TOKEN_SIZE := 16
const MAX_COMMANDS := 20
const MAX_EVENTS := 48
const MAX_LISTINGS := 200
const COMMAND_SIZE := 14
const MAX_SHOTS := 60
const MAX_FIELDS := 40
## Bir haber paketinde en çok bu kadar harita karesi; girişte giden parçanın kare sayısı.
const MAX_CELLS := 200
const CHART_PART := 4096
const MAX_TEXT_BYTES := 512
## Bir ad en çok bu kadar bayt; harf sayısını CharacterSheet sınırlar.
const MAX_NAME_BYTES := 64
const MAX_PEOPLE := 200
## İçeriği Society.view_at'tan JSON olarak gelen iş yerleri.
const WRITTEN: Array[String] = ["board", "guard", "registry", "guide", "garden", "rift", "descent", "stable", "grandmaster", "forge", "bench", "cauldron", "echo", "memory"]
const SEEN_SCALE := 16.0
## Oyuncunun basabileceği tuşlar; Press.SPECIAL yaratıklara özeldir.
const ALL_BUTTONS := 127 | CombatInput.Press.INTERACT | CombatInput.Press.FINISH | CombatInput.Press.RITUAL \
		| CombatInput.Press.SKILL_1 | CombatInput.Press.SKILL_2 | CombatInput.Press.SKILL_3 | CombatInput.Press.SKILL_4 \
		| CombatInput.Press.SKILL_5 | CombatInput.Press.SWAP | CombatInput.Press.FOCUS \
		| CombatInput.Press.KICK | CombatInput.Press.GRAPPLE | CombatInput.Press.THROW | CombatInput.Press.SEIZE

## FighterState.FIELDS'in her biri için biçim. Kendi karakteri için hepsi gider.
const OWN: Dictionary[StringName, As] = {
	&"id": As.U16, &"position": As.VECTOR3, &"velocity": As.VECTOR3, &"yaw": As.FLOAT,
	&"health": As.FLOAT, &"stamina": As.FLOAT, &"poise_taken": As.FLOAT,
	&"action": As.U8, &"action_tick": As.U16, &"action_length": As.U16, &"attack_index": As.S16, &"hit_ids": As.IDS,
	&"dodge_direction": As.VECTOR2, &"dodge_chain": As.U8, &"dodge_chain_ticks": As.U16,
	&"exhausted": As.U8, &"sprinting": As.U8, &"grounded": As.U8,
	&"pushed_ticks": As.U16, &"regen_delay": As.U16, &"combat_ticks": As.U16, &"poise_decay_delay": As.U16,
	&"stagger_grace": As.U16, &"held_buttons": As.U32, &"buffered_button": As.U32, &"buffered_ticks": As.U16,
	&"kind": As.U8, &"gear": As.GEAR, &"blood_ticks": As.U16, &"wounds": As.WOUNDS, &"fatigue_ticks": As.U16,
	&"channel_tick": As.U16, &"channel_length": As.U16, &"load": As.FLOAT, &"drinking": As.U8, &"line": As.U8, &"chill": As.FLOAT, &"heat": As.FLOAT,
	&"party": As.S16, &"master": As.U16, &"essence": As.FLOAT, &"essence_delay": As.U16, &"focusing": As.U8,
	&"cast_id": As.U8, &"cast_hold": As.U16, &"cast_held": As.U16, &"cooldowns": As.TIMERS, &"effects": As.TIMERS,
	&"control_step": As.U8, &"control_ticks": As.U16, &"path": As.U8, &"mastery": As.U8, &"edges": As.EDGES,
	&"ammo": As.U8, &"ammo_left": As.U16, &"mark": As.U8, &"crew": As.U16,
	&"grip": As.U16, &"struggle": As.FLOAT, &"grip_wait": As.U16, &"brawl": As.U8, &"loaded": As.U8, &"spare_loaded": As.U8, &"gait": As.U8, &"footing": As.FLOAT, &"mount": As.U8,
	&"tow": As.U16, &"haul": As.U16,
}
## Rakip hakkında yalnızca görülebilen şeyler gider; staminası ve poise'ı gizlidir (B19: hedef çubuğu yok).
const OTHERS: Array[StringName] = [
	&"id", &"position", &"velocity", &"yaw", &"health", &"action", &"action_tick", &"action_length",
	&"attack_index", &"dodge_direction", &"sprinting", &"grounded",
	&"kind", &"gear", &"blood_ticks", &"drinking", &"line",
	&"party", &"master", &"focusing", &"cast_id", &"effects", &"mark", &"crew", &"mount",
]
const BOOLEANS: Array[StringName] = [&"exhausted", &"sprinting", &"grounded", &"focusing"]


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

	func s8() -> int:
		return buffer.get_8() if has(1) else 0

	func s16() -> int:
		return buffer.get_16() if has(2) else 0

	func s32() -> int:
		return buffer.get_32() if has(4) else 0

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
	return not kind_of(data) in [Kind.INPUT, Kind.SNAPSHOT, Kind.TRACKS, Kind.PARTY]


## password: sunucunun parolası; parolasız sunucuda önemsizdir.
## profile: kurulumun bu kişiye özel gizli anahtarı (Identity.profile_key); boş olabilir.
static func hello(token: PackedByteArray, password: String = "", profile: PackedByteArray = []) -> PackedByteArray:
	var out := _start(Kind.HELLO)
	out.put_u16(VERSION)
	_put_token(out, token)
	_put_short(out, password)
	_put_token(out, profile)
	return out.data_array


## [sürüm, anahtar, sunucu parolası, profil anahtarı]; anahtar yeni oyuncuda boştur. Başka sürümün gerisi okunmaz, bozuk pakette boş.
static func read_hello(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var version := reader.u16()
	if reader.broken:
		return []
	if version != VERSION:
		return [version, PackedByteArray(), "", PackedByteArray()]
	var token := _read_token(reader)
	var password := _read_short(reader)
	var profile := _read_token(reader)
	return [version, token, password, profile] if reader.is_done() else []


## Karakterinin adı ve hesabının parolasıyla giriş.
static func login(name: String, password: String) -> PackedByteArray:
	var out := _start(Kind.LOGIN)
	_put_short(out, name)
	_put_short(out, password)
	return out.data_array


## [ad, parola]; bozuksa boş.
static func read_login(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var name := _read_short(reader)
	var password := _read_short(reader)
	return [name, password] if reader.is_done() else []


static func login_refused(problem: NetMessages.LoginProblem, wait_s: float = 0.0) -> PackedByteArray:
	var out := _start(Kind.LOGIN_REFUSED)
	out.put_u8(problem)
	out.put_u16(mini(ceili(wait_s), 65535))
	return out.data_array


## [LoginProblem, beklenecek saniye]; bozuksa boş.
static func read_login_refused(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var problem := reader.u8()
	var wait := reader.u16()
	return [problem, wait] if reader.is_done() else []


static func secure(what: NetMessages.Secure, password: String = "", token: PackedByteArray = []) -> PackedByteArray:
	var out := _start(Kind.SECURE)
	out.put_u8(what)
	_put_short(out, password)
	_put_token(out, token)
	return out.data_array


## [Secure, parola, anahtar]; bozuksa boş.
static func read_secure(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var what := reader.u8()
	var password := _read_short(reader)
	var token := _read_token(reader)
	return [what, password, token] if reader.is_done() else []


static func secured(what: NetMessages.Secured, token: PackedByteArray = []) -> PackedByteArray:
	var out := _start(Kind.SECURED)
	out.put_u8(what)
	_put_token(out, token)
	return out.data_array


## [Secured, anahtar]; bozuksa boş.
static func read_secured(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var what := reader.u8()
	var token := _read_token(reader)
	return [what, token] if reader.is_done() else []


## Boş ya da TOKEN_SIZE baytlık anahtar.
static func _put_token(out: StreamPeerBuffer, token: PackedByteArray) -> void:
	out.put_u8(token.size())
	out.put_data(token)


static func _read_token(reader: Reader) -> PackedByteArray:
	var size := reader.u8()
	if not size in [0, TOKEN_SIZE] or not reader.has(size):
		reader.broken = true
		return PackedByteArray()
	return reader.buffer.get_data(size)[1] if size > 0 else PackedByteArray()


## En çok 255 baytlık yazı.
static func _put_short(out: StreamPeerBuffer, text: String) -> void:
	var written := text.to_utf8_buffer()
	if written.size() > 255:
		written.clear()
	out.put_u8(written.size())
	out.put_data(written)


static func _read_short(reader: Reader) -> String:
	var size := reader.u8()
	if size == 0 or not reader.has(size):
		return ""
	var written: PackedByteArray = reader.buffer.get_data(size)[1]
	if not _is_plain(written):
		reader.broken = true
		return ""
	return written.get_string_from_utf8()


## Hesabın bu dünyada karakteri yok: istemci bir tane yaratmalı. problem: son denemenin neden geri çevrildiği.
static func newcomer(problem: CharacterSheet.Refusal) -> PackedByteArray:
	return PackedByteArray([Kind.NEWCOMER, problem])


static func create(token: PackedByteArray, sheet: CharacterSheet) -> PackedByteArray:
	var out := _start(Kind.CREATE)
	out.put_data(token)
	_put_sheet(out, sheet)
	return out.data_array


## [anahtar, CharacterSheet]; bozuksa boş.
static func read_create(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	if not reader.has(TOKEN_SIZE):
		return []
	var token: PackedByteArray = reader.buffer.get_data(TOKEN_SIZE)[1]
	var sheet := _read_sheet(reader)
	return [token, sheet] if reader.is_done() else []


## Oyuncuların numarası, adı ve görünüşü; en çok MAX_PEOPLE kişi.
static func people(players: Array[WorldPlayer]) -> PackedByteArray:
	var out := _start(Kind.PEOPLE)
	out.put_u8(players.size())
	for player in players:
		out.put_u16(player.number)
		_put_sheet(out, player.sheet)
	return out.data_array


## Bozuk pakette boş.
static func read_people(data: PackedByteArray) -> Dictionary[int, CharacterSheet]:
	var reader := _reader(data)
	var found: Dictionary[int, CharacterSheet] = {}
	for i in reader.u8():
		var number := reader.u16()
		found[number] = _read_sheet(reader)
		if reader.broken:
			break
	if not reader.is_done():
		found.clear()
	return found


static func _put_sheet(out: StreamPeerBuffer, sheet: CharacterSheet) -> void:
	out.put_data(sheet.look)
	out.put_data(sheet.worn)
	var written := sheet.name.to_utf8_buffer().slice(0, MAX_NAME_BYTES)
	out.put_u8(written.size())
	out.put_data(written)


static func _read_sheet(reader: Reader) -> CharacterSheet:
	var sheet := CharacterSheet.new()
	for i in sheet.look.size():
		sheet.look[i] = reader.u8()
	for i in sheet.worn.size():
		sheet.worn[i] = reader.u8()
	var size := reader.u8()
	if size > MAX_NAME_BYTES or not reader.has(size):
		reader.broken = true
		return sheet
	if size > 0:
		var written: PackedByteArray = reader.buffer.get_data(size)[1]
		if not _is_plain(written):
			reader.broken = true
			return sheet
		sheet.name = written.get_string_from_utf8()
	return sheet


static func reject(reason: NetMessages.Reject) -> PackedByteArray:
	return PackedByteArray([Kind.REJECT, reason])


static func welcome(message: NetMessages.Welcome) -> PackedByteArray:
	var out := _start(Kind.WELCOME)
	out.put_u16(message.id)
	out.put_u32(message.tick)
	out.put_u32(message.last_event)
	out.put_u8(message.map)
	out.put_u8(message.zone)
	out.put_float(message.day)
	out.put_u32(message.days)
	out.put_u32(message.weather_seed)
	out.put_8(message.held_weather)
	out.put_data(message.token)
	return out.data_array


static func read_welcome(data: PackedByteArray) -> NetMessages.Welcome:
	var reader := _reader(data)
	var message := NetMessages.Welcome.new()
	message.id = reader.u16()
	message.tick = reader.u32()
	message.last_event = reader.u32()
	message.map = reader.u8() as RegionLayouts.Map
	message.zone = reader.u8()
	message.day = reader.real()
	message.days = reader.u32()
	message.weather_seed = reader.u32()
	message.held_weather = reader.s8()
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
		out.put_u32(command.input.buttons & ALL_BUTTONS)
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
		command.input.buttons = reader.u32() & ALL_BUTTONS
		command.seen_tick = reader.u32() / SEEN_SCALE
		batch.commands.append(command)
	return batch


## written: önceden yazılmış parçalar (part). Yayında onları Broadcast yazar.
static func snapshot(message: NetMessages.Snapshot, written: Dictionary[RefCounted, PackedByteArray] = {}) -> PackedByteArray:
	var out := _start(Kind.SNAPSHOT)
	out.put_u32(message.tick)
	out.put_u32(message.last_command)
	_put_own(out, message.own)
	if message.crowd:
		out.put_u16(message.crowd.count)
		out.put_data(message.crowd.states)
		out.put_u16(message.crowd.held_count)
		out.put_data(message.crowd.held)
	else:
		out.put_u16(message.others.size())
		for other in message.others:
			_put_part(out, other, written)
		out.put_u16(message.held.size())
		for id in message.held:
			out.put_u16(id)
	var count := mini(message.events.size(), MAX_EVENTS)
	out.put_u8(count)
	for i in count:
		_put_part(out, message.events[i], written)
	out.put_u8(message.objects.size())
	for object in message.objects:
		_put_part(out, object, written)
	out.put_u8(message.veins.size())
	for site in message.veins:
		out.put_u16(site)
		out.put_u8(message.veins[site].left | int(message.veins[site].is_rich) << 7)
	out.put_u8(message.tents.size())
	for tent in message.tents:
		out.put_u16(tent.id)
		out.put_u16(tent.owner_id)
		_put_vector3(out, tent.position)
		out.put_float(tent.yaw)
		out.put_u8(int(tent.is_burning()) | int(tent.is_abandoned) << 1 | int(tent.is_forced) << 2)
	out.put_u8(message.engines.size())
	for i in message.engines.size():
		var engine := message.engines[i]
		out.put_u16(engine.id)
		out.put_u8(engine.kind | int(engine.is_burning) << 4 | int(engine.is_charred()) << 5)
		out.put_u8(engine.parts | int(engine.ward > 0.0) << 3 | engine.band() << 4 | int(engine.is_sabotaged) << 6 | int(message.owned_engines[i]) << 7)
		_put_vector3(out, engine.position)
		out.put_u16(_angle_code(engine.base_yaw))
		out.put_u16(_angle_code(engine.yaw))
		out.put_u16(_angle_code(engine.pitch))
		out.put_u16(mini(engine.reload_ticks, 65535))
		out.put_u16(engine.crew)
		out.put_u8(engine.stock if message.owned_engines[i] else 0)
	out.put_u8(message.rigs.size())
	for rig in message.rigs:
		out.put_u16(rig.id)
		out.put_u8(rig.kind)
		_put_vector3(out, rig.position)
		out.put_float(rig.yaw)
		out.put_float(rig.length)
	out.put_u8(message.shots.size())
	for shot in message.shots:
		out.put_u16(shot.id)
		out.put_u16(shot.source)
		out.put_u8(shot.ability)
		out.put_u8(shot.engine)
		out.put_u8(shot.item)
		_put_vector3(out, shot.position)
		_put_vector3(out, shot.velocity)
		out.put_float(shot.gravity)
	out.put_u8(message.fields.size())
	for field in message.fields:
		out.put_u16(field.id)
		out.put_u16(field.source)
		out.put_u8(field.ability.id)
		_put_vector3(out, field.position)
		out.put_u16(mini(field.arm_left, 65535))
	return out.data_array


## Sıra SkillBook.all'dur.
static func growth(player: WorldPlayer, recipes: RecipeBook) -> PackedByteArray:
	var out := _start(Kind.GROWTH)
	out.put_float(player.growth.general)
	out.put_float(player.growth.companion)
	out.put_u16(player.steps)
	for i in player.growth.xp.size():
		out.put_float(player.growth.xp[i])
		out.put_u16(player.growth.surpass[i])
		out.put_u8(player.growth.craft[i])
		out.put_u8(player.growth.milestones[i])
	for one in player.growth.loadouts:
		for value: int in [one.path, one.mastery, one.weapon, one.spare]:
			out.put_u8(value)
	out.put_u8(int(player.lore.known.has(Lore.EVERYTHING)))
	for table: Dictionary in [player.lore.known, player.lore.studied]:
		var rows := recipes.all.filter(func(recipe: RecipeBook.Recipe) -> bool: return table.has(recipe.output.key))
		out.put_u8(rows.size())
		for recipe: RecipeBook.Recipe in rows:
			out.put_u8(recipe.id)
			out.put_u8(int(table[recipe.output.key]))
	return out.data_array


## [Growth, FirstSteps bitleri, Lore]; bozuksa boş.
static func read_growth(data: PackedByteArray, book: SkillBook, recipes: RecipeBook) -> Array:
	var reader := _reader(data)
	var message := Growth.new(book)
	message.general = reader.real()
	message.companion = reader.real()
	var steps := reader.u16()
	for i in message.xp.size():
		message.xp[i] = reader.real()
		message.surpass[i] = reader.u16()
		message.craft[i] = reader.u8()
		message.milestones[i] = reader.u8()
	for one in message.loadouts:
		one.path = reader.u8()
		one.mastery = reader.u8()
		one.weapon = reader.u8()
		one.spare = reader.u8()
	var lore := Lore.new()
	if reader.u8():
		lore.known[Lore.EVERYTHING] = true
	for table: Dictionary in [lore.known, lore.studied]:
		for i in reader.u8():
			var recipe := recipes.by_id(reader.u8())
			var amount := reader.u8()
			if recipe == null:
				return []
			table[recipe.output.key] = amount if table == lore.studied else true
	return [message, steps, lore] if reader.is_done() else []


## Test dünyasının paneli (Admin). Yetkiyi sunucu her emirde denetler.
static func admin(order: Admin.Order, amount: int, target: int, text: String) -> PackedByteArray:
	var out := _start(Kind.ADMIN)
	out.put_u8(order)
	# Para eksilebilir.
	out.put_32(amount)
	out.put_u32(maxi(0, target))
	out.put_data(text.to_utf8_buffer().slice(0, MAX_TEXT_BYTES))
	return out.data_array


## [emir, amount, target, text]; bozuksa boş.
static func read_admin(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var message := [reader.u8(), reader.s32(), reader.u32()]
	if reader.broken or message[0] >= Admin.Order.size():
		return []
	var written := data.slice(reader.buffer.get_position())
	if written.size() > MAX_TEXT_BYTES or not _is_plain(written):
		return []
	return message + [written.get_string_from_utf8()]


static func admin_view(view: Dictionary) -> PackedByteArray:
	var out := _start(Kind.ADMIN_VIEW)
	_put_view(out, view)
	return out.data_array


static func read_admin_view(data: PackedByteArray) -> Dictionary:
	var reader := _reader(data)
	var view := _read_view(reader)
	return view if reader.is_done() else {}


## Profiles.view; yalnızca sahibine, istenince gider.
static func profile_view(view: Dictionary) -> PackedByteArray:
	var out := _start(Kind.PROFILE)
	_put_view(out, view)
	return out.data_array


static func read_profile_view(data: PackedByteArray) -> Dictionary:
	var reader := _reader(data)
	var view := _read_view(reader)
	return view if reader.is_done() else {}


## Story.to_data; yalnızca sahibine gider.
static func story(view: Dictionary) -> PackedByteArray:
	var out := _start(Kind.STORY)
	_put_view(out, view)
	return out.data_array


static func read_story(data: PackedByteArray) -> Dictionary:
	var reader := _reader(data)
	var view := _read_view(reader)
	return view if reader.is_done() else {}


## İçine girilen Inner Domain'in odası, basamağı ve sahibi (Domains.view).
static func home(view: Dictionary) -> PackedByteArray:
	var out := _start(Kind.HOME)
	out.put_u16(view.room)
	out.put_u8(view.tier)
	out.put_u16(view.owner)
	out.put_u8(view.path)
	return out.data_array


## Bozuksa ya da öyle bir oda yoksa boş.
static func read_home(data: PackedByteArray, layout: RegionLayout) -> Dictionary:
	var reader := _reader(data)
	var view := {"room": reader.u16(), "tier": reader.u8(), "owner": reader.u16(), "path": reader.u8()}
	return view if reader.is_done() and view.room < layout.rooms.size() and view.tier < HomePlan.TIERS else {}


## Panelden değişen saat, takvim ve hava; olağan akışı istemci kendisi hesaplar.
static func sky(climate: Climate, tick: int) -> PackedByteArray:
	var out := _start(Kind.SKY)
	out.put_u32(tick)
	out.put_float(climate.day)
	out.put_u32(climate.days)
	out.put_8(climate.held)
	return out.data_array


## [adım, günün saati, gün, sabit hava]; bozuksa boş.
static func read_sky(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var message := [reader.u32(), reader.real(), reader.u32(), reader.s8()]
	return message if reader.is_done() and message[1] >= 0.0 and message[1] < 1.0 else []


static func action(message: NetMessages.Action) -> PackedByteArray:
	var out := _start(Kind.ACTION)
	for value: int in [message.op, message.bag_index, message.item_id, message.cell]:
		out.put_u8(value)
	out.put_u32(message.amount)
	out.put_u32(message.target)
	if message.text:
		out.put_data(message.text.to_utf8_buffer().slice(0, MAX_TEXT_BYTES))
	return out.data_array


static func read_action(data: PackedByteArray) -> NetMessages.Action:
	var reader := _reader(data)
	var op := reader.u8()
	var message := NetMessages.Action.new()
	message.bag_index = reader.u8()
	message.item_id = reader.u8()
	message.cell = reader.u8()
	message.amount = reader.u32()
	message.target = reader.u32()
	if reader.broken or op >= GameWorld.Op.size():
		return null
	var written := data.slice(reader.buffer.get_position())
	if written.size() > MAX_TEXT_BYTES or not _is_plain(written):
		return null
	message.text = written.get_string_from_utf8()
	message.op = op as GameWorld.Op
	return message


static func belongings(player: WorldPlayer) -> PackedByteArray:
	var out := _start(Kind.BELONGINGS)
	out.put_u8(player.bound)
	out.put_u32(player.money)
	out.put_u32(player.fund)
	for item in player.inventory.worn:
		_put_item(out, item)
	out.put_u8(player.inventory.bag.size())
	for item in player.inventory.bag:
		_put_item(out, item)
	return out.data_array


static func read_belongings(data: PackedByteArray, catalog: ItemCatalog) -> NetMessages.Belongings:
	var reader := _reader(data)
	var message := NetMessages.Belongings.new()
	message.bound = reader.u8()
	message.money = reader.u32()
	message.fund = reader.u32()
	for slot in Inventory.SLOTS:
		message.worn.append(_read_item(reader, catalog))
	for i in reader.u8():
		var item := _read_item(reader, catalog)
		if item == null:
			return null
		message.bag.append(item)
	return message if reader.is_done() else null


## Açık iş yerinin içeriği. Fiyatlar gitmez: istemci stoktan aynı hesapla bulur (Merchant, Market).
static func stall(player: WorldPlayer, world: GameWorld, catalog: ItemCatalog) -> PackedByteArray:
	var layout := world.layout
	var economy := world.economy
	var tick := world.combat.tick
	var out := _start(Kind.STALL)
	var tent: Campsites.Tent = world.camps.all.get(player.open_tent)
	if tent:
		out.put_u16(NetMessages.Stall.CAMP)
		out.put_u8(int(world.players.get(tent.owner_id) == player) | int(tent.is_abandoned) << 1)
		out.put_u16(ceili(tent.fuel_ticks * CombatRules.DT))
		out.put_u16(clampi(ceili(tent.left_ticks * CombatRules.DT), 0, 65535))
		_put_items(out, tent.chest.bag)
		return out.data_array
	var worker: Workers.Worker = world.workers.all.get(player.open_worker)
	if worker:
		out.put_u16(NetMessages.Stall.WORKER)
		_put_items(out, worker.box.bag)
		_put_view(out, world.workers.view(worker))
		return out.data_array
	var person := world.folk.by_id(player.open_worker)
	if person:
		out.put_u16(NetMessages.Stall.PERSON)
		_put_view(out, world.folk.view(world, world.players.find_key(player), person))
		return out.data_array
	var beast := world.mounts.by_body(player.open_worker)
	if beast:
		out.put_u16(NetMessages.Stall.BAGS)
		_put_items(out, beast.bags.bag)
		_put_view(out, {"kind": beast.kind, "limit": roundi(beast.bags.limit_kg)})
		return out.data_array
	var wagon: SiegeEngine = world.engines.all.get(player.open_worker - Wagons.BED_PLACE)
	if wagon and wagon.bed:
		out.put_u16(NetMessages.Stall.WAGON)
		_put_items(out, wagon.bed.bag)
		_put_view(out, world.wagons.view(world, wagon))
		return out.data_array
	if player.open_piece:
		out.put_u16(NetMessages.Stall.STRUCTURE)
		out.put_u8(player.open_piece.kind)
		if player.open_piece.chest:
			_put_items(out, player.open_piece.chest.bag)
		elif player.open_piece.kind == Piece.Kind.BANNER:
			_put_view(out, world.society.view_at("banner", world, player))
		elif player.open_piece.kind == Piece.Kind.WORKSHOP:
			_put_view(out, world.workers.view_hire(world, player, true))
		return out.data_array
	if player.open_station < 0:
		out.put_u16(NetMessages.Stall.CLOSED)
		return out.data_array
	out.put_u16(player.open_station)
	var kind := layout.stations[player.open_station].kind
	if kind == "merchant":
		var merchant := economy.merchants[player.open_station]
		out.put_u32(merchant.budget)
		out.put_u8(roundi(economy.discount_at(world, player) * 100.0))
		out.put_u8(merchant.goods.size())
		for key in merchant.goods:
			out.put_u8(catalog.by_key(key).id)
			out.put_u16(clampi(merchant.goods[key].stock, 0, 65535))
	elif kind == "terminal":
		var listings := economy.market.listings.slice(-MAX_LISTINGS)
		out.put_u16(listings.size())
		for listing in listings:
			out.put_u32(listing.id)
			_put_item(out, listing.item)
			out.put_u32(listing.price)
			out.put_u8(int(listing.seller == player.account))
		var parcels := player.parcels.slice(0, 255)
		out.put_u8(parcels.size())
		for parcel in parcels:
			_put_item(out, parcel.item)
			out.put_u16(layout.terminal_in(parcel.town))
			out.put_u16(clampi(ceili((parcel.ready_tick - tick) * CombatRules.DT), 0, 65535))
		for item in player.inventory.worn:
			out.put_u32(economy.market.insurance_fee(item) if item else 0)
	elif kind == "vault" or kind == "depot":
		_put_items(out, Economy.chest_of(player, world).bag)
	elif kind == "lease":
		var items: Array[Item] = []
		var chest := Economy.chest_of(player, world)
		if chest:
			items = chest.bag
		_put_items(out, items)
		_put_view(out, world.society.view_at(kind, world, player))
	elif WRITTEN.has(kind):
		_put_view(out, world.society.view_at(kind, world, player))
	elif kind == "gate" or kind == "door":
		var id: int = world.players.find_key(player)
		var people := world.domains.open_to(id, world.players)
		if kind == "door":
			var room := layout.stations[player.open_station].room
			out.put_u8(int(room < world.domains.owners.size() and world.domains.owners[room] == id))
			people = world.domains.people_in(room, world.players)
			people.remove_at(people.find(id))
		out.put_u8(people.size())
		for other in people:
			out.put_u16(other)
	return out.data_array


static func read_stall(data: PackedByteArray, layout: RegionLayout, catalog: ItemCatalog) -> NetMessages.Stall:
	var reader := _reader(data)
	var message := NetMessages.Stall.new()
	message.station = reader.u16()
	if message.station == NetMessages.Stall.CLOSED:
		return message if reader.is_done() else null
	if message.station == NetMessages.Stall.CAMP:
		message.kind = "camp"
		var flags := reader.u8()
		message.is_owner = flags & 1 != 0
		message.is_abandoned = flags & 2 != 0
		message.fuel_seconds = reader.u16()
		message.left_seconds = reader.u16()
		return message if _read_items(reader, catalog, message.chest) and reader.is_done() else null
	if message.station in [NetMessages.Stall.WORKER, NetMessages.Stall.BAGS, NetMessages.Stall.WAGON]:
		message.kind = {NetMessages.Stall.WORKER: "worker", NetMessages.Stall.BAGS: "bags", NetMessages.Stall.WAGON: "wagon"}[message.station]
		if not _read_items(reader, catalog, message.chest):
			return null
		message.view = _read_view(reader)
		return message if reader.is_done() else null
	if message.station == NetMessages.Stall.PERSON:
		message.kind = "person"
		message.view = _read_view(reader)
		return message if reader.is_done() else null
	if message.station == NetMessages.Stall.STRUCTURE:
		var kind := reader.u8()
		if kind >= Piece.KEYS.size():
			return null
		message.kind = Piece.KEYS[kind]
		if kind == Piece.Kind.CHEST and not _read_items(reader, catalog, message.chest):
			return null
		if kind == Piece.Kind.BANNER or kind == Piece.Kind.WORKSHOP:
			message.view = _read_view(reader)
		return message if reader.is_done() else null
	if message.station >= layout.stations.size():
		return null
	message.kind = layout.stations[message.station].kind
	if message.kind == "merchant":
		message.budget = reader.u32()
		message.discount = reader.u8()
		for i in reader.u8():
			var def := catalog.by_id(reader.u8())
			var stock := reader.u16()
			if def == null:
				return null
			message.stock[def.key] = stock
	elif message.kind == "terminal":
		for i in reader.u16():
			var listing := NetMessages.Listing.new()
			listing.id = reader.u32()
			listing.item = _read_item(reader, catalog)
			listing.price = reader.u32()
			listing.is_mine = reader.u8() != 0
			if reader.broken or listing.item == null:
				return null
			message.listings.append(listing)
		for i in reader.u8():
			var item := _read_item(reader, catalog)
			message.parcel_stations.append(reader.u16())
			message.parcel_seconds.append(reader.u16())
			if item == null or message.parcel_stations[-1] >= layout.stations.size():
				return null
			message.parcels.append(item)
		for slot in Inventory.SLOTS:
			message.insurance_fees.append(reader.u32())
	elif message.kind == "vault" or message.kind == "depot":
		if not _read_items(reader, catalog, message.chest):
			return null
	elif message.kind == "lease":
		if not _read_items(reader, catalog, message.chest):
			return null
		message.view = _read_view(reader)
	elif WRITTEN.has(message.kind):
		message.view = _read_view(reader)
	elif message.kind == "gate" or message.kind == "door":
		message.is_owner = message.kind == "door" and reader.u8() != 0
		for i in reader.u8():
			message.people.append(reader.u16())
	return message if reader.is_done() else null


## trade null ise takas kapanmıştır.
static func trade(open: Trade, id: int, inventory: Inventory) -> PackedByteArray:
	var out := _start(Kind.TRADE)
	out.put_u16(open.other_side(id).id if open else 0)
	if open == null:
		return out.data_array
	out.put_u32(open.revision)
	for side: Trade.Stake in [open.side_of(id), open.other_side(id)]:
		out.put_u32(side.money)
		out.put_u8(int(side.is_locked) | int(side.is_confirmed) << 1)
		out.put_u8(side.items.size())
		for item in side.items:
			# Kendi teklifi çantadaki sırasıyla, karşınınki içeriğiyle gider.
			if side.id == id:
				out.put_u8(inventory.bag.find(item))
			else:
				_put_item(out, item)
	return out.data_array


static func read_trade(data: PackedByteArray, catalog: ItemCatalog) -> NetMessages.TradeView:
	var reader := _reader(data)
	var message := NetMessages.TradeView.new()
	message.partner = reader.u16()
	if message.partner == 0:
		return message if reader.is_done() else null
	message.revision = reader.u32()
	message.my_money = reader.u32()
	var flags := reader.u8()
	message.is_locked = flags & 1 != 0
	message.is_confirmed = flags & 2 != 0
	for i in reader.u8():
		message.my_items.append(reader.u8())
	message.their_money = reader.u32()
	flags = reader.u8()
	message.is_their_locked = flags & 1 != 0
	message.is_their_confirmed = flags & 2 != 0
	for i in reader.u8():
		var item := _read_item(reader, catalog)
		if item == null:
			return null
		message.their_items.append(item)
	return message if reader.is_done() else null


static func notes(messages: Array[WorldPlayer.Message]) -> PackedByteArray:
	var out := _start(Kind.NOTES)
	var count := mini(messages.size(), 255)
	out.put_u8(count)
	for i in count:
		out.put_u16(messages[i].note)
		out.put_u8(messages[i].item)
		out.put_u32(maxi(0, messages[i].amount))
		out.put_u8(messages[i].place)
	return out.data_array


static func read_notes(data: PackedByteArray) -> Array[WorldPlayer.Message]:
	var reader := _reader(data)
	var messages: Array[WorldPlayer.Message] = []
	for i in reader.u8():
		var message := WorldPlayer.Message.new()
		var note := reader.u16()
		message.item = reader.u8()
		message.amount = reader.u32()
		message.place = reader.u8()
		if reader.broken or note >= WorldPlayer.Note.size():
			return []
		message.note = note as WorldPlayer.Note
		messages.append(message)
	return messages if reader.is_done() else []


## Kişisel haritada son gönderimden beri değişenler: en çok MAX_CELLS kare, XP ve yerler. Gönderilen kareler news'tan düşer.
static func chart(player: WorldPlayer, maps: Cartography) -> PackedByteArray:
	var out := _start(Kind.CHART)
	var sent := player.chart.news.slice(0, MAX_CELLS)
	player.chart.news = player.chart.news.slice(sent.size())
	out.put_u16(sent.size())
	for cell in sent:
		out.put_u32(cell << 2 | player.chart.cells[cell])
	out.put_u32(player.chart.xp)
	for place in player.chart.stages.size():
		var first: Cartography.First = maps.firsts.get(place)
		var finder := 0 if first == null else (2 if first.accounts.has(player.account) else 1)
		out.put_u8(player.chart.stages[place] | finder << 4)
		if first:
			out.put_u16(mini(first.day, 65535))
	return out.data_array


static func read_chart(data: PackedByteArray, cell_count: int, place_count: int) -> NetMessages.ChartView:
	var reader := _reader(data)
	var message := NetMessages.ChartView.new()
	for i in reader.u16():
		var code := reader.u32()
		if reader.broken or code >> 2 >= cell_count:
			return null
		message.changes.append_array([code >> 2, code & 3])
	message.xp = reader.u32()
	for i in place_count:
		var code := reader.u8()
		message.stages.append(code & 15)
		message.firsts.append(code >> 4)
		message.first_days.append(reader.u16() if code >> 4 else 0)
	return message if reader.is_done() else null


## Girişte harita parça parça gider: tek büyük paket kötü hatta bölünüp ötekileri de geciktirir. İçinde bilinen kare olmayan
## parça gönderilmez.
static func chart_parts(cells: PackedByteArray) -> PackedInt32Array:
	var parts: PackedInt32Array = []
	for part in ceili(float(cells.size()) / CHART_PART):
		var here := cells.slice(part * CHART_PART, (part + 1) * CHART_PART)
		if here.count(Chart.Cell.UNKNOWN) < here.size():
			parts.append(part)
	return parts


static func chart_part(cells: PackedByteArray, part: int) -> PackedByteArray:
	var out := _start(Kind.CHART_PART)
	out.put_u16(part)
	_put_cells(out, cells.slice(part * CHART_PART, (part + 1) * CHART_PART))
	return out.data_array


## [ilk karenin sırası, kareler]; bozuksa boş.
static func read_chart_part(data: PackedByteArray, cell_count: int) -> Array:
	var reader := _reader(data)
	var from := reader.u16() * CHART_PART
	if reader.broken or from >= cell_count:
		return []
	var cells := _read_cells(reader, mini(CHART_PART, cell_count - from))
	return [from, cells] if reader.is_done() else []


## Harita kareleri: art arda aynı olanlar tek baytta, değer | adet << 2. Motorun sıkıştırması bozuk pakette hata yazar.
static func _put_cells(out: StreamPeerBuffer, cells: PackedByteArray) -> void:
	var at := 0
	while at < cells.size():
		var value := cells[at]
		var count := 1
		while count < 63 and at + count < cells.size() and cells[at + count] == value:
			count += 1
		out.put_u8(value | count << 2)
		at += count


static func _read_cells(reader: Reader, size: int) -> PackedByteArray:
	var cells: PackedByteArray = []
	cells.resize(size)
	var at := 0
	while at < size:
		var code := reader.u8()
		var count := code >> 2
		if reader.broken or count == 0 or at + count > size:
			reader.broken = true
			return []
		for i in count:
			cells[at + i] = code & 3
		at += count
	return cells


static func read_snapshot(data: PackedByteArray, catalog: ItemCatalog, book: AbilityBook) -> NetMessages.Snapshot:
	var reader := _reader(data)
	var message := NetMessages.Snapshot.new()
	message.tick = reader.u32()
	message.last_command = reader.u32()
	message.own = _read_state(reader, OWN.keys())
	for i in reader.u16():
		if reader.broken:
			return null
		message.others.append(_read_state(reader, OTHERS))
	for i in reader.u16():
		message.held.append(reader.u16())
	for i in reader.u8():
		message.events.append(_read_event(reader))
	for i in reader.u8():
		message.objects.append(_read_object(reader, catalog))
	for i in reader.u8():
		var site := reader.u16()
		var vein := ResourceNodes.Vein.new()
		var code := reader.u8()
		vein.left = code & 0x7f
		vein.is_rich = code & 0x80 != 0
		message.veins[site] = vein
	for i in reader.u8():
		var tent := Campsites.Tent.new()
		tent.id = reader.u16()
		tent.owner_id = reader.u16()
		tent.position = reader.vector3()
		tent.yaw = reader.real()
		var flags := reader.u8()
		tent.fuel_ticks = flags & 1
		tent.is_abandoned = flags & 2 != 0
		tent.is_forced = flags & 4 != 0
		message.tents.append(tent)
	for i in reader.u8():
		var engine := SiegeEngine.new()
		engine.id = reader.u16()
		var kind := reader.u8()
		if kind & 15 >= SiegeEngine.Kind.size():
			return null
		engine.kind = kind & 15 as SiegeEngine.Kind
		engine.is_burning = kind & 16 != 0
		engine.fuel = float(kind & 32 == 0)
		var code := reader.u8()
		engine.parts = code & 7
		engine.ward = code >> 3 & 1
		engine.durability = [1.0, 0.5, 0.2][mini(code >> 4 & 3, 2)]
		engine.is_sabotaged = code & 64 != 0
		engine.is_mine = code & 128 != 0
		engine.position = reader.vector3()
		engine.base_yaw = _angle(reader.u16())
		engine.yaw = _angle(reader.u16())
		engine.pitch = _angle(reader.u16())
		engine.reload_ticks = reader.u16()
		engine.crew = reader.u16()
		engine.stock = reader.u8()
		message.engines.append(engine)
	for i in reader.u8():
		var rig := Rigs.Rig.new()
		rig.id = reader.u16()
		var kind := reader.u8()
		rig.position = reader.vector3()
		rig.yaw = reader.real()
		rig.length = reader.real()
		if reader.broken or kind >= Rigs.Kind.size() or rig.id == 0:
			return null
		rig.kind = kind as Rigs.Kind
		message.rigs.append(rig)
	for i in reader.u8():
		var shot := Projectile.new()
		shot.id = reader.u16()
		shot.source = reader.u16()
		shot.ability = reader.u8()
		shot.engine = reader.u8()
		shot.item = reader.u8()
		shot.position = reader.vector3()
		shot.velocity = reader.vector3()
		shot.gravity = reader.real()
		message.shots.append(shot)
	for i in reader.u8():
		var field := Field.new()
		field.id = reader.u16()
		field.source = reader.u16()
		field.ability = book.by_id(reader.u8())
		field.position = reader.vector3()
		field.arm_left = reader.u16()
		if field.ability == null:
			return null
		message.fields.append(field)
	return message if reader.is_done() else null


## Yapının tamamı; parçası ve enkazı kalmayan yapı kalkmış demektir. Dayanıklılık yalnızca görünen hâliyle gider (9.55).
static func building(one: Building, is_mine: bool) -> PackedByteArray:
	var out := _start(Kind.BUILDING)
	out.put_u16(one.id)
	out.put_u8(int(is_mine) | int(one.is_abandoned) << 1 | int(one.claimant != 0) << 2)
	_put_vector3(out, one.origin)
	out.put_float(one.yaw)
	out.put_u16(one.pieces.size())
	for slot in one.pieces:
		var piece := one.pieces[slot]
		out.put_8(slot.x)
		out.put_8(slot.y)
		out.put_u8(slot.z | slot.w << 4)
		out.put_u8(piece.kind | piece.turn << 4 | int(piece.is_open) << 6 | int(piece.is_forced) << 7)
		out.put_u8(piece.stuff | piece.band() << 4 | int(piece.is_burning) << 6 | int(piece.is_charred()) << 7)
	out.put_u8(one.rubble.size())
	for rubble in one.rubble:
		_put_vector3(out, rubble.position)
		out.put_float(rubble.yaw)
		out.put_u8(rubble.stuff)
	return out.data_array


static func read_building(data: PackedByteArray) -> Building:
	var reader := _reader(data)
	var one := Building.new()
	one.id = reader.u16()
	var flags := reader.u8()
	one.is_mine = flags & 1 != 0
	one.is_abandoned = flags & 2 != 0
	one.claimant = flags >> 2 & 1
	one.origin = reader.vector3()
	one.yaw = reader.real()
	for i in reader.u16():
		if not reader.has(5):
			return null
		var piece := Piece.new()
		var x := reader.buffer.get_8()
		var z := reader.buffer.get_8()
		var where := reader.u8()
		piece.slot = Vector4i(x, z, where & 15, where >> 4)
		var code := reader.u8()
		if code & 15 >= Piece.KEYS.size():
			return null
		piece.kind = code & 15 as Piece.Kind
		piece.turn = code >> 4 & 3
		piece.is_open = code & 64 != 0
		piece.is_forced = code & 128 != 0
		code = reader.u8()
		if code & 15 >= Piece.STUFFS.size() or where >> 4 >= Piece.Side.size():
			return null
		piece.stuff = code & 15 as Piece.Stuff
		piece.durability = [1.0, 0.5, 0.2][mini(code >> 4 & 3, 2)]
		piece.is_burning = code & 64 != 0
		piece.fuel = float(code & 128 == 0)
		one.pieces[piece.slot] = piece
	for i in reader.u8():
		var rubble := Building.Rubble.new()
		rubble.position = reader.vector3()
		rubble.yaw = reader.real()
		rubble.stuff = mini(reader.u8(), Piece.STUFFS.size() - 1) as Piece.Stuff
		one.rubble.append(rubble)
	return one if reader.is_done() else null


## Karakterin defteri: işaretler, çizgiler, rota, gözlemler. Yalnızca sahibine gider (10.5).
static func ink(from: MapInk) -> PackedByteArray:
	var out := _start(Kind.INK)
	_put_ink(out, from)
	return out.data_array


static func read_ink(data: PackedByteArray) -> MapInk:
	var reader := _reader(data)
	var found := _read_ink(reader)
	return found if reader.is_done() else null


## Okunan haritanın içeriği; numarası eşyanın üstündekiyle aynıdır.
static func sheet(from: MapSheet, layout: RegionLayout) -> PackedByteArray:
	var out := _start(Kind.SHEET)
	out.put_u32(from.id)
	_put_cells(out, from.cells)
	for place in layout.places:
		out.put_u8(from.places.get(place.name, 0))
	_put_ink(out, from.ink)
	return out.data_array


static func read_sheet(data: PackedByteArray, layout: RegionLayout, cell_count: int) -> MapSheet:
	var reader := _reader(data)
	var found := MapSheet.new()
	found.id = reader.u32()
	found.map = layout.key
	found.cells = _read_cells(reader, cell_count)
	if reader.broken:
		return null
	for place in layout.places:
		var stage := reader.u8()
		if stage > 0:
			found.places[place.name] = mini(stage, Chart.Stage.REACHED)
	found.ink = _read_ink(reader)
	return found if reader.is_done() else null


## Oyuncunun seçebildiği izler. İzi bırakanın kim olduğu ve hilesi gitmez; is_strange yalnızca uzmana. Yerler bakanın
## bulunduğu metreye göre yazılır: harita ne kadar büyük olursa olsun 1/32 m duyarlık iki bayta sığar.
static func tracks(prints: Array[Tracks.Print], tick: int, viewer: Vector3, followed: int, strange: Callable) -> PackedByteArray:
	var out := _start(Kind.TRACKS)
	var from := Vector2(roundf(viewer.x), roundf(viewer.z))
	out.put_u32(tick)
	out.put_16(int(from.x))
	out.put_16(int(from.y))
	out.put_u8(prints.size())
	for one in prints:
		out.put_u32(one.id)
		out.put_16(roundi((one.at.x - from.x) * 32.0))
		out.put_16(roundi((one.at.y - from.y) * 32.0))
		out.put_u8(roundi(fposmod(one.yaw, TAU) / TAU * 255.0))
		out.put_u8(roundi(Tracks.freshness(one, tick) * 255.0))
		out.put_u8(one.mark | int(one.trail != 0 and one.trail == followed) << 4 | int(strange.call(one)) << 5)
	return out.data_array


## Birinci öğe gönderildiği adım, ikincisi izler; bozuksa boş.
static func read_tracks(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var tick := reader.u32()
	var from := Vector2(reader.s16(), reader.s16())
	var prints: Array[Tracks.Print] = []
	for i in reader.u8():
		var one := Tracks.Print.new()
		one.id = reader.u32()
		one.at = from + Vector2(reader.s16(), reader.s16()) / 32.0
		one.yaw = reader.u8() / 255.0 * TAU
		one.clarity = reader.u8() / 255.0
		var code := reader.u8()
		if reader.broken or code & 15 >= Tracks.Mark.size():
			return []
		one.mark = code & 15 as Tracks.Mark
		one.is_followed = code & 16 != 0
		one.is_strange = code & 32 != 0
		prints.append(one)
	return [tick, prints] if reader.is_done() else []


## Grubundakiler ve yerleri (10.17); öncü ilk sıradadır, kendisi de listededir.
static func party(members: PackedInt32Array, companions: Dictionary[int, Parties.Companion], tick: int) -> PackedByteArray:
	var out := _start(Kind.PARTY)
	out.put_u32(tick)
	out.put_u8(members.size())
	for number in members:
		var one: Parties.Companion = companions.get(number)
		var is_known := one != null and one.seen_tick >= 0
		out.put_u16(number)
		out.put_u8(int(is_known) | int(is_known and one.is_live) << 1)
		_put_point(out, one.at if is_known else Vector2.ZERO)
		out.put_u16(clampi(floori((tick - one.seen_tick) * CombatRules.DT), 0, 65535) if is_known else 0)
	return out.data_array


## Birinci öğe gönderildiği adım, ikincisi üyeler; bozuksa boş.
static func read_party(data: PackedByteArray) -> Array:
	var reader := _reader(data)
	var tick := reader.u32()
	var members: Array[Parties.Companion] = []
	for i in reader.u8():
		var one := Parties.Companion.new()
		one.number = reader.u16()
		var state := reader.u8()
		one.at = _read_point(reader)
		one.age = reader.u16()
		one.is_live = state & 2 != 0
		one.seen_tick = tick if state & 1 else -1
		members.append(one)
	return [tick, members] if reader.is_done() else []


## Mini haritadaki lonca arkadaşları, numara -> yer.
static func mates(near: Dictionary[int, Vector2]) -> PackedByteArray:
	var out := _start(Kind.MATES)
	out.put_u8(near.size())
	for number in near:
		out.put_u16(number)
		_put_point(out, near[number])
	return out.data_array


## Bozuk pakette null.
static func read_mates(data: PackedByteArray) -> Variant:
	var reader := _reader(data)
	var near: Dictionary[int, Vector2] = {}
	for i in reader.u8():
		var number := reader.u16()
		near[number] = _read_point(reader)
	return near if reader.is_done() else null


static func _put_ink(out: StreamPeerBuffer, from: MapInk) -> void:
	out.put_u8(from.marks.size())
	for mark in from.marks:
		out.put_u8(mark.id)
		out.put_u8(mark.icon | int(mark.is_open) << 7)
		_put_point(out, mark.at)
		out.put_u16(mini(mark.day, 65535))
		_put_text(out, mark.text)
	out.put_u8(from.lines.size())
	for line: PackedVector2Array in from.lines + [from.route]:
		out.put_u8(line.size())
		for point in line:
			_put_point(out, point)
	out.put_u8(from.sights.size())
	for sight: MapInk.Sight in from.sights.values():
		out.put_u8(sight.sort | int(sight.is_quiet) << 6 | int(sight.is_hearsay) << 7)
		_put_point(out, sight.at)
		out.put_u16(mini(sight.day, 65535))


static func _read_ink(reader: Reader) -> MapInk:
	var found := MapInk.new()
	for i in reader.u8():
		var mark := MapInk.Mark.new()
		mark.id = reader.u8()
		var code := reader.u8()
		mark.icon = mini(code & 0x7f, MapInk.Icon.size() - 1) as MapInk.Icon
		mark.is_open = code & 0x80 != 0
		mark.at = _read_point(reader)
		mark.day = reader.u16()
		mark.text = _read_text(reader)
		found.marks.append(mark)
	var line_count := reader.u8()
	for i in line_count + 1:
		var line: PackedVector2Array = []
		for k in reader.u8():
			line.append(_read_point(reader))
		if i < line_count:
			found.lines.append(line)
		else:
			found.route = line
	for i in reader.u8():
		var code := reader.u8()
		var at := _read_point(reader)
		found.note(mini(code & 0x3f, MapInk.Sort.size() - 1) as MapInk.Sort, Vector3(at.x, 0, at.y), reader.u16(), code & 0x40 != 0, code & 0x80 != 0)
	return found


## Yarım metre duyarlıkla.
static func _put_point(out: StreamPeerBuffer, at: Vector2) -> void:
	out.put_16(clampi(roundi(at.x * 2.0), -32768, 32767))
	out.put_16(clampi(roundi(at.y * 2.0), -32768, 32767))


static func _read_point(reader: Reader) -> Vector2:
	return Vector2(reader.s16(), reader.s16()) * 0.5


static func _put_text(out: StreamPeerBuffer, text: String) -> void:
	var written := text.to_utf8_buffer()
	out.put_u8(mini(written.size(), 255))
	out.put_data(written.slice(0, 255))


static func _read_text(reader: Reader) -> String:
	var size := reader.u8()
	if size == 0 or not reader.has(size):
		return ""
	var written: PackedByteArray = reader.buffer.get_data(size)[1]
	if not _is_plain(written):
		reader.broken = true
		return ""
	return written.get_string_from_utf8()


## Seyrek giden, yazı ağırlıklı listeler (pano) JSON olarak gider.
static func _put_view(out: StreamPeerBuffer, view: Dictionary) -> void:
	var data := JSON.stringify(view).to_utf8_buffer()
	out.put_u32(data.size())
	out.put_data(data)


static func _read_view(reader: Reader) -> Dictionary:
	var size := reader.u32()
	if not reader.has(size):
		return {}
	var written: PackedByteArray = reader.buffer.get_data(size)[1]
	var json := JSON.new()
	if not _is_plain(written) or json.parse(written.get_string_from_utf8()) != OK or not json.data is Dictionary:
		reader.broken = true
		return {}
	return json.data


## Geçerli UTF-8 mi. Motor bozuk diziye hata yazar; ağdan gelen önce burada elenir.
static func _is_plain(data: PackedByteArray) -> bool:
	var i := 0
	while i < data.size():
		var first := data[i]
		var more := 0 if first > 0 and first < 0x80 else (1 if first >= 0xc2 and first < 0xe0 else (2 if first >= 0xe0 and first < 0xf0 else (3 if first >= 0xf0 and first < 0xf5 else -1)))
		if more < 0 or i + more >= data.size():
			return false
		for k in range(1, more + 1):
			if data[i + k] & 0xc0 != 0x80:
				return false
		# Aşırı uzun yazım, vekil kod ve sınırın üstü.
		if (first == 0xe0 and data[i + 1] < 0xa0) or (first == 0xed and data[i + 1] >= 0xa0) \
				or (first == 0xf0 and data[i + 1] < 0x90) or (first == 0xf4 and data[i + 1] >= 0x90):
			return false
		i += more + 1
	return true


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


## Birçok pakete aynen giren parça: başka bir savaşçı, olay ya da yerdeki nesne.
static func part(what: RefCounted) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	if what is FighterState:
		_put_other(out, what)
	elif what is NetMessages.NumberedEvent:
		_put_event(out, what)
	else:
		_put_object(out, what)
	return out.data_array


static func _put_part(out: StreamPeerBuffer, what: RefCounted, written: Dictionary[RefCounted, PackedByteArray]) -> void:
	out.put_data(written[what] if written.has(what) else part(what))


## OTHERS'taki her alan, o sırayla. Yayının en çok yaptığı iş olduğu için alanlar adla aranmaz, elle yazılır.
static func _put_other(out: StreamPeerBuffer, s: FighterState) -> void:
	out.put_u16(s.id)
	_put_vector3(out, s.position)
	_put_vector3(out, s.velocity)
	out.put_float(s.yaw)
	out.put_float(s.health)
	out.put_u8(s.action)
	out.put_u16(clampi(s.action_tick, 0, 65535))
	out.put_u16(clampi(s.action_length, 0, 65535))
	out.put_16(s.attack_index)
	out.put_float(s.dodge_direction.x)
	out.put_float(s.dodge_direction.y)
	out.put_u8(int(s.sprinting))
	out.put_u8(int(s.grounded))
	out.put_u8(s.kind)
	for code in s.gear:
		out.put_u32(code)
	out.put_u16(clampi(s.blood_ticks, 0, 65535))
	out.put_u8(s.drinking)
	out.put_u8(s.line)
	out.put_16(s.party)
	out.put_u16(s.master)
	out.put_u8(int(s.focusing))
	out.put_u8(s.cast_id)
	_put_timers(out, s.effects)
	out.put_u8(s.mark)
	out.put_u16(s.crew)
	out.put_u8(s.mount)


## OWN'daki her alan, OWN sırasıyla. _read_state OWN'a göre okur; yeni alan ikisine de yazılır, unutulursa test yakalar.
static func _put_own(out: StreamPeerBuffer, s: FighterState) -> void:
	out.put_u16(clampi(s.id, 0, 65535))
	_put_vector3(out, s.position)
	_put_vector3(out, s.velocity)
	out.put_float(s.yaw)
	out.put_float(s.health)
	out.put_float(s.stamina)
	out.put_float(s.poise_taken)
	out.put_u8(s.action)
	out.put_u16(clampi(s.action_tick, 0, 65535))
	out.put_u16(clampi(s.action_length, 0, 65535))
	out.put_16(s.attack_index)
	out.put_u8(s.hit_ids.size())
	for target in s.hit_ids:
		out.put_u16(target)
	out.put_float(s.dodge_direction.x)
	out.put_float(s.dodge_direction.y)
	out.put_u8(s.dodge_chain)
	out.put_u16(clampi(s.dodge_chain_ticks, 0, 65535))
	out.put_u8(int(s.exhausted))
	out.put_u8(int(s.sprinting))
	out.put_u8(int(s.grounded))
	out.put_u16(clampi(s.pushed_ticks, 0, 65535))
	out.put_u16(clampi(s.regen_delay, 0, 65535))
	out.put_u16(clampi(s.combat_ticks, 0, 65535))
	out.put_u16(clampi(s.poise_decay_delay, 0, 65535))
	out.put_u16(clampi(s.stagger_grace, 0, 65535))
	out.put_u32(s.held_buttons)
	out.put_u32(s.buffered_button)
	out.put_u16(clampi(s.buffered_ticks, 0, 65535))
	out.put_u8(s.kind)
	for code in s.gear:
		out.put_u32(code)
	out.put_u16(clampi(s.blood_ticks, 0, 65535))
	for wound in s.wounds:
		out.put_u8(roundi(clampf(wound, 0.0, 1.0) * 255.0))
	out.put_u16(clampi(s.fatigue_ticks, 0, 65535))
	out.put_u16(clampi(s.channel_tick, 0, 65535))
	out.put_u16(clampi(s.channel_length, 0, 65535))
	out.put_float(s.load)
	out.put_u8(s.drinking)
	out.put_u8(s.line)
	out.put_float(s.chill)
	out.put_float(s.heat)
	out.put_16(s.party)
	out.put_u16(clampi(s.master, 0, 65535))
	out.put_float(s.essence)
	out.put_u16(clampi(s.essence_delay, 0, 65535))
	out.put_u8(int(s.focusing))
	out.put_u8(s.cast_id)
	out.put_u16(clampi(s.cast_hold, 0, 65535))
	out.put_u16(clampi(s.cast_held, 0, 65535))
	_put_timers(out, s.cooldowns)
	_put_timers(out, s.effects)
	out.put_u8(s.control_step)
	out.put_u16(clampi(s.control_ticks, 0, 65535))
	out.put_u8(s.path)
	out.put_u8(s.mastery)
	for share in s.edges:
		out.put_float(share)
	out.put_u8(s.ammo)
	out.put_u16(clampi(s.ammo_left, 0, 65535))
	out.put_u8(s.mark)
	out.put_u16(clampi(s.crew, 0, 65535))
	out.put_u16(clampi(s.grip, 0, 65535))
	out.put_float(s.struggle)
	out.put_u16(clampi(s.grip_wait, 0, 65535))
	out.put_u8(s.brawl)
	out.put_u8(s.loaded)
	out.put_u8(s.spare_loaded)
	out.put_u8(s.gait)
	out.put_float(s.footing)
	out.put_u8(s.mount)
	out.put_u16(clampi(s.tow, 0, 65535))
	out.put_u16(clampi(s.haul, 0, 65535))


## Çoğu sayaç sıfırdır; yalnızca çalışanlar gider.
static func _put_timers(out: StreamPeerBuffer, timers: PackedInt32Array) -> void:
	var mask := 0
	for i in timers.size():
		mask |= int(timers[i] > 0) << i
	out.put_u16(mask)
	for ticks in timers:
		if ticks > 0:
			out.put_u16(mini(ticks, 65535))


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
					s.gear[slot] = reader.u32()
			As.WOUNDS:
				for zone in s.wounds.size():
					s.wounds[zone] = reader.u8() / 255.0
			As.TIMERS:
				var timers: PackedInt32Array = s.get(field)
				var mask := reader.u16()
				for i in timers.size():
					timers[i] = reader.u16() if mask & 1 << i else 0
				s.set(field, timers)
			As.EDGES:
				for i in s.edges.size():
					s.edges[i] = reader.real()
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
	out.put_u8(event.ability)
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
	event.ability = reader.u8()
	event.critical = reader.u8() != 0
	event.power = reader.real()
	numbered.event = event
	return numbered


static func _put_item(out: StreamPeerBuffer, item: Item) -> void:
	out.put_u8(item.def.id if item else 0)
	if item == null:
		return
	out.put_u8(item.count)
	# Yukarı yuvarlanır: az kalmış eşya kırık görünmesin.
	out.put_u8(ceili(item.durability * 255.0))
	out.put_u8(ceili(item.ceiling * 255.0))
	out.put_u8(item.quality | int(item.is_starter) << 2 | int(item.is_insured) << 3 | mini(item.patches, 15) << 4)
	out.put_u8(cell_code(item))
	if item.def.wears_out() or item.def.is_legend:
		out.put_u8(item.rune | int(item.legend != null) << 4)
		out.put_u8(item.spell)
		if item.legend:
			_put_legend(out, item.legend)
	if item.def.wears_out():
		out.put_u16(item.mark.maker if item.mark else 0)
		if item.mark:
			_put_text(out, item.mark.words)
	if item.def.key == "map":
		# Haritanın yalnızca kapağı görünür; içeriği READ_MAP ister (10.2).
		var sheet := item.sheet if item.sheet else MapSheet.new()
		out.put_u32(sheet.id)
		out.put_u16(sheet.author)
		out.put_u16(mini(sheet.day, 65535))
		out.put_u8(sheet.share)
		_put_text(out, sheet.title)


static func _put_legend(out: StreamPeerBuffer, mark: LegendMark) -> void:
	out.put_u8(mark.kind | mark.stage << 4)
	out.put_u16(mini(mark.serial, 65535))
	out.put_u8(mark.lines.size())
	for line in mark.lines:
		out.put_u16(mini(line[0], 65535))
		out.put_u8(line[1])
		_put_text(out, line[2])


static func _read_legend(reader: Reader) -> LegendMark:
	var mark := LegendMark.new()
	var both := reader.u8()
	mark.kind = both & 15
	mark.stage = both >> 4 & 3
	mark.serial = reader.u16()
	for i in reader.u8():
		if reader.broken:
			break
		mark.lines.append([reader.u16(), mini(reader.u8(), LegendMark.Deed.size() - 1), _read_text(reader)])
	return mark


static func _put_items(out: StreamPeerBuffer, items: Array[Item]) -> void:
	out.put_u8(items.size())
	for item in items:
		_put_item(out, item)


static func _read_items(reader: Reader, catalog: ItemCatalog, into: Array[Item]) -> bool:
	for i in reader.u8():
		var item := _read_item(reader, catalog)
		if item == null:
			return false
		into.append(item)
	return true


static func cell_code(item: Item) -> int:
	return item.cell.x | item.cell.y << 4


static func _read_item(reader: Reader, catalog: ItemCatalog) -> Item:
	var def := catalog.by_id(reader.u8())
	if def == null:
		return null
	var item := Item.create(def)
	item.count = reader.u8()
	item.durability = reader.u8() / 255.0
	item.ceiling = reader.u8() / 255.0
	var flags := reader.u8()
	item.quality = flags & 3
	item.is_starter = flags & 4 != 0
	item.is_insured = flags & 8 != 0
	item.patches = flags >> 4
	var cell := reader.u8()
	item.cell = Vector2i(cell & 15, cell >> 4)
	if def.wears_out() or def.is_legend:
		var imbued := reader.u8()
		item.rune = imbued & 15
		item.spell = reader.u8() & 15
		if imbued & 16:
			item.legend = _read_legend(reader)
	if def.wears_out():
		var maker := reader.u16()
		if maker != 0:
			item.mark = MakerMark.new()
			item.mark.maker = maker
			item.mark.words = _read_text(reader)
	if def.key == "map":
		item.sheet = MapSheet.new()
		item.sheet.id = reader.u32()
		item.sheet.author = reader.u16()
		item.sheet.day = reader.u16()
		item.sheet.share = reader.u8()
		item.sheet.title = _read_text(reader)
	return item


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
