class_name Legends
extends RefCounted
## Efsanevi özler ve rünler (B7, B10). Her özden dünyada bir tane vardır ve gerçek kayıt buradadır: eşyadaki LegendMark
## ancak dönüş sayısı buradakiyle aynıysa çalışır. Böylece öz nerede kaybolursa kaybolsun kopyası kalmaz.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const Deed := LegendMark.Deed
const Tale := WorldEvents.Tale
const SECOND := 60
enum Outcome { BOUND, MATERIAL_LOST, HURT, RETURNED }


class Legend:
	## Doğadaysa null; dünyadaysa eşyasındaki iz.
	var mark: LegendMark
	## Kaç kez ortaya çıktı.
	var serial := 0
	## Doğadayken yeniden bulunabileceği adım.
	var ready_tick := 0
	## Eşyayla bağı: atıl kaldıkça azalır, 0'da öz doğaya döner.
	var bond := 1.0
	## Özün gelişimi; eşya el değiştirse de kalır (B10).
	var growth := 0.0
	## Şimdiki sahibinin uyumu; el değişince baştan başlar.
	var attune := 0.0
	## Şimdiki sahibinin hesabı.
	var holder := ""
	## Son bağlandığı eşya türü; aynı eser bir daha yapılamaz (B10).
	var last_host := ""


## Öz numarası - 1 sırasıyla.
var all: Array[Legend] = []

var _balance: Node
var _random := RandomNumberGenerator.new()


