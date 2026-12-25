class_name Creatures
extends RefCounted
## Bölgenin yaratıkları: yuvalardaki yerler, doğuş pencereleri ve ölünce düşen ganimet (B18, B10).

## Yakınında oyuncu olmayan yuvanın savaşçısı yoktur: yaratık yaşar ve doğar ama yerini, canını ve yarasını burada bekletir.

## Yaratıklar oyuncularla aynı numara uzayını kullanır; her yuva yerinin numarası sabittir.
const FIRST_ID := 1000
const PARTY := -1
const NEVER := 1 << 40
## Uyandırma bu kadar adımda bir bakılır; bu sürede en hızlı binici wake_range ile sleep_range arasını geçemez.
const TEND_EVERY := 6
## Uyanık yuva bu kat uzaklaşılınca uyur; sınırda gidip gelen onu açıp kapatmaz.
const SLEEP_FACTOR := 1.25

class Spot:
	var id := 0
	var creature := ""
	var home := Vector3.ZERO
	var brain: CreatureBrain
	var is_alive := false
	## Canlıyken savaşçısı var mı.
	var is_awake := false
	var yaw := 0.0
	## Uyurken yaralıysa hâli.
	var hurt: Slumber
	## Ölü beden kalkınca 0.
	var body_until := 0
	var born_at := 0
	## Zindandaysa RegionLayout.lairs sırası, değilse -1.
	var lair := -1
	## RegionLayout.camps sırası; ardından kapalı zindanların yuvaları gelir.
	var nest := 0
	## Yuvadaki yeri. home, göçte onunla birlikte yürür.
	var place := Vector3.ZERO
	## Haritada olmayan fazladan yer: yalnızca kalabalıklaşan yuvada dolar (Herds).
	var is_guest := false
	## Yoldaysa göçü.
	var trek: Herds.Trek


var spots: Array[Spot] = []
## Yuva sırası -> yerleri; konuk yerleri sondadır.
var _nests: Array[Array] = []
var senses: Senses
## Zindan özleri; Dungeons kurulurken kendini yazar.
var dungeons: Dungeons
## Dönüş süresi ve açlık mevsime uyar (B18); verilmezse uymaz.
var climate: Climate
## Nüfus (B18); Herds kurulurken kendini yazar, yoksa yuva hep haritadaki sayıdadır.
var herds: Herds

var _balance: Node
var _combat: CombatWorld
var _objects: WorldObjects
var _random: RandomNumberGenerator
var _body_ticks := 0
var _sleep_range := 0.0
var _wake_range := 0.0
## Yuva sırası -> yuvanın ilk yeriyle en uzak yeri arası.
var _spread: PackedFloat32Array = []
var _strike_gap := 0
## Oyuncu numarası -> bir sonraki yaratık vuruşunun başlayabileceği adım.
var _next_strike: Dictionary[int, int] = {}
var _travellers: Array[Spot] = []


func _init(balance: Node, layout: RegionLayout, combat: CombatWorld, objects: WorldObjects,
		random: RandomNumberGenerator) -> void:
	_balance = balance
	_combat = combat
	_objects = objects
	_random = random
	_body_ticks = CombatRules.to_ticks(balance.num("creatures.body_s"))
	_sleep_range = balance.num("creatures.sleep_range")
	_wake_range = balance.num("creatures.wake_range")
	_strike_gap = CombatRules.to_ticks(balance.num("creatures.strike_gap_s"))
	for camp in layout.camps:
		for spot in _add_spots(camp):
			_give_birth(spot)
	_add_halls(layout, false)
	for nest in layout.camps.size():
		if is_free_nest(nest):
			_add_guests(nest, layout.arena)
	# En sonda: kayıt yerleri sırasıyla yazar, eskilerin sırası kaymamalı.
	_add_halls(layout, true)


## Kapalı zindanın ve hikâye mekânının yaratıkları yalnızca açılınca doğar.
func _add_halls(layout: RegionLayout, is_tale: bool) -> void:
	for lair in layout.lairs:
		if lair.is_tale == is_tale:
			for camp in lair.camps:
				for spot in _add_spots(camp):
					spot.born_at = NEVER


