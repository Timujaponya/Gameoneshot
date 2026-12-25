class_name FighterView
extends Node3D
## Savaşçı durumunu çizer; kurallara hiçbir şey geri vermez. Kukla geçici şekildir (ASSETS_TODO.md).
## Aktif evrede kılıç, isabet hesabının kullandığı yolu birebir izler (AttackDef.pose_at).

## Efsanevi özlerin silahtaki ışığı, legends.kinds sırasıyla.
const LEGEND_COLORS: Array[Color] = [Color(1.0, 0.42, 0.15), Color(0.45, 0.75, 1.0), Color(0.9, 0.8, 0.5), Color(0.75, 0.75, 0.95), Color(0.5, 0.9, 0.6)]
const Action := FighterState.Action
const Zone := BodyZones.Zone
const BODY_MODEL := preload("res://assets/models/chr_wanderer.glb")
const BEAST_MODEL := preload("res://assets/models/chr_ghoul.glb")
const WRAITH_MODEL := preload("res://assets/models/chr_wraith.glb")
const TURRET_MODEL := preload("res://assets/models/prop_turret.glb")
const HOUND_MODEL := preload("res://assets/models/chr_hound.glb")
const HERALD_MODEL := preload("res://assets/models/chr_herald.glb")
const DEMON_MODEL := preload("res://assets/models/chr_demon.glb")
const DRAKE_MODEL := preload("res://assets/models/chr_drake.glb")
const FUR_GEAR := preload("res://assets/models/gear_fur.glb")
## Bedenin üstüne giyilen kıyafetler (docs/ASSETS_TODO.md, Takım bağlama).
const OUTFITS: Dictionary[String, PackedScene] = {
	"guard": preload("res://assets/models/gear_guard.glb"), "holy_guard": preload("res://assets/models/gear_holy_guard.glb"),
	"house_guard": preload("res://assets/models/gear_guard.glb"),
	"guide": preload("res://assets/models/gear_guide.glb"), "crewman": preload("res://assets/models/gear_crew.glb"),
	"laborer": preload("res://assets/models/gear_worker_apron.glb"), "crypt_keeper": preload("res://assets/models/gear_crypt_keeper.glb"),
	"dummy": preload("res://assets/models/gear_dummy.glb"), "grandmaster": preload("res://assets/models/gear_grandmaster.glb"),
}
const ROD_MODEL := preload("res://assets/models/wpn_fishing_rod.glb")
const FLOAT_MODEL := preload("res://assets/models/prop_fishing_float.glb")
## Oltanın ucu, kabzadan.
const ROD_TIP := Vector3(0, 0, -1.75)
## Savurmanın ve şamandıranın suya varmasının süresi, sn; sesi de buna göredir (claude_sounds.py rod_cast).
const ROD_SWING_S := 0.3
const ROD_LANDS_S := 0.75
## Yukarıdaki kameradan seçilsin diye gerçek boyundan büyüktür.
const FLOAT_SCALE := 2.4
const BARRICADE_MODEL := preload("res://assets/models/prop_barricade.glb")
## Zırh modeli kumaş ve deri ya da plaka takımından gelir; Bekçi'nin takımı da plakadır.
const LEATHER_GEAR := preload("res://assets/models/gear_leather.glb")
const PLATE_GEAR := preload("res://assets/models/gear_warden.glb")
## Silah modeli ve kabzadan uca boyu.
const WEAPONS: Dictionary[String, Array] = {
	"longsword": [preload("res://assets/models/wpn_sword_iron.glb"), 1.05],
	"greatsword": [preload("res://assets/models/wpn_greatsword_meshy.glb"), 1.35],
	"claws": [preload("res://assets/models/wpn_ghoul_claws.glb"), 0.6],
	"hatchet": [preload("res://assets/models/wpn_axe_throwing.glb"), 0.55],
	"branch": [preload("res://assets/models/wpn_branch.glb"), 0.72],
	"sword_shield": [preload("res://assets/models/wpn_sword_iron.glb"), 1.05],
}
## Üstündeki etkinin rengi; birkaçı birdense sıradaki ilki görünür (B2 Okunabilirlik).
const STATUS_COLORS: Dictionary[Effects.Status, Color] = {
	Effects.Status.BURN: Color(1.0, 0.35, 0.05), Effects.Status.FROST: Color(0.3, 0.65, 1.0),
	Effects.Status.POISON: Color(0.35, 0.75, 0.1), Effects.Status.STUN: Color(0.95, 0.85, 0.3),
	Effects.Status.ROOT: Color(0.55, 0.4, 0.2), Effects.Status.COUNTER: Color(1.0, 0.85, 0.5),
	Effects.Status.SILENCE: Color(0.45, 0.25, 0.6), Effects.Status.WARD: Color(0.75, 0.7, 0.45),
	Effects.Status.WET: Color(0.15, 0.3, 0.5),
}
const GEAR_PARTS: Dictionary[int, Array] = {
	Zone.HEAD: ["Head/Armor_Head"], Zone.TORSO: ["Torso/Armor_Torso"], Zone.LEGS: ["Leg_L/Armor_Legs_L", "Leg_R/Armor_Legs_R"],
	Zone.ARMS: ["Shoulder_L", "Shoulder_R", "../Forearm_L/Armor_Arms_L", "../Forearm_R/Armor_Arms_R"],
}
## Taret kollarının uçları kirişin uçlarına denk gelsin diye yayın yeri.
const TURRET_BOW := Vector3(0, 1.3, -0.5)
const ARM_PART := 0.34
const LEG_SWING := 0.75
const TRAIL_POINTS := 10
const IDLE_HAND := Vector3(0.12, 1.02, -0.36)
const IDLE_BLADE := Vector3(-0.12, 0.72, -0.55)

