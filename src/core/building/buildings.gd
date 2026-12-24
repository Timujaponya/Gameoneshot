class_name Buildings
extends RefCounted
## Dünyadaki bütün yapılar (B15, 9.51–9.58, 9.65): inşa, hasar, çöküş, onarım, bakım ve sancağın el değiştirmesi.

const Kind := Piece.Kind
const Stuff := Piece.Stuff
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const SECOND := CombatRules.TICK_RATE
const AIM_REACH := 2.4
const MATERIALS: Array[String] = ["wood", "stone", "iron_ingot"]
## Üzerine E ile işlem yapılan parçalar.
const USABLE: Array[Kind] = [Kind.CHEST, Kind.BANNER, Kind.GATE, Kind.WORKSHOP]

enum Refusal { NONE, NO_GUILD, NO_RIGHT, BAD_GROUND, NO_SUPPORT, TOO_MANY, NO_MATERIAL }

var all: Dictionary[int, Building] = {}

var _balance: Node
var _arena: CombatArena
var _next_id := 1
var _toughness: Dictionary[int, float] = {}
var _day := 0
var _storm_decay := 0.0


func _init(balance: Node, arena: CombatArena) -> void:
	_balance = balance
	_arena = arena
	_day = CombatRules.to_ticks(balance.num("climate.day_s"))
	_storm_decay = balance.num("exposure.building")
	for kind in Piece.KEYS.size():
		_toughness[kind] = balance.num("building.toughness." + Piece.KEYS[kind])


func num(key: String) -> float:
	return _balance.num("building." + key)


## Parçanın malzemesi ve adedi.
func cost_of(kind: Kind) -> int:
	return int(num("cost." + Piece.KEYS[kind]))


## Bu parça bu malzemeden yapılır mı: levha metal, kapı ve eşya ahşap, gerisi ahşap ya da taş.
static func is_made_of(kind: Kind, stuff: Stuff) -> bool:
	if kind == Kind.PLATE:
		return stuff == Stuff.METAL
	return stuff == Stuff.WOOD or stuff == Stuff.STONE and kind in [Kind.FOUNDATION, Kind.WALL, Kind.FLOOR, Kind.STAIR, Kind.PILLAR]


func nearest(at: Vector3, reach: float) -> Building:
	var best: Building = null
	for building: Building in all.values():
		if _is_within(building, at, reach) and (best == null or building.origin.distance_to(at) < best.origin.distance_to(at)):
			best = building
	return best


func _is_within(building: Building, at: Vector3, reach: float) -> bool:
	var local := building.to_local(at)
	if Vector2(local.x, local.z).length() > (Building.REACH_CELLS + 2) * Piece.CELL * 1.5 + reach:
		return false
	return building.pieces.values().any(func(piece: Piece) -> bool:
		return Piece.place_of(piece.slot).distance_to(local) < reach + Piece.CELL)


## Karakterin yanındaki, istenen türden parça ve yapısı: [Building, Piece]; yoksa boş.
func aimed(s: FighterState, fits: Callable, reach: float = AIM_REACH) -> Array:
	for building: Building in all.values():
		if building.origin.distance_to(s.position) > (Building.REACH_CELLS + 2) * Piece.CELL * 1.5:
			continue
		var piece := building.piece_ahead(s, reach, fits)
		if piece:
			return [building, piece]
	return []


## İş yeri olarak kullanılan atölyenin yanında mı.
func has_workshop(world: GameWorld, id: int) -> bool:
	var found := aimed(world.combat.fighters[id], func(piece: Piece) -> bool: return piece.kind == Kind.WORKSHOP, 3.0)
	return not found.is_empty() and is_open_to(world, found[0], found[1], id)


func guild_id(world: GameWorld, id: int) -> int:
	var guild := world.society.hall.guilds.of(world.players[id].account)
	return guild.id if guild else 0