func _add_spots(camp: RegionLayout.Camp) -> Array[Spot]:
	var added: Array[Spot] = []
	for home in camp.spots:
		var spot := Spot.new()
		spot.id = FIRST_ID + spots.size()
		spot.creature = member_of(_balance, camp.creature, added.size())
		spot.home = home
		spot.place = home
		spot.lair = camp.lair
		spot.nest = _nests.size()
		spots.append(spot)
		added.append(spot)
	_nests.append(added)
	_spread.append(camp.spots.reduce(func(far: float, home: Vector3) -> float: return maxf(far, home.distance_to(camp.spots[0])), 0.0))
	return added


## Topluluğun index sıradaki üyesinin türü: harami çetesinde okçu da vardır.
static func member_of(balance: Node, creature: String, index: int) -> String:
	var path := "creatures.%s.mix" % creature
	if not balance.has_value(path):
		return creature
	var mix: Array = balance.list(path)
	return mix[index % mix.size()]


## Kalabalıklaşan yuvanın fazladan yerleri: ötekilerin arasında, biraz dışta. Bütün yerlerin sonuna eklenir ki numaralar kaymasın.
func _add_guests(nest: int, arena: CombatArena) -> void:
	var count := _nests[nest].size()
	var middle := Vector3.ZERO
	for spot: Spot in _nests[nest]:
		middle += spot.place / count
	for i in ceili(count * (_balance.num("herds.crowd") - 1.0)):
		var spot := Spot.new()
		spot.id = FIRST_ID + spots.size()
		spot.creature = _nests[nest][0].creature
		spot.nest = nest
		spot.is_guest = true
		var at := middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * (i * 2 + 0.5) / count) * (_spread[nest] * 0.5 + 2.2)
		at = arena.push_out(at, 0.7, 2.0)
		spot.place = Vector3(at.x, arena.base_height(at.x, at.z), at.z)
		spot.home = spot.place
		spots.append(spot)
		_nests[nest].append(spot)
		_spread[nest] = maxf(_spread[nest], spot.place.distance_to(_nests[nest][0].place))


## Nüfusu Herds'ün tuttuğu yuva: zindanda değil ve boss yuvası değil.
func is_free_nest(nest: int) -> bool:
	return _nests[nest][0].lair < 0 and _is_common(_nests[nest][0])


## Yuvanın yerleri. guests_first: önce konuklar; seyrelirken ve göçerken onlar gider.
func members(nest: int, guests_first: bool = false) -> Array[Spot]:
	var found: Array[Spot] = []
	found.assign(_nests[nest])
	if guests_first:
		found.reverse()
	return found


## Yuvanın canlı yaratıkları; yolda olanlar da yeni yuvasından sayılır.
func living(nest: int) -> int:
	var count := 0
	for spot: Spot in _nests[nest]:
		count += int(spot.is_alive)
	return count


## Doğuş penceresi süren yerler.
func awaited(nest: int) -> int:
	var count := 0
	for spot: Spot in _nests[nest]:
		count += int(not spot.is_alive and spot.born_at > _combat.tick)
	return count


# ---- Nüfus ve göç (Herds)

## Yaratık ganimet bırakmadan yuvadan ayrılır; yerine yuvada yer varsa yenisi doğabilir.
func withdraw(spot: Spot) -> void:
	_end_trek(spot)
	keep_dead(spots.find(spot), _combat.tick)


func revive(spot: Spot) -> void:
	_give_birth(spot)


## Yaratık bu yuvanındır ama önce yolu yürür.
func send(spot: Spot, trek: Herds.Trek, at: Vector3) -> void:
	_give_birth(spot)
	spot.trek = trek
	spot.home = at
	_travellers.append(spot)


func travellers() -> Array[Spot]:
	return _travellers.duplicate()