var cloth := Color(0.2, 0.23, 0.26)
var skin := Color(0.55, 0.45, 0.38)
var accent := Color(0.42, 0.2, 0.13)
## Oyuncunun seçtiği görünüş (CharacterSheet.look); boşsa hazır model.
var look: PackedByteArray = []
## Takılı kozmetikler (CharacterSheet.worn); boşsa oyuncu değil.
var worn: PackedByteArray = []
## Başının üstünde okunan ad; boşsa yazılmaz.
var title := ""
var is_wooden := false
## Türün kıyafeti; yoksa null.
var outfit: PackedScene
## Pelerinsiz, zırhsız, öne eğik yaratık.
var is_beast := false
var beast_model := BEAST_MODEL
## Etekli model: iki yarım etek tek parça gibi birlikte savrulur, adım atınca ortadan ayrılmaz.
var has_skirt := false
## Bacaksız, kolsuz, yerinde duran taret ya da barikat.
var is_machine := false
var is_barricade := false
## Binek: Mounts.KEYS sırası; değilse -1.
var steed := -1
## Av hayvanı (Wildlife); değilse boş.
var prey := ""
var _prey: PreyShape
var _rod: Node3D
var _line := MeshInstance3D.new()
var _float: Node3D
var _bite: MeshInstance3D
## Atılan oltanın suda durduğu yer; istemci en yakın balık yerini yazar, bilinmiyorsa INF.
var water_at := Vector3.INF
var _float_at := Vector3.ZERO
var _rod_age := 0.0
var _water_turn := 0.0
var _mount: MountShape
var _mounted := 0
## 1 altında yarı saydam (hayalet).
var solidity := 1.0
## Yaratık modelinin rengini değiştirir; aynı model her risk bölgesinde ayrı okunur (B2 Okunabilirlik).
var tint := Color.WHITE

## Çizilen tanım; kuşanılan değişince görünüm yeniden kurulur.
var def: FighterDef

var _body := Node3D.new()
var _legs: Array[Node3D] = []
## İnsan modelinin kolları: [üst kol, ön kol], solda ve sağda.
var _model_arms: Array[Array] = []
var _sword := Node3D.new()
var _bow: Node3D
var _crossbow: Node3D
var _shield: Node3D
## Boştaki elin yeri; yoksa kabzayı tutar.
var _off_hand: Variant = null
var _zone_materials: Dictionary[int, Array] = {}
var _flash: Dictionary[int, float] = {}
var _trail := MeshInstance3D.new()
var _trail_mesh := ImmediateMesh.new()
var _trail_edges: Array[PackedVector3Array] = []

var _hand := IDLE_HAND
var _blade := IDLE_BLADE.normalized()
var _edge_normal := Vector3.UP
var _from_hand := IDLE_HAND
var _from_blade := IDLE_BLADE.normalized()
var _seen_action := Action.FREE
var _seen_attack := -1
var _seen_tick := 0
var _stride := 0.0
var _freeze_left := 0.0
## Duraksama yüzünden görüntünün kuraldan kaç adım geride olduğu.
var _lag := 0.0
var _slip := Vector3.ZERO
var _sign := Label3D.new()


## Türün renkleri ve duruşu. accent oyuncunun pelerin rengidir.
static func for_kind(kind: int, cloak: Color) -> FighterView:
	var view := FighterView.new()
	view.accent = cloak
	view.outfit = OUTFITS.get(FighterDef.KINDS[kind])
	match FighterDef.KINDS[kind]:
		"ghoul":
			view.is_beast = true
			view.skin = Color(0.4, 0.43, 0.33)
			view.cloth = Color(0.3, 0.32, 0.25)
			view.accent = Color(0.2, 0.17, 0.12)
		"starved_ghoul":
			view.is_beast = true
			view.tint = Color(1.35, 1.15, 0.95)
		"frost_ghoul":
			view.is_beast = true
			view.tint = Color(1.1, 1.6, 2.1)
		"ash_ghoul":
			view.is_beast = true
			view.tint = Color(0.75, 0.32, 0.24)
		"ember_warden":
			view.cloth = Color(0.1, 0.08, 0.08)
			view.skin = Color(0.35, 0.2, 0.16)
			view.accent = Color(0.7, 0.26, 0.06)
		"crypt_keeper":
			view.cloth = Color(0.2, 0.2, 0.14)
			view.skin = Color(0.46, 0.45, 0.36)
			view.accent = Color(0.16, 0.3, 0.2)
		"wraith":
			view.is_beast = true
			view.beast_model = WRAITH_MODEL
			view.has_skirt = true
			view.solidity = 0.7
		"raised_ghoul":
			view.is_beast = true
			view.tint = Color(0.75, 1.35, 0.6)
		"turret":
			view.is_machine = true
		"barricade":
			view.is_machine = true
			view.is_barricade = true
		"hound":
			view.is_beast = true
			view.beast_model = HOUND_MODEL
		"herald":
			view.is_beast = true
			view.beast_model = HERALD_MODEL
			view.has_skirt = true
		"demon":
			view.is_beast = true
			view.beast_model = DEMON_MODEL
		"guard":
			view.cloth = Color(0.16, 0.2, 0.28)
			view.accent = Color(0.18, 0.28, 0.46)
		"guide":
			view.cloth = Color(0.24, 0.22, 0.14)
			view.accent = Color(0.3, 0.36, 0.2)
		"crewman":
			view.cloth = Color(0.27, 0.19, 0.12)
			view.accent = Color(0.5, 0.33, 0.12)
		"laborer":
			view.cloth = Color(0.3, 0.27, 0.23)
			view.accent = Color(0.22, 0.17, 0.12)
		"townsman":
			view.cloth = Color(0.3, 0.26, 0.2)
			view.accent = Color(0.34, 0.24, 0.2)
		"raider":
			view.cloth = Color(0.17, 0.11, 0.1)
			view.accent = Color(0.42, 0.12, 0.08)
		"raid_chief":
			view.cloth = Color(0.12, 0.09, 0.09)
			view.accent = Color(0.66, 0.16, 0.08)
		"horse", "mule", "goat", "strider":
			view.steed = Mounts.KEYS.find(FighterDef.KINDS[kind])
		"deer", "hare", "boar", "wolf":
			view.prey = FighterDef.KINDS[kind]
		"soldier":
			view.cloth = Color(0.2, 0.12, 0.12)
			view.accent = Color(0.5, 0.42, 0.24)
		"escort":
			view.cloth = Color(0.2, 0.18, 0.14)
			view.accent = Color(0.36, 0.38, 0.22)
		"drake":
			view.is_beast = true
			view.beast_model = DRAKE_MODEL
		"holy_guard":
			view.cloth = Color(0.42, 0.4, 0.34)
			view.accent = Color(0.66, 0.56, 0.3)
		"house_guard":
			view.cloth = Color(0.24, 0.08, 0.09)
			view.accent = Color(0.62, 0.5, 0.26)
		"warden":
			view.cloth = Color(0.12, 0.12, 0.14)
			view.skin = Color(0.3, 0.27, 0.27)
			view.accent = Color(0.4, 0.07, 0.06)
	return view