## Sandık, kapı ve atölye sahibi loncaya açıktır; zorlanmış ya da terk edilmişse herkese (B15).
func is_open_to(world: GameWorld, building: Building, piece: Piece, id: int) -> bool:
	return piece.is_forced or building.is_abandoned or building.guild == 0 or building.guild == guild_id(world, id)


## Karakterin önüne parça koyar. Yakında yapısı yoksa temel yeni bir yapı başlatır (B15 serbest inşa).
func build(world: GameWorld, id: int, kind: Kind, stuff: Stuff) -> Refusal:
	var s := world.combat.fighters[id]
	var guild := world.society.hall.guilds.of(world.players[id].account)
	if guild == null:
		return Refusal.NO_GUILD
	if not world.society.hall.guilds.may(guild, world.players[id].account, guild.charter.build, world.combat.tick):
		return Refusal.NO_RIGHT
	if s.in_combat() or not s.grounded or not is_made_of(kind, stuff):
		return Refusal.BAD_GROUND
	var building := nearest(s.position, 4.0)
	var is_new := building == null
	if is_new:
		if kind != Kind.FOUNDATION:
			return Refusal.NO_SUPPORT
		building = plan(s)
		if not _may_settle(world, building.origin):
			return Refusal.BAD_GROUND
		if all.values().filter(func(one: Building) -> bool: return one.guild == guild.id).size() >= int(num("max_per_guild")):
			return Refusal.TOO_MANY
	elif building.guild != guild.id:
		return Refusal.NO_RIGHT
	elif building.pieces.size() >= int(num("max_pieces")):
		return Refusal.TOO_MANY
	var piece := Piece.new()
	piece.kind = kind
	piece.stuff = stuff
	piece.slot = Vector4i.ZERO if is_new else building.slot_ahead(s, kind)
	piece.turn = posmod(roundi((s.yaw - building.yaw) / (PI * 0.5)), 4)
	if not building.accepts(kind, piece.slot):
		return Refusal.NO_SUPPORT
	if (kind == Kind.BANNER and building.find(Kind.BANNER)) or (kind == Kind.FOUNDATION and not _is_level(building, piece.slot)):
		return Refusal.BAD_GROUND
	var material := ItemCatalog.shared(_balance).by_key(MATERIALS[stuff])
	if world.players[id].inventory.count_of(material) < cost_of(kind):
		return Refusal.NO_MATERIAL
	world.players[id].inventory.consume(material, cost_of(kind))
	world.sync_gear(id)
	if kind == Kind.CHEST:
		piece.chest = world.new_chest("building.chest")
	if is_new:
		_settle(world, building, guild.id)
	building.add(piece, _arena)
	return Refusal.NONE


func _settle(world: GameWorld, building: Building, guild: int) -> void:
	building.id = _next_id
	_next_id += 1
	building.guild = guild
	_note_owner(building, guild, world.climate.days)
	all[building.id] = building


## Önündeki ilk uygun düzlüğe o loncanın taş kalesini kurar (Admin): 3x3 temel, çevre duvarı, ona bakan kapı, sancak ve
## sandık. Yer yoksa null.
func raise_fort(world: GameWorld, id: int, guild: int) -> Building:
	const SIDE := [-1, 0, 1]
	const DEPTH := [-2, -1, 0]
	var from := world.combat.fighters[id].copy()
	for distance in range(12, 72, 6):
		for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
			var stand := from.copy()
			stand.position += from.forward().rotated(Vector3.UP, turn) * distance
			var building := plan(stand)
			var slots: Array[Vector4i] = []
			for x: int in SIDE:
				for z: int in DEPTH:
					slots.append(Vector4i(x, z, 0, Piece.Side.BASE))
			if not _may_settle(world, building.origin) or not slots.all(func(slot: Vector4i) -> bool: return _is_level(building, slot)):
				continue
			_settle(world, building, guild)
			for slot in slots:
				_put(building, Kind.FOUNDATION, Stuff.STONE, slot)
			for x: int in SIDE:
				_put(building, Kind.WALL, Stuff.STONE, Vector4i(x, DEPTH[0], 0, Piece.Side.NORTH))
				_put(building, Kind.GATE if x == 0 else Kind.WALL, Stuff.WOOD if x == 0 else Stuff.STONE, Vector4i(x, 1, 0, Piece.Side.NORTH))
			for z: int in DEPTH:
				_put(building, Kind.WALL, Stuff.STONE, Vector4i(-1, z, 0, Piece.Side.WEST))
				_put(building, Kind.WALL, Stuff.STONE, Vector4i(2, z, 0, Piece.Side.WEST))
			_put(building, Kind.BANNER, Stuff.WOOD, Vector4i(0, -1, 0, Piece.Side.INSIDE))
			_put(building, Kind.CHEST, Stuff.WOOD, Vector4i(1, -2, 0, Piece.Side.INSIDE)).chest = world.new_chest("building.chest")
			building.funds = upkeep(building) * 30.0
			return building
	return null


