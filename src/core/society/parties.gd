class_name Parties
extends RefCounted
## Oyuncuların kurduğu gruplar ve grubun birbirinden haberi (10.17). Yakın ve önü açık üyelerin yeri bilinir; uzaklaşanın,
## kopanın ya da Inner Domain'e girenin yalnızca son bilinen yeri kalır. Kayda girmez.

const Note := WorldPlayer.Note
const EVERY_TICKS := 30

class Party:
	var id := 0
	## Kalıcı numaralar; ilki öncüdür.
	var members: PackedInt32Array = []


class Companion:
	## Bir üyenin öteki hakkında bildiği.
	var number := 0
	var at := Vector2.ZERO
	## Son bilinen yerin adımı; hiç bilinmediyse -1.
	var seen_tick := -1
	var is_live := false
	## Yerin yaşı, saniye; istemcide dolar.
	var age := 0


var all: Dictionary[int, Party] = {}
## Çağrılan -> [çağıran, bitiş adımı].
var asks: Dictionary[int, Array] = {}

var _max := 0
var _ask_range := 0.0
var _ask_ticks := 0
var _range := 0.0
var _dark := 0.0
var _absent := 0
var _biomes: Dictionary = {}
## Numara -> bağlantısının koptuğu adım.
var _gone: Dictionary[int, int] = {}


func _init(balance: Node) -> void:
	_max = int(balance.num("party.max"))
	_ask_range = balance.num("party.ask_range")
	_ask_ticks = CombatRules.to_ticks(balance.num("party.ask_s"))
	_range = balance.num("party.range")
	_dark = balance.num("party.dark")
	_absent = CombatRules.to_ticks(balance.num("party.absent_s"))
	for biome: String in balance.keys("party.biomes"):
		_biomes[biome] = balance.num("party.biomes." + biome)


func of(number: int) -> Party:
	for party: Party in all.values():
		if party.members.has(number):
			return party
	return null


func step(world: GameWorld) -> void:
	var tick := world.combat.tick
	if tick % EVERY_TICKS != 0:
		return
	for number: int in asks.keys():
		if asks[number][1] < tick:
			asks.erase(number)
	for party: Party in all.values():
		for number: int in Array(party.members):
			if world.players.has(number):
				_gone.erase(number)
			elif tick - _gone.get_or_add(number, tick) > _absent:
				_remove(world, party, number)
	for id in world.players:
		_look_around(world, id)


## Yakındakini gruba çağırır; o seni zaten çağırdıysa kabul eder.
func ask(world: GameWorld, id: int, other: int) -> bool:
	var player := world.players[id]
	if other == id or not world.players.has(other) or world.combat.fighters[other].is_down() \
			or world.combat.fighters[id].position.distance_to(world.combat.fighters[other].position) > _ask_range:
		return false
	# Dost ateşi dövüşün ortasında değişmesin.
	if world.combat.fighters[id].in_combat() or world.combat.fighters[other].in_combat():
		player.tell(Note.PARTY_BUSY)
		return false
	var mine := of(id)
	var theirs := of(other)
	if mine and mine == theirs:
		return false
	if asks.has(id) and asks[id][0] == other:
		if mine:
			player.tell(Note.PARTY_OTHER)
			return false
		if theirs == null:
			theirs = _found(other)
		if theirs.members.size() >= _max:
			player.tell(Note.PARTY_FULL)
			return false
		asks.erase(id)
		join(world, theirs, id)
		return true
	if theirs:
		player.tell(Note.PARTY_OTHER)
		return false
	if mine and mine.members.size() >= _max:
		player.tell(Note.PARTY_FULL)
		return false
	asks[other] = [id, world.combat.tick + _ask_ticks]
	player.tell(Note.PARTY_ASK_SENT, null, other)
	world.players[other].tell(Note.PARTY_ASKED, null, id)
	return true


## Sunucu seçeneği: herkes aynı grupta.
func join_everyone(world: GameWorld, id: int) -> void:
	if of(id) == null:
		join(world, all.values()[0] if not all.is_empty() else _found(id), id)


func join(world: GameWorld, party: Party, id: int) -> void:
	if not party.members.has(id):
		party.members.append(id)
	for number in party.members:
		_sync(world, number)
		if world.players.has(number):
			world.players[number].tell(Note.PARTY_JOINED, null, id)


func leave(world: GameWorld, id: int) -> bool:
	var party := of(id)
	if party == null:
		return false
	if world.combat.fighters[id].in_combat():
		world.players[id].tell(Note.PARTY_BUSY)
		return false
	_remove(world, party, id)
	return true


## Yalnızca öncü birini çıkarabilir.
func dismiss(world: GameWorld, id: int, number: int) -> bool:
	var party := of(id)
	if party == null or party.members[0] != id or number == id or not party.members.has(number):
		return false
	if world.players.has(number) and world.combat.fighters[number].in_combat():
		world.players[id].tell(Note.PARTY_BUSY)
		return false
	_remove(world, party, number)
	return true


## Dünyaya giren oyuncunun savaşçısına grubunu yazar.
func _sync(world: GameWorld, number: int) -> void:
	if world.combat.fighters.has(number):
		var party := of(number)
		world.combat.fighters[number].party = party.id if party else 0


func welcome(world: GameWorld, id: int) -> void:
	_sync(world, id)


func _found(number: int) -> Party:
	var party := Party.new()
	party.id = 1
	while all.has(party.id):
		party.id += 1
	party.members = [number]
	all[party.id] = party
	return party


func _remove(world: GameWorld, party: Party, number: int) -> void:
	for one in party.members:
		if world.players.has(one):
			world.players[one].tell(Note.PARTY_LEFT, null, number)
	party.members.remove_at(party.members.find(number))
	_gone.erase(number)
	_sync(world, number)
	if world.players.has(number):
		world.players[number].companions.clear()
	if party.members.size() < 2:
		all.erase(party.id)
		for one in party.members:
			_sync(world, one)
			if world.players.has(one):
				world.players[one].companions.clear()


func _look_around(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	var party := of(id)
	if party == null:
		player.companions.clear()
		return
	for number: int in player.companions.keys():
		if not party.members.has(number):
			player.companions.erase(number)
	for number in party.members:
		if number == id:
			continue
		var one: Companion = player.companions.get_or_add(number, Companion.new())
		one.number = number
		one.is_live = is_in_touch(world, id, number)
		if one.is_live:
			var at := world.combat.fighters[number].position
			one.at = Vector2(at.x, at.z).round()
			one.seen_tick = world.combat.tick


## Haber menzili: mesafe, iki ucun arazisi ve havası, karanlık belirler (10.17).
func is_in_touch(world: GameWorld, id: int, other: int) -> bool:
	if not world.players.has(other) or world.players[id].room != world.players[other].room:
		return false
	var a := world.combat.fighters[id].position
	var b := world.combat.fighters[other].position
	if world.players[id].room >= 0:
		return true
	var reach := _range * minf(_biomes.get(world.layout.biome_at(a), 1.0), _biomes.get(world.layout.biome_at(b), 1.0))
	reach *= minf(world.climate.sky_at(world.layout, a).sight, world.climate.sky_at(world.layout, b).sight)
	return a.distance_to(b) < reach * lerpf(1.0, _dark, world.climate.darkness())
