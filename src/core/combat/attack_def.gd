class_name AttackDef
extends RefCounted
## Tek bir saldırının değişmeyen değerleri. Süreler adım (tick) cinsindendir.

enum Phase { WINDUP, ACTIVE, RECOVERY }
## Vuruşun yoluna yükseklik için kaç yerinde bakıldığı.
const SAMPLES := 20
## Uzun bedenli yaratığın vuruşunun burnundan öteye geçen payı (ölçeksiz).
const PAST_NOSE := 0.3

var name := ""
var windup := 0
var active := 0
var recovery := 0
## Kılıcın aktif evredeki yolu: (yön rad, eğim rad, el yüksekliği, el uzaklığı).
var from_pose := Vector4.ZERO
var to_pose := Vector4.ZERO
var damage_type := ""
var damage := 0.0
var penetration := 0.0
var poise_damage := 0.0
var knockback := 0.0
var stamina_cost := 0.0
var block_cost := 0.0
var lunge := 0.0
## Sıfırdan büyükse saldırı kılıçla değil, önündeki daireye tek anda vurur ve yerde önceden gösterilir (9.23).
var area_radius := 0.0
var area_offset := 0.0
## Effects.Status -> adım: isabet edenin üstünde kalan etkiler (9.5, 9.32).
var effects: Dictionary[int, int] = {}
## Hazırlık bitince salınan yaratık yetenekleri (abilities.json foe_abilities): kabaran kök, buz mermisi, duruş.
var casts: PackedStringArray = []
## Sıfırdan büyükse hücumdur: engele çarpan bu kadar adım sersemler ve yolu yerde önceden gösterilir (9.23).
var crash := 0
## Hazırlığın iptal edilebildiği ilk adımlar ve toparlanmanın iptale açıldığı adım (9.9).
var cancel_windup_ticks := 0
var cancel_recovery_tick := 0
## Evrelere göre dönüş hızı, radyan/sn (9.10).
var turn_windup := 0.0
var turn_active := 0.0
var turn_recovery := 0.0


## Savuruşu olmayan vuruş: yalnızca etkisi (diz, fırlatma, silahın boğuşmadaki darbesi).
static func load_blow(balance: Node, path: String, damage_factor: float) -> AttackDef:
	var def := AttackDef.new()
	def.name = path.get_slice(".", path.get_slice_count(".") - 1)
	def.damage_type = balance.text(path + ".type")
	for key: String in ["damage", "penetration", "poise_damage", "knockback", "stamina_cost", "block_cost"]:
		def.set(key, balance.num("%s.%s" % [path, key]) if balance.has_value("%s.%s" % [path, key]) else 0.0)
	def.damage *= damage_factor
	return def


static func load_from(balance: Node, path: String, windup_factor: float, damage_factor: float) -> AttackDef:
	var def := AttackDef.new()
	def.name = path.get_slice(".", path.get_slice_count(".") - 1)
	def.windup = CombatRules.to_ticks(balance.num(path + ".windup_s") * windup_factor)
	def.active = CombatRules.to_ticks(balance.num(path + ".active_s"))
	def.recovery = CombatRules.to_ticks(balance.num(path + ".recovery_s"))
	def.from_pose = _pose(balance.list(path + ".from"))
	def.to_pose = _pose(balance.list(path + ".to"))
	def.damage_type = balance.text(path + ".type")
	for key: String in ["damage", "penetration", "poise_damage", "knockback", "stamina_cost", "block_cost", "lunge"]:
		def.set(key, balance.num("%s.%s" % [path, key]))
	def.damage *= damage_factor
	if balance.has_value(path + ".area_radius"):
		def.area_radius = balance.num(path + ".area_radius")
		def.area_offset = balance.num(path + ".area_offset")
	def.effects = Effects.read(balance, path + ".effects")
	if balance.has_value(path + ".casts"):
		def.casts = PackedStringArray(balance.list(path + ".casts"))
	if balance.has_value(path + ".crash_s"):
		def.crash = CombatRules.to_ticks(balance.num(path + ".crash_s"))
	for key: String in ["turn_windup", "turn_active", "turn_recovery"]:
		def.set(key, deg_to_rad(balance.num("%s.%s" % [path, key])))
	def.cancel_windup_ticks = roundi(def.windup * balance.num(path + ".cancel_windup_until"))
	def.cancel_recovery_tick = def.windup + def.active \
			+ roundi(def.recovery * balance.num(path + ".cancel_recovery_from"))
	return def