static func for_sheet(sheet: CharacterSheet) -> FighterView:
	var view := FighterView.new()
	view.look = sheet.look
	view.skin = CharacterSheet.color_of(Balance, sheet.look, CharacterSheet.Trait.SKIN)
	view.accent = CharacterSheet.color_of(Balance, sheet.look, CharacterSheet.Trait.CLOAK)
	# Kazanılmış pelerin ve eyer rengi (V-120).
	view.worn = sheet.worn.duplicate()
	var cloak := Profiles.worn(Balance, Profiles.Kind.CLOAK, sheet.worn[Profiles.Kind.CLOAK])
	if cloak:
		view.accent = Color(cloak.color)
	return view


func setup(new_def: FighterDef) -> void:
	def = new_def
	_sign.position.y = BodyZones.HEIGHT + 0.35
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.pixel_size = 0.005
	_sign.outline_size = 10
	add_child(_sign)
	scale = Vector3.ONE * def.scale
	add_child(_body)
	if steed >= 0:
		_mount = MountShape.new(steed)
		_body.add_child(_mount)
		return
	if prey:
		_prey = PreyShape.new(prey)
		_body.add_child(_prey)
		return
	if is_barricade:
		_build_barricade()
	elif is_machine:
		_build_turret()
	else:
		_build_model(def)
	_build_weapon(def)
	_trail.mesh = _trail_mesh
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = material
	add_child(_trail)


## Muhafızların işareti herkesçe görülür (B14).
func _show_mark(mark: int) -> void:
	var state := "tutuklu" if mark & FighterState.Mark.HELD else ("teslim oldu" if mark & FighterState.Mark.SURRENDERED
			else ("aranıyor" if mark & FighterState.Mark.WANTED else ""))
	if mark & FighterState.Mark.BOUND:
		state = "bağlı" if state.is_empty() else "bağlı, " + state
	_sign.text = title + ("\n" if title and state else "") + state
	_sign.modulate = Color(0.9, 0.35, 0.25) if mark == FighterState.Mark.WANTED else Color(0.85, 0.8, 0.65)


## Portrede yalnızca kişi görünür (B19).
func hide_weapons() -> void:
	for one: Node3D in [_sword, _bow, _crossbow, _shield]:
		if one:
			one.visible = false


## Vuruş anındaki kısa duraksama (B2 Okunabilirlik). Yalnızca görüntü durur.
func freeze(seconds: float) -> void:
	_freeze_left = maxf(_freeze_left, seconds)


func flash_zone(zone: int) -> void:
	_flash[zone] = 1.0


func body_position() -> Vector3:
	return global_position


## previous ve current art arda iki kural adımı, alpha aralarındaki oran.
func show_state(previous: Array, current: FighterState, _def: FighterDef, rules: CombatRules, alpha: float, delta: float) -> void:
	_fade_flash(delta, current.health / def.health, _status_color(current))
	_show_mark(current.mark)
	var old_position: Vector3 = previous[FighterState.FIELDS.find(&"position")]
	var place := old_position.lerp(current.position, alpha)
	if old_position.distance_to(current.position) > 2.0:
		place = current.position
		_slip = Vector3.ZERO
	if _freeze_left > 0.0:
		_freeze_left -= delta
		_lag += delta * CombatRules.TICK_RATE
		_slip = global_position - current.perch() - place
		return
	_slip *= exp(-18.0 * delta)
	global_position = place + _slip + current.perch()
	rotation.y = lerp_angle(previous[FighterState.FIELDS.find(&"yaw")], current.yaw, alpha)

	# Sunucu düzeltmesi eylemi birkaç adım geri alabilir; bu yeni bir eylem değildir.
	if current.action != _seen_action or current.attack_index != _seen_attack or current.action_tick < _seen_tick - 4:
		_seen_action = current.action
		_seen_attack = current.attack_index
		_from_hand = _hand
		_from_blade = _blade
		_lag = 0.0
	_seen_tick = current.action_tick
	var pace := Vector2(current.velocity.x, current.velocity.z).length()
	if _prey:
		_prey.stride(pace, delta)
		if current.action == FighterState.Action.ATTACK:
			_prey.lunge(clampf(current.action_tick / maxf(1.0, current.action_length), 0.0, 1.0))
		elif current.is_down():
			_prey.rest()
		_body.rotation.z = lerpf(_body.rotation.z, PI * 0.5 if current.is_down() else 0.0, 1.0 - exp(-8.0 * delta))
		return
	if steed >= 0:
		_mount.stride(pace, delta)
		_body.rotation.z = lerpf(_body.rotation.z, PI * 0.5 if current.is_down() else 0.0, 1.0 - exp(-8.0 * delta))
		return
	_show_mount(current)
	_show_rod(current, delta)
	if _rod:
		# Kural sırtı dönük olta atmaya izin verir; beden yine de suya döner.
		_water_turn = minf(1.0, _water_turn + delta / ROD_SWING_S)
		var way := _float_at - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), smoothstep(0.0, 1.0, _water_turn))
	if _mount:
		_mount.stride(pace, delta)
	_lag = maxf(0.0, _lag - delta * CombatRules.TICK_RATE * 0.5)
	var tick := maxf(0.0, current.action_tick + alpha - _lag)
	if is_machine:
		_pose_turret(current, rules)
		return
	_sword.visible = not def.weapon.is_empty() and _mounted == 0
	_pose_body(current, tick, delta)
	_off_hand = null
	_pose_sword(current, def, rules, tick, delta)
	_pose_props(current, rules)
	_draw_line(current)
	_pose_arms()


## Binici bineğin sırtında çizilir; vuruş bölgeleri de oradadır (FighterState.perch).
func _show_mount(s: FighterState) -> void:
	if s.mount == _mounted:
		return
	_mounted = s.mount
	if _mount:
		_mount.queue_free()
		_mount = null
	if _mounted != 0:
		_mount = MountShape.new(_mounted - 1)
		_mount.dress_saddle(worn)
		_mount.position.y = -FighterState.SADDLE
		add_child(_mount)


