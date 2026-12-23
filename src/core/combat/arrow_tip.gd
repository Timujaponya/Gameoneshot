class_name ArrowTip
extends RefCounted
## Okun malzemesi (9.32): yayın atışını değiştirir ve nereye çarpınca sağlam kaldığını söyler (9.31).

## Eşya numarası; ücretsiz kaba okta 0.
var item := 0
var keeps: Array[String] = []

var _damage := 1.0
var _penetration := 1.0
var _type := ""
var _effects: Dictionary[int, int] = {}
var _made: Dictionary[AttackDef, AttackDef] = {}


## Eşya numarası -> uç. 0 kaba oktur.
static func shared(balance: Node) -> Dictionary[int, ArrowTip]:
	if not balance.cache.has("arrow_tips"):
		var tips: Dictionary[int, ArrowTip] = {}
		for key: String in balance.keys("arrows"):
			var tip := ArrowTip.new()
			tip.item = 0 if key == "none" else ItemCatalog.shared(balance).by_key(key).id
			var path := "arrows.%s." % key
			tip._damage = balance.num(path + "damage")
			tip._penetration = balance.num(path + "penetration")
			tip.keeps.assign(balance.list(path + "keeps"))
			if balance.has_value(path + "type"):
				tip._type = balance.text(path + "type")
			tip._effects = Effects.read(balance, path + "effects")
			tips[tip.item] = tip
		balance.cache["arrow_tips"] = tips
	return balance.cache["arrow_tips"]


func tip(shot: AttackDef) -> AttackDef:
	if not _made.has(shot):
		var made := AttackDef.new()
		for field: String in ["name", "damage_type", "poise_damage", "knockback", "block_cost"]:
			made.set(field, shot.get(field))
		made.damage = shot.damage * _damage
		made.penetration = shot.penetration * _penetration
		made.effects = _effects
		if not _type.is_empty():
			made.damage_type = _type
		_made[shot] = made
	return _made[shot]
