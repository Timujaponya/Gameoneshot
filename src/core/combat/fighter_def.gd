class_name FighterDef
extends RefCounted
## Bir savaşçı türünün değişmeyen değerleri: can, zırh, silah.

var health := 0.0
var stamina := 0.0
var poise := 0.0
## 0 zırhsız, 1 en ağır zırh (B3 Kaçış: zırh seçimi mobilite seçimidir).
var armor_weight := 0.0
var mass := 1.0
## BodyZones.Zone sırasıyla zırh değerleri.
var armor: PackedFloat32Array = []
## Hasar türü -> zırhın o türe karşı etkinliği (9.26).
var armor_vs: Dictionary[String, float] = {}
var attacks: Array[AttackDef] = []
var light_chain: PackedInt32Array = []
var heavy_index := 0
var blade_length := 0.0
var blade_radius := 0.0
var cancel_cost := 0.0


static func load_from(balance: Node, name: String) -> FighterDef:
	var def := FighterDef.new()
	var path := "fighters.%s." % name
	for key: String in ["health", "stamina", "poise", "armor_weight", "mass"]:
		def.set(key, balance.num(path + key))
	for zone: String in BodyZones.KEYS:
		def.armor.append(balance.num(path + "armor." + zone))
	var material := "armor_materials." + (balance.text(path + "armor_material") as String)
	for type: String in balance.keys(material):
		def.armor_vs[type] = balance.num("%s.%s" % [material, type])

	var weapon := "weapons.%s." % balance.text(path + "weapon")
	for key: String in ["blade_length", "blade_radius", "cancel_cost"]:
		def.set(key, balance.num(weapon + key))
	var names: PackedStringArray = balance.keys(weapon + "attacks")
	for attack_name in names:
		var attack := AttackDef.load_from(balance, weapon + "attacks." + attack_name, balance.num(path + "windup_factor"))
		if not def.armor_vs.has(attack.damage_type):
			push_error("Bilinmeyen hasar türü: %s" % attack.damage_type)
		def.attacks.append(attack)
	for attack_name: String in balance.list(weapon + "light_chain"):
		def.light_chain.append(names.find(attack_name))
	def.heavy_index = names.find(balance.text(weapon + "heavy"))
	if def.heavy_index < 0 or def.light_chain.is_empty() or def.light_chain.has(-1):
		push_error("Silahın saldırı listesi bozuk: %s" % weapon)
	return def
