class_name Servants
extends RefCounted
## Süreli çağrılar, kurulanlar ve kalıcı yoldaş (B8 Summoner, Artificer, Beastmaster). Savaşçılarla aynı kurallara uyar; vuruşları efendisinin sayılır.

## Yaratık numaralarının üstünde; numara ömür bitince yeniden kullanılır.
const FIRST_ID := 5000
const LAST_ID := 5999

class Servant:
	var id := 0
	var master := 0
	var ability: AbilityDef
	## Kalan süre; yoldaşta işlemez.
	var left := 0
	## Ölünce bedenin kalacağı süre.
	var body_left := 0
	var brain: ServantBrain


var all: Dictionary[int, Servant] = {}
## Oyuncu numarasından yoldaşının seviyesi; gelişimi bilen verir (GameWorld).
var companion_level := func(_id: int) -> int: return 0

var _balance: Node
var _combat: CombatWorld
var _next_id := FIRST_ID
var _lost_range := 0.0
var _body_ticks := 0
var _remember_ticks := 0
var _rest_ticks := 0
var _companion_share := 0.0
var _order_range := 0.0
var _order_half_arc := 0.0
## Efendi -> {düşmanı: hangi adıma dek hatırlanır}.
var _grudges: Dictionary[int, Dictionary] = {}


func _init(balance: Node, combat: CombatWorld) -> void:
	_balance = balance
	_combat = combat
	_lost_range = balance.num("servants.lost")
	_body_ticks = CombatRules.to_ticks(balance.num("servants.body_s"))
	_remember_ticks = CombatRules.to_ticks(balance.num("servants.remember_s"))
	_rest_ticks = CombatRules.to_ticks(balance.num("servants.companion_rest_s"))
	_companion_share = balance.num("servants.companion_share")
	_order_range = balance.num("servants.order_range")
	_order_half_arc = deg_to_rad(balance.num("servants.order_arc")) * 0.5


func think(inputs: Dictionary[int, CombatInput]) -> void:
	for id in all:
		var servant := all[id]
		if _combat.fighters.has(servant.master) and not _combat.fighters[id].is_down():
			inputs[id] = servant.brain.think(_combat.fighters[id], _combat.fighters[servant.master], _foes_of(servant.master), _combat)


