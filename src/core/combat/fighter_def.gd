class_name FighterDef
extends RefCounted
## Bir savaşçının değişmeyen değerleri: tür (can, poise, boy) ile kuşanılan eşyaların (silah, zırh) birleşimi.

## Ağda giden tür numarası bu listedeki yerdir.
const KINDS: Array[String] = ["player", "dummy", "ghoul", "warden", "starved_ghoul", "frost_ghoul", "ash_ghoul", "ember_warden",
		"wraith", "raised_ghoul", "turret", "guard", "holy_guard", "hound", "herald",
		"demon", "barricade", "guide", "crewman", "laborer", "crypt_keeper", "townsman", "raider", "raid_chief", "drake",
		"horse", "mule", "goat", "strider", "escort", "deer", "hare", "boar", "wolf", "soldier", "house_guard",
		"raider_archer", "root_mother", "stone_bull", "rime_mother", "ash_soldier", "black_regent", "keep_lord", "sleeping_forge", "stair_shade"]

var kind := 0
## ItemDef.Slot sırasıyla kuşanılanların Item.code değerleri, sonda yedek silah; 0 boş.
var gear: PackedInt32Array = [0, 0, 0, 0, 0, 0]
var health := 0.0
var stamina := 0.0
var poise := 0.0
## Yalnızca yetenek kullananlarda sıfırdan büyüktür.
var essence := 0.0
## Sert kontrolün işleyen payı; bosslarda düşüktür (9.2 özel boss istisnaları).
var control_taken := 1.0
## Yerinde durur, itilmez (taret).
var is_fixed := false
## 0 zırhsız, 1 en ağır zırh (B3 Kaçış: zırh seçimi mobilite seçimidir).
var armor_weight := 0.0
var mass := 1.0
## Beden boyunun insana oranı: vücut bölgeleri, silah ve adım buna göre büyür.
var scale := 1.0
var speed := 1.0
## Önü arkası uzun bedenin yeri; insana benzeyende null.
var shape: BodyShape
## Can 0'da hemen ölmez, yere düşüp kan kaybeder ve bölgesel yara alır (B9).
var bleeds := false
var bleed_ticks := 0
## BodyZones.Zone sırasıyla zırh değerleri.
var armor: PackedFloat32Array = []
## Bölge başına hasar türü -> zırhın o türe karşı etkinliği (9.26). Çıplak bölge boştur.
var armor_vs: Array[Dictionary] = []
## Silahsız oyuncu yumruk dövüşür (9.40); silahsız yaratık saldıramaz.
var weapon := ""
var attacks: Array[AttackDef] = []
var light_chain: PackedInt32Array = []
var heavy_index := -1
## Yalnızca yaratıklarda; yoksa -1.
var special_index := -1
## Yaratığın sırasında adıyla geçen öteki saldırıları -> attacks sırası.
var moves: Dictionary[String, int] = {}
## Her silahla kullanılan tekme ve block'tayken itme (9.40); yoksa -1.
var kick_index := -1
var shove_index := -1
## Zincirin yalnızca uzmana açık son vuruşu var mı (9.40).
var has_expert_blow := false
## Kolluğun yumruğa ve tekmeye kattığı.
var fist_power := 1.0
## Tek elle taşınan silah: boğuşmada öteki el boştur (9.44).
var has_free_hand := true
## Kısa silahın boğuşmadaki darbesi; uzunda null.
var clinch: AttackDef
## Gizlenebilen, çabuk saklanan silah (9.47).
var is_small := false
## Fırlatılınca verdiği darbe; fırlatılamayanda null (9.49).
var throw: AttackDef
var throw_speed := 0.0
var throw_gravity := 0.0
var blade_length := 0.0
var blade_radius := 0.0
var cancel_cost := 0.0
## Silahın kendi yuvasındaki yetenek (9.14); yoksa 0.
var skill := 0
## Kuşanılan silahın kalite ve durumdan gelen hasar payı.
var weapon_power := 1.0
## Yay gibi çekilip bırakılan silahın atışı; yoksa null.
var shot: AttackDef
var shot_speed := Vector2.ZERO
var shot_gravity := 0.0
var shot_radius := 0.0
var shot_life := 0
## Kurulan silahın aşama süreleri; yayda boş (9.36).
var load_ticks: PackedInt32Array = []
## Yürürken kurulabilir mi: hafif arbalet evet, ağır hayır (9.35).
var loads_moving := false
## Atılan mermi türü (ItemDef.ammo).
var ammo := ""
## Kalkanın yarıçapı; kalkansızda 0 (9.28).
var shield_radius := 0.0
## Block'un yarı yayı ve hasar azaltması; sıfırsa ortak değer.
var guard_half_arc := 0.0
var guard_reduction := 0.0
## Silahın ağır vuruşunda ve ağır darbe yiyince tetiklenen büyüler (B10); yoksa null ve boş.
var strike_spell: Spell
var hurt_spells: Array[Spell] = []


