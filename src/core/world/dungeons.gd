class_name Dungeons
extends RefCounted
## Zindanlar (B7 Zindan özü, B18 Zindanlar). Açık zindana yürüyerek girilir, paylaşılır; özü doğumlarla tükenir ve
## zamanla yenilenir. Kapalı zindan, bir zindan özüyle kapısında açılır; yalnızca açanın yanındaki grup girer.
## Zindan özü eşyasında durability enerjiyi (yenilenir), ceiling bütünlüğü (geri gelmez) tutar.

const Note := WorldPlayer.Note
const REFRESH := 600
const GATE: Array[String] = ["rift"]
const DESCENT: Array[String] = ["descent"]

class Hall:
	## Kapalı zindanın şu anki hâli; açık değilse left 0'dır.
	var left := 0
	var empty_for := 0
	## Özün bütünlüğünden gelen yaratık ve ganimet kapasitesi.
	var share := 1.0
	## Girebilen hesaplar; ilki açandır.
	var members: Array[String] = []
	## Hikâye mekânı nereden açıldıysa: içeride kalan eşya oraya çıkar.
	var mouth := Vector3.INF


## RegionLayout.lairs sırası -> kapalı zindan; açık zindanda null.
var halls: Array[Hall] = []
## RegionLayout.lairs sırası -> açık zindanın özünde kalan enerji, 0-1.
var energy: PackedFloat32Array = []

var _balance: Node
var _layout: RegionLayout
var _creatures: Creatures
var _birth_cost := 0.0
var _regen := 0.0
var _rest_step := 0.0
var _least := 0.0
var _opening_cost := 0.0
var _wear := 0.0
var _life := 0
var _empty_ticks := 0
var _party_max := 0
var _company_range := 0.0
var _tale_people := 0
## Oyuncu -> hâlini okuduğu açık zindan.
var _told: Dictionary[int, int] = {}


func _init(balance: Node, layout: RegionLayout, creatures: Creatures) -> void:
	_balance = balance
	_layout = layout
	_creatures = creatures
	_birth_cost = balance.num("dungeon.birth_cost")
	_regen = CombatRules.DT / balance.num("dungeon.refill_s")
	_rest_step = REFRESH * CombatRules.DT / balance.num("dungeon.essence_rest_s")
	_least = balance.num("dungeon.least_share")
	_opening_cost = balance.num("dungeon.opening_cost")
	_wear = balance.num("dungeon.integrity_cost")
	_life = CombatRules.to_ticks(balance.num("dungeon.life_s"))
	_empty_ticks = CombatRules.to_ticks(balance.num("dungeon.empty_s"))
	_party_max = int(balance.num("dungeon.party_max"))
	_company_range = balance.num("dungeon.company_range")
	_tale_people = int(balance.num("story.hall_people"))
	for lair in layout.lairs:
		halls.append(Hall.new() if lair.is_closed() else null)
		energy.append(1.0)
	creatures.dungeons = self


## Bu bütünlükteki özün açacağı zindanın kapasitesi.
static func share_of(integrity: float, balance: Node) -> float:
	return lerpf(balance.num("dungeon.least_share"), 1.0, clampf(integrity, 0.0, 1.0))


## Yaratığın doğabilmesi ve ganimetinin payı: tükenen zindan az doğurur, az verir (B18).
func share_in(lair: int) -> float:
	return halls[lair].share if halls[lair] else lerpf(_least, 1.0, energy[lair])


## Açık zindanın yaratığı yalnızca özde güç varsa yeniden doğar; kapalı zindanda ölen dönmez.
func may_be_born(lair: int) -> bool:
	return halls[lair] == null and energy[lair] >= _birth_cost


func born(lair: int) -> void:
	energy[lair] = maxf(0.0, energy[lair] - _birth_cost)


func is_open(lair: int) -> bool:
	return halls[lair] != null and halls[lair].left > 0


func step(world: GameWorld) -> void:
	for i in halls.size():
		var hall := halls[i]
		if hall == null:
			energy[i] = minf(1.0, energy[i] + _regen)
			continue
		if hall.left == 0:
			continue
		hall.left -= 1
		hall.empty_for = hall.empty_for + 1 if people_in(world, i).is_empty() else 0
		if hall.left == 0 or hall.empty_for >= _empty_ticks:
			close(world, i)
	if world.combat.tick % 30 == 0:
		_read_state(world)
	if world.combat.tick % REFRESH == 0:
		_rest_essences(world)
		world.economy.refresh_stalls(world, "rift")
		world.economy.refresh_stalls(world, "descent")


