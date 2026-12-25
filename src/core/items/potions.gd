class_name Potions
extends RefCounted
## İksir içme, etkisi, ortak bekleme ve tolerans (9.18-9.20). Yaraları iyileştirmez; o sargının işidir (9.19).

class Effect:
	var category := ""
	var per_tick := 0.0
	var ticks := 0


class Drink:
	var item: Item
	var ticks := 0
	var length := 0


static func _path(def: ItemDef) -> String:
	return "potions.kinds.%s." % def.potion


## Bekleme bitmediyse ya da eller doluysa false.
static func start(player: WorldPlayer, s: FighterState, item: Item, tick: int, balance: Node) -> bool:
	var category: String = balance.text(_path(item.def) + "category")
	if player.drink or s.action != FighterState.Action.FREE or player.potion_ready.get(category, 0) > tick:
		return false
	player.drink = Drink.new()
	player.drink.item = item
	player.drink.length = CombatRules.to_ticks(balance.num(_path(item.def) + "drink_s"))
	s.drinking = int(balance.num(_path(item.def) + "slow"))
	return true


## İçmeyi ilerletir. Büyük iksir darbeyle, ikisi de başka bir eylemle kesilir; kesilince iksir harcanmaz (9.18).
## İksir bittiyse içilen eşyayı döndürür.
static func advance(player: WorldPlayer, s: FighterState, is_disturbed: bool, tick: int, balance: Node) -> Item:
	var drink := player.drink
	if s.action != FighterState.Action.FREE or (is_disturbed and s.drinking > 1) or not player.inventory.bag.has(drink.item):
		stop(player, s)
		return null
	drink.ticks += 1
	s.channel_tick = drink.ticks
	s.channel_length = drink.length
	if drink.ticks < drink.length:
		return null
	stop(player, s)
	player.inventory.remove_from_bag(player.inventory.bag.find(drink.item), 1)
	var path := _path(drink.item.def)
	var category: String = balance.text(path + "category")
	var tolerance: float = player.tolerance.get(category, 0.0)
	var effect := Effect.new()
	effect.category = category
	effect.ticks = CombatRules.to_ticks(balance.num(path + "over_s"))
	effect.per_tick = balance.num(path + "amount") * (1.0 - balance.num("potions.tolerance_cut") * tolerance) / effect.ticks
	player.effects.append(effect)
	player.potion_ready[category] = tick + CombatRules.to_ticks(balance.num("potions.cooldown_s"))
	if tolerance > balance.num("potions.sick_above"):
		s.fatigue_ticks = maxi(s.fatigue_ticks, CombatRules.to_ticks(balance.num("potions.sick_s")))
	player.tolerance[category] = minf(1.0, tolerance + balance.num(path + "tolerance"))
	return drink.item


static func stop(player: WorldPlayer, s: FighterState) -> void:
	player.drink = null
	s.drinking = 0
	s.channel_tick = 0
	s.channel_length = 0


## Süren etkiler ve toleransın azalması. Yere düşen oyuncunun etkileri biter.
static func apply_effects(player: WorldPlayer, s: FighterState, def: FighterDef, rules: CombatRules, balance: Node) -> void:
	if s.is_down():
		player.effects.clear()
		return
	for effect: Effect in player.effects.duplicate():
		if effect.category == "heal":
			s.health = maxf(s.health, minf(FighterStep.max_health(s, def, rules), s.health + effect.per_tick * Effects.healing(s, rules)))
		elif effect.category == "warmth":
			s.chill = maxf(0.0, s.chill - effect.per_tick)
		elif effect.category == "cooling":
			s.heat = maxf(0.0, s.heat - effect.per_tick)
		else:
			s.stamina = minf(def.stamina, s.stamina + effect.per_tick)
		effect.ticks -= 1
		if effect.ticks <= 0:
			player.effects.erase(effect)
	for category in player.tolerance:
		player.tolerance[category] = maxf(0.0, player.tolerance[category] - balance.num("potions.tolerance_decay_per_s") * CombatRules.DT)