func _put(building: Building, kind: Kind, stuff: Stuff, slot: Vector4i) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.stuff = stuff
	piece.slot = slot
	building.add(piece, _arena)
	return piece


## Sahibi önündeki parçayı söker; malzemenin yarısı döner.
func dismantle(world: GameWorld, id: int) -> bool:
	var found := aimed(world.combat.fighters[id], func(_piece: Piece) -> bool: return true)
	if found.is_empty() or world.combat.fighters[id].in_combat():
		return false
	var building: Building = found[0]
	var piece: Piece = found[1]
	var account := world.players[id].account
	var guild := world.society.hall.guilds.of(account)
	if guild == null or building.guild != guild.id or not world.society.hall.guilds.may(guild, account, guild.charter.build, world.combat.tick):
		return false
	if piece.chest and not piece.chest.bag.is_empty():
		world.players[id].tell(Note.CAMP_NOT_EMPTY)
		return false
	var back := int(cost_of(piece.kind) * piece.durability * 0.5)
	if back > 0 and not world.give(id, Item.create(ItemCatalog.shared(_balance).by_key(MATERIALS[piece.stuff]), 1.0, back)):
		return false
	building.remove(piece, _arena)
	_collapse(world, building, -1)
	_forget_if_empty(building)
	return true


## Kapıyı açar ya da kapar; sandık ve sancak panelle açılır (Economy.OPEN).
func swing_gate(world: GameWorld, id: int) -> bool:
	var found := aimed(world.combat.fighters[id], func(piece: Piece) -> bool: return piece.kind == Kind.GATE)
	if found.is_empty() or not is_open_to(world, found[0], found[1], id):
		return false
	var piece: Piece = found[1]
	piece.is_open = not piece.is_open
	found[0].raise(piece, _arena)
	found[0].revision += 1
	return true


func break_lock(world: GameWorld, id: int) -> void:
	var found := aimed(world.combat.fighters[id], func(piece: Piece) -> bool: return USABLE.has(piece.kind))
	if found.is_empty():
		return
	found[1].is_forced = true
	found[0].revision += 1
	world.players[id].tell(Note.LOCK_BROKEN)
	world.society.on_raid(world, id, found[0], Law.Crime.THEFT if found[1].kind == Kind.CHEST else Law.Crime.SABOTAGE)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events.duplicate():
		if event.type == Type.HIT_WALL:
			var s: FighterState = world.combat.fighters.get(event.source)
			if s and s.attack_index >= 0:
				var attack := world.combat.defs[s.id].attacks[s.attack_index]
				strike(world, event.position, attack.damage * Edges.gain(s, Edges.Kind.WEAPON), attack.damage_type, s.id, events)
		elif event.type == Type.BURST:
			var ability := world.combat.rules.book.by_id(event.ability)
			if ability and ability.hit:
				blast(world, event.position, event.power, ability.hit.damage, "blast", event.source, events)
	for shot in world.combat.impacts:
		if shot.burst > 0.0:
			blast(world, shot.position, shot.burst, shot.siege, "siege", shot.source, events)
		else:
			strike(world, shot.position, shot.siege, "siege", shot.source, events)
	world.combat.impacts.clear()
	if world.combat.tick % SECOND == 0:
		for building: Building in all.values():
			_age(world, building)
			_contest(world, building)


