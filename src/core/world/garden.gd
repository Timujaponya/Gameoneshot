class_name Garden
extends RefCounted
## Inner Domain'deki ekim yatağı (B7 kişisel üretim alanı). Ekilen, sahibi içeride ya da bağlı olmasa da büyür; bakım istemez,
## çürümez. Tohum bitkinin kendisidir. Verimi ve kalitesi açık dünyada toplamanın altındadır: güvenli ama yavaş (B12 Toplama).

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const BED: Array[String] = ["garden"]

class Plot:
	## Boşsa null.
	var crop: ItemDef
	var ready_tick := 0


var _balance: Node


func _init(balance: Node) -> void:
	_balance = balance


## Ekilebilen eşyalar, denge dosyasındaki sırayla.
static func crops(balance: Node) -> Array[ItemDef]:
	var found: Array[ItemDef] = []
	for key: String in balance.keys("garden.crops"):
		found.append(ItemCatalog.shared(balance).by_key(key))
	return found


func new_plots() -> Array[Plot]:
	var plots: Array[Plot] = []
	for i in int(_balance.num("garden.plots")):
		plots.append(Plot.new())
	return plots


## SOW'da target: eşya türü, amount: kaç yatağa; REAP olgunların hepsini toplar.
func act(world: GameWorld, id: int, op: Op, amount: int, target: int) -> bool:
	var player := world.players[id]
	# Yatağın başında, alanın sahibi: konuk ekmez, biçmez (B7).
	if not world.economy.is_near(world, id, BED) or world.domains.owners[player.room] != id:
		return false
	player.is_stall_changed = true
	return _sow(world, id, amount, target) if op == Op.SOW else _reap(world, id)


func _sow(world: GameWorld, id: int, amount: int, target: int) -> bool:
	var player := world.players[id]
	var crop := ItemCatalog.shared(_balance).by_id(target)
	if crop == null or not crops(_balance).has(crop) or amount <= 0:
		return false
	var free := player.plots.filter(func(plot: Plot) -> bool: return plot.crop == null)
	if free.is_empty():
		player.tell(Note.GARDEN_FULL)
		return false
	amount = mini(amount, free.size())
	if player.inventory.consume(crop, amount) < 0:
		player.tell(Note.NO_MATERIAL)
		return false
	for i in amount:
		free[i].crop = crop
		free[i].ready_tick = world.combat.tick + CombatRules.to_ticks(_balance.num("garden.crops.%s.grow_s" % crop.key))
	player.tell(Note.SOWN, crop, amount)
	world.sync_gear(id)
	return true


## Yer yoksa kalanı yatakta bekler.
func _reap(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var taken: Dictionary[ItemDef, int] = {}
	for plot in player.plots:
		if plot.crop == null or plot.ready_tick > world.combat.tick:
			continue
		var count := int(_balance.num("garden.crops.%s.yield" % plot.crop.key))
		if not world.give(id, Item.create(plot.crop, 1.0, count)):
			break
		taken[plot.crop] = taken.get(plot.crop, 0) + count
		plot.crop = null
	for crop in taken:
		player.tell(Note.REAPED, crop, taken[crop])
	return not taken.is_empty()


## Kalan süre saniyedir; -1 boş yatak.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	return {"plots": player.plots.map(func(plot: Plot) -> Array:
		return [plot.crop.id, maxi(0, ceili((plot.ready_tick - world.combat.tick) * CombatRules.DT))] if plot.crop else [0, -1])}


static func to_data(plots: Array[Plot], tick: int) -> Array:
	return plots.filter(func(plot: Plot) -> bool: return plot.crop != null).map(func(plot: Plot) -> Array:
		return [plot.crop.key, maxi(0, plot.ready_tick - tick)])


func read(rows: Array, tick: int) -> Array[Plot]:
	var plots := new_plots()
	for i in mini(rows.size(), plots.size()):
		plots[i].crop = ItemCatalog.shared(_balance).by_key(rows[i][0])
		plots[i].ready_tick = tick + int(rows[i][1])
	return plots
