class_name AbilityDef
extends RefCounted
## Bir yeteneğin değişmeyen değerleri (B3 Cast tipleri, B4 Öz enerjisi ve büyü). Süreler adım cinsindendir.

enum Cast { INSTANT, ANIMATED, CHANNELED, DEPLOYED }
enum Shape { SELF, AREA, BEAM, BOLT, FIELD, SUMMON }

const CASTS: Array[String] = ["instant", "animated", "channeled", "deployed"]
const SHAPES: Array[String] = ["self", "area", "beam", "bolt", "field", "summon"]

## 1'den başlar; 0 yetenek yok. Ağda gider.
var id := 0
var key := ""
var name := ""
var text := ""
var cast := Cast.INSTANT
var shape := Shape.SELF
var stamina := 0.0
var essence := 0.0
var cooldown := 0
var windup := 0
var active := 0
var recovery := 0
## Kanalizenin vuruş aralığı; tek vuruşlukta active kadardır.
var every := 1
## Hazırlıkta ve kanalizede yürüyüş payı; still ise yürümek keser (9.6).
var move := 0.0
var turn := 0.0
var still := false
## Aktif evrede bakılan yöne atılma, metre; eksi geriye.
var dash := 0.0
var evades := false
var ghost := false

var offset := 0.0
var radius := 0.0
var length := 0.0
## Dilimin yarı açısı; tam dairede PI.
var half_arc := PI
## Etki uzakta doğar (gökten iner): arada engel aranmaz.
var remote := false
## Kendi silahının gücünü kullanır; silahı aşındırır.
var with_weapon := false

## Vuruş değerleri; hasar yoksa null.
var hit: AttackDef
var heal := 0.0
var self_heal := 0.0
var drain := 0.0
## Effects.Status -> adım.
var own_effects: Dictionary[int, int] = {}
## radius içindeki dostlara, kendisi dâhil.
var ally_effects: Dictionary[int, int] = {}
## Sert kontrolü çözer (9.3).
var frees := false
## İyileştirdiği dosttan yanma, zehir ve vebayı siler.
var cleanses := false
## Kanalizenin son vuruşunda alandaki yerdeki dostları kaldırır.
var revives := false
## Kendi canından ödenen bedel.
var blood := 0.0

var count := 1
var spread := 0.0
## Yan yana kurulan alanların ya da çağrıların arası, metre.
var gap := 0.0
## Mermi savaşçıda durmaz, arkasındakine de çarpar.
var pierces := false
var speed := 0.0
var gravity := 0.0
var rise := 0.0
var burst := 0.0
## Çağrıda 0: süresizdir.
var life := 0

var arm := 0
var limit := 0
var triggers := false
var breaks := false
var hides := false
## Kurulduğu yerde, arm bitince kendiliğinden patlar; yeri o ana dek işaretlidir (9.23). Yaratık yeteneklerinde vardır.
var erupts := false
## Kabaranların dizilişi: ring çevreye eşit dağıtır; yoksa lanes kol, her kolda march metre arayla. Sıradaki arm_step sonra kabarır.
var ring := false
var lanes := 1
var march := 0.0
var arm_step := 0
## Yalnızca yaratıkların: bedeli ve beklemesi yoktur, sırası beyindedir.
var is_natural := false
## İkinci kullanış, en çok tether metre ötedeki alana geri döndürür. settle: ikisi arasındaki bekleme.
var returns := false
var tether := 0.0
var settle := 0

var summons := ""
## Bu uzaklıkta bir yaratık ölüsü ister.
var needs_body := 0.0