## Durumdaki tür ve kuşanılanlara göre tanım. Sunucu ve istemci aynı sonucu bulur; sonuç paylaşılır,
## değiştirilmemelidir. Bilinmeyen numarada null.
static func for_gear(balance: Node, kind_id: int, worn: PackedInt32Array) -> FighterDef:
	var key := "fighter %d:%s" % [kind_id, worn]
	if not balance.cache.has(key):
		if kind_id < 0 or kind_id >= KINDS.size() or worn.size() != Inventory.SLOTS:
			return null
		for slot in worn.size():
			var item := ItemCatalog.shared(balance).by_id(Item.id_in(worn[slot]))
			var wanted := ItemDef.Slot.WEAPON if slot == Inventory.SPARE else slot
			if worn[slot] != 0 and (item == null or item.slot != wanted or Item.condition_in(worn[slot]) >= Item.Condition.size() \
					or not Imbuement.is_known(worn[slot], balance)):
				return null
		balance.cache[key] = _build(balance, KINDS[kind_id], worn)
	return balance.cache[key]


## Türün kendi başlangıç takımıyla yeni bir tanım.
static func load_from(balance: Node, name: String) -> FighterDef:
	var worn: PackedInt32Array = [0, 0, 0, 0, 0, 0]
	for item in starter_gear(balance, name):
		worn[item.slot] = item.id
	return _build(balance, name, worn)


static func starter_gear(balance: Node, name: String) -> Array[ItemDef]:
	var items: Array[ItemDef] = []
	if balance.has_value("fighters.%s.gear" % name):
		for key: String in balance.list("fighters.%s.gear" % name):
			items.append(ItemCatalog.shared(balance).by_key(key))
	return items


