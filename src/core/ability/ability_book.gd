class_name AbilityBook
extends RefCounted
## Bütün yetenekler, sınıflar ve mastery dalları (B8 Sınıflar ve mastery). İki taraf aynı dosyadan aynı numaraları çıkarır.

## Yuvalar (9.14): iki sınıf yeteneği, mastery yeteneği, silahın yeteneği, kontrol bozma.
enum Slot { FIRST, SECOND, MASTERY, WEAPON, BREAK }

const SLOTS := 5
## FighterState.cooldowns içinde, kuşanılmayan silahın yeteneğinin beklemesi (9.14: değişim sıfırlamaz).
const SPARE_COOLDOWN := 5
const BREAK_FREE := "break_free"

class Path:
	## 1'den başlar; 0 henüz seçilmemiş.
	var id := 0
	var key := ""
	var name := ""
	var nature := ""
	var abilities: Array[AbilityDef] = []
	var passive := Edges.Kind.WEAPON
	var passive_share := 0.0
	var starter := ""


class Mastery:
	var id := 0
	var key := ""
	var name := ""
	var path := 0
	## Dalın üçüncü yuvası (V-60).
	var ability: AbilityDef
	var passive := Edges.Kind.WEAPON
	var passive_share := 0.0


var all: Array[AbilityDef] = [null]
var paths: Array[Path] = [null]
var masteries: Array[Mastery] = [null]

var _ids: Dictionary[String, int] = {}


static func shared(balance: Node) -> AbilityBook:
	if not balance.cache.has("abilities"):
		balance.cache["abilities"] = AbilityBook.new(balance)
	return balance.cache["abilities"]


func _init(balance: Node) -> void:
	for key in balance.keys("abilities"):
		var def := AbilityDef.load_from(balance, key)
		def.id = all.size()
		_ids[key] = def.id
		all.append(def)
	# Yaratıklarınki sondadır; oyuncunun yuvasına hiçbir yoldan girmez.
	for key in balance.keys("foe_abilities"):
		var def := AbilityDef.load_from(balance, key, "foe_abilities")
		def.is_natural = true
		def.id = all.size()
		_ids[key] = def.id
		all.append(def)
	for key in balance.keys("classes"):
		var at := "classes.%s." % key
		var path := Path.new()
		path.id = paths.size()
		path.key = key
		path.name = balance.text(at + "name")
		path.nature = balance.text(at + "nature")
		for ability: String in balance.list(at + "abilities"):
			path.abilities.append(by_key(ability))
		path.passive = Edges.KEYS.find(balance.list(at + "passive")[0]) as Edges.Kind
		path.passive_share = balance.list(at + "passive")[1]
		if balance.has_value(at + "starter"):
			path.starter = balance.text(at + "starter")
		paths.append(path)
	var cap: float = balance.num("mastery.max_passive_stat_bonus")
	for key in balance.keys("masteries"):
		var at := "masteries.%s." % key
		var mastery := Mastery.new()
		mastery.id = masteries.size()
		mastery.key = key
		mastery.name = balance.text(at + "name")
		mastery.path = paths.find_custom(func(p: Path) -> bool: return p != null and p.key == balance.text(at + "class"))
		if balance.has_value(at + "ability"):
			mastery.ability = by_key(balance.text(at + "ability"))
			mastery.passive = Edges.KEYS.find(balance.list(at + "passive")[0]) as Edges.Kind
			# Üst sınır veride yanlış yazılsa da aşılmaz (B8: en fazla %5-8).
			mastery.passive_share = minf(cap, balance.list(at + "passive")[1])
		masteries.append(mastery)


func by_key(key: String) -> AbilityDef:
	if not _ids.has(key):
		push_error("Bilinmeyen yetenek: %s" % key)
		return null
	return all[_ids[key]]


## Bilinmeyen numarada null.
func by_id(id: int) -> AbilityDef:
	return all[id] if id > 0 and id < all.size() else null


func path_of(id: int) -> Path:
	return paths[id] if id > 0 and id < paths.size() else null


func mastery_of(id: int) -> Mastery:
	return masteries[id] if id > 0 and id < masteries.size() else null


## Savaşçının yuvasındaki yetenek; boşsa null. Yaratıkların yuvası yoktur.
func in_slot(s: FighterState, def: FighterDef, slot: int) -> AbilityDef:
	if def.essence <= 0.0:
		return null
	match slot:
		Slot.FIRST, Slot.SECOND:
			var path := path_of(s.path)
			return path.abilities[slot] if path else null
		Slot.MASTERY:
			var mastery := mastery_of(s.mastery)
			return mastery.ability if mastery and mastery.path == s.path else null
		Slot.WEAPON:
			return by_id(def.skill)
	return by_key(BREAK_FREE)


func slot_of(s: FighterState, def: FighterDef, ability: AbilityDef) -> int:
	for slot in SLOTS:
		if in_slot(s, def, slot) == ability:
			return slot
	return -1