## Savaş adımından sonra: yeni çağrılar gelir, süresi dolan ya da sahipsiz kalan dağılır.
func after_step(events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == CombatEvent.Type.HIT or event.type == CombatEvent.Type.BLOCKED:
			_remember(event.source, event.target)
	for call in _combat.summons:
		if _combat.fighters.has(call.source) and not _combat.fighters[call.source].is_down():
			_give_birth(call)
	_combat.summons.clear()
	for id: int in all.keys():
		var servant := all[id]
		var s := _combat.fighters[id]
		var is_lasting := servant.ability.is_lasting()
		if s.is_down():
			if is_lasting and servant.body_left == _body_ticks:
				_rest(servant)
			servant.body_left -= 1
			if servant.body_left <= 0:
				_dismiss(id)
			continue
		var master: FighterState = _combat.fighters.get(servant.master)
		var is_over := false
		if is_lasting:
			# Yoldaş yere düşen efendisinin başında kalır; yalnızca dal bırakılınca gider.
			is_over = master != null and _combat.rules.book.slot_of(master, _combat.defs[master.id], servant.ability) < 0
		else:
			servant.left -= 1
			is_over = servant.left <= 0 or master != null and master.is_down()
		if is_over or master == null or master.position.distance_to(s.position) > _lost_range:
			var event := CombatEvent.create(CombatEvent.Type.DISPELLED, servant.master, s.position)
			event.ability = servant.ability.id
			events.append(event)
			_dismiss(id)
			continue
		s.party = master.party
		s.edges[Edges.Kind.WEAPON] = master.edges[Edges.Kind.ABILITY]
		if is_lasting:
			var grown := companion_level.call(servant.master) * _companion_share as float
			s.edges[Edges.Kind.WEAPON] += grown
			s.edges[Edges.Kind.POISE] = grown
		if servant.ability.heal > 0.0 and _combat.tick % servant.ability.every == 0:
			_soothe(servant, s, events)


## Süresiz yoldaş mı (B8 Beastmaster).
func is_companion(id: int) -> bool:
	return all.has(id) and all[id].ability.is_lasting()


## Yanındakilere işleyen iyileştirme (B8 Celestial).
func _soothe(servant: Servant, s: FighterState, events: Array[CombatEvent]) -> void:
	var amount := servant.ability.heal * _combat.ability_power(_combat.fighters[servant.master], servant.ability)
	for other: FighterState in _combat.fighters.values():
		if _combat.is_ally(servant.master, other.id) and other.position.distance_to(s.position) <= servant.ability.radius:
			_combat.heal(other.id, amount, servant.master, servant.ability.id, events)


## Yenilen yoldaş ölmez: iyileşene dek çağrılamaz.
func _rest(servant: Servant) -> void:
	var master: FighterState = _combat.fighters.get(servant.master)
	var slot := _combat.rules.book.slot_of(master, _combat.defs[master.id], servant.ability) if master else -1
	if slot >= 0:
		master.cooldowns[slot] = maxi(master.cooldowns[slot], _rest_ticks)


## Hepsinin durumu; yaratıklar bunlara da saldırır.
func states() -> Array[FighterState]:
	var found: Array[FighterState] = []
	for id in all:
		found.append(_combat.fighters[id])
	return found


func _give_birth(call: CombatWorld.Summons) -> void:
	for spot in call.spots:
		var mine := all.keys().filter(func(id: int) -> bool: return all[id].master == call.source and all[id].ability == call.ability)
		if call.ability.is_lasting() and not mine.is_empty():
			_give_order(all[mine[0]])
			return
		if mine.size() >= call.ability.limit:
			# Sınır dolunca en eskisi yerini yenisine bırakır.
			mine.sort_custom(func(a: int, b: int) -> bool: return all[a].left < all[b].left)
			_dismiss(mine[0])
		var servant := Servant.new()
		servant.id = _free_id()
		servant.master = call.source
		servant.ability = call.ability
		servant.left = call.ability.life
		servant.body_left = _body_ticks
		servant.brain = ServantBrain.new(_balance)
		all[servant.id] = servant
		var def := FighterDef.load_from(_balance, call.ability.summons)
		var s := _combat.add_fighter(servant.id, def, spot, call.yaw)
		s.master = call.source
		s.party = _combat.fighters[call.source].party


## Yoldaş yanındayken çağrı saldırı emridir: efendinin baktığı yöndeki en yakın düşman.
func _give_order(servant: Servant) -> void:
	var master := _combat.fighters[servant.master]
	var best: FighterState = null
	for s: FighterState in _combat.fighters.values():
		var away := s.position.distance_to(master.position)
		if s.is_down() or away > _order_range or master.angle_to_point(s.position) > _order_half_arc \
				or _combat.damage_share(servant.id, s.id) <= 0.0 or _combat.is_ally(master.id, s.id):
			continue
		if best == null or away < best.position.distance_to(master.position):
			best = s
	servant.brain.order = best.id if best else 0


func _dismiss(id: int) -> void:
	all.erase(id)
	_combat.remove_fighter(id)


func _free_id() -> int:
	while all.has(_next_id):
		_next_id = _next_id + 1 if _next_id < LAST_ID else FIRST_ID
	return _next_id


func _remember(source: int, target: int) -> void:
	var a := _combat.lord_of(source)
	var b := _combat.lord_of(target)
	if a == b or not _combat.fighters.has(a) or not _combat.fighters.has(b) or _combat.is_ally(a, b):
		return
	_grudges.get_or_add(a, {})[b] = _combat.tick + _remember_ticks
	_grudges.get_or_add(b, {})[a] = _combat.tick + _remember_ticks


## Yaratıklar her zaman, oyuncular ve onların çağrıları yalnızca efendiyle dövüştülerse düşmandır.
func _foes_of(master: int) -> Array[FighterState]:
	var grudges: Dictionary = _grudges.get(master, {})
	for id: int in grudges.keys():
		if grudges[id] < _combat.tick:
			grudges.erase(id)
	var foes: Array[FighterState] = []
	for s: FighterState in _combat.fighters.values():
		if not s.is_down() and not _combat.is_ally(master, s.id) and (s.party < 0 or grudges.has(_combat.lord_of(s.id))):
			foes.append(s)
	return foes