## Darbe: noktadaki parça hasar alır (9.51 malzeme ve hasar türü). Levha, altındaki duvarı korur.
func strike(world: GameWorld, at: Vector3, damage: float, type: String, source: int, events: Array[CombatEvent]) -> void:
	var box := _arena.box_at(at, 0.35)
	if box and box.owner is SiegeEngine:
		world.engines.hurt(world, box.owner, damage, type, source, events)
	if box == null or not box.owner is Piece:
		return
	for building: Building in all.values():
		var piece := box.owner as Piece
		if building.pieces.get(piece.slot) == piece:
			_hurt(world, building, piece, damage, type, source, events)
			return


## Patlama ve ağır mermi: yarıçaptaki bütün parçalar uzaklıkla azalan hasar alır.
func blast(world: GameWorld, at: Vector3, radius: float, damage: float, type: String, source: int, events: Array[CombatEvent]) -> void:
	for engine: SiegeEngine in world.engines.all.values():
		var gap := engine.distance_to(at)
		if gap < radius:
			world.engines.hurt(world, engine, damage * (1.0 - 0.6 * gap / radius), type, source, events)
	for building: Building in all.values().duplicate():
		if building.origin.distance_to(at) > (Building.REACH_CELLS + 2) * Piece.CELL * 1.5:
			continue
		for piece: Piece in building.pieces.values().duplicate():
			var distance := building.distance_to(piece, at)
			if distance < radius and building.pieces.get(piece.slot) == piece:
				_hurt(world, building, piece, damage * (1.0 - 0.6 * distance / radius), type, source, events)


func _hurt(world: GameWorld, building: Building, piece: Piece, damage: float, type: String, source: int, events: Array[CombatEvent]) -> void:
	var plate: Piece = building.pieces.get(Building.plate_of(piece.slot)) if piece.kind in [Kind.WALL, Kind.GATE] else null
	if plate:
		piece = plate
	var lord := world.combat.lord_of(source)
	if world.players.has(lord) and building.guild != 0 and not building.is_abandoned and building.guild != guild_id(world, lord):
		world.society.on_raid(world, lord, building)
	var before := piece.band()
	piece.durability -= damage * num("against.%s.%s" % [Piece.STUFFS[piece.stuff], type]) / toughness(piece)
	if piece.durability <= 0.0:
		wreck(world, building, piece, source, events)
	elif piece.band() != before:
		building.revision += 1


## Dayanıklılığı biten parça ve onsuz ayakta kalamayanlar yıkılır.
func wreck(world: GameWorld, building: Building, piece: Piece, source: int, events: Array[CombatEvent]) -> void:
	_fall(world, building, piece, source, events)
	_collapse(world, building, source, events)
	_forget_if_empty(building)


func toughness(piece: Piece) -> float:
	return _toughness[piece.kind] * num("stuff." + Piece.STUFFS[piece.stuff])


## Dayanağı kalmayanlar birlikte iner (9.54).
func _collapse(world: GameWorld, building: Building, source: int, events: Array[CombatEvent] = []) -> void:
	for piece in building.unsupported():
		_fall(world, building, piece, source, events)