## Taşınan ve kişisel depodaki özler dinlenir.
func _rest_essences(world: GameWorld) -> void:
	for player: WorldPlayer in world.players.values():
		for item: Item in player.inventory.bag + player.vault.bag:
			if item.def.opens_dungeon and item.durability < 1.0:
				item.durability = minf(1.0, item.durability + _rest_step)
				player.is_changed = true


## Açık zindanın gücü, daha girişinde anlaşılır (B18: oyuncu özün durumunu önceden anlayabilir).
func _read_state(world: GameWorld) -> void:
	for id: int in world.players:
		var here := -1
		for i in _layout.lairs.size():
			if halls[i] == null and world.combat.fighters[id].position.distance_to(_layout.lairs[i].position) < _layout.lairs[i].radius:
				here = i
		if here >= 0 and _told.get(id, -1) != here:
			world.players[id].tell(Note.LAIR_STATE, null, roundi(energy[here] * 100.0))
		_told[id] = here


func act(world: GameWorld, id: int, op: GameWorld.Op, bag_index: int) -> bool:
	var s := world.combat.fighters[id]
	var descent := _layout.station_near(s.position, _balance.num("stations.reach"), DESCENT) if op == GameWorld.Op.ENTER_DUNGEON else -1
	if descent >= 0:
		return descend(world, id, _layout.lairs[_layout.stations[descent].lair].name)
	var station := _layout.station_near(s.position, _balance.num("stations.reach"), GATE)
	if station < 0 or not Domains.may_travel(s) or world.players[id].room >= 0:
		return false
	var lair := _layout.stations[station].lair
	return open(world, id, lair, bag_index) if op == GameWorld.Op.OPEN_DUNGEON else _join(world, id, lair)


## Özü harcar ve zindanı kurar; açan, yanındaki grup üyeleriyle birlikte girer.
func open(world: GameWorld, id: int, lair: int, bag_index: int) -> bool:
	var player := world.players[id]
	var item := player.inventory.in_bag(bag_index)
	var hall := halls[lair]
	if item == null or not item.def.opens_dungeon:
		return false
	if hall.left > 0:
		player.tell(Note.DUNGEON_BUSY)
		return false
	if item.durability < _opening_cost:
		player.tell(Note.DUNGEON_WEAK, null, roundi(item.durability * 100.0))
		return false
	hall.share = share_of(item.ceiling, _balance)
	hall.left = _life
	hall.empty_for = 0
	hall.members.clear()
	item.durability -= _opening_cost
	item.ceiling -= _wear
	if item.ceiling < 0.01:
		player.inventory.remove_from_bag(bag_index, 1)
		player.tell(Note.DUNGEON_SPENT, item.def)
	world.sync_gear(id)
	_creatures.fill(lair, hall.share)
	var door := world.combat.fighters[id].position
	var party := world.combat.fighters[id].party
	hall.members.append(player.account)
	for other: int in world.players:
		if other != id and party != 0 and world.combat.fighters[other].party == party and hall.members.size() < _party_max:
			hall.members.append(world.players[other].account)
	for other: int in world.players.keys():
		if hall.members.has(world.players[other].account) and world.players[other].room < 0 \
				and Domains.may_travel(world.combat.fighters[other]) \
				and world.combat.fighters[other].position.distance_to(door) < _company_range:
			_move_in(world, other, lair)
	world.economy.refresh_stalls(world, "rift")
	return true


func _join(world: GameWorld, id: int, lair: int) -> bool:
	if not is_open(lair):
		return false
	if not halls[lair].members.has(world.players[id].account):
		world.players[id].tell(Note.DUNGEON_BUSY)
		return false
	_move_in(world, id, lair)
	return true


## Hikâyenin mekânına iner (V-142): çağrıldığı açık kopya varsa oraya, yoksa kendi hikâyesi buraya geldiyse boş bir
## kopyaya. Yanındaki en yakın grup üyesi de iner. Yaratıkları inenin yaşadığı adıma göredir; ganimet ve XP vermezler.
func descend(world: GameWorld, id: int, name: String) -> bool:
	var player := world.players[id]
	if player.room >= 0 or not Domains.may_travel(world.combat.fighters[id]):
		return false
	var lair := _tale_of(player, name)
	if lair >= 0:
		_move_in(world, id, lair)
		return true
	if not world.story.leads_into(player.tale, name):
		player.tell(Note.HALL_SHUT)
		return false
	lair = _free_tale(name)
	if lair < 0:
		player.tell(Note.HALL_BUSY)
		return false
	var hall := halls[lair]
	var door := world.combat.fighters[id].position
	hall.share = 0.0
	hall.left = _life
	hall.empty_for = 0
	hall.mouth = door
	hall.members.assign([player.account])
	_creatures.call_up(lair, world.story.foes_in(player.tale, name))
	_move_in(world, id, lair)
	var party := world.combat.fighters[id].party
	var near: Array[int] = []
	for other: int in world.players:
		if other != id and party != 0 and world.combat.fighters[other].party == party and world.players[other].room < 0 \
				and Domains.may_travel(world.combat.fighters[other]) and world.combat.fighters[other].position.distance_to(door) < _company_range:
			near.append(other)
	near.sort_custom(func(one: int, two: int) -> bool:
		return world.combat.fighters[one].position.distance_to(door) < world.combat.fighters[two].position.distance_to(door))
	for other in near.slice(0, _tale_people - 1):
		hall.members.append(world.players[other].account)
		_move_in(world, other, lair)
	world.economy.refresh_stalls(world, "descent")
	return true