func is_area() -> bool:
	return area_radius > 0.0


## Kendisi vurmaz, yalnızca yeteneğini salar.
func is_gesture() -> bool:
	return not casts.is_empty() and damage <= 0.0 and poise_damage <= 0.0


## Uzun bedenli yaratık başıyla vurur: yol öne kayar, en ileri ucu burnun PAST_NOSE ötesine varır; görülen baş ile isabet ayrılmaz (ölçeksiz).
func start_from(nose: float, blade_length: float) -> void:
	var by := nose + PAST_NOSE - maxf(from_pose.w, to_pose.w) - blade_length
	from_pose = _ahead(from_pose, by, blade_length)
	to_pose = _ahead(to_pose, by, blade_length)


static func _ahead(pose: Vector4, by: float, blade_length: float) -> Vector4:
	var reach := pose.w + blade_length
	var tip := Vector2(sin(pose.x) * reach, cos(pose.x) * reach + by)
	return Vector4(atan2(tip.x, tip.y), pose.y, pose.z, tip.length() - blade_length)


## İri bedenin silahı da büyür; ucu öne geldiği anda head üstünden geçen vuruş, o an height yüksekliğinde olacak kadar aşağıdan savrulur (ölçeksiz).
func aim_down(height: float, head: float, blade_length: float) -> void:
	var ahead := INF
	var lowest := INF
	for i in SAMPLES + 1:
		var pose := pose_at(float(i) / SAMPLES)
		var tip := pose.z + sin(pose.y) * blade_length
		# Önünden geçişi; dikine vuruşta en alçak anı.
		if absf(pose.x) < ahead - 0.01 or (absf(pose.x) < ahead + 0.01 and tip < lowest):
			ahead = absf(pose.x)
			lowest = tip
	if lowest > head:
		from_pose.z -= lowest - height
		to_pose.z -= lowest - height


## Hücumun süpürdüğü yol: x yarı en, y boy.
func lane(def: FighterDef) -> Vector2:
	var reach := (maxf(from_pose.w, to_pose.w) + def.blade_length) * def.scale
	var side := maxf(absf(sin(from_pose.x)), absf(sin(to_pose.x))) * reach
	return Vector2(side + def.blade_radius * def.scale + BodyZones.RADIUS, lunge + reach)


func area_center(s: FighterState) -> Vector3:
	return s.position + s.forward() * area_offset


func total() -> int:
	return windup + active + recovery


func phase_at(tick: int) -> Phase:
	if tick < windup:
		return Phase.WINDUP
	return Phase.ACTIVE if tick < windup + active else Phase.RECOVERY


func turn_rate_at(tick: int) -> float:
	match phase_at(tick):
		Phase.WINDUP:
			return turn_windup
		Phase.ACTIVE:
			return turn_active
	return turn_recovery


## Aktif evrenin [0, 1] ilerlemesindeki kılıç duruşu. Görünüm de aynı yolu çizer:
## oyuncunun gördüğü kılıç ile isabet eden kılıç aynıdır (9.11).
func pose_at(progress: float) -> Vector4:
	return from_pose.lerp(to_pose, progress)


static func _pose(values: Array) -> Vector4:
	if values.size() != 4:
		push_error("Kılıç duruşu dört sayı olmalı: %s" % [values])
		return Vector4.ZERO
	return Vector4(deg_to_rad(values[0]), deg_to_rad(values[1]), values[2], values[3])