## Parça yıkılır: altındakiler yaralanır, büyüğü siper olan enkaz bırakır (9.53), sandıktakiler yere saçılır.
func _fall(world: GameWorld, building: Building, piece: Piece, source: int, events: Array[CombatEvent]) -> void:
	var at := building.center_of(piece)
	building.remove(piece, _arena)
	if piece.chest:
		for item in piece.chest.bag:
			world.objects.drop_item(item, _on_ground(at + Vector3.UP * 0.5), world.combat.tick)
	if piece.kind in [Kind.WALL, Kind.GATE, Kind.FLOOR, Kind.STAIR]:
		for s: FighterState in world.combat.fighters.values():
			if not s.is_down() and Vector2(s.position.x - at.x, s.position.z - at.z).length() < 1.6 and s.position.y < at.y + 0.5 and piece.slot.z > 0:
				events.append_array(world.combat.apply_sustained_damage(s.id, num("falling_damage")))
		var one := Building.Rubble.new()
		one.position = _on_ground(at)
		one.yaw = building.yaw + piece.slot.x * 0.7 + piece.slot.y * 1.3
		one.stuff = piece.stuff
		one.left = CombatRules.to_ticks(num("rubble_s"))
		if building.rubble.size() < int(num("max_rubble")):
			building.add_rubble(one, _arena)
	var event := CombatEvent.create(Type.CRUMBLED, source, at)
	event.power = 1.0
	events.append(event)


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _arena.ground_height(at), at.z)


## G ile yapılan iş: kendi hasarlı parçanı onar (9.56).
func mendable(world: GameWorld, id: int) -> Array:
	var mine := guild_id(world, id)
	if mine == 0:
		return []
	var is_fighting := world.combat.fighters[id].in_combat()
	var found := aimed(world.combat.fighters[id], func(piece: Piece) -> bool:
		return piece.can_mend(is_fighting, _balance))
	return found if not found.is_empty() and found[0].guild == mine else []


func mend(world: GameWorld, id: int) -> bool:
	var found := mendable(world, id)
	if found.is_empty():
		return false
	var piece: Piece = found[1]
	var is_patch := world.combat.fighters[id].in_combat()
	var material := ItemCatalog.shared(_balance).by_key(MATERIALS[piece.stuff])
	var needed := maxi(1, ceili(cost_of(piece.kind) * num("patch_cost" if is_patch else "mend_cost")))
	if world.players[id].inventory.consume(material, needed) < 0:
		world.players[id].tell(Note.NO_MATERIAL)
		return false
	world.sync_gear(id)
	piece.mend(is_patch, _balance)
	found[0].revision += 1
	return true


## Önündeki enkazı temizler; malzemenin bir kısmı geri kazanılır (9.53).
func rubble_near(at: Vector3, reach: float) -> Array:
	for building: Building in all.values():
		for one in building.rubble:
			if one.position.distance_to(at) < reach + 0.8:
				return [building, one]
	return []


func clear_rubble(world: GameWorld, id: int) -> bool:
	var found := rubble_near(world.combat.fighters[id].position, world.reach)
	if found.is_empty():
		return false
	found[0].remove_rubble(found[1], _arena)
	_forget_if_empty(found[0])
	var back := Item.create(ItemCatalog.shared(_balance).by_key(MATERIALS[found[1].stuff]), 1.0, int(num("rubble_gives")))
	if not world.give(id, back):
		world.objects.drop_item(back, world.combat.fighters[id].position, world.combat.tick)
	return true


## Bir günlük bakım; büyüklükle orantısız artar (B15).
func upkeep(building: Building) -> int:
	return ceili(num("upkeep") * pow(building.pieces.size(), num("upkeep_growth")))


## Bakım parası eridikçe yapı sağlam kalır; ödenmeyince yıpranır, terk edilmiş sayılır ve sonunda temizlenir.
func _age(world: GameWorld, building: Building) -> void:
	for one: Building.Rubble in building.rubble.duplicate():
		one.left -= SECOND
		if one.left <= 0:
			building.remove_rubble(one, _arena)
	building.funds -= upkeep(building) * float(SECOND) / _day
	if building.funds >= 0.0:
		building.unpaid_ticks = 0
		if building.is_abandoned and building.guild != 0:
			building.is_abandoned = false
			building.revision += 1
	else:
		building.funds = 0.0
		building.unpaid_ticks += SECOND
		if building.unpaid_ticks > num("grace_days") * _day:
			_weather(world, building)
		if not building.is_abandoned and (building.guild == 0 or building.unpaid_ticks > num("abandon_days") * _day):
			building.is_abandoned = true
			building.revision += 1
	_forget_if_empty(building)