## Oyuncunun girebildiği açık kopya; kendi açtığı önce gelir. Yoksa -1.
func _tale_of(player: WorldPlayer, name: String) -> int:
	var found := -1
	for i in halls.size():
		if _layout.lairs[i].is_tale and _layout.lairs[i].name == name and halls[i].left > 0 and halls[i].members.has(player.account):
			if halls[i].members[0] == player.account:
				return i
			found = i
	return found


func _free_tale(name: String) -> int:
	for i in halls.size():
		if _layout.lairs[i].is_tale and _layout.lairs[i].name == name and halls[i].left == 0:
			return i
	return -1


## Oyuncunun içinde olduğu hikâye mekânının lairs sırası; değilse -1.
func tale_around(player: WorldPlayer) -> int:
	return _layout.lairs.find_custom(func(one: RegionLayout.Lair) -> bool: return one.is_tale and one.room == player.room)


func _move_in(world: GameWorld, id: int, lair: int) -> void:
	var count := people_in(world, lair).size()
	var at := _layout.lairs[lair].door + Vector3(1.6 + count % 3, 0, -1.0 - count / 3)
	world.domains.move_in(id, _layout.lairs[lair].room, at, world)
	world.players[id].tell(Note.HALL_ENTERED if _layout.lairs[lair].is_tale else Note.DUNGEON_ENTERED, null, ceili(halls[lair].left * CombatRules.DT / 60.0))


func people_in(world: GameWorld, lair: int) -> PackedInt32Array:
	return world.domains.people_in(_layout.lairs[lair].room, world.players)


## Süre bitince ya da boş kalınca dağılır. İçeridekiler ve yerde kalan her şey kapının önüne döner; hiçbir eşya silinmez.
func close(world: GameWorld, lair: int) -> void:
	halls[lair].left = 0
	halls[lair].members.clear()
	for id in people_in(world, lair):
		world.domains.leave(id, world)
		world.players[id].tell(Note.DUNGEON_CLOSED)
	_creatures.clear(lair)
	for object: WorldObject in world.objects.all.values():
		object.position = outside_of(object.position, lair)
	world.economy.refresh_stalls(world, "rift")
	world.economy.refresh_stalls(world, "descent")


## Zindanın içindeki noktanın dışarıdaki karşılığı; başka yerdeki nokta değişmez. lair -1 ise bütün zindanlara bakılır.
func outside_of(at: Vector3, lair: int = -1) -> Vector3:
	var room := _layout.arena.room_at(at)
	for i in _layout.lairs.size():
		if halls[i] and room >= 0 and _layout.lairs[i].room == room and (lair < 0 or lair == i):
			var spread := (at - _layout.lairs[i].center) * 0.06
			var gate := halls[i].mouth if halls[i].mouth.is_finite() else _layout.lairs[i].position + _layout.lairs[i].facing * 2.0
			var out := _layout.arena.push_out(gate + Vector3(spread.x, 0, spread.z), 0.3, 1.0)
			out.y = _layout.arena.base_height(out.x, out.z)
			return out
	return at


## Kapının paneli: içeride kim var, ne kadar sürer.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var lair := _layout.stations[player.open_station].lair
	if _layout.lairs[lair].is_tale:
		var name := _layout.lairs[lair].name
		return {"may": world.story.leads_into(player.tale, name), "mine": _tale_of(player, name) >= 0, "full": _free_tale(name) < 0}
	var hall := halls[lair]
	return {"open": hall.left > 0, "mine": hall.members.has(player.account), "left": ceili(hall.left * CombatRules.DT),
			"inside": people_in(world, lair).size(), "share": hall.share}


func to_data() -> Dictionary:
	var rows := {}
	for i in halls.size():
		if halls[i] == null:
			rows[_layout.lairs[i].name] = energy[i]
	return rows


func apply_data(data: Dictionary) -> void:
	for i in halls.size():
		if halls[i] == null:
			energy[i] = clampf(data.get(_layout.lairs[i].name, 1.0), 0.0, 1.0)
