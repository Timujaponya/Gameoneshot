class_name Fishing
extends RefCounted
## Balıkçılık (B12 Toplama): göl kıyısında olta atılır, balık vurunca zamanında çekilir. Beklerken savunmasızdır: yürümek,
## dövüşmek ya da darbe yemek oltayı toplatır. Balık yeri de damar gibi tükenir ve başka kıyıda yeniden açılır (B17).

enum Line { IN, WAITING, BITING }

const Note := WorldPlayer.Note
const TOOL := "fishing"

class Cast:
	var site := -1
	var bite_tick := 0


var _balance: Node
var _random := RandomNumberGenerator.new()
var _casts: Dictionary[int, Cast] = {}


func _init(balance: Node, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed + 211


func num(key: String) -> float:
	return _balance.num("fishing." + key)


func level_of(world: GameWorld, id: int) -> float:
	var book := world.experience.book
	return world.players[id].growth.effective_level(book.by_key("fishing"), book)


func throw_line(world: GameWorld, id: int, site: int) -> void:
	if world.find_tool(id, TOOL) < 0:
		world.players[id].tell(Note.NEEDS_ROD)
		return
	var s := world.combat.fighters[id]
	var sky := world.climate.sky_at(world.layout, s.position)
	var window: Vector2 = _balance.num_range("fishing.bite_s")
	var wait := _random.randf_range(window.x, window.y) / (1.0 + num("haste") * level_of(world, id))
	wait *= lerpf(1.0, num("rain"), sky.rain) * lerpf(1.0, num("night"), world.climate.darkness())
	var cast := Cast.new()
	cast.site = site
	cast.bite_tick = world.combat.tick + CombatRules.to_ticks(wait)
	_casts[id] = cast
	s.line = Line.WAITING


## Olta sudayken her adımda. Olta suda değilse false; o zaman tuş başka işe yarar.
func hold(world: GameWorld, id: int, is_pressed: bool, is_disturbed: bool) -> bool:
	var s := world.combat.fighters[id]
	var cast: Cast = _casts.get(id)
	if cast == null:
		s.line = Line.IN
		return false
	var tick := world.combat.tick
	var is_free := s.action == FighterState.Action.FREE and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
	if is_disturbed or not is_free or not world.nodes.active.has(cast.site) or world.find_tool(id, TOOL) < 0:
		reel_in(world, id)
		return false
	s.line = Line.BITING if tick >= cast.bite_tick else Line.WAITING
	if tick >= cast.bite_tick + CombatRules.to_ticks(num("window_s")):
		world.players[id].tell(Note.FISH_LOST)
		reel_in(world, id)
	elif is_pressed:
		if s.line == Line.BITING:
			_land(world, id, cast.site)
		reel_in(world, id)
	return true


func reel_in(world: GameWorld, id: int) -> void:
	_casts.erase(id)
	if world.combat.fighters.has(id):
		world.combat.fighters[id].line = Line.IN


func _land(world: GameWorld, id: int, site: int) -> void:
	var item := _pick(world, id)
	item.quality = int(world.nodes.active[site].is_rich) if item.def.key == "fish" else 0
	if not world.give(id, item):
		return
	world.nodes.take(site, world.combat.tick)
	world.wear_tool(id, TOOL)
	world.experience.fished(world, id)
	var event := CombatEvent.create(CombatEvent.Type.PICKED_UP, id, world.combat.fighters[id].position)
	event.item = item.def.id
	world.announce(event)


## Mevsime, geceye ve seviyeye uyan satırlardan ağırlığına göre.
func _pick(world: GameWorld, id: int) -> Item:
	var level := level_of(world, id)
	var season: String = Climate.SEASONS[world.climate.season()]
	var is_night := world.climate.darkness() > 0.5
	var rows: Array = _balance.list("fishing.catches").filter(func(row: Array) -> bool:
		return level >= row[2] and (row[3] == "" or row[3] == season) and (is_night or not row[4]))
	var roll: float = _random.randf() * rows.reduce(func(sum: float, row: Array) -> float: return sum + row[1], 0.0)
	for row: Array in rows:
		roll -= row[1]
		if roll <= 0.0:
			return Item.create(ItemCatalog.shared(_balance).by_key(row[0]))
	return Item.create(ItemCatalog.shared(_balance).by_key(rows[0][0]))