func _weather(world: GameWorld, building: Building) -> void:
	# Bakımsız yapıyı kötü hava daha çabuk çürütür (4.1-3).
	var harsh := world.climate.sky_at(world.layout, building.origin).harsh()
	var loss: float = num("decay_per_day") * (1.0 + _storm_decay * harsh) * SECOND / _day
	var events: Array[CombatEvent] = []
	for piece: Piece in building.pieces.values().duplicate():
		if building.pieces.get(piece.slot) != piece:
			continue
		var before := piece.band()
		piece.durability -= loss
		if piece.durability <= 0.0:
			_fall(world, building, piece, -1, events)
			_collapse(world, building, -1, events)
		elif piece.band() != before:
			building.revision += 1


func pay_upkeep(world: GameWorld, id: int, amount: int, from_purse: bool) -> bool:
	var building := banner_of(world, id)
	var account := world.players[id].account
	var guild := world.society.hall.guilds.of(account)
	if building == null or guild == null or building.guild != guild.id or amount <= 0:
		return false
	if from_purse:
		if amount > guild.purse or not world.society.hall.guilds.may(guild, account, guild.charter.build, world.combat.tick):
			return false
		guild.purse -= amount
	elif not world.players[id].pay(amount):
		return false
	building.funds += amount
	return true


## Oyuncunun önünde durduğu sancağın yapısı; yoksa null.
func banner_of(world: GameWorld, id: int) -> Building:
	var found := aimed(world.combat.fighters[id], func(piece: Piece) -> bool: return piece.kind == Kind.BANNER)
	return found[0] if not found.is_empty() else null


## Ele geçirme başlar: bedeli peşindir (B15 pahalı fiilî işgal).
func claim(world: GameWorld, id: int) -> bool:
	var building := banner_of(world, id)
	var mine := guild_id(world, id)
	if building == null or mine == 0 or building.guild == mine or building.claimant == mine:
		return false
	if not world.players[id].pay(int(num("claim_cost"))):
		world.players[id].tell(Note.TOO_POOR, null, int(num("claim_cost")))
		return false
	building.claimant = mine
	building.claim_ticks = 0
	building.revision += 1
	world.society.on_raid(world, id, building)
	world.society.hall.tell_guild(world, building.guild, Note.BANNER_CONTESTED)
	world.players[id].tell(Note.BANNER_CLAIMED)
	return true


## Hâkimiyet yalnızca sancağın yanında ayakta duranla sürer; savunan oradaysa durur, kimse yoksa geri düşer (9.65).
func _contest(world: GameWorld, building: Building) -> void:
	if building.claimant == 0:
		return
	var banner := building.find(Kind.BANNER)
	var claimants := 0
	var defenders := 0
	for id in world.players:
		if banner == null or world.combat.fighters[id].is_down() \
				or world.combat.fighters[id].position.distance_to(building.center_of(banner)) > num("claim_range"):
			continue
		var side := guild_id(world, id)
		claimants += int(side == building.claimant)
		defenders += int(side == building.guild and side != 0)
	if banner:
		# Maaşlı asker de fiilî varlıktır (B15).
		claimants += world.soldiers.holding(world, building.claimant, building.center_of(banner), num("claim_range"))
		if building.guild != 0:
			defenders += world.soldiers.holding(world, building.guild, building.center_of(banner), num("claim_range"))
	if claimants > 0 and defenders == 0:
		building.claim_ticks += SECOND
	elif claimants == 0:
		building.claim_ticks -= SECOND * 2
	if building.claim_ticks < 0:
		building.claimant = 0
		building.revision += 1
	elif building.claim_ticks >= CombatRules.to_ticks(num("claim_s")):
		var loser := building.guild
		building.guild = building.claimant
		building.claimant = 0
		building.claim_ticks = 0
		building.is_abandoned = false
		building.unpaid_ticks = 0
		_note_owner(building, building.guild, world.climate.days)
		building.revision += 1
		world.society.hall.tell_guild(world, loser, Note.BANNER_LOST)
		world.society.hall.tell_guild(world, building.guild, Note.BANNER_TAKEN)