## Olta: elde sırık, suda şamandıra, aralarında ip.
func _show_rod(s: FighterState, delta: float) -> void:
	if s.line == Fishing.Line.IN:
		if _rod:
			_rod.queue_free()
			_float.queue_free()
			_bite.queue_free()
			_line.visible = false
			_rod = null
		water_at = Vector3.INF
		return
	if _rod == null:
		_rod = ROD_MODEL.instantiate()
		add_child(_rod)
		_float = FLOAT_MODEL.instantiate()
		_float.top_level = true
		add_child(_float)
		_bite = WaterViews.bite()
		_bite.top_level = true
		add_child(_bite)
		if _line.mesh == null:
			var thread := BoxMesh.new()
			thread.size = Vector3(0.012, 0.012, 1.0)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(0.78, 0.76, 0.68)
			thread.material = material
			_line.mesh = thread
			_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_line.top_level = true
			add_child(_line)
		_line.visible = true
		_float_at = _aim_float()
		_bite.global_position = _float_at + Vector3.UP * 0.03
		_rod_age = 0.0
		_water_turn = 0.0
	_rod_age += delta
	_bite.visible = s.line == Fishing.Line.BITING


## Şamandıra balık yerine iner; yer ayağının dibindeyse biraz ötesine.
func _aim_float() -> Vector3:
	var way := water_at - global_position
	if not water_at.is_finite():
		way = -global_basis.z * 2.6 + Vector3.DOWN * 0.35
	var flat := Vector3(way.x, 0, way.z)
	var out := flat.normalized() if flat.length() > 0.1 else -global_basis.z.normalized()
	return global_position + out * maxf(1.6, flat.length()) + Vector3.UP * way.y


## Sırığın duruşu: [el, yönü]. Önce geriden öne savrulur, sonra suya uzanır; balık vurunca ucu eğilir.
func _rod_pose(s: FighterState) -> Array:
	var way := to_local(_float_at)
	way.y = 0.0
	var out := Vector3(0, lerpf(0.2, 0.42, clampf(way.length() / 3.0, 0.0, 1.0)), 0) + way.normalized()
	if s.line == Fishing.Line.BITING:
		out.y -= 0.16 + 0.05 * sin(_rod_age * 31.0)
	var swing := smoothstep(0.0, 1.0, _rod_age / ROD_SWING_S)
	return [Vector3(0.24, 1.4, 0.05).lerp(Vector3(0.12, 1.12, -0.4), swing), _turn_blade(Vector3(0.1, 0.9, 0.75).normalized(), out.normalized(), swing)]


func _draw_line(s: FighterState) -> void:
	if _rod == null:
		return
	_rod.transform = _sword.transform
	var tip := _rod.global_transform * ROD_TIP
	var flight := clampf((_rod_age - ROD_SWING_S * 0.6) / (ROD_LANDS_S - ROD_SWING_S * 0.6), 0.0, 1.0)
	var at := (tip + Vector3.DOWN * 0.25).lerp(_float_at, flight) + Vector3.UP * 1.1 * sin(flight * PI)
	if flight >= 1.0:
		at.y += -0.09 + 0.05 * sin(_rod_age * 24.0) if s.line == Fishing.Line.BITING else 0.018 * sin(_rod_age * 2.3)
	_float.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.12 * sin(_rod_age * 1.7)) * Basis.from_scale(Vector3.ONE * FLOAT_SCALE), at)
	var top := at + Vector3.UP * 0.1 * FLOAT_SCALE
	_line.global_transform = Transform3D(Basis.looking_at(top - tip, Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, tip.distance_to(top))), (tip + top) * 0.5)


func _pose_body(s: FighterState, tick: float, delta: float) -> void:
	var local := s.velocity.rotated(Vector3.UP, -s.yaw)
	var speed := Vector2(local.x, local.z).length()
	var tilt := Vector3.ZERO
	var height := 0.0
	match s.action:
		Action.DOWN:
			tilt.x = PI / 2 * ease(minf(1.0, tick / 26.0), 2.2)
			height = 0.14 * minf(1.0, tick / 26.0)
		Action.STAGGER:
			tilt.x = 0.42 * sin(PI * clampf(tick / maxf(1.0, s.action_length), 0.0, 1.0) ** 0.5)
			height = -0.05
		Action.DODGE:
			var push := sin(PI * minf(1.0, tick / s.action_length))
			var direction := Vector3(s.dodge_direction.x, 0, s.dodge_direction.y).rotated(Vector3.UP, -s.yaw)
			tilt = Vector3(direction.z, 0, -direction.x) * 0.6 * push
			height = -0.24 * push
		Action.CAST:
			tilt.x = -0.1
			if s.velocity.length() > 9.0:
				tilt.x = 0.45 if local.z > 0.0 else -0.45
		Action.CLIMB:
			tilt.x = 0.08
		Action.BLOCK:
			tilt.x = -0.06
			height = -0.04
		_:
			tilt = Vector3(local.z, 0, -local.x) * 0.022
			if is_beast:
				tilt.x -= 0.28
	var smooth := 1.0 if s.action == Action.DOWN else 1.0 - exp(-20.0 * delta)
	_body.rotation = _body.rotation.lerp(tilt, smooth)
	_body.position.y = lerpf(_body.position.y, height, smooth)

	_stride = fposmod(_stride + speed * delta * 2.6, TAU)
	var swing := clampf(speed / 5.0, 0.0, 1.0) * LEG_SWING * sin(_stride)
	if not s.grounded:
		swing = LEG_SWING * 0.6
	var way := signf(-local.z) if absf(local.z) > absf(local.x) * 0.5 else 1.0
	var kick := _kick_height(s, tick)
	for i in 2:
		var target := kick if i == 1 and kick > 0.0 else swing * way * (1.0 if i == 0 else -1.0)
		if has_skirt:
			target = -0.2 * way * clampf(speed / 5.0, 0.0, 1.0) + 0.07 * swing
		if _mounted != 0:
			target = 0.9
		_legs[i].rotation.z = lerpf(_legs[i].rotation.z, (0.5 if i == 0 else -0.5) * signf(_legs[0].position.x) if _mounted != 0 else 0.0, 1.0 - exp(-24.0 * delta))
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, target, 1.0 - exp(-24.0 * delta))