static func _build(balance: Node, name: String, worn: PackedInt32Array) -> FighterDef:
	var def := FighterDef.new()
	var path := "fighters.%s." % name
	def.kind = KINDS.find(name)
	def.gear = worn.duplicate()
	for key: String in ["health", "stamina", "poise", "mass"]:
		def.set(key, balance.num(path + key))
	for key: String in ["scale", "speed", "essence", "control_taken"]:
		if balance.has_value(path + key):
			def.set(key, balance.num(path + key))
	def.is_fixed = balance.has_value(path + "is_fixed")
	def.bleeds = balance.has_value(path + "bleeds")
	def.bleed_ticks = CombatRules.to_ticks(balance.num("downed.bleed_s"))
	# Eşya kuşanmayan türlerin silahı ve zırhı kendi bedenidir.
	for zone: String in BodyZones.KEYS:
		var is_natural: bool = balance.has_value(path + "armor")
		def.armor.append(balance.num(path + "armor." + zone) if is_natural else 0.0)
		def.armor_vs.append(_material(balance, balance.text(path + "armor_material")) if is_natural else {})
	if balance.has_value(path + "armor_weight"):
		def.armor_weight = balance.num(path + "armor_weight")
	if balance.has_value(path + "weapon"):
		def.weapon = balance.text(path + "weapon")
	var base_damage: float = balance.num(path + "damage_factor") if balance.has_value(path + "damage_factor") else 1.0
	var damage_factor := base_damage
	var imbued := Imbuement.worn(worn, balance)
	for slot in Inventory.SPARE:
		var code := worn[slot]
		var item := ItemCatalog.shared(balance).by_id(Item.id_in(code))
		if item == null:
			continue
		# Kalite güçlendirir, yıpranma zayıflatır; kırık parça tamamen işe yaramaz olmaz (9.38, 9.39).
		var power: float = 1.0 + balance.num("quality.power") * Item.quality_in(code)
		power *= balance.list("condition.weapon" if item.slot == ItemDef.Slot.WEAPON else "condition.armor")[Item.condition_in(code)]
		var spell := Spell.by_number(balance, Item.spell_in(code))
		if spell and spell.on_heavy:
			def.strike_spell = spell
		elif spell:
			def.hurt_spells.append(spell)
		var item_weight := item.weight
		for row in imbued:
			if row[0] == slot:
				power *= 1.0 + (row[1].damage if item.slot == ItemDef.Slot.WEAPON else row[1].armor) * row[2]
				item_weight *= 1.0 + row[1].weight * row[2]
		if item.slot == ItemDef.Slot.WEAPON:
			def.weapon = item.weapon
			def.weapon_power = item.damage_factor * power
			damage_factor = def.weapon_power * base_damage
		else:
			var zone := item.slot - ItemDef.Slot.HEAD
			def.armor[zone] = item.armor * power
			def.armor_vs[zone] = _material(balance, item.material)
			def.armor_weight = minf(1.0, def.armor_weight + item_weight)
	if balance.has_value(path + "armor_poise"):
		def.poise += balance.num(path + "armor_poise") * def.armor_weight
	if balance.has_value(path + "unarmed"):
		def.fist_power = 1.0 + balance.num("grapple.fist_armor") * def.armor[BodyZones.Zone.ARMS]
		if def.weapon.is_empty():
			def.weapon = balance.text(path + "unarmed")
			damage_factor = base_damage * def.fist_power
	def._load_weapon(balance, balance.num(path + "windup_factor"), damage_factor)
	for row in imbued:
		def.poise += row[1].poise * row[2]
		def.stamina += row[1].stamina * row[2]
		for attack: AttackDef in def.attacks + ([def.shot] if def.shot else []):
			attack.poise_damage *= 1.0 + row[1].poise_damage * row[2]
			attack.stamina_cost *= 1.0 + row[1].stamina_cost * row[2]
	if balance.has_value(path + "unarmed"):
		def.kick_index = def.attacks.size()
		def.attacks.append(AttackDef.load_from(balance, "grapple.kick", 1.0, 1.0))
		def.shove_index = def.attacks.size()
		def.attacks.append(AttackDef.load_from(balance, "grapple.shove", 1.0, 1.0))
	# Türün ağır vuruşu silahınkinin yerine geçer; silahı alan oyuncuya geçmez.
	if balance.has_value(path + "heavy"):
		def.heavy_index = def.attacks.size()
		def.attacks.append(AttackDef.load_from(balance, path + "heavy", 1.0, base_damage))
	if balance.has_value(path + "special"):
		def.special_index = def.attacks.size()
		def.attacks.append(AttackDef.load_from(balance, path + "special", 1.0, base_damage))
	if balance.has_value(path + "moves"):
		for move in balance.keys(path + "moves"):
			def.moves[move] = def.attacks.size()
			def.attacks.append(AttackDef.load_from(balance, path + "moves." + move, 1.0, base_damage))
	if balance.has_value(path + "body"):
		def.shape = BodyShape.read(balance, path + "body", def.kind, def.scale)
	for i in def.attacks.size():
		var attack := def.attacks[i]
		if attack.is_area() or attack.is_gesture() or def.is_brawl(i):
			continue
		if def.shape:
			attack.start_from(def.shape.front / def.scale, def.blade_length)
		if def.scale > 1.0:
			attack.aim_down(balance.num("giants.reach_height") / def.scale, balance.num("giants.head_height") / def.scale, def.blade_length)
	return def


