class_name SkillBook
extends RefCounted
## Kullanımla gelişen beceriler ve seviye hesabı (B8 Kullanıma dayalı gelişim).

class Skill:
	## Listedeki yeri; ağda ve kayıtta anahtarıyla birlikte aynıdır.
	var index := 0
	var key := ""
	var name := ""
	## Etkisi olmayan becerilerde -1.
	var edge := -1
	var per_level := 0.0
	var weapon := ""
	## AbilityBook.paths sırası; sınıfa bağlı değilse 0.
	var path := 0
	var is_trade := false
	var haste := 0.0


var all: Array[Skill] = []
var cap := 0
var mastery_from := 0
var luck_per_point := 0.0

var _scale := 0.0
var _power := 0.0
var _general_scale := 0.0
var _general_power := 0.0
var _surpass_first := 0.0
var _surpass_decay := 0.0
var _points_first := 0
var _points_last := 0
var _points_step := 0
var _by_key: Dictionary[String, Skill] = {}


static func shared(balance: Node) -> SkillBook:
	if not balance.cache.has("skills"):
		balance.cache["skills"] = SkillBook.new(balance)
	return balance.cache["skills"]


func _init(balance: Node) -> void:
	cap = int(balance.num("growth.cap"))
	mastery_from = int(balance.num("growth.mastery_from"))
	luck_per_point = balance.num("growth.luck_per_point")
	for key: String in ["scale", "power", "general_scale", "general_power", "surpass_first", "surpass_decay"]:
		set("_" + key, balance.num("growth." + key))
	_points_first = int(balance.num("crafting_points.first_level"))
	_points_last = int(balance.num("crafting_points.last_level"))
	_points_step = int(balance.num("crafting_points.level_step"))
	var abilities := AbilityBook.shared(balance)
	for key: String in balance.keys("skills"):
		var at := "skills.%s." % key
		var skill := Skill.new()
		skill.index = all.size()
		skill.key = key
		skill.name = balance.text(at + "name")
		if balance.has_value(at + "edge"):
			skill.edge = Edges.KEYS.find(balance.list(at + "edge")[0])
			skill.per_level = balance.list(at + "edge")[1]
		if balance.has_value(at + "weapon"):
			skill.weapon = balance.text(at + "weapon")
		if balance.has_value(at + "class"):
			skill.path = abilities.paths.find_custom(func(p: AbilityBook.Path) -> bool:
				return p != null and p.key == balance.text(at + "class"))
		if balance.has_value(at + "haste"):
			skill.haste = balance.num(at + "haste")
		skill.is_trade = balance.has_value(at + "trade")
		all.append(skill)
		_by_key[key] = skill


## Bilinmeyen anahtarda null.
func by_key(key: String) -> Skill:
	return _by_key.get(key)


func level_of(xp: float) -> int:
	return mini(cap, floori(pow(xp / _scale, 1.0 / _power) + 0.0001))


func xp_for(level: int) -> float:
	return _scale * pow(level, _power)


func general_level(xp: float) -> int:
	return floori(pow(xp / _general_scale, 1.0 / _general_power) + 0.0001)


func general_xp_for(level: int) -> float:
	return _general_scale * pow(level, _general_power)


## Aşım puanlarının sınırın üstüne kattığı seviye; getirisi giderek azalır (B8).
func surpassed(points: int) -> float:
	return _surpass_first * (1.0 - pow(_surpass_decay, points)) / (1.0 - _surpass_decay)


## Genel seviyenin verdiği toplam zanaatkârlık puanı: 10'dan 100'e her 10 seviyede bir (B8 Zanaatkârlık puanları).
func craft_points(general: int) -> int:
	return maxi(0, (mini(general, _points_last) - _points_first) / _points_step + 1) if general >= _points_first else 0