## Tekmenin ve dizin bacağı kaldırışı, radyan; yoksa 0.
func _kick_height(s: FighterState, tick: float) -> float:
	if s.action == Action.HOLD:
		return 0.9 * clampf(s.grip_wait / 12.0 - 1.8, 0.0, 1.0)
	if s.action != Action.ATTACK or s.attack_index != def.kick_index or def.kick_index < 0:
		return 0.0
	var attack := def.attacks[s.attack_index]
	if tick < attack.windup:
		return -0.5 * tick / attack.windup + 0.001 if tick > 1.0 else 0.001
	return 1.35 * clampf((attack.total() - tick) / attack.recovery, 0.0, 1.0) + 0.001


## Boğuşma ve itme duruşu: iki el de öne uzanır.
func _reach_out(part: float) -> Vector3:
	_off_hand = Vector3(-0.2, 1.25, lerpf(-0.25, -0.75, part))
	return Vector3(0.2, 1.25, lerpf(-0.25, -0.75, part))


func _pose_sword(s: FighterState, def: FighterDef, rules: CombatRules, tick: float, delta: float) -> void:
	var hand := IDLE_HAND
	var blade := IDLE_BLADE.normalized()
	var follow := 1.0 - exp(-14.0 * delta)
	var trailing := false
	_sword.visible = _mounted == 0
	if def.weapon == "fists":
		_off_hand = Vector3(-0.16, 1.28, -0.38)
	match s.action:
		Action.GRAB:
			hand = _reach_out(clampf(tick / rules.grab_windup_ticks, 0.0, 1.0) * clampf((rules.grab_ticks - tick) / 20.0, 0.0, 1.0))
		Action.HOLD:
			hand = _reach_out(0.8)
			follow = 1.0 - exp(-25.0 * delta)
		Action.CLIMB:
			# Eller sırayla uzanır; silah görünmez.
			var reach := 0.22 * sin(s.position.y * 5.0)
			hand = Vector3(0.22, 1.6 + reach, -0.36)
			_off_hand = Vector3(-0.22, 1.6 - reach, -0.36)
			_sword.visible = false
		Action.HELD:
			# Çırpındıkça kolları oynar.
			hand = Vector3(0.36, 1.0 + 0.1 * sin(tick * 0.5), -0.2)
			_off_hand = Vector3(-0.36, 1.0 - 0.1 * sin(tick * 0.5), -0.2)
		Action.ATTACK when def.is_brawl(s.attack_index):
			if s.attack_index == def.shove_index:
				var attack := def.attacks[s.attack_index]
				hand = _reach_out(clampf(tick / attack.windup, 0.0, 1.0) * clampf((attack.total() - tick) / attack.recovery, 0.0, 1.0))
				follow = 1.0 - exp(-40.0 * delta)
			else:
				hand = Vector3(0.38, 1.05, -0.1)
		Action.ATTACK:
			var attack := def.attacks[s.attack_index]
			_edge_normal = _swing_normal(attack)
			follow = 1.0
			if tick < attack.windup:
				# Hazırlık duruşu erken belli olur, sonra bekler: saldırı okunabilsin (9.23).
				var part := ease(minf(1.0, tick / (attack.windup * 0.75)), 0.4)
				var points := BladeSweep.blade_points(attack.from_pose, 1.0)
				hand = _from_hand.lerp(points[0], part)
				blade = _turn_blade(_from_blade, (points[1] - points[0]).normalized(), part)
			else:
				var progress := minf(1.0, (tick - attack.windup) / attack.active)
				var points := BladeSweep.blade_points(attack.pose_at(progress), 1.0)
				hand = points[0]
				blade = (points[1] - points[0]).normalized()
				trailing = progress < 1.0
				var rest := (tick - attack.windup - attack.active) / attack.recovery
				if rest > 0.35:
					var back := smoothstep(0.35, 1.0, rest)
					hand = hand.lerp(IDLE_HAND, back)
					blade = _turn_blade(blade, IDLE_BLADE.normalized(), back)
		Action.CAST:
			var pose := _cast_pose(rules.book.by_id(s.cast_id), tick)
			hand = pose[0]
			blade = pose[1]
			trailing = pose[2]
			follow = 1.0 - exp(-35.0 * delta)
		Action.DRAW, Action.LOOSE when _crossbow != null:
			hand = Vector3(0.1, 1.34, -0.3)
			blade = Vector3.FORWARD
			_edge_normal = Vector3.UP
			follow = 1.0 - exp(-25.0 * delta)
		Action.RELOAD:
			# Ucu yere dayalı, boştaki el kirişi yukarı çeker.
			hand = Vector3(0.08, 0.95, -0.34)
			blade = Vector3(0, -0.95, -0.3).normalized()
			_edge_normal = Vector3.FORWARD
			follow = 1.0 - exp(-20.0 * delta)
		Action.DRAW, Action.LOOSE:
			hand = Vector3(-0.08, 1.38, -0.55)
			blade = Vector3(0.12, 1.0, 0.0).normalized()
			_edge_normal = Vector3.BACK
			follow = 1.0 - exp(-25.0 * delta)
		Action.THROW:
			# Omuzun gerisine çekilir, bırakınca kol öne savrulur.
			var release := float(rules.throw_release_ticks)
			var out := clampf((tick - release * 0.7) / (release * 0.3), 0.0, 1.0)
			hand = Vector3(0.34, 1.62, 0.28).lerp(Vector3(0.05, 1.4, -0.72), out)
			blade = Vector3(0.0, 0.8, 0.6).lerp(Vector3(0.0, 0.1, -1.0), out).normalized()
			follow = 1.0 - exp(-30.0 * delta)
			_sword.visible = tick < release
		Action.SWAP:
			hand = Vector3(0.3, 0.95, 0.12)
			blade = Vector3(0.1, -1.0, 0.3).normalized()
		Action.BLOCK when _shield != null:
			hand = Vector3(0.32, 1.0, -0.2)
			blade = Vector3(-0.1, 0.8, -0.5).normalized()
		Action.BLOCK:
			hand = Vector3(0.3, 1.12, -0.42)
			blade = Vector3(-0.95, 0.35, -0.1).normalized()
			follow = 1.0 - exp(-30.0 * delta)
		Action.PARRY:
			var window := float(rules.parry_startup_ticks + rules.parry_window_ticks)
			var part := clampf(tick / window, 0.0, 1.0)
			hand = Vector3(lerpf(0.4, -0.1, part), 1.25, -0.5)
			blade = Vector3(lerpf(0.7, -0.5, part), 0.8, -0.25).normalized()
			follow = 1.0 - exp(-40.0 * delta)
			trailing = tick < window
		Action.STAGGER:
			hand = Vector3(0.45, 0.85, -0.05)
			blade = Vector3(0.6, -0.35, -0.5).normalized()
		Action.DOWN:
			hand = Vector3(0.6, 0.12, 0.4)
			blade = Vector3(0.3, 0.0, -1.0).normalized()
	if _rod:
		var pose := _rod_pose(s)
		hand = pose[0]
		blade = pose[1]
		_edge_normal = Vector3.UP
		follow = 1.0 - exp(-30.0 * delta)
		_sword.visible = false
	_hand = _hand.lerp(hand, follow)
	_blade = blade if follow == 1.0 else _turn_blade(_blade, blade, follow)
	var up := _edge_normal if absf(_edge_normal.dot(_blade)) < 0.95 else Vector3.RIGHT
	if absf(up.dot(_blade)) > 0.95:
		up = Vector3.UP
	_sword.transform = Transform3D(Basis.looking_at(_blade, up), _hand)
	_draw_trail(trailing, def.blade_length)