func move_home(spot: Spot, at: Vector3) -> void:
	spot.home = at
	if spot.is_awake:
		spot.brain.home = at


## Yeni yuvasına vardı.
func settle(spot: Spot) -> void:
	_end_trek(spot)
	if spot.is_awake:
		spot.brain.home = spot.home
		spot.brain.marches = false


func _end_trek(spot: Spot) -> void:
	if spot.trek:
		spot.trek = null
		spot.home = spot.place
		_travellers.erase(spot)


## Bakan olsa da uyutur (Admin).
func lull(spot: Spot) -> void:
	if spot.is_awake:
		_sleep(spot)


## Kapalı zindanı doldurur: kapasite düştükçe olağan yaratık azalır, boss hep vardır (B18).
func fill(lair: int, share: float) -> void:
	var mine := spots.filter(func(spot: Spot) -> bool: return spot.lair == lair)
	var common := mine.filter(_is_common)
	var kept := ceili(common.size() * share)
	for spot: Spot in mine:
		if not _is_common(spot) or common.find(spot) < kept:
			_give_birth(spot)
			# Açan birazdan içeridedir.
			_wake(spot)


## Hikâye mekânında bu türler belirir; bu kopyada bir kez doğmuş olan yeniden doğmaz.
func call_up(lair: int, kinds: Array[String]) -> void:
	for spot in spots:
		if spot.lair == lair and spot.creature in kinds and not spot.is_alive and spot.born_at == NEVER:
			_give_birth(spot)
			_wake(spot)


## Bu türden, o mekânda doğmuş olan herkes devrildi mi.
func are_fallen(lair: int, kind: String) -> bool:
	var mine := spots.filter(func(spot: Spot) -> bool: return spot.lair == lair and spot.creature == kind)
	return not mine.is_empty() and mine.all(func(spot: Spot) -> bool: return not spot.is_alive and spot.born_at < NEVER)


## Kapanan zindanın yaratıkları kalkar.
func clear(lair: int) -> void:
	for i in spots.size():
		if spots[i].lair == lair and (spots[i].is_alive or spots[i].born_at != NEVER):
			keep_dead(i, NEVER)


## Yaratıkların bu adımdaki girdilerini ekler. seen: görebildikleri; people: oyuncular, dumanın içindekiler dahil.
func think(inputs: Dictionary[int, CombatInput], seen: Array[FighterState], people: Array[FighterState]) -> void:
	if _combat.tick % TEND_EVERY == 0:
		tend_sleep(people)
	var hunger := climate.factor("hunger") if climate else 1.0
	for spot in spots:
		if not spot.is_awake:
			continue
		var me := _combat.fighters[spot.id]
		if spot.trek or spot.brain.is_away(me) or _is_any_near(seen, me.position):
			# Aynı oyuncuya vuruşlar arasında boşluk vardır: kalabalık da okunabilir kalır (B2 Okunabilirlik).
			spot.brain.senses = senses
			spot.brain.hunger = hunger * (herds.mood(spot.nest) if herds else 1.0) if _is_common(spot) else 1.0
			var may_strike: bool = _combat.tick >= _next_strike.get(spot.brain.target_id, 0)
			var input := spot.brain.think(me, _combat.defs[spot.id], seen, _combat.arena, may_strike)
			inputs[spot.id] = input
			if input.buttons & CreatureBrain.STRIKES:
				_next_strike[spot.brain.target_id] = _combat.tick + _strike_gap


## Yalnızca oyuncuya yakın yuvalar savaşçı olarak yaşar (docs/WORLD.md D.2). Dünya büyüdükçe yük oyuncuyla artar, yuvayla değil.
func tend_sleep(people: Array[FighterState]) -> void:
	for nest in _spread.size():
		var nearest := _nearest(people, _nests[nest][0].place) - _spread[nest]
		for spot: Spot in _nests[nest]:
			if spot.is_alive:
				_tend(spot, _nearest(people, spot.home) if spot.trek else nearest, people)
		var awake: Array[CreatureBrain] = []
		for spot: Spot in _nests[nest]:
			if spot.is_awake and spot.trek == null:
				awake.append(spot.brain)
		CreatureBrain.band(awake)


