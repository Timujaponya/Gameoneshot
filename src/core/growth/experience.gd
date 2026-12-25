class_name Experience
extends RefCounted
## Dünyada olanların XP karşılığı (B8): zorluk, başarı ve eylemin değeri. Kendi başına tekrar edilen, karşılıksız
## hareket XP vermez.

const Type := CombatEvent.Type
const Note := WorldPlayer.Note

var book: SkillBook
var catalog: ItemCatalog
var _amount: Dictionary[String, float] = {}
var _threat := Vector2.ZERO
## Seviye sırasıyla [seviye, eşya, adet].
var _milestones: Array = []
## (oyuncu, karşısındaki oyuncu) -> yakın zamanda birbirinden alınan XP.
var _rivalry: Dictionary[Vector2i, float] = {}
## Koşunun ölçüldüğü başlangıç noktası.
var _anchors: Dictionary[int, Vector3] = {}
## Oyuncunun beceriye sayılmış keşif XP'si.
var _charted: Dictionary[WorldPlayer, int] = {}


func _init(balance: Node) -> void:
	book = SkillBook.shared(balance)
	catalog = ItemCatalog.shared(balance)
	for key: String in balance.keys("growth_xp"):
		_amount[key] = balance.num("growth_xp." + key)
	_milestones = balance.list("milestones.trade")
	_threat = Vector2(_amount.threat_min, _amount.threat_max)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		_learn(world, event)
	for id in world.players:
		_run(world, id)
		_chart(world, id)
	for pair: Vector2i in _rivalry.keys():
		_rivalry[pair] -= _amount.rival_rest * CombatRules.DT
		if _rivalry[pair] <= 0.0:
			_rivalry.erase(pair)


func crafted(world: GameWorld, id: int, trade: String) -> void:
	_gain(world, id, trade, _amount.crafted)
	_reward_milestones(world, id, book.by_key(trade))


## Meslekte bir kez kazanılan ödüller (B8). Süreye ya da ilk olmaya bağlı değildir; geç başlayan da aynısını alır.
func _reward_milestones(world: GameWorld, id: int, skill: SkillBook.Skill) -> void:
	if skill == null:
		return
	var player := world.players[id]
	var level := player.growth.level(skill, book)
	while player.growth.milestones[skill.index] < _milestones.size():
		var step: Array = _milestones[player.growth.milestones[skill.index]]
		if level < int(step[0]):
			return
		player.growth.milestones[skill.index] += 1
		player.is_growth_changed = true
		var reward := Item.create(catalog.by_key(step[1]), 1.0, int(step[2]))
		player.tell(Note.MILESTONE, reward.def, reward.count)
		player.messages[-1].place = skill.index
		if not world.give(id, reward):
			world.economy.deliver(player, reward, world.layout.first_town(), world.combat.tick)


func _learn(world: GameWorld, event: CombatEvent) -> void:
	var combat := world.combat
	var id := combat.lord_of(event.source)
	match event.type:
		Type.HIT:
			var worth := _worth(world, id, event.target)
			if worth <= 0.0:
				return
			var damage := event.damage * _amount.damage * worth
			_gain(world, id, _skill_of(world, id, event), _spent(id, event.target, damage, world))
			if world.servants.is_companion(event.source):
				_teach_companion(world, id, damage)
			if event.source == id:
				_gain(world, id, "might", _spent(id, event.target, event.power * _amount.might * worth, world))
		Type.BLOCKED, Type.PARRIED:
			# BLOCKED'ı vuran, PARRIED'ı savuşturan bildirir.
			var keeper := event.target if event.type == Type.BLOCKED else event.source
			var other := event.source if event.type == Type.BLOCKED else event.target
			var amount: float = _amount.blocked if event.type == Type.BLOCKED else _amount.parried
			_gain(world, keeper, "guarding", _spent(keeper, other, amount * _worth(world, keeper, other), world))
		Type.EVADED:
			_gain(world, event.source, "agility", _spent(event.source, event.target, _amount.evaded * _worth(world, event.source, event.target), world))
		Type.HEALED:
			if event.target != id and world.players.has(event.target) and combat.fighters[event.target].in_combat():
				_gain(world, id, _path_skill(world, id), _spent(id, event.target, event.damage * _amount.healed, world))
		Type.CAST:
			if world.players.has(id) and combat.fighters[id].in_combat():
				_gain(world, id, "focus", combat.rules.book.by_id(event.ability).essence * _amount.essence_spent)
		Type.GATHERED:
			_gain(world, id, "gathering", _amount.gathered)
		Type.DIED:
			var worth := _worth(world, id, event.target)
			if worth > 0.0 and world.players.has(id) and not world.players.has(event.target):
				_gain(world, id, "", _amount.kill * worth)


func _teach_companion(world: GameWorld, id: int, amount: float) -> void:
	var player := world.players[id]
	var level := book.level_of(player.growth.companion)
	player.growth.companion += amount
	player.is_growth_changed = true
	if book.level_of(player.growth.companion) > level:
		player.tell(Note.COMPANION_UP, null, level + 1)