## Yeteneğin duruşu: [el, kılıcın yönü, iz bırakır mı]. Hazırlık ayrı bir siluettir; ne geleceği bedenden okunur (B2).
func _cast_pose(ability: AbilityDef, tick: float) -> Array:
	var charge := ease(clampf(tick / maxf(1.0, ability.windup), 0.0, 1.0), 0.4)
	var progress := clampf((tick - ability.windup) / ability.active, 0.0, 1.0)
	var is_out := tick >= ability.windup
	if ability.shape == AbilityDef.Shape.AREA and ability.dash > 0.0:
		return [Vector3(0.28, 1.1, -0.15), Vector3(0.4, 0.5, 0.5).normalized(), false]
	if ability.shape == AbilityDef.Shape.AREA and ability.hit.damage_type in ["slash", "pierce"]:
		# Silahla biçme: yetenek kadar geniş bir yay.
		var arc := minf(ability.half_arc, PI)
		_edge_normal = Vector3.UP
		if ability.is_channel():
			# Süren biçme her vuruşta baştan döner.
			progress = fposmod((tick - ability.windup) / ability.every, 1.0) if tick < ability.windup + ability.active else 1.0
		var angle := -arc * charge if not is_out else lerpf(-arc, arc, progress)
		return [Vector3(-sin(-angle) * 0.4, 1.12, -cos(angle) * 0.4), Vector3(-sin(-angle), 0.05, -cos(angle)).normalized(), is_out and progress < 1.0]
	if ability.shape == AbilityDef.Shape.AREA and ability.hit.damage_type == "blunt":
		if not is_out:
			return [Vector3(0.1, lerpf(1.1, 1.75, charge), -0.1), Vector3(0, 0.9, 0.5).normalized(), false]
		return [Vector3(0.05, 0.75, -0.6), Vector3(0, -0.45, -1.0).normalized(), progress < 1.0]
	if ability.cast == AbilityDef.Cast.DEPLOYED:
		_off_hand = Vector3(-0.15, 0.45, -0.5)
		return [Vector3(0.2, 0.5, -0.45), Vector3(0.5, -0.1, -0.6).normalized(), false]
	# Fırlatma ve büyü: boştaki el öne uzanır, silah geride kalır.
	_off_hand = Vector3(-0.3, 1.55, 0.1).lerp(Vector3(-0.05, 1.42, -0.62), 1.0 if is_out else charge * 0.3)
	return [Vector3(0.38, 1.0, -0.05), Vector3(0.35, 0.8, -0.2).normalized(), false]


func _pose_props(s: FighterState, rules: CombatRules) -> void:
	if _bow:
		var is_drawn := s.action == Action.DRAW
		var draw := Archery.draw_of(s, rules) if is_drawn else 0.0
		WeaponProps.pull(_bow, draw, is_drawn)
		if is_drawn:
			_off_hand = _sword.transform * Vector3(0, 0.2 + 0.42 * draw, 0)
	if _crossbow:
		var part := s.loaded / float(def.load_ticks.size())
		if s.action == Action.RELOAD:
			part += float(s.action_tick) / s.action_length / def.load_ticks.size()
		WeaponProps.cock(_crossbow, part, Archery.is_loaded(s, def))
		_off_hand = _sword.transform * (Vector3(0, 0.04, lerpf(-0.36, -0.08, part)) if s.action == Action.RELOAD else Vector3(0, -0.04, -0.28))
	if _shield:
		var at := Vector3(-0.34, 1.12, -0.28)
		if s.action == Action.BLOCK or s.action == Action.CAST:
			at = Vector3(-0.1, 1.2, -0.5)
		elif s.action == Action.DOWN:
			at = Vector3(-0.5, 0.2, 0.3)
		_shield.position = _shield.position.lerp(at, 0.25)
		_off_hand = _shield.position + Vector3(0, 0, 0.05)


func _swing_normal(attack: AttackDef) -> Vector3:
	var from := BladeSweep.blade_points(attack.from_pose, 1.0)
	var to := BladeSweep.blade_points(attack.to_pose, 1.0)
	var normal := (to[1] - from[1]).cross(Vector3.FORWARD)
	return Vector3.UP if normal.length() < 0.2 else normal.normalized()


## Zıt yönlerde bile sıçramayan yön geçişi: kılıç gövdenin önünden döner.
func _turn_blade(from: Vector3, to: Vector3, part: float) -> Vector3:
	var middle := from.lerp(to, part)
	if from.dot(to) < -0.2:
		middle += Vector3(0, 0.5, -0.5) * sin(PI * part)
	return middle.normalized() if middle.length() > 0.01 else Vector3.UP