## Dağılan loncanın yapıları sahipsiz kalır.
func orphan(guild: int) -> void:
	for building: Building in all.values():
		if building.guild == guild:
			building.guild = 0
			building.is_abandoned = true
			building.revision += 1


func _note_owner(building: Building, guild: int, day: int) -> void:
	var owner := Building.Owner.new()
	owner.guild = guild
	owner.day = day
	building.history.append(owner)


## Yeni yapının köşesi: karakterin önü, zeminin en yüksek yerine oturur.
func plan(s: FighterState) -> Building:
	var building := Building.new()
	building.yaw = s.yaw
	building.origin = s.position + s.forward() * 1.7
	var top := -INF
	for corner: Vector3 in _corners(building, Vector4i.ZERO):
		top = maxf(top, _arena.base_height(corner.x, corner.z))
	building.origin.y = top + 0.12
	return building


static func _corners(building: Building, slot: Vector4i) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			found.append(building.to_world(Piece.place_of(slot) + Vector3(x, 0, z) * Piece.CELL))
	return found


## Temelin altı dolu, üstü açık mı; dünyanın kendi engellerine oturmaz.
func _is_level(building: Building, slot: Vector4i) -> bool:
	for corner in _corners(building, slot):
		var ground := _arena.base_height(corner.x, corner.z)
		if ground > building.origin.y + 0.1 or ground < building.origin.y - 1.1:
			return false
		var box := _arena.box_at(Vector3(corner.x, ground + 0.8, corner.z), 0.4)
		if box and not box.owner is Piece:
			return false
	return true


## B15 uygun konum: yerleşim, ruh bağı, kamp yuvası ve başka yapılardan uzak.
func _may_settle(world: GameWorld, at: Vector3) -> bool:
	var layout := world.layout
	if maxf(absf(at.x), absf(at.z)) > _arena.half_extent - 20.0 or layout.station_near(at, num("town_distance")) >= 0:
		return false
	if layout.bind_points.any(func(point: RegionLayout.BindPoint) -> bool: return point.position.distance_to(at) < num("clearance")):
		return false
	if layout.camps.any(func(camp: RegionLayout.Camp) -> bool: return camp.spots[0].distance_to(at) < num("clearance")):
		return false
	return not all.values().any(func(one: Building) -> bool: return one.origin.distance_to(at) < num("spacing"))


func _forget_if_empty(building: Building) -> void:
	if building.pieces.is_empty() and building.rubble.is_empty():
		all.erase(building.id)


## Sancakta görünen (B15, 9.65).
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var id: int = world.players.find_key(player)
	var building := banner_of(world, id)
	if building == null:
		return {}
	var mine := guild_id(world, id)
	var guild := world.society.hall.guilds.of(player.account)
	return {
		"mine": building.guild == mine and mine != 0, "guild": mine != 0, "abandoned": building.is_abandoned,
		"size": building.pieces.size(), "upkeep": upkeep(building), "funds": int(building.funds), "purse": guild.purse if guild else 0,
		"unpaid": float(building.unpaid_ticks) / _day, "claimed": building.claimant != 0, "claiming": building.claimant == mine and mine != 0,
		"left": maxi(0, int(num("claim_s")) - building.claim_ticks / SECOND), "cost": int(num("claim_cost")),
		# Sahibin adı yalnızca kendi üyelerine görünür (12.6); geçmişte el değiştirme günleri herkese açıktır.
		"history": building.history.map(func(one: Building.Owner) -> Array: return [one.day, one.guild == mine]),
	}