func _tend(spot: Spot, nearest: float, people: Array[FighterState]) -> void:
	if not spot.is_awake:
		if nearest < _wake_range:
			_wake(spot)
	elif nearest > _wake_range * SLEEP_FACTOR and not _is_busy(spot, people):
		_sleep(spot)


func _nearest(people: Array[FighterState], at: Vector3) -> float:
	var nearest := INF
	for s in people:
		nearest = minf(nearest, s.position.distance_to(at))
	return nearest


## Yuvasından uzaktayken yanında oyuncu olan ya da hâlâ yanan, zehirli olan yaratık uyumaz.
func _is_busy(spot: Spot, people: Array[FighterState]) -> bool:
	var me := _combat.fighters[spot.id]
	return me.is_down() or me.in_combat() \
			or people.any(func(s: FighterState) -> bool: return s.position.distance_to(me.position) < _wake_range * SLEEP_FACTOR)


func _wake(spot: Spot) -> void:
	spot.is_awake = true
	spot.brain = CreatureBrain.new(_balance, spot.creature, spot.home, _random)
	spot.brain.marches = spot.trek != null
	var s := _combat.add_fighter(spot.id, FighterDef.load_from(_balance, spot.creature), spot.home, spot.yaw)
	s.party = PARTY
	if spot.hurt:
		spot.hurt.end(_combat, spot.id)
		spot.hurt = null


## Kimse görmediği için dolaşan yaratık doğrudan yuvasına döner.
func _sleep(spot: Spot) -> void:
	spot.is_awake = false
	spot.yaw = _combat.fighters[spot.id].yaw
	spot.hurt = Slumber.begin(_combat, spot.id)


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
		if spot.body_until == 0 and _combat.tick >= spot.born_at and _has_room(spot) and _is_clear(spot, players) \
				and (spot.lair < 0 or dungeons.may_be_born(spot.lair)):
			if spot.lair >= 0:
				dungeons.born(spot.lair)
			_give_birth(spot)


func _has_room(spot: Spot) -> bool:
	if not herds:
		return not spot.is_guest
	# Konuk, yeni ölenin yerini penceresi dolmadan kapamaz (B18).
	return herds.has_room(spot.nest, awaited(spot.nest) if spot.is_guest else 0)


## Yuvada canlı yaratık var mı; yoldaki daha gelmemiştir. nest: RegionLayout.camps sırası.
func is_nest_alive(nest: int) -> bool:
	return _nests[nest].any(func(spot: Spot) -> bool: return spot.is_alive and spot.trek == null)


## Ölü yuva yaratıkları beklemeden doğar (Admin); zindanlarınki Dungeons'a kalır.
func wake_all() -> void:
	if herds:
		for herd: Herds.Herd in herds.all.values():
			herd.stock = maxf(herd.stock, herd.slots)
	for spot in spots:
		if not spot.is_alive and spot.lair < 0 and not spot.is_guest:
			_give_birth(spot)


## Kayıttan dönen dünyada bu yuva yerinin yaratığı ölüdür; born_at'te doğar.
func keep_dead(index: int, born_at: int) -> void:
	var spot := spots[index]
	spot.is_alive = false
	spot.is_awake = false
	spot.body_until = 0
	spot.born_at = born_at
	_combat.remove_fighter(spot.id)


## Ganimet önceliksiz, fiziksel olarak dağılır (B10). Hesaba kaç kişinin savaştığı girmez.
func _fall(spot: Spot) -> void:
	spot.is_alive = false
	spot.is_awake = false
	_end_trek(spot)
	if herds:
		herds.lose(spot.nest)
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
	if spot.body_until > 0:
		_combat.remove_fighter(spot.id)
	spot.is_alive = true
	spot.is_awake = false
	spot.body_until = 0
	spot.hurt = null
	spot.yaw = _random.randf_range(-PI, PI)