func _pose_arms() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var shoulder := _body.transform * Vector3(0.29 * side, 1.38, 0)
		var grip := _hand - _blade * (0.12 if i == 0 else 0.0)
		# Yayı sol el tutar, sağ el kirişi çeker; ötekilerde boştaki el soldur.
		if _off_hand != null and (i == 1) == (_bow != null):
			grip = _off_hand
		_pose_model_arm(_model_arms[i], shoulder, grip, side)


## İki parçalı kol: dirsek aşağı ve dışa bükülür. El kabzaya yetişmezse kol uzatılır, kılıç kaymaz.
func _pose_model_arm(parts: Array, shoulder: Vector3, grip: Vector3, side: float) -> void:
	var reach := maxf(0.05, shoulder.distance_to(grip))
	var direction := (grip - shoulder) / reach
	var stretch := maxf(1.0, reach / (ARM_PART * 1.98))
	var part := ARM_PART * stretch
	var bend := Vector3(0.6 * side, -1.0, 0.35)
	bend = (bend - direction * bend.dot(direction)).normalized()
	var elbow := shoulder + direction * reach * 0.5 + bend * sqrt(maxf(0.0, part * part - reach * reach * 0.25))
	for pair: Array in [[parts[0], shoulder, elbow], [parts[1], elbow, grip]]:
		var along: Vector3 = (pair[2] - pair[1]).normalized()
		var hint := Vector3.RIGHT if absf(along.y) > 0.9 else Vector3.UP
		(pair[0] as Node3D).transform = Transform3D(Basis.looking_at(along, hint) * Basis.from_scale(Vector3(1, 1, stretch)), pair[1])


func _draw_trail(active: bool, length: float) -> void:
	if active:
		_trail_edges.push_front(PackedVector3Array([to_global(_hand + _blade * length * 0.35), to_global(_hand + _blade * length)]))
	elif not _trail_edges.is_empty():
		_trail_edges.pop_back()
	if _trail_edges.size() > TRAIL_POINTS:
		_trail_edges.resize(TRAIL_POINTS)
	_trail_mesh.clear_surfaces()
	if _trail_edges.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_edges.size():
		var fade := 1.0 - float(i) / (_trail_edges.size() - 1)
		for k in 2:
			_trail_mesh.surface_set_color(Color(0.8, 0.86, 0.9, (0.1 if k == 0 else 0.5) * fade))
			_trail_mesh.surface_add_vertex(_trail_edges[i][k])
	_trail_mesh.surface_end()


func _status_color(s: FighterState) -> Color:
	for status in STATUS_COLORS:
		if s.effects[status] > 0:
			return STATUS_COLORS[status]
	return Color.BLACK


func _fade_flash(delta: float, health_left: float, status: Color) -> void:
	for zone in _zone_materials:
		var value := maxf(0.0, _flash.get(zone, 0.0) - delta * 5.0)
		_flash[zone] = value
		for material: StandardMaterial3D in _zone_materials[zone]:
			var has_status := status != Color.BLACK
			material.emission = status.lerp(Color(1.0, 0.55, 0.4), value) if has_status else Color(1.0, 0.55, 0.4)
			material.emission_energy_multiplier = maxf(value * 1.6, 0.18 if has_status else 0.0)
			# Can ekrandaki çubuktan değil, bedenden okunur: yara aldıkça koyulaşır ve kızarır (B19).
			material.albedo_color = (material.get_meta(&"base") as Color).lerp(Color(0.26, 0.05, 0.04, solidity), (1.0 - health_left) * 0.55)


## Antrenman kuklası.
func _build_model(def: FighterDef) -> void:
	var model: Node3D = (beast_model if is_beast else BODY_MODEL).instantiate()
	add_child(model)
	_body.free()
	_body = model.get_node("Body")
	for side: String in ["L", "R"]:
		_legs.append(_body.get_node("Leg_" + side))
		_model_arms.append([model.get_node("UpperArm_" + side), model.get_node("Forearm_" + side)])
	if not is_beast:
		_dress(def)
		if outfit:
			wear(model, outfit)
	if not look.is_empty():
		var width := Face.BODIES[mini(look[CharacterSheet.Trait.BODY], Face.BODIES.size() - 1)]
		_body.scale = Vector3(width.x, 1.0, width.y)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var zone := _model_zone(part.name)
		var is_armor := part.name.begins_with("Armor_") or part.name.begins_with("Shoulder_")
		for i in part.mesh.get_surface_count():
			var material: StandardMaterial3D = part.mesh.surface_get_material(i).duplicate()
			part.set_surface_override_material(i, material)
			if part.name == "Cape" and material.resource_name.ends_with("_rust"):
				material.albedo_color = accent
			elif not is_armor and not is_beast and material.resource_name.ends_with("_skin"):
				material.albedo_color = skin
			elif not is_armor and not is_beast and material.resource_name.ends_with("_cloth"):
				material.albedo_color = cloth
			if is_beast:
				material.albedo_color *= tint
			if solidity < 1.0:
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color.a = solidity
			_track_zone(material, zone)
	if not look.is_empty() and def.armor[Zone.HEAD] <= 0:
		_show_face()


## Başı açık oyuncunun yüzü; miğfer ve başlık takınca modelin kapalı başı görünür.
func _show_face() -> void:
	(_body.get_node("Head") as MeshInstance3D).visible = false
	var holder := Node3D.new()
	# Baş, gövdeyle birlikte genişlemez.
	holder.scale = Vector3.ONE / _body.scale
	_body.add_child(holder)
	var face := Face.build(look)
	holder.add_child(face)
	for part: MeshInstance3D in face.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var material: StandardMaterial3D = part.mesh.surface_get_material(i).duplicate()
			material.albedo_color = Face.tint(material, look, Balance)
			part.set_surface_override_material(i, material)
			_track_zone(material, Zone.HEAD)