func _init(balance: Node, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed + 131
	for kind in Imbuement.legends(balance):
		all.append(Legend.new())


func num(key: String) -> float:
	return _balance.num("legends." + key)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.HIT and event.source != event.target:
			_use_worn(world, event)
		elif event.type == Type.DIED and world.combat.defs.has(event.target) \
				and _balance.list("legends.bosses").has(FighterDef.KINDS[world.combat.defs[event.target].kind]):
			_offer(world, event)
	if world.combat.tick % SECOND != 0:
		return
	for legend in all:
		if legend.mark:
			legend.bond -= 1.0 / num("idle_s")
			if legend.bond <= 0.0:
				release(world, legend.mark, Deed.IDLE)
	for id in world.players:
		_tend(world, id)


# ---- Doğadan dünyaya, dünyadan doğaya

## Boss ölünce doğadaki bir öz ortaya çıkabilir. Boss başına tek zar atılır; kaç kişinin savaştığı sayılmaz (B10, B18).
func _offer(world: GameWorld, event: CombatEvent) -> void:
	if _random.randf() >= num("found_chance"):
		return
	var waiting: Array[int] = []
	for i in all.size():
		if all[i].mark == null and all[i].ready_tick <= world.combat.tick:
			waiting.append(i + 1)
	if waiting.is_empty():
		return
	var kind := waiting[_random.randi_range(0, waiting.size() - 1)]
	var at := event.position
	at.y = world.combat.arena.ground_height(at + Vector3.UP * 0.5)
	world.objects.drop_item(bring_out(kind), at, world.combat.tick)


## Özü doğadan çıkarır; dünyadaysa null.
func bring_out(kind: int) -> Item:
	var legend := all[kind - 1]
	if legend.mark:
		return null
	legend.serial += 1
	legend.mark = LegendMark.new()
	legend.mark.kind = kind
	legend.mark.serial = legend.serial
	legend.mark.stage = 1
	legend.bond = 1.0
	legend.growth = 0.0
	legend.attune = 0.0
	legend.holder = ""
	return _essence_of(legend.mark)


func _essence_of(mark: LegendMark) -> Item:
	var item := Item.create(ItemCatalog.shared(_balance).by_key("legend_essence"))
	item.legend = mark
	return item


## İz hâlâ özü mü taşıyor; kayıttan gelen ya da özü gitmiş izi düzeltir.
func owner_of(mark: LegendMark) -> Legend:
	var legend := all[mark.kind - 1] if mark.kind > 0 and mark.kind <= all.size() else null
	return legend if legend and legend.mark and legend.serial == mark.serial else null


## Öz doğaya döner; eşya tarihiyle birlikte kalıntı olarak kalır (B10).
func release(world: GameWorld, mark: LegendMark, deed: Deed) -> void:
	var legend := owner_of(mark)
	if legend == null:
		return
	var who := _name_of(world, legend.holder)
	legend.mark.note(world.climate.days, deed, who, int(num("lines_max")))
	legend.mark.stage = 0
	mark.stage = 0
	legend.mark = null
	legend.ready_tick = world.combat.tick + CombatRules.to_ticks(num("return_s"))
	world.world_events.history.append_line(world.climate.days, Tale.LEGEND_RETURNED, who, Imbuement.legend(_balance, mark.kind).name)
	for player: WorldPlayer in world.players.values():
		if player.account and player.account == legend.holder:
			player.tell(Note.LEGEND_GONE, null, mark.kind)


# ---- Bağ, gelişim ve uyum

## Silahtaki öz vurunca, zırhtaki öz darbe alınca kullanılmış sayılır (B10 amacına uygun kullanım).
func _use_worn(world: GameWorld, event: CombatEvent) -> void:
	if world.players.has(event.source) and not event.ability in [CombatEvent.SIEGE, CombatEvent.BRAWL]:
		_use(world.players[event.source].inventory.worn[ItemDef.Slot.WEAPON])
	if world.players.has(event.target):
		for slot in range(ItemDef.Slot.HEAD, Inventory.SPARE):
			_use(world.players[event.target].inventory.worn[slot])


func _use(item: Item) -> void:
	var legend := owner_of(item.legend) if item and item.legend else null
	if legend:
		legend.bond = minf(1.0, legend.bond + num("bond_per_use"))
		legend.growth = minf(1.0, legend.growth + num("growth_per_use"))
		legend.attune = minf(1.0, legend.attune + num("attune_per_use"))


## Ustanın elindeki öz atıl sayılmaz.
func keep(mark: LegendMark) -> void:
	var legend := owner_of(mark)
	if legend:
		legend.bond = 1.0


## Gelişim ve uyumdan zayıf olanı gücü belirler.
func stage_of(legend: Legend) -> int:
	var stages: int = _balance.list("legends.stages").size()
	return clampi(1 + floori(minf(legend.growth, legend.attune) * (stages - 1) + 0.001), 1, stages)


func _tend(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	var is_changed := false
	for item: Item in player.inventory.worn + player.inventory.bag:
		if item == null or item.legend == null:
			continue
		var legend := owner_of(item.legend)
		if legend == null:
			if item.legend.stage > 0 or item.def.is_legend:
				is_changed = true
			item.legend.stage = 0
			if item.def.is_legend:
				player.inventory.bag.erase(item)
			continue
		item.legend = legend.mark
		if item.def.wears_out() and item.durability <= 0.0:
			release(world, item.legend, Deed.BROKEN)
			is_changed = true
			continue
		if player.account and legend.holder != player.account:
			_change_hands(world, legend, player, item)
			is_changed = true
		var stage := stage_of(legend) if not item.def.is_legend else 1
		if stage != legend.mark.stage:
			if stage > legend.mark.stage:
				player.tell(Note.LEGEND_GREW, item.def, legend.mark.kind)
			legend.mark.stage = stage
			is_changed = true
	# İz paylaşılır: başka yerde sönen öz, kuşananın değerlerine burada yansır.
	if is_changed or player.inventory.gear(_balance.num("condition.damaged_below")) != world.combat.fighters[id].gear:
		world.sync_gear(id)


func _change_hands(world: GameWorld, legend: Legend, player: WorldPlayer, item: Item) -> void:
	var is_first := legend.holder.is_empty()
	legend.holder = player.account
	legend.attune = 0.0
	legend.mark.note(world.climate.days, Deed.FOUND if is_first else Deed.TAKEN, _name_of(world, player.account), int(num("lines_max")))
	world.world_events.history.append_line(world.climate.days, Tale.LEGEND_FOUND if is_first else Tale.LEGEND_TAKEN, _name_of(world, player.account),
			Imbuement.legend(_balance, legend.mark.kind).name)
	player.tell(Note.LEGEND_FOUND, item.def, legend.mark.kind)


static func _name_of(world: GameWorld, account: String) -> String:
	var player := world.find_account(account) if account else null
	return player.sheet.name if player and player.sheet else ""


# ---- Rün

## Bu rün bu eşyaya kazınır mı: yer tektir, özlü eşyada rüne yer kalmaz (B10 kısıtlı).
static func takes_rune(item: Item, number: int, balance: Node) -> bool:
	var rune := Imbuement.rune(balance, number)
	return rune != null and item.rune != number and _is_worthy(item, "runes", balance) and rune.suits(item.def, balance)


static func _is_worthy(item: Item, kind: String, balance: Node) -> bool:
	return item.def.is_wearable() and item.def.station != "" and not item.is_starter and not item.has_legend() and item.durability > 0.0 \
			and item.quality >= int(balance.num(kind + ".min_quality"))


## [öz kırığı, para]; dolu yeri değiştirmek kat kat pahalıdır.
static func rune_cost(item: Item, balance: Node) -> Vector2i:
	return Vector2i(int(balance.num("runes.shards")), int(balance.num("runes.price"))) * (int(balance.num("runes.swap_factor")) if item.rune else 1)


func _carve(world: GameWorld, id: int, place: int, number: int) -> bool:
	var player := world.players[id]
	var item := world.item_at(id, place)
	if item == null or world.combat.fighters[id].in_combat() or not world.economy.is_near(world, id, [item.def.station]):
		return false
	if not takes_rune(item, number, _balance):
		player.tell(Note.IMBUE_REFUSED, item.def)
		return false
	var cost := rune_cost(item, _balance)
	if not _pay(player, cost.x, 0, cost.y):
		return false
	item.rune = number
	player.tell(Note.RUNE_CARVED, item.def, number)
	world.sync_gear(id)
	return true


## Hepsi varsa harcar, yoksa hiçbirine dokunmaz.
func _pay(player: WorldPlayer, shards: int, ingots: int, price: int) -> bool:
	var catalog := ItemCatalog.shared(_balance)
	var shard := catalog.by_key("essence_shard")
	var ingot := catalog.by_key("iron_ingot")
	if player.inventory.count_of(shard) < shards or player.inventory.count_of(ingot) < ingots:
		player.tell(Note.NO_MATERIAL)
		return false
	if not player.pay(price):
		player.tell(Note.TOO_POOR, null, price)
		return false
	player.inventory.consume(shard, shards)
	if ingots > 0:
		player.inventory.consume(ingot, ingots)
	return true


# ---- Öz bağlama

func act(world: GameWorld, id: int, op: Op, bag_index: int, amount: int, target: int) -> bool:
	return _carve(world, id, target, amount) if op == Op.CARVE else _bind(world, id, bag_index, target)


## Olasılıklar işlemden önce söylenir (B10): [başarı, malzeme kaybı, eşya hasarı, özün doğaya dönmesi].
static func odds(by: String, item: Item, balance: Node) -> PackedFloat32Array:
	var found := PackedFloat32Array(balance.list("legends.odds." + by))
	var safe := minf(0.97, found[0] + balance.num("legends.quality_odds") * (item.quality - int(balance.num("legends.min_quality"))))
	var shrink := (1.0 - safe) / (1.0 - found[0])
	return [safe, found[1] * shrink, found[2] * shrink, found[3] * shrink]


## Bu eşya özü taşıyabilir mi. last_host yalnızca sunucuda bilinir.
static func takes_legend(item: Item, essence: Item, balance: Node) -> bool:
	return essence.def.is_legend and essence.has_legend() and _is_worthy(item, "legends", balance) \
			and Imbuement.legend(balance, essence.legend.kind).suits(item.def, balance)


## Kayıp eserin birebir kopyası yapılamaz: öz, son yattığı eşya türüne dönmez (B10).
func can_bind(item: Item, essence: Item) -> bool:
	var legend := owner_of(essence.legend) if essence.legend else null
	return legend != null and takes_legend(item, essence, _balance) and legend.last_host != item.def.key


func _bind(world: GameWorld, id: int, bag_index: int, place: int) -> bool:
	var player := world.players[id]
	var essence := player.inventory.in_bag(bag_index)
	var item := world.item_at(id, place)
	if essence == null or item == null or not essence.def.is_legend or world.combat.fighters[id].in_combat() \
			or not world.economy.is_near(world, id, [item.def.station]):
		return false
	if not can_bind(item, essence) or not MakerMark.is_master(player, trade_of(item), world.experience.book, _balance):
		player.tell(Note.IMBUE_REFUSED, item.def)
		return false
	if not _pay(player, int(num("shards")), int(num("ingots")), int(num("price"))):
		return false
	var outcome := bind(world, item, essence.legend, "player", player)
	if outcome == Outcome.BOUND or outcome == Outcome.RETURNED:
		player.inventory.bag.erase(essence)
	world.sync_gear(id)
	return true


## Eşyanın mesleği: ocakta demircilik, tezgâhta dericilik.
static func trade_of(item: Item) -> String:
	return "smithing" if item.def.station == "forge" else "leatherwork"


## Zarı atar ve sonucu eşyaya, öze ve sahibine işler. Bedeli çağıran almıştır.
func bind(world: GameWorld, item: Item, mark: LegendMark, by: String, player: WorldPlayer) -> Outcome:
	var chances := odds(by, item, _balance)
	var roll := _random.randf()
	var outcome := Outcome.BOUND
	for i in chances.size() - 1:
		if roll < chances[i]:
			break
		roll -= chances[i]
		outcome = (i + 1) as Outcome
	settle(world, item, mark, outcome, player)
	return outcome


func settle(world: GameWorld, item: Item, mark: LegendMark, outcome: Outcome, player: WorldPlayer) -> void:
	match outcome:
		Outcome.BOUND:
			var legend := owner_of(mark)
			legend.last_host = item.def.key
			legend.bond = 1.0
			legend.mark.note(world.climate.days, Deed.BOUND, _name_of(world, player.account), int(num("lines_max")))
			item.legend = legend.mark
			item.rune = 0
			item.spell = 0
			player.tell(Note.LEGEND_BOUND, item.def, mark.kind)
		Outcome.MATERIAL_LOST:
			player.tell(Note.LEGEND_MATERIAL_LOST, item.def)
		Outcome.HURT:
			var left: Array = _balance.list("legends.hurt")
			item.durability *= left[0]
			item.ceiling *= left[1]
			item.durability = minf(item.durability, item.ceiling)
			player.tell(Note.LEGEND_HURT, item.def)
		Outcome.RETURNED:
			release(world, mark, Deed.FAILED)


# ---- Kayıt

func to_data(tick: int) -> Array:
	return all.map(func(one: Legend) -> Dictionary:
		return {"mark": one.mark.write() if one.mark else [], "serial": one.serial, "wait": maxi(0, one.ready_tick - tick), "bond": one.bond,
				"growth": one.growth, "attune": one.attune, "holder": one.holder, "host": one.last_host})


func apply_data(rows: Array, tick: int) -> void:
	for i in mini(rows.size(), all.size()):
		var row: Dictionary = rows[i]
		var one := all[i]
		one.mark = LegendMark.read(row.mark) if not row.mark.is_empty() else null
		one.serial = int(row.serial)
		one.ready_tick = tick + int(row.wait)
		one.bond = row.bond
		one.growth = row.growth
		one.attune = row.attune
		one.holder = row.holder
		one.last_host = row.host