static func load_from(balance: Node, ability_key: String, section: String = "abilities") -> AbilityDef:
	var def := AbilityDef.new()
	var path := "%s.%s." % [section, ability_key]
	def.key = ability_key
	def.name = balance.text(path + "name")
	def.text = balance.text(path + "text")
	def.cast = CASTS.find(balance.text(path + "cast")) as Cast
	def.shape = SHAPES.find(balance.text(path + "shape")) as Shape
	if def.cast < 0 or def.shape < 0:
		push_error("Yeteneğin türü ya da biçimi bilinmiyor: %s" % ability_key)
	for field: String in ["stamina", "essence", "move", "dash", "offset", "radius", "length", "heal", "self_heal", "drain",
			"speed", "gravity", "burst", "needs_body", "blood", "gap", "tether", "march"]:
		def.set(field, _num(balance, path + field))
	for field: String in ["turn", "rise", "spread"]:
		def.set(field, deg_to_rad(_num(balance, path + field)))
	for field: String in ["still", "evades", "ghost", "remote", "with_weapon", "frees", "triggers", "breaks", "hides", "cleanses",
			"revives", "pierces", "returns", "erupts", "ring"]:
		def.set(field, balance.has_value(path + field))
	for field: String in ["cooldown", "windup", "active", "recovery", "life", "arm", "settle", "arm_step"]:
		def.set(field, CombatRules.to_ticks(_num(balance, path + field + "_s")))
	def.active = maxi(1, def.active)
	def.every = CombatRules.to_ticks(_num(balance, path + "every_s")) if balance.has_value(path + "every_s") else def.active
	def.count = int(_num(balance, path + "count", 1.0))
	def.limit = int(_num(balance, path + "limit"))
	def.lanes = int(_num(balance, path + "lanes", 1.0))
	if balance.has_value(path + "arc"):
		def.half_arc = deg_to_rad(balance.num(path + "arc")) * 0.5
	if balance.has_value(path + "summons"):
		def.summons = balance.text(path + "summons")
	def.own_effects = Effects.read(balance, path + "own_effects")
	def.ally_effects = Effects.read(balance, path + "ally_effects")
	var effects := Effects.read(balance, path + "effects")
	if balance.has_value(path + "damage") or not effects.is_empty():
		def.hit = AttackDef.new()
		def.hit.name = ability_key
		def.hit.effects = effects
		def.hit.damage_type = balance.text(path + "type") if balance.has_value(path + "type") else "essence"
		for field: String in ["damage", "penetration", "poise_damage", "knockback", "block_cost"]:
			def.hit.set(field, _num(balance, path + field))
	return def


func total() -> int:
	return windup + active + recovery


func phase_at(tick: int) -> AttackDef.Phase:
	if tick < windup:
		return AttackDef.Phase.WINDUP
	return AttackDef.Phase.ACTIVE if tick < windup + active else AttackDef.Phase.RECOVERY


## Kabaranlardan i'incisinin yeri: x sola açı, y uzaklık.
func eruption(i: int) -> Vector2:
	if ring:
		return Vector2(TAU * i / count, offset)
	return Vector2(spread * (i % lanes - (lanes - 1) * 0.5), offset + march * (i / lanes))


func eruption_delay(i: int) -> int:
	return arm + arm_step * (i / lanes)


func is_channel() -> bool:
	return cast == Cast.CHANNELED


## Süresiz tek yoldaş çağrısı (B8 Beastmaster).
func is_lasting() -> bool:
	return shape == Shape.SUMMON and life == 0


## Kesilebildiği süre: anlık hiç; hazırlıklı ve kurulumlu hazırlıkta; kanalize bitene dek (B3 Cast tipleri).
func is_breakable_at(tick: int) -> bool:
	if cast == Cast.INSTANT:
		return false
	return tick < windup + (active if is_channel() else 0)


## Bütün vuruşları isabet ederse vereceği can hasarı.
func full_damage() -> float:
	if hit == null:
		return 0.0
	return hit.damage * count * (ceili(float(active) / every) if is_channel() else 1)


## Bu yeteneği kullanmaya değer en uzak hedef; denemeler ve çağrılar için.
func reach() -> float:
	match shape:
		Shape.AREA:
			return offset + radius * 0.8 + maxf(0.0, dash) * 0.8
		Shape.BEAM:
			return length * 0.9
		Shape.BOLT:
			return minf(11.0, speed * life * CombatRules.DT * 0.7)
		Shape.FIELD:
			return offset + radius
		Shape.SUMMON:
			return 9.0
	return 2.5


static func _num(balance: Node, path: String, default: float = 0.0) -> float:
	return balance.num(path) if balance.has_value(path) else default