## Bedenin kendi zırhı yerine kuşanılan takımın ağını koyar. Zırhı eksik bölge modelde görünür (B2 Fiziksel isabet).
func _dress(def: FighterDef) -> void:
	var sets: Array[Node3D] = [LEATHER_GEAR.instantiate(), PLATE_GEAR.instantiate(), FUR_GEAR.instantiate()]
	for zone in GEAR_PARTS:
		var item := ItemCatalog.shared(Balance).by_id(Item.id_in(def.gear[zone + ItemDef.Slot.HEAD]))
		var gear := sets[1 if item == null or item.material == "plate" else (2 if item.key.begins_with("fur_") else 0)]
		for path: String in GEAR_PARTS[zone]:
			var own: MeshInstance3D = _body.get_node(path)
			if def.armor[zone] <= 0:
				own.get_parent().remove_child(own)
				own.free()
			else:
				own.mesh = (gear.get_node("Body").get_node(path) as MeshInstance3D).mesh
	for one in sets:
		one.free()


## Kıyafetin ağlarını bedene geçirir: adı olan ağ değişir, olmayan eklenir. Kırık bölgede zırh ağı durmadığından takılmaz
## (B2 Fiziksel isabet).
static func wear(model: Node3D, scene: PackedScene) -> void:
	var clothes: Node3D = scene.instantiate()
	for part: MeshInstance3D in clothes.find_children("*", "MeshInstance3D", true, false):
		var path := clothes.get_path_to(part)
		if model.has_node(path):
			(model.get_node(path) as MeshInstance3D).mesh = part.mesh
		elif not (part.name.begins_with("Armor_") or part.name.begins_with("Shoulder_")):
			var added := MeshInstance3D.new()
			added.name = part.name
			added.mesh = part.mesh
			model.get_node(clothes.get_path_to(part.get_parent())).add_child(added)
	if clothes.find_child("NoCape"):
		(model.get_node("Body/Cape") as MeshInstance3D).visible = false
	clothes.free()


## Savaşmayan bedenin kolları yanına iner; modelde ayrı parçadırlar.
static func hang_arms(model: Node3D) -> void:
	for side: String in ["L", "R"]:
		var out := -1.0 if side == "L" else 1.0
		var shoulder := Vector3(0.29 * out, 1.38, 0)
		var elbow := shoulder + Vector3(0.12 * out, -0.31, 0.02)
		for limb: Array in [["UpperArm_", shoulder, elbow], ["Forearm_", elbow, elbow + Vector3(0.05 * out, -0.33, -0.04)]]:
			model.get_node(limb[0] + side).transform = Transform3D(Basis.looking_at(limb[2] - limb[1], Vector3.BACK), limb[1])


static func _model_zone(part: String) -> BodyZones.Zone:
	if "Head" in part:
		return Zone.HEAD
	if "Arm" in part.trim_prefix("Armor_") or "Forearm" in part or "Shoulder" in part:
		return Zone.ARMS
	return Zone.LEGS if "Leg" in part else Zone.TORSO


## Sivri kazıklar ve kuşak.
func _build_barricade() -> void:
	_add_machine(BARRICADE_MODEL)


## Modelin kolları durur; kiriş ve ok çekişle oynar.
func _build_turret() -> void:
	_add_machine(TURRET_MODEL)
	_bow = Node3D.new()
	WeaponProps.add_string(_bow)
	_bow.transform = Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), TURRET_BOW)
	_body.add_child(_bow)


func _add_machine(scene: PackedScene) -> void:
	var model: Node3D = scene.instantiate()
	_body.add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var material: StandardMaterial3D = part.mesh.surface_get_material(i).duplicate()
			part.set_surface_override_material(i, material)
			_track_zone(material, Zone.TORSO)


func _pose_turret(s: FighterState, rules: CombatRules) -> void:
	if _bow:
		WeaponProps.pull(_bow, Archery.draw_of(s, rules) if s.action == Action.DRAW else 0.0, s.action == Action.DRAW)
	_body.rotation.x = 1.3 if s.is_down() else 0.0


func _build_weapon(def: FighterDef) -> void:
	add_child(_sword)
	var stage := Item.stage_in(def.gear[ItemDef.Slot.WEAPON])
	if stage > 0:
		# Efsanevi öz silahta belli olur; gücü arttıkça parlar (B10).
		var glow := OmniLight3D.new()
		glow.light_color = LEGEND_COLORS[(Item.legend_in(def.gear[ItemDef.Slot.WEAPON]) - 1) % LEGEND_COLORS.size()]
		glow.light_energy = 1.5 + 1.2 * stage
		glow.omni_range = 2.2
		glow.position = Vector3(0, 0, -0.6)
		_sword.add_child(glow)
	if def.weapon == "bow":
		_bow = WeaponProps.bow()
		_sword.add_child(_bow)
	if def.shield_radius > 0.0:
		_shield = WeaponProps.shield(def.shield_radius)
		_shield.position = Vector3(-0.34, 1.12, -0.28)
		add_child(_shield)
	_build_stowed(def)
	if _bow:
		return
	var model := WeaponProps.weapon(def.weapon)
	if model == null:
		return
	if WEAPONS.has(def.weapon):
		# Uç, isabet hesabındaki uçla aynı yerde durur.
		model.scale = Vector3(1, 1, def.blade_length / float(WEAPONS[def.weapon][1]))
	_sword.add_child(model)
	if not def.load_ticks.is_empty():
		_crossbow = model


## Yedekteki büyük silah sırtta görünür; küçüğü görünmez (9.47).
func _build_stowed(def: FighterDef) -> void:
	var item := ItemCatalog.shared(Balance).by_id(Item.id_in(def.gear[Inventory.SPARE]))
	if item == null or Balance.has_value("weapons.%s.small" % item.weapon):
		return
	var model := WeaponProps.weapon(item.weapon)
	if model == null:
		return
	# Kabza sağ omuzda, uç sol kalçada; yay ortasından asılır.
	var grip := Vector3(0.0, 1.15, 0.3) if item.weapon == "bow" else Vector3(0.24, 1.55, 0.3)
	model.transform = Transform3D(Basis.looking_at(Vector3(-0.42, -0.9, 0.06), Vector3.BACK), grip)
	if item.weapon == "bow":
		model.get_node("Arrow").visible = false
	_body.add_child(model)


## Vurulma parlaması ve yara rengi bölge bölge verilir.
func _track_zone(material: StandardMaterial3D, zone: int) -> void:
	material.set_meta(&"base", material.albedo_color)
	material.emission_enabled = true
	material.emission_energy_multiplier = 0.0
	if not _zone_materials.has(zone):
		_zone_materials[zone] = []
	_zone_materials[zone].append(material)