func to_data() -> Array:
	return all.values().map(func(one: Building) -> Dictionary:
		return {"id": one.id, "guild": one.guild, "at": [one.origin.x, one.origin.y, one.origin.z], "yaw": one.yaw, "funds": one.funds,
				"unpaid": one.unpaid_ticks, "abandoned": one.is_abandoned, "claimant": one.claimant, "claim": one.claim_ticks,
				"history": one.history.map(func(o: Building.Owner) -> Array: return [o.guild, o.day]),
				"rubble": one.rubble.map(func(r: Building.Rubble) -> Array:
					return [r.position.x, r.position.y, r.position.z, r.yaw, Piece.STUFFS[r.stuff], r.left]),
				"pieces": one.pieces.values().map(func(p: Piece) -> Dictionary:
					var row := {"kind": Piece.KEYS[p.kind], "stuff": Piece.STUFFS[p.stuff], "slot": [p.slot.x, p.slot.y, p.slot.z, p.slot.w],
							"turn": p.turn, "durability": p.durability, "ceiling": p.ceiling, "patches": p.patches, "open": p.is_open, "forced": p.is_forced,
							"fuel": p.fuel, "burning": p.is_burning}
					if p.chest:
						row["chest"] = ItemData.write_all(p.chest.bag)
					return row)})


func apply_data(rows: Array, world: GameWorld) -> void:
	for row: Dictionary in rows:
		var one := Building.new()
		one.id = int(row.id)
		_next_id = maxi(_next_id, one.id + 1)
		one.guild = int(row.guild)
		one.origin = Vector3(row.at[0], row.at[1], row.at[2])
		one.yaw = row.yaw
		one.funds = row.funds
		one.unpaid_ticks = int(row.unpaid)
		one.is_abandoned = row.abandoned
		one.claimant = int(row.claimant)
		one.claim_ticks = int(row.claim)
		for line: Array in row.history:
			_note_owner(one, int(line[0]), int(line[1]))
		for line: Dictionary in row.pieces:
			var piece := Piece.new()
			piece.kind = Piece.KEYS.find(line.kind) as Kind
			piece.stuff = Piece.STUFFS.find(line.stuff) as Stuff
			piece.slot = Vector4i(int(line.slot[0]), int(line.slot[1]), int(line.slot[2]), int(line.slot[3]))
			piece.turn = int(line.turn)
			piece.durability = line.durability
			piece.ceiling = line.ceiling
			piece.patches = int(line.patches)
			piece.is_open = line.open
			piece.is_forced = line.forced
			piece.fuel = line.get("fuel", 1.0)
			piece.is_burning = line.get("burning", false)
			piece.heat = float(piece.is_burning)
			if piece.kind == Kind.CHEST:
				piece.chest = world.new_chest("building.chest")
				for item in ItemData.read_all(line.get("chest", []), ItemCatalog.shared(_balance)):
					if item and piece.chest.fits(item.def, item.cell):
						piece.chest.bag.append(item)
			one.add(piece, _arena)
		for line: Array in row.rubble:
			var rubble := Building.Rubble.new()
			rubble.position = Vector3(line[0], line[1], line[2])
			rubble.yaw = line[3]
			rubble.stuff = Piece.STUFFS.find(line[4]) as Stuff
			rubble.left = int(line[5])
			one.add_rubble(rubble, _arena)
		all[one.id] = one


## İstemci: sunucudan gelen hâli eskisinin yerine koyar.
func accept(incoming: Building) -> void:
	if all.has(incoming.id):
		all[incoming.id].vanish(_arena)
		all.erase(incoming.id)
	if incoming.pieces.is_empty() and incoming.rubble.is_empty():
		return
	for slot in incoming.pieces:
		incoming.raise(incoming.pieces[slot], _arena)
	for one in incoming.rubble:
		one.box = _arena.add_box(one.position + Vector3.UP * 0.4, Vector3(2.0, 0.9, 1.1), one.yaw, "piece")
	all[incoming.id] = incoming