func skinned(world: GameWorld, id: int) -> void:
	_gain(world, id, "hunting", _amount.skinned)


func fished(world: GameWorld, id: int) -> void:
	_gain(world, id, "fishing", _amount.fished)


## Kişisel hikâyenin bölümü bitti; bir kezdir (B8).
func lived(world: GameWorld, id: int, amount: float) -> void:
	_gain(world, id, "", amount)


## Her iz bir kez öğretir (10.7).
func tracked(world: GameWorld, id: int) -> void:
	_gain(world, id, "tracking", _amount.tracked)


## Karşıdakinin zorluğu; dost, kendi çağrısı ve karşılıksız duran için 0. Hikâyenin mekânında XP'yi bölüm verir: kimsenin
## giremediği yerde yaratık kesilerek gelişilmez (V-143).
func _worth(world: GameWorld, id: int, other: int) -> float:
	var combat := world.combat
	if not world.players.has(id) or not combat.fighters.has(other) or combat.is_ally(id, other):
		return 0.0
	var hall := world.layout.hall_at(combat.fighters[other].position)
	if hall and hall.is_tale:
		return 0.0
	return clampf(combat.defs[other].health / 100.0, _threat.x, _threat.y)


## Aynı oyuncudan üst üste alınan XP giderek azalır; iki arkadaş birbirini döverek gelişemez.
func _spent(id: int, other: int, amount: float, world: GameWorld) -> float:
	var rival := world.combat.lord_of(other)
	if not world.players.has(rival) or amount <= 0.0:
		return amount
	var pair := Vector2i(id, rival)
	var had: float = _rivalry.get(pair, 0.0)
	var left := amount * _amount.rival_half / (_amount.rival_half + had * 3.0)
	_rivalry[pair] = had + left
	return left


## Vuruşu yapan beceri: silah ya da sınıf yolu.
func _skill_of(world: GameWorld, id: int, event: CombatEvent) -> String:
	var ability := world.combat.rules.book.by_id(event.ability) if event.ability != CombatEvent.ARROW else null
	if event.ability == CombatEvent.SIEGE:
		return ""
	if event.ability == CombatEvent.THROW:
		return catalog.by_id(event.item).weapon
	if event.ability == CombatEvent.BRAWL and event.source == id:
		return "fists"
	if event.source != id or (ability and not ability.with_weapon):
		return _path_skill(world, id)
	return world.combat.defs[id].weapon


func _path_skill(world: GameWorld, id: int) -> String:
	var path := world.combat.rules.book.path_of(world.players[id].growth.path) if world.players.has(id) else null
	return path.key if path else ""


## Koşu, yol aldıkça sayılır; olduğu yerde dönmek saymaz.
func _run(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	var anchor: Vector3 = _anchors.get(id, s.position)
	if not s.sprinting and s.position.distance_to(anchor) < 1.0 or not _anchors.has(id):
		_anchors[id] = s.position
		return
	if s.position.distance_to(anchor) >= _amount.run_every_m:
		_anchors[id] = s.position
		# Işınlanma ya da yürüyüş koşu sayılmaz.
		if s.sprinting and s.position.distance_to(anchor) < _amount.run_every_m + 2.0:
			_gain(world, id, "running", _amount.run)


## Keşfin genel XP'si Chart'tadır; burada yalnızca ilgili beceri gelişir (10.24).
func _chart(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	var known: int = _charted.get(player, player.chart.xp)
	_charted[player] = player.chart.xp
	if player.chart.xp > known:
		_practise(world, id, "cartography", (player.chart.xp - known) * _amount.charted)


## skill boşsa yalnızca genel XP. Seviye atlayınca oyuncuya bildirir ve etkisini uygular.
func _gain(world: GameWorld, id: int, skill_key: String, amount: float) -> void:
	var player: WorldPlayer = world.players.get(id)
	if player == null or amount <= 0.0:
		return
	var growth := player.growth
	var general := growth.general_level(book, player.chart.xp)
	growth.general += amount
	player.is_growth_changed = true
	if growth.general_level(book, player.chart.xp) > general:
		player.tell(Note.LEVEL_UP, null, general + 1)
	_practise(world, id, skill_key, amount)


func _practise(world: GameWorld, id: int, skill_key: String, amount: float) -> void:
	var skill := book.by_key(skill_key)
	if skill == null:
		return
	var player := world.players[id]
	var growth := player.growth
	player.is_growth_changed = true
	var level := growth.level(skill, book)
	growth.xp[skill.index] += amount
	if growth.level(skill, book) > level:
		player.tell(Note.SKILL_UP, null, growth.level(skill, book))
		player.messages[-1].place = skill.index
		world.sync_growth(id)
		if skill.path != 0 and level + 1 == book.mastery_from:
			player.tell(Note.MASTERY_OPEN)
