class_name Domains
extends RefCounted
## Inner Domain (B7): oyuncunun cep evreni; tek tam güvenli alan. Sahibi içerideyken var olan boş bir odada açılır,
## çıkan girdiği dış konuma döner (10.36). Davet bağlantı süresince geçerlidir; kayda girmez.

## RegionLayout.rooms sırası -> sahibinin numarası; boşsa 0.
var owners: PackedInt32Array = []

## Odanın basamağı (HomePlan). Kapı açılırken sahibinin genel seviyesinden belli olur, içeride değişmez (V-117).
var tiers: PackedInt32Array = []

var _layout: RegionLayout
var _grows_at: Array = []
var _company_range := 0.0


func _init(balance: Node, layout: RegionLayout) -> void:
	_layout = layout
	owners.resize(layout.rooms.size())
	tiers.resize(layout.rooms.size())
	_grows_at = balance.list("domain.grows_at")
	_company_range = balance.num("domain.company_range")


func room_of(owner_id: int) -> int:
	return owners.find(owner_id)


## Genel seviyenin açtığı basamak.
func tier_at(level: int) -> int:
	return _grows_at.filter(func(from: float) -> bool: return level >= int(from)).size()


## Davetli ziyaretçiler dahil, bu odadakiler.
func people_in(room: int, players: Dictionary[int, WorldPlayer]) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for id in players:
		if players[id].room == room:
			found.append(id)
	return found


## Bu oyuncunun şu an girebileceği başkalarının alanları.
func open_to(id: int, players: Dictionary[int, WorldPlayer]) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for owner_id in owners:
		if owner_id != 0 and owner_id != id and players.has(owner_id) and players[owner_id].guests.has(id):
			found.append(owner_id)
	return found


## Kendi alanını açar ya da başkasınınkine girer. Yanındaki davetliler sahibiyle birlikte girer. Yer yoksa false.
func enter(id: int, owner_id: int, world: GameWorld) -> bool:
	var room := room_of(owner_id)
	if owner_id != id and (room < 0 or not world.players[owner_id].guests.has(id)):
		return false
	if room < 0:
		room = owners.find(0)
		if room < 0:
			return false
		owners[room] = owner_id
		_build(room, world)
	var door := world.combat.fighters[id].position
	_move_in(id, room, world)
	if owner_id == id:
		for guest: int in world.players[id].guests:
			if world.players.has(guest) and world.players[guest].room < 0 and may_travel(world.combat.fighters[guest]) \
					and world.combat.fighters[guest].position.distance_to(door) < _company_range:
				_move_in(guest, room, world)
	return true


func _build(room: int, world: GameWorld) -> void:
	var player := world.players[owners[room]]
	tiers[room] = tier_at(player.growth.general_level(world.experience.book, player.chart.xp))
	_layout.furnish(room, tiers[room])
	if tiers[room] > player.home_tier:
		player.home_tier = tiers[room]
		player.tell(WorldPlayer.Note.DOMAIN_GROWN, null, tiers[room])


## Sahibi çıkınca alan kapanır; konuklar da kendi girdikleri yere döner.
func leave(id: int, world: GameWorld) -> void:
	var player := world.players[id]
	if player.room < 0:
		return
	var room := player.room
	place(world, id, player.outside, player.outside_yaw)
	player.room = -1
	if room < owners.size() and owners[room] == id:
		for guest in people_in(room, world.players):
			leave(guest, world)
		owners[room] = 0


func _move_in(id: int, room: int, world: GameWorld) -> void:
	var plan := HomePlan.of(tiers[room])
	var at := plan.entry if owners[room] == id else plan.guests
	move_in(id, room, _layout.rooms[room] + at + Vector3(-1.5 + people_in(room, world.players).size() % 4, 0, 0), world)
	world.players[id].is_home_changed = true


## Anı Duvarı (V-117): dünyada ilk araştırdıkları ve hikâyesinin bitmiş bölümleri. Konuk da okur.
func memories(world: GameWorld, reader: WorldPlayer) -> Dictionary:
	var player := world.players[owners[reader.room]]
	var found: Array = []
	for place in world.maps.firsts:
		if world.maps.firsts[place].accounts.has(player.account):
			found.append([place, world.maps.firsts[place].day, world.maps.firsts[place].accounts.size()])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return {"owner": player.number, "path": player.growth.path, "level": player.growth.general_level(world.experience.book, player.chart.xp),
			"firsts": found, "chapters": world.story.chapters_done(player.tale), "choices": player.tale.choices}


## Odadakilere giden hâli; istemci odayı buna göre kurar.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	return {"room": player.room, "tier": tiers[player.room], "owner": owners[player.room],
			"path": world.players[owners[player.room]].growth.path}


## Oyuncuyu bir odaya (Inner Domain ya da zindan) alır ve girdiği yeri anımsar.
func move_in(id: int, room: int, at: Vector3, world: GameWorld) -> void:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	player.outside = s.position
	player.outside_yaw = s.yaw
	player.room = room
	place(world, id, at, 0.0)


static func may_travel(s: FighterState) -> bool:
	return not s.is_down() and not s.in_combat() and s.mark & FighterState.Mark.HELD == 0


## Yer değiştiren oyuncunun canı, yarası ve üşümesi aynı kalır.
static func place(world: GameWorld, id: int, at: Vector3, yaw: float) -> void:
	var s := world.combat.fighters[id]
	s.position = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	s.velocity = Vector3.ZERO
	s.yaw = yaw
	s.channel_tick = 0
	s.channel_length = 0
	if world.combat.history:
		world.combat.history.forget(id)
	world.players[id].open_station = -1
	world.players[id].open_tent = 0
	world.players[id].open_worker = 0
	world.players[id].is_stall_changed = true
