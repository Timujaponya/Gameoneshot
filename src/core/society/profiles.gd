class_name Profiles
extends RefCounted
## Global profil (B8 Tek karakter, B13): yalnızca kozmetik, istatistik ve itibar; güç taşımaz. İstatistik ve itibar
## dünyanın kaydından çıkarılır, ayrıca sayılmaz. Kozmetik bütün dünyaların toplamından açılır (V-120).

## level dünyaların en yükseği, ötekiler toplamıdır.
const STATS: Array[String] = ["level", "researched", "firsts", "crafted", "done", "paid", "refused", "failed", "chapters"]
## Sırası kayıt ve paket biçimidir; yenisi sona eklenir.
enum Kind { TITLE, CLOAK, EMBLEM, TENT, SADDLE }
const KINDS: Array[String] = ["title", "cloak", "emblem", "tent", "saddle"]
## Dünya başına profile yazılan en yeni onaylı şikâyet.
const MAX_COMPLAINTS := 10

## Null ise profil bu dünyayla sınırlıdır (kaydedilmeyen dünya, test dünyası).
var store: ProfileStore
var world_name := ""

var balance: Node
## Profil -> öteki dünyaların yazdıkları.
var _others: Dictionary[String, Dictionary] = {}
## Profil -> son yazılanın metni.
var _written: Dictionary[String, String] = {}


func _init(values: Node) -> void:
	balance = values


static func catalog(values: Node, kind: Kind) -> Array:
	return values.list("cosmetics.list").filter(func(one: Dictionary) -> bool: return one.kind == KINDS[kind])


## Karakter sayfasındaki sıra numarasının karşılığı; 0 ve tanınmayan boştur.
static func worn(values: Node, kind: Kind, number: int) -> Dictionary:
	var all := catalog(values, kind)
	return all[number - 1] if number > 0 and number <= all.size() else {}


static func number_of(values: Node, kind: Kind, id: String) -> int:
	var all := catalog(values, kind)
	for i in all.size():
		if all[i].id == id:
			return i + 1
	return 0


## Bu dünyadaki karakterin profile yazdığı.
func entry(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var reputation := world.society.reputation
	var tally: PackedInt32Array = reputation.record.get(player.account, PackedInt32Array([0, 0, 0, 0]))
	var crafted := 0
	for trade in player.practice:
		crafted += player.practice[trade]
	var firsts := 0
	for place in world.maps.firsts:
		firsts += int(world.maps.firsts[place].accounts.has(player.account))
	var complaints: Array = []
	for one in reputation.complaints:
		if one.accused == player.account and one.state == Reputation.State.UPHELD:
			complaints.append([one.day, one.about])
	return {
		"stats": {
			"level": player.growth.general_level(world.experience.book, player.chart.xp),
			"researched": Array(player.chart.stages).count(Chart.Stage.RESEARCHED), "firsts": firsts, "crafted": crafted,
			"paid": tally[Reputation.Tally.PAID], "refused": tally[Reputation.Tally.REFUSED],
			"chapters": world.story.chapters_done(player.tale),
			"done": tally[Reputation.Tally.DONE], "failed": tally[Reputation.Tally.FAILED],
		},
		"upheld": complaints.size(), "complaints": complaints.slice(-MAX_COMPLAINTS),
	}


## Değişen profilleri yazar; dünya kaydedilirken çağrılır.
func publish(world: GameWorld) -> void:
	if store == null:
		return
	for player in Census.everyone(world):
		if player.profile.is_empty() or player.sheet == null:
			continue
		var made := entry(world, player)
		var text := JSON.stringify(made)
		if _written.get(player.profile, "") != text and store.write(player.profile, world_name, made):
			_written[player.profile] = text


## Öteki dünyaların yazdıkları diskten yeniden okunsun.
func forget(profile: String) -> void:
	_others.erase(profile)


func elsewhere(player: WorldPlayer) -> Dictionary:
	if store == null or player.profile.is_empty():
		return {}
	if not _others.has(player.profile):
		var rows := store.read(player.profile)
		rows.erase(world_name)
		_others[player.profile] = rows
	return _others[player.profile]


func upheld_elsewhere(player: WorldPlayer) -> int:
	var count := 0
	for row: Dictionary in elsewhere(player).values():
		count += int(row.get("upheld", 0))
	return count


## Bütün dünyaların toplamı.
func totals(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var sum: Dictionary = entry(world, player).stats
	for row: Dictionary in elsewhere(player).values():
		for stat in STATS:
			var there := int(row.stats.get(stat, 0))
			sum[stat] = maxi(sum[stat], there) if stat == "level" else sum[stat] + there
	return sum


func is_unlocked(world: GameWorld, player: WorldPlayer, cosmetic: Dictionary) -> bool:
	return player.has_every_cosmetic or totals(world, player)[cosmetic.stat] >= int(cosmetic.need)


## Kazanılmış kozmetiği takar; number 0 çıkarır. Dövüşürken görünüş değişmez.
func wear(world: GameWorld, id: int, kind: int, number: int) -> bool:
	var player := world.players[id]
	if player.sheet == null or kind < 0 or kind >= KINDS.size() or world.combat.fighters[id].in_combat():
		return false
	if number != 0:
		var cosmetic := worn(balance, kind as Kind, number)
		if cosmetic.is_empty() or not is_unlocked(world, player, cosmetic):
			return false
	player.sheet.worn[kind] = number
	player.is_sheet_changed = true
	player.is_profile_changed = true
	return true


## Sahibine gösterilen profil.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var sum := totals(world, player)
	var open: Array = []
	for one: Dictionary in balance.list("cosmetics.list"):
		if player.has_every_cosmetic or sum[one.stat] >= int(one.need):
			open.append(one.id)
	var rows: Array = []
	var here := entry(world, player)
	here.name = world_name
	here.is_here = true
	rows.append(here)
	var others := elsewhere(player)
	for name: String in others:
		var row: Dictionary = others[name].duplicate()
		row.name = name
		row.is_here = false
		rows.append(row)
	return {"stats": sum, "open": open, "worlds": rows,
			"worn": Array(player.sheet.worn if player.sheet else CharacterSheet.bare())}
