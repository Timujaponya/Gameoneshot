class_name Creatures
extends RefCounted
## Bölgenin yaratıkları: yuvalardaki yerler, doğuş pencereleri ve ölünce düşen ganimet (B18, B10).

## Yaratıklar oyuncularla aynı numara uzayını kullanır; her yuva yerinin numarası sabittir.
const FIRST_ID := 1000
const PARTY := -1
const NEVER := 1 << 40

class Spot:
	var id := 0
	var creature := ""
	var home := Vector3.ZERO
	var brain: CreatureBrain
	var is_alive := false
	## Ölü beden kalkınca 0.
	var body_until := 0
	var born_at := 0
	## Zindandaysa RegionLayout.lairs sırası, değilse -1.
	var lair := -1


var spots: Array[Spot] = []
## RegionLayout.camps sırası -> yuvanın ilk yeri.
var _nests: PackedInt32Array = []
var senses: Senses
## Zindan özleri; Dungeons kurulurken kendini yazar.
var dungeons: Dungeons
## Dönüş süresi ve açlık mevsime uyar (B18); verilmezse uymaz.
var climate: Climate

var _balance: Node
var _combat: CombatWorld
var _objects: WorldObjects
var _random: RandomNumberGenerator
var _body_ticks := 0
var _sleep_range := 0.0
var _strike_gap := 0
## Oyuncu numarası -> bir sonraki yaratık vuruşunun başlayabileceği adım.
var _next_strike: Dictionary[int, int] = {}


func _init(balance: Node, layout: RegionLayout, combat: CombatWorld, objects: WorldObjects,
		random: RandomNumberGenerator) -> void:
	_balance = balance
	_combat = combat
	_objects = objects
	_random = random
	_body_ticks = CombatRules.to_ticks(balance.num("creatures.body_s"))
	_sleep_range = balance.num("creatures.sleep_range")
	_strike_gap = CombatRules.to_ticks(balance.num("creatures.strike_gap_s"))
	for camp in layout.camps:
		_nests.append(spots.size())
		for spot in _add_spots(camp):
			_give_birth(spot)
	_nests.append(spots.size())
	# Kapalı zindanınkiler yalnızca zindan açılınca doğar.
	for lair in layout.lairs:
		for camp in lair.camps:
			for spot in _add_spots(camp):
				spot.born_at = NEVER


func _add_spots(camp: RegionLayout.Camp) -> Array[Spot]:
	var added: Array[Spot] = []
	for home in camp.spots:
		var spot := Spot.new()
		spot.id = FIRST_ID + spots.size()
		spot.creature = camp.creature
		spot.home = home
		spot.lair = camp.lair
		spots.append(spot)
		added.append(spot)
	return added


## Kapalı zindanı doldurur: kapasite düştükçe olağan yaratık azalır, boss hep vardır (B18).
func fill(lair: int, share: float) -> void:
	var mine := spots.filter(func(spot: Spot) -> bool: return spot.lair == lair)
	var common := mine.filter(_is_common)
	var kept := ceili(common.size() * share)
	for spot: Spot in mine:
		if not _is_common(spot) or common.find(spot) < kept:
			_give_birth(spot)


## Kapanan zindanın yaratıkları kalkar.
func clear(lair: int) -> void:
	for i in spots.size():
		if spots[i].lair == lair and (spots[i].is_alive or spots[i].body_until > 0):
			keep_dead(i, NEVER)


## Yaratıkların bu adımdaki girdilerini ekler. Yuvasındaki yaratık, çevresinde oyuncu yoksa uyur.
func think(inputs: Dictionary[int, CombatInput], players: Array[FighterState]) -> void:
	var hunger := climate.factor("hunger") if climate else 1.0
	for spot in spots:
		if not spot.is_alive:
			continue
		var me := _combat.fighters[spot.id]
		if spot.brain.is_away(me) or _is_any_near(players, me.position):
			# Aynı oyuncuya vuruşlar arasında boşluk vardır: kalabalık da okunabilir kalır (B2 Okunabilirlik).
			spot.brain.senses = senses
			spot.brain.hunger = hunger if _is_common(spot) else 1.0
			var may_strike: bool = _combat.tick >= _next_strike.get(spot.brain.target_id, 0)
			var input := spot.brain.think(me, _combat.defs[spot.id], players, _combat.arena, may_strike)
			inputs[spot.id] = input
			if input.buttons & CreatureBrain.STRIKES:
				_next_strike[spot.brain.target_id] = _combat.tick + _strike_gap