## Elindeki silahla değil, bedeniyle vurduğu saldırı mı.
func is_brawl(attack_index: int) -> bool:
	return attack_index >= 0 and (attack_index == kick_index or attack_index == shove_index)


## Elinden alınabilen bir silahı var mı; yaratığın pençesi alınamaz (9.45).
func can_be_disarmed() -> bool:
	return kick_index >= 0 and gear[ItemDef.Slot.WEAPON] != 0


func radius() -> float:
	return BodyZones.RADIUS * scale


## Bedenin merkezden önüne uzaklığı.
func front() -> float:
	return shape.front if shape else radius()


## Bedenin merkezden en uzak ucu.
func extent() -> float:
	return maxf(shape.front, shape.back) if shape else radius()


func height() -> float:
	return BodyZones.HEIGHT * scale


func _load_weapon(balance: Node, windup_factor: float, damage_factor: float) -> void:
	if weapon.is_empty():
		return
	var path := "weapons.%s." % weapon
	for key: String in ["blade_length", "blade_radius", "cancel_cost"]:
		set(key, balance.num(path + key))
	var names: PackedStringArray = balance.keys(path + "attacks")
	for attack_name in names:
		attacks.append(AttackDef.load_from(balance, path + "attacks." + attack_name, windup_factor, damage_factor))
	for attack_name: String in balance.list(path + "light_chain"):
		light_chain.append(names.find(attack_name))
	has_free_hand = not balance.has_value(path + "two_handed")
	has_expert_blow = balance.has_value(path + "expert_blow")
	if balance.has_value(path + "guard_reduction"):
		guard_reduction = balance.num(path + "guard_reduction")
	if balance.has_value(path + "clinch"):
		clinch = AttackDef.load_blow(balance, path + "clinch", damage_factor)
	is_small = balance.has_value(path + "small")
	if balance.has_value(path + "throw"):
		throw = AttackDef.load_blow(balance, path + "throw", damage_factor)
		throw_speed = balance.num(path + "throw.speed")
		throw_gravity = balance.num(path + "throw.gravity")
	if balance.has_value(path + "skill"):
		skill = AbilityBook.shared(balance).by_key(balance.text(path + "skill")).id
	if balance.has_value(path + "shot"):
		_load_shot(balance, path + "shot.", damage_factor)
	if balance.has_value(path + "shield"):
		shield_radius = balance.num(path + "shield.radius")
		guard_half_arc = deg_to_rad(balance.num(path + "shield.arc_deg")) * 0.5
		guard_reduction = balance.num(path + "shield.damage_reduction")
	heavy_index = names.find(balance.text(path + "heavy"))
	if heavy_index < 0 or light_chain.is_empty() or light_chain.has(-1):
		push_error("Silahın saldırı listesi bozuk: %s" % path)


func _load_shot(balance: Node, path: String, damage_factor: float) -> void:
	shot = AttackDef.new()
	shot.name = "shot"
	shot.damage_type = "pierce"
	for field: String in ["damage", "penetration", "poise_damage", "knockback", "block_cost"]:
		shot.set(field, balance.num(path + field))
	shot.damage *= damage_factor
	shot_speed = balance.num_range(path + "speed")
	shot_gravity = balance.num(path + "gravity")
	shot_radius = balance.num(path + "radius")
	shot_life = CombatRules.to_ticks(balance.num(path + "life_s"))
	ammo = balance.text(path + "ammo")
	if balance.has_value(path + "load_s"):
		for seconds: float in balance.list(path + "load_s"):
			load_ticks.append(CombatRules.to_ticks(seconds))
		loads_moving = balance.has_value(path + "loads_moving")


static func _material(balance: Node, name: String) -> Dictionary:
	var effect := {}
	for type: String in balance.keys("armor_materials." + name):
		effect[type] = balance.num("armor_materials.%s.%s" % [name, type])
	return effect