func _is_any_near(players: Array[FighterState], at: Vector3) -> bool:
	for s in players:
		if s.position.distance_squared_to(at) < _sleep_range * _sleep_range:
			return true
	return false


func after_step(events: Array[CombatEvent], players: Array[FighterState]) -> void:
	for event in events:
		if event.type != CombatEvent.Type.DIED or event.target < FIRST_ID \
				or event.target >= FIRST_ID + spots.size():
			continue
		var spot := spots[event.target - FIRST_ID]
		if spot.is_alive:
			_fall(spot)
	for spot in spots:
		if spot.is_alive:
			continue
		if spot.body_until > 0 and _combat.tick >= spot.body_until:
			spot.body_until = 0
			_combat.remove_fighter(spot.id)
		if spot.body_until == 0 and _combat.tick >= spot.born_at and _is_clear(spot, players) \
				and (spot.lair < 0 or dungeons.may_be_born(spot.lair)):
			if spot.lair >= 0:
				dungeons.born(spot.lair)
			_give_birth(spot)


## Yuvada canlı yaratık var mı. nest: RegionLayout.camps sırası.
func is_nest_alive(nest: int) -> bool:
	return spots.slice(_nests[nest], _nests[nest + 1]).any(func(spot: Spot) -> bool: return spot.is_alive)


## Ölü yuva yaratıkları beklemeden doğar (Admin); zindanlarınki Dungeons'a kalır.
func wake_all() -> void:
	for spot in spots:
		if not spot.is_alive and spot.lair < 0:
			_give_birth(spot)


## Kayıttan dönen dünyada bu yuva yerinin yaratığı ölüdür; born_at'te doğar.
func keep_dead(index: int, born_at: int) -> void:
	var spot := spots[index]
	spot.is_alive = false
	spot.body_until = 0
	spot.born_at = born_at
	_combat.remove_fighter(spot.id)


## Ganimet önceliksiz, fiziksel olarak dağılır (B10). Hesaba kaç kişinin savaştığı girmez.
func _fall(spot: Spot) -> void:
	spot.is_alive = false
	spot.body_until = _combat.tick + _body_ticks
	var window: Vector2 = _balance.num_range("creatures.%s.respawn_s" % spot.creature)
	var pace := climate.factor("respawn") if climate and _is_common(spot) else 1.0
	spot.born_at = _combat.tick + CombatRules.to_ticks(_random.randf_range(window.x, window.y) * pace)
	spill(spot.creature, spot.id, dungeons.share_in(spot.lair) if spot.lair >= 0 else 1.0)


## Ölenin ganimetini çevresine saçar. Dünya olaylarının yaratıkları da kullanır.
func spill(creature: String, id: int, share: float = 1.0) -> void:
	var s := _combat.fighters[id]
	var pool: String = _balance.text("creatures.%s.pool" % creature)
	var items := LootRules.roll(_balance, pool, _combat.defs[id], _combat.zone_damage[id], _random, share)
	for i in items.size():
		var angle := TAU * i / items.size() + s.yaw
		var at := s.position + Vector3(cos(angle), 0, sin(angle)) * (0.7 + 0.12 * items.size())
		at = _combat.arena.push_out(at, 0.3, 1.0)
		at.y = _combat.arena.ground_height(at + Vector3.UP * 0.5)
		_objects.drop_item(items[i], at, _combat.tick)


## Bossun doğuş penceresi ve gücü mevsimle değişmez (B18).
func _is_common(spot: Spot) -> bool:
	return _balance.num("creatures.%s.needs_absence" % spot.creature) > 0.0


func _is_clear(spot: Spot, players: Array[FighterState]) -> bool:
	var needed: float = _balance.num("creatures.%s.needs_absence" % spot.creature)
	return not players.any(func(s: FighterState) -> bool: return s.position.distance_to(spot.home) < needed)


func _give_birth(spot: Spot) -> void:
	spot.is_alive = true
	spot.body_until = 0
	spot.brain = CreatureBrain.new(_balance, spot.creature, spot.home, _random)
	_combat.add_fighter(spot.id, FighterDef.load_from(_balance, spot.creature), spot.home, _random.randf_range(-PI, PI))
	_combat.fighters[spot.id].party = PARTY
