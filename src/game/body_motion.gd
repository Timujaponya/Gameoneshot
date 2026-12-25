class_name BodyMotion
extends RefCounted
## Bedenin hareketi: kalça, bel, baş, pelerin ve bacaklar. Yalnızca görüntüdür; zamanı kuraldaki adımdan okur, kurala
## hiçbir şey vermez. Silahın ve ellerin yolu FighterView'dadır (9.11). Açılar radyan, uzunluklar metre.
##
## Baş ve gövde isabet bölgelerinden (BodyZones) uzaklaşmaz: eğilme belden olur, kalça az oynar (B2 Fiziksel isabet).

const Action := FighterState.Action
const WAIST := 0.95
const NECK := 1.52
const CAPE := 1.46
const HIP := Vector3(0.14, 0.8, 0.0)
const SHOULDER := Vector3(0.29, 1.38, 0.0)
## Adım döngüsünün uzunluğu (iki adım), hıza göre; basan ayak yerde kaymasın diye ikisi birlikte seçilir.
const CYCLE := Vector2(0.8, 0.36)
## Sarsılma yayı.
const SPRING := 230.0
const DAMPING := 17.0
## Düşenin yere vardığı adım.
const FALL_TICKS := 26.0
const RISE_S := 0.55
## Sırtüstü yatanın bacakları: kalça, yana açılma, diz.
const LYING: Array[Vector3] = [Vector3(0.42, -0.16, -0.82), Vector3(0.05, 0.2, -0.1)]
## Sırtüstü yatanın omurgası yerden ne kadar yukarıda: en azı çıplak beden, en çoğu kalın zırh.
const LIE := Vector2(0.14, 0.24)
## Sırttaki yükün bedenin altında ezildiği en az kalınlık.
const PRESSED := 0.1

## Bükülen parçalar; modeldeki düğümler bunların altına taşınır.
var chest := Node3D.new()
var neck := Node3D.new()
## Kalçanın yer değiştirmesi; eller de onunla iner çıkar.
var sway := Vector3.ZERO
## Yürüyüşün payı (0 durur, 1 yürür) ve döngüdeki yeri, 0..1.
var share := 0.0
var phase := 0.0
## Bineğin sırtının inip çıkışı; binici onunla oynar.
var seat := 0.0
## Soluğun döngüsü, radyan.
var breath := randf() * TAU
## Can azaldıkça 0'dan 1'e: kambur durur, topallar, sık solur (B19: can bedenden okunur).
var weary := 0.0

var _body: Node3D
var _width := Vector3.ONE
var _is_beast := false
var _has_skirt := false
var _cape: Node3D
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []

## Hedeflerine yumuşayan duruş. _bend ve _nod: x öne eksi, y sola artı, z yana. _feet: ayağın kalça altından farkı.
var _hips := Vector3.ZERO
var _bend := Vector3.ZERO
var _nod := Vector3.ZERO
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Yere basmayan bacağın açıları: kalça, yana açılma, diz.
var _free: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _loose: Array[float] = [0.0, 0.0]
var _fallen := 0.0
var _rise := 0.0
var _way := Vector2.ZERO
var _heading := 0.0
var _is_backing := false
var _last_yaw := 0.0
var _turning := 0.0
var _jolt := Vector3.ZERO
var _jolt_speed := Vector3.ZERO
var _dip := 0.0
var _dip_speed := 0.0
var _fall_speed := 0.0
## Yatanın ölçüleri modelden, ilk düşüşte alınır: omurganın yerden yüksekliği, başın öne eğilmesi, sırttaki yükler.
var _lie := LIE.x
var _tuck := 0.0
var _burdens: Array[Burden] = []
var _is_measured := false
var _was_pressed := false
var _flap := 0.0
var _flap_speed := 0.0


## Sırtta duran parça (pelerin, flama, balyoz, yedek silah) ve bedenin uzayında önden arkaya kapladığı yer.
class Burden:
	var node: Node3D
	var rest: Transform3D
	var front: float
	var back: float


## body: modelin Body düğümü, giydirilmiş hâliyle.
func _init(body: Node3D, is_beast: bool, has_skirt: bool) -> void:
	_body = body
	_width = body.scale
	_is_beast = is_beast
	_has_skirt = has_skirt
	chest.name = "Chest"
	chest.position.y = WAIST
	neck.name = "Neck"
	neck.position.y = NECK - WAIST
	for part: Node3D in body.get_children():
		if part.name.begins_with("Leg_"):
			_legs.append(part)
			continue
		body.remove_child(part)
		part.owner = null
		if part.name == "Head":
			neck.add_child(part)
			part.position.y -= NECK
		elif part.name == "Cape":
			_cape = Node3D.new()
			_cape.position.y = CAPE - WAIST
			_cape.add_child(part)
			part.position.y -= CAPE
			chest.add_child(_cape)
		else:
			chest.add_child(part)
			part.position.y -= WAIST
	chest.add_child(neck)
	body.add_child(chest)
	if not has_skirt:
		for leg: MeshInstance3D in _legs:
			_shins.append(KneeCut.split(leg))


## Darbenin savuruşu: push karakterin yerelinde darbenin gittiği yön, strength 0..1.
func jolt(push: Vector3, strength: float, zone: int) -> void:
	var speed := lerpf(3.0, 8.0, clampf(strength, 0.0, 1.0))
	_jolt_speed += Vector3(push.z, 0.0, -push.x) * speed
	if zone == BodyZones.Zone.ARMS:
		_jolt_speed.y += speed * (0.9 if push.x > 0.0 else -0.9)
	elif zone == BodyZones.Zone.LEGS:
		_dip_speed -= speed * 0.22


## Işınlanan doğrulmaz, ayakta belirir.
func stand() -> void:
	_rise = 0.0
	_fall_speed = 0.0


## Omzun karakterin yerelindeki yeri; side -1 sol, 1 sağ.
func shoulder(side: float) -> Vector3:
	return _body.transform * (chest.transform * Vector3(SHOULDER.x * side, SHOULDER.y - WAIST, 0.0))


## Bacakların ve baldırların üst düğüme göre dönüşü (SkinRig).
func leg_turns() -> Array[Basis]:
	return [_legs[0].basis, _legs[1].basis]


func shin_turns() -> Array[Basis]:
	# Etekli bedenin dizi yoktur.
	if _shins.is_empty():
		return [Basis.IDENTITY, Basis.IDENTITY]
	return [_shins[0].basis, _shins[1].basis]


## Yerden kalkışın neresinde (0–1); kalkmıyorsa -1.
func rising() -> float:
	return 1.0 - _rise if _rise > 0.0 else -1.0


## Bu karenin duruşunu klip verdi: düğümler onun yerine gelir, sonraki kare yine buradaki hesaptan başlar.
func take(body: Transform3D, chest_turn: Basis, head_turn: Basis, legs: Array[Basis], shins: Array[Basis]) -> void:
	_body.transform = Transform3D(body.basis * Basis.from_scale(_width), body.origin)
	chest.basis = chest_turn
	neck.basis = head_turn
	for i in _legs.size():
		_legs[i].basis = legs[i]
	for i in _shins.size():
		var knee := Vector3(0, -KneeCut.KNEE, 0)
		_shins[i].transform = Transform3D(shins[i], knee - shins[i] * knee)


## Bir çizim adımı. tick kuralın adımıdır; blade_turn yetenekte silahın baktığı yön, hand_side vuran el (1 sağ, -1 sol).
func step(s: FighterState, def: FighterDef, rules: CombatRules, tick: float, delta: float, blade_turn: float,
		hand_side: float = 1.0) -> void:
	var local := s.velocity.rotated(Vector3.UP, -s.yaw) / def.scale
	var speed := Vector2(local.x, local.z).length()
	weary = 0.0 if _has_skirt else smoothstep(0.5, 0.12, s.health / def.health)
	breath = fposmod(breath + delta * (1.7 + 2.2 * weary + (2.0 if s.sprinting else 0.0)), TAU)
	_walk(s, local, speed, delta)

	var hips := Vector3(0.0, -0.025, 0.0)
	var bend := Vector3(-0.09 * weary, 0.0, 0.0)
	var nod := Vector3.ZERO
	# Sol ve sağ bacak ayrı değişkenlerde: her karede dizi kurmak kalabalıkta pahalıdır.
	var foot_l := Vector3(-0.02, 0, -0.09)
	var foot_r := Vector3(0.03, 0, 0.11)
	var loose_l := 0.0
	var loose_r := 0.0
	var free_l := Vector3(0.6, -0.1, -1.1)
	var free_r := Vector3(0.3, 0.1, -1.0)
	var rate := 12.0
	if _is_beast and not _has_skirt:
		hips.y = -0.07
		bend.x -= 0.33
		nod.x = 0.3
		foot_l = Vector3(-0.07, 0, -0.1)
		foot_r = Vector3(0.08, 0, 0.12)
	elif _has_skirt:
		bend.x -= 0.14
	# Hıza göre öne ya da geriye yaslanır; koşarken daha çok.
	bend.x += clampf(local.z, -6.0, 6.0) * (0.034 if s.sprinting else 0.022)
	bend.z -= clampf(local.x, -6.0, 6.0) * 0.02
	var falling := 0.0
	match s.action:
		Action.FREE:
			if s.mount != 0:
				loose_l = 1.0
				loose_r = 1.0
				free_l = Vector3(0.62, -0.55, -0.95)
				free_r = Vector3(0.62, 0.55, -0.95)
				hips.y = -0.2
				bend.x -= 0.1 + 0.02 * speed
			elif s.focusing:
				# Başı önde, dizleri kırık: savunmasızlığı uzaktan okunur (9.22).
				hips.y = -0.1
				bend.x = -0.2
				nod.x = -0.35
			elif s.drinking > 0:
				nod.x = 0.25
				bend.x += 0.08
		Action.ATTACK:
			rate = 20.0
			var attack := def.attacks[s.attack_index]
			var weight := clampf(attack.windup / 28.0, 0.65, 1.35)
			if def.is_brawl(s.attack_index):
				var out := clampf(tick / attack.windup, 0.0, 1.0) * clampf((attack.total() - tick) / attack.recovery, 0.0, 1.0)
				if s.attack_index == def.kick_index:
					# Diz göğse çekilir, sonra bacak açılır.
					loose_r = minf(1.0, out * 2.0)
					free_r = Vector3(1.15, 0.05, -1.7) if tick < attack.windup * 0.85 else Vector3(1.62, 0.05, -0.04)
					bend = Vector3(0.3 * out, 0.2 * out, 0.0)
					rate = 28.0
				else:
					bend.x = -0.24 * out
					hips.z = -0.06 * out
					foot_l = Vector3(-0.03, 0, -0.2)
					foot_r = Vector3(0.05, 0, 0.24)
			else:
				var from := attack.from_pose
				var to := attack.to_pose
				var reach := (to.w - from.w) * (0.6 if hand_side > 0.0 else -0.6)
				if tick < attack.windup * 0.8:
					# Silahın tarafına kurulur, ağırlık arka ayakta: savuruşun yönü bedenden okunur (9.23).
					bend += Vector3(0.13 * sin(from.y), clampf(from.x * 0.42 - reach, -0.65, 0.65), 0.0)
					hips = Vector3(0.0, -0.05 * weight, 0.05)
					foot_l = Vector3(-0.02, 0, -0.12)
					foot_r = Vector3(0.05, 0, 0.18)
				else:
					var rest := clampf((tick - attack.windup - attack.active) / attack.recovery, 0.0, 1.0)
					var back := smoothstep(0.3, 0.95, rest)
					bend += Vector3((0.17 * sin(to.y) - 0.12) * minf(weight, 1.1), clampf(to.x * 0.4 + reach, -0.6, 0.6), 0.07 * signf(to.x)) * (1.0 - back)
					hips = hips.lerp(Vector3(0.0, -0.085 * weight, -0.07), 1.0 - back)
					foot_l = foot_l.lerp(Vector3(-0.03, 0, -0.3), 1.0 - back)
					foot_r = foot_r.lerp(Vector3(0.05, 0, 0.24), 1.0 - back)
					rate = 24.0 if rest <= 0.0 else 11.0
		Action.CAST:
			rate = 18.0
			var ability := rules.book.by_id(s.cast_id)
			var is_out := tick >= ability.windup
			foot_l = Vector3(-0.03, 0, -0.18)
			foot_r = Vector3(0.05, 0, 0.2)
			hips.y = -0.06
			if s.velocity.length() > 9.0:
				bend.x = 0.35 if local.z > 0.0 else -0.35
			elif ability.shape == AbilityDef.Shape.AREA and ability.hit.damage_type in ["slash", "pierce"]:
				bend.y = blade_turn * 0.4
				bend.x -= 0.1
			elif ability.shape == AbilityDef.Shape.AREA and ability.hit.damage_type == "blunt":
				bend.x += -0.3 if is_out else 0.14
				hips.y = -0.12 if is_out else 0.0
			elif ability.cast == AbilityDef.Cast.DEPLOYED:
				bend.x = -0.4
				hips.y = -0.16
			else:
				bend += Vector3(-0.14, -0.35, 0.0) if is_out else Vector3(0.08, 0.3, 0.0)
		Action.DRAW:
			var draw := Archery.draw_of(s, rules)
			bend += Vector3(0.03 * draw, -0.45 - 0.25 * draw, 0.0)
			foot_l = Vector3(-0.02, 0, -0.17)
			foot_r = Vector3(0.06, 0, 0.2)
		Action.LOOSE:
			bend += Vector3(0.07, -0.55, 0.0)
			foot_l = Vector3(-0.02, 0, -0.17)
			foot_r = Vector3(0.06, 0, 0.2)
			rate = 25.0
		Action.THROW:
			var is_out := tick >= rules.throw_release_ticks * 0.7
			bend += Vector3(-0.2, 0.5, 0.0) if is_out else Vector3(0.12, -0.6, 0.0)
			foot_l = Vector3(-0.02, 0, -0.28 if is_out else -0.12)
			foot_r = Vector3(0.05, 0, 0.22)
			rate = 24.0
		Action.RELOAD:
			bend.x = -0.36
			hips.y = -0.1
			nod.x = -0.1
		Action.GRAB, Action.HOLD:
			bend.x = -0.22
			hips.y = -0.08
			foot_l = Vector3(-0.05, 0, -0.2)
			foot_r = Vector3(0.06, 0, 0.24)
			if s.action == Action.HOLD:
				loose_r = clampf(s.grip_wait / 12.0 - 1.8, 0.0, 1.0)
				free_r = Vector3(1.25, 0.0, -1.6)
		Action.HELD:
			bend = Vector3(0.12 + 0.05 * sin(tick * 0.4), 0.12 * sin(tick * 0.5), 0.06 * sin(tick * 0.31))
			rate = 25.0
		Action.BLOCK:
			hips.y = -0.08
			bend.x -= 0.1
			bend.y = -0.32 if def.shield_radius > 0.0 else 0.16
			foot_l = Vector3(-0.04, 0, -0.2)
			foot_r = Vector3(0.06, 0, 0.22)
			rate = 24.0
		Action.PARRY:
			var window := float(rules.parry_startup_ticks + rules.parry_window_ticks)
			bend += Vector3(-0.06, lerpf(-0.32, 0.4, clampf(tick / window, 0.0, 1.0)), 0.0) * (1.0 - smoothstep(window, s.action_length, tick))
			hips.y = -0.06
			foot_l = Vector3(-0.04, 0, -0.22)
			foot_r = Vector3(0.05, 0, 0.2)
			rate = 28.0
		Action.STAGGER:
			var part := clampf(tick / maxf(1.0, s.action_length), 0.0, 1.0)
			var hit := smoothstep(0.0, 0.1, part) * (1.0 - smoothstep(0.2, 0.9, part))
			# Darbenin gittiği yana savrulur, sonra dizleri kırık toparlanır.
			var push := Vector2(local.x, local.z).limit_length(1.0) if speed > 0.4 else Vector2(0.0, 1.0)
			bend = Vector3(0.36 * push.y * hit - 0.16 * part * (1.0 - hit), 0.2 * hit, -0.3 * push.x * hit)
			nod = Vector3(-0.35 * hit, 0.0, 0.1 * hit)
			hips.y = -0.1 - 0.05 * sin(PI * part)
			foot_l = Vector3(-0.09, 0, -0.16)
			foot_r = Vector3(0.09, 0, 0.2)
			rate = 26.0
		Action.DODGE:
			var part := clampf(tick / maxf(1.0, s.action_length), 0.0, 1.0)
			var push := s.dodge_direction.rotated(s.yaw)
			# İlk yarıda gidilen yana yatar, sonra topuklarını yere basıp yavaşlar.
			var lean := 0.6 * (smoothstep(0.0, 0.12, part) - 1.1 * smoothstep(0.45, 0.78, part)) + 0.06 * smoothstep(0.8, 1.0, part)
			bend = Vector3(push.y * lean, 0.0, -push.x * lean)
			nod = -bend * 0.5
			hips.y = -0.17 * (1.0 - smoothstep(0.6, 1.0, part))
			rate = 26.0
		Action.CLIMB:
			loose_l = 1.0
			loose_r = 1.0
			var pull := sin(s.position.y * 5.0)
			free_l = Vector3(0.95 + 0.4 * pull, -0.15, -1.35 - 0.3 * pull)
			free_r = Vector3(0.95 - 0.4 * pull, 0.15, -1.35 + 0.3 * pull)
			bend = Vector3(0.05, 0.12 * pull, 0.08 * pull)
			nod.x = 0.25
		Action.DOWN:
			falling = clampf(tick / FALL_TICKS, 0.0, 1.0)
			var rest := smoothstep(FALL_TICKS * 0.6, FALL_TICKS * 1.5, tick)
			# Kalın zırhlının kalçası yukarıda kalır; topuğu yine yere iner.
			var heel := Vector3((_lie - LIE.x) / HIP.y, 0.0, 0.0)
			free_l = Vector3(0.75, -0.1, -1.2).lerp(LYING[0] - heel, rest)
			free_r = Vector3(0.5, 0.12, -1.3).lerp(LYING[1] - heel, rest)
			loose_l = smoothstep(0.15, 0.6, falling)
			loose_r = smoothstep(0.1, 0.5, falling)
			hips = Vector3(0.0, -0.3 * sin(PI * minf(1.0, falling * 1.25)), 0.0)
			bend = Vector3(-0.35 * sin(PI * falling), 0.05 * falling, 0.0)
			nod = Vector3(0.0, 0.35 * falling, 0.0)
			rate = 22.0
	if not s.grounded and s.action != Action.DOWN and s.mount == 0 and s.action != Action.CLIMB:
		loose_l = 1.0
		loose_r = 1.0
		# Sıçrarken arka bacak geride açılır, tepede dizler toplanır, inerken ayaklar yeri arar.
		var climb := clampf(s.velocity.y / 5.0, -1.0, 1.0)
		var tuck := 1.0 - absf(climb)
		free_l = Vector3(0.35 + 0.5 * tuck + 0.25 * maxf(climb, 0.0), -0.05, -0.45 - 0.8 * tuck)
		free_r = Vector3(0.1 + 0.25 * tuck - 0.6 * maxf(climb, 0.0), 0.05, -0.3 - 0.75 * tuck)
		_fall_speed = minf(_fall_speed, s.velocity.y)
	elif _fall_speed < 0.0:
		_dip_speed += maxf(_fall_speed * 0.22, -1.8)
		_fall_speed = 0.0

	if _rise > 0.3 and s.action != Action.DOWN:
		# Sırtı yerde kalmaz: önce oturur, sonra ayağa kalkar.
		bend.x -= 0.75 * sin(PI * _rise)
		rate = 20.0

	var follow := 1.0 - exp(-rate * delta)
	_hips = _hips.lerp(hips, follow)
	_bend = _bend.lerp(bend, follow)
	_nod = _nod.lerp(nod, follow)
	var step_follow := 1.0 - exp(-18.0 * delta)
	_feet[0] = _feet[0].lerp(foot_l, step_follow)
	_feet[1] = _feet[1].lerp(foot_r, step_follow)
	_free[0] = free_l if _loose[0] < 0.05 else _free[0].lerp(free_l, 1.0 - exp(-26.0 * delta))
	_free[1] = free_r if _loose[1] < 0.05 else _free[1].lerp(free_r, 1.0 - exp(-26.0 * delta))
	_loose[0] = lerpf(_loose[0], loose_l, step_follow)
	_loose[1] = lerpf(_loose[1], loose_r, step_follow)
	_settle(s, falling, delta)
	_write(local, speed, delta)


## Yerdeki ceset, düşen savaşçının son duruşundadır (ObjectViews).
static func lay_out(body: Node3D) -> void:
	for i in 2:
		var leg: MeshInstance3D = body.get_node("Leg_L" if i == 0 else "Leg_R")
		leg.basis = Basis.from_euler(Vector3(LYING[i].x, 0.0, LYING[i].y), EULER_ORDER_YZX)
		KneeCut.split(leg).transform = KneeCut.bent(LYING[i].z)
	SkinRig.settle(body.get_parent())


## Adımın döngüsü. Dururken dönen de yerinde adım atar.
func _walk(s: FighterState, local: Vector3, speed: float, delta: float) -> void:
	var turn := absf(angle_difference(_last_yaw, s.yaw)) / maxf(delta, 0.001)
	_last_yaw = s.yaw
	var is_on_foot := s.grounded and s.mount == 0 and s.action != Action.DOWN and s.action != Action.CLIMB
	var follow := 1.0 - exp(-14.0 * delta)
	_turning = lerpf(_turning, smoothstep(1.0, 5.0, turn) if is_on_foot else 0.0, follow * 0.6)
	share = lerpf(share, smoothstep(0.05, 1.1, speed) if is_on_foot else 0.0, follow)
	_way = _way.lerp(Vector2(local.x, local.z), follow)
	phase = fposmod(phase + (speed / (CYCLE.x + CYCLE.y * speed) + 1.1 * _turning * (1.0 - share)) * delta, 1.0)
	# Bacaklar gidilen yöne döner; geri giderken ters adımlar. Eşikteki pay yan yürürken titremeyi önler.
	var heading := atan2(-_way.x, -_way.y) if _way.length() > 0.2 else 0.0
	_is_backing = absf(heading) > (1.75 if _is_backing else 2.0)
	if _is_backing:
		heading -= signf(heading) * PI
	_heading = lerp_angle(_heading, clampf(heading * 0.6, -0.65, 0.65), follow * 0.75)


## Yaylar ve yere düşüş.
func _settle(s: FighterState, falling: float, delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)
	_jolt_speed += (-_jolt * SPRING - _jolt_speed * DAMPING) * dt
	_jolt = (_jolt + _jolt_speed * dt).clampf(-0.4, 0.4)
	_dip_speed += (-_dip * SPRING - _dip_speed * DAMPING) * dt
	_dip = clampf(_dip + _dip_speed * dt, -0.16, 0.05)
	if s.action == Action.DOWN:
		_measure()
		# Devrilen beden hızlanarak düşer, yere vurunca bir kez sıçrar.
		_fallen = smoothstep(0.0, 1.0, falling) * falling
		var after := (float(s.action_tick) - FALL_TICKS) / 9.0
		if after > 0.0 and after < 1.0:
			_fallen -= 0.045 * sin(PI * after)
		_rise = 1.0
	elif _rise > 0.0:
		_rise = maxf(0.0, _rise - delta / RISE_S)
		_fallen = 1.0 - smoothstep(0.0, 0.65, 1.0 - _rise)
	else:
		_fallen = 0.0


func _write(local: Vector3, speed: float, delta: float) -> void:
	var wave := phase * TAU
	var stance := clampf(0.62 - 0.055 * speed, 0.3, 0.6)
	var pace := clampf(speed / 5.0, 0.0, 1.2)
	var bob := -(0.012 + 0.022 * pace) * cos(2.0 * wave - TAU * stance) * share
	var limp := weary * share * maxf(0.0, sin(wave + PI)) * 0.09
	sway = Vector3(_hips.x + 0.018 * sin(wave) * share, _hips.y + _dip + bob - 0.025 * share * pace - limp, _hips.z)
	sway.y += seat
	if _has_skirt:
		sway.y = _hips.y + _dip + 0.03 * sin(breath)
	var lying := PI / 2 * _fallen
	_body.transform = Transform3D(Basis(Vector3.RIGHT, lying) * Basis.from_scale(_width), sway + Vector3(0, _lie * _fallen, 0))
	if _rise > 0.0 and _rise < 1.0:
		# Ayaklar yerdeyken önce oturur, sonra kalçasını ayaklarının üstüne alıp doğrulur.
		var up := 1.0 - _rise
		var pelvis := Vector3(0.0, lerpf(_lie + 0.02, HIP.y + sway.y, smoothstep(0.35, 1.0, up)), HIP.y * (1.0 - smoothstep(0.2, 0.85, up)))
		_body.position = pelvis - _body.basis * Vector3(0, HIP.y, 0)
	var calm := (1.0 - share) * (1.0 - _fallen)
	var bend := _bend + _jolt + Vector3((0.012 + 0.022 * weary) * sin(breath) * calm, 0.12 * pace * cos(wave) * share, 0.03 * pace * sin(wave) * share - limp * 1.6)
	chest.basis = Basis.from_euler(bend, EULER_ORDER_XZY)
	# Baş ileri bakar: gövdenin dönüşünü geri alır.
	neck.basis = Basis.from_euler(Vector3(_nod.x - bend.x * 0.35 - _jolt.x * 0.6 - _tuck * _fallen, _nod.y - bend.y * 0.85, _nod.z - bend.z * 0.5))
	if _cape:
		var wind := clampf(-local.z * 0.05, -0.05, 0.3) * (1.0 - _fallen) - bend.x * 0.5 * (1.0 - _fallen)
		_flap_speed += ((wind + 0.03 * pace * sin(2.0 * wave) - _flap) * 70.0 - _flap_speed * 9.0) * minf(delta, 1.0 / 30.0)
		_flap = clampf(_flap + _flap_speed * minf(delta, 1.0 / 30.0), -0.25, 0.42)
		_cape.basis = Basis.from_euler(Vector3(-_flap, -bend.y * 0.4, 0.0))
	_press()
	if _has_skirt:
		for i in _legs.size():
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, clampf(local.z * 0.045, -0.24, 0.2) + 0.04 * sin(breath * 2.0 + i), 1.0 - exp(-6.0 * delta))
		return
	for i in _legs.size():
		_place_leg(i, speed, stance)
	if _rise >= 1.0 and _fallen < 1.0:
		# Devrilirken ve doğrulurken en alttaki taban yerin altına inmez.
		var lowest := 0.0
		for i in _legs.size():
			lowest = minf(lowest, (_body.transform * (_legs[i].transform * (_shins[i].transform * Vector3(0, -KneeCut.SOLE, 0)))).y)
		_body.position.y -= lowest


## Yerde yatışın payı, 0..1.
func fallen() -> float:
	return _fallen


## Sırtüstü yatınca neyin yere değeceği. Parça adına bakılmaz: gövde ve zırhı bedeni taşır, sırttaki her şey altında ezilir.
## Yeni bir takım ya da silah bu yüzden ayar istemez. İskelete dikili ağ ölçülmez.
func _measure() -> void:
	if _is_measured:
		return
	_is_measured = true
	var depth := absf(_width.z)
	for part: Node3D in chest.get_children():
		var box := _box_of(part, part.transform)
		if part == neck or not box.has_volume():
			continue
		if part.name == "Torso" or part.name.begins_with("Shoulder_"):
			_lie = clampf(maxf(_lie, box.end.z * depth), LIE.x, LIE.y)
			continue
		var burden := Burden.new()
		burden.node = part
		burden.rest = part.transform
		burden.front = box.position.z
		burden.back = box.end.z
		_burdens.append(burden)
	_burdens = _burdens.filter(func(one: Burden) -> bool: return one.back * depth > _lie - 0.01)
	_tuck = _find_tuck(_box_of(neck, Transform3D.IDENTITY), depth)


## Miğferin arkası yere girmesin diye başın ne kadar öne eğileceği. Ense siperi boyundan aşağı sarkıyorsa eğmek onu batırır, o yüzden
## en az batıran açı aranır.
func _find_tuck(head: AABB, depth: float) -> float:
	var best := 0.0
	var least := INF
	for i in 6:
		var angle := 0.1 * i
		var back := maxf(-head.position.y * sin(angle), -head.end.y * sin(angle)) + head.end.z * cos(angle)
		if back < least - 0.005:
			least = back
			best = angle
		if back * depth <= _lie:
			break
	return best


## Düğümün ve altındakilerin görünen ağlarının kutusu; place düğümün yeridir.
static func _box_of(node: Node3D, place: Transform3D) -> AABB:
	var box := AABB()
	if not node.visible:
		return box
	var shape := node as MeshInstance3D
	if shape and shape.mesh and shape.skin == null:
		box = place * shape.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var inner := _box_of(child, place * (child as Node3D).transform)
			if inner.has_volume():
				box = box.merge(inner) if box.has_volume() else inner
	return box


## Sırttaki yük, beden yere yaklaştıkça sırtla yer arasında yassılır; doğrulunca eski biçimini alır.
func _press() -> void:
	if _burdens.is_empty() or (_fallen <= 0.0 and not _was_pressed):
		return
	_was_pressed = _fallen > 0.0
	var part := smoothstep(0.15, 0.65, _fallen)
	var limit := (_lie - 0.01) / absf(_width.z)
	for one in _burdens:
		var front := minf(one.front, limit - PRESSED)
		var thin := (limit - front) / (one.back - one.front)
		var pressed := Transform3D(Basis.from_scale(Vector3(1.0, 1.0, lerpf(1.0, thin, part))),
				Vector3(0.0, 0.0, lerpf(0.0, front - one.front * thin, part)))
		var rest := Transform3D(_cape.basis, one.rest.origin) if one.node == _cape else one.rest
		one.node.transform = pressed * rest


## Ayağın yeri adım döngüsünden, bacağın açıları iki kemikli çözümden gelir. Yetişmeyen ayak yerden kesilir.
func _place_leg(i: int, speed: float, stance: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var at := fposmod(phase + 0.5 * i, 1.0)
	var travel := (CYCLE.x + CYCLE.y * speed) * stance
	var along := 0.5 - at / stance
	var lift := 0.0
	if at > stance:
		var swing := (at - stance) / (1.0 - stance)
		along = smoothstep(0.0, 1.0, swing) - 0.5
		lift = sin(PI * swing) * maxf((0.05 + 0.034 * speed) * share, 0.07 * _turning)
	if i == 1:
		travel *= 1.0 - 0.3 * weary
	var still := 1.0 - 0.85 * share
	var way := _way / maxf(speed, 0.6)
	var turned := way.rotated(_heading)
	var foot := Vector3(side * HIP.x + _feet[i].x * still + turned.x * travel * along * share * 0.75, lift,
			_feet[i].z * still + turned.y * travel * along * share)
	var d := foot - Vector3(side * HIP.x, HIP.y, 0.0) - sway
	if _rise > 0.0:
		d = Basis(Vector3.LEFT, PI / 2 * _fallen) * (foot - _body.transform * Vector3(side * HIP.x, HIP.y, 0.0))
	var down := Vector2(d.x, d.y).length()
	var reach := clampf(sqrt(down * down + d.z * d.z), 0.3, KneeCut.SOLE * 0.998)
	var shin := KneeCut.SOLE - KneeCut.KNEE
	var bent := acos(clampf((KneeCut.KNEE * KneeCut.KNEE + reach * reach - shin * shin) / (2.0 * KneeCut.KNEE * reach), -1.0, 1.0))
	var knee := acos(clampf((KneeCut.KNEE * KneeCut.KNEE + shin * shin - reach * reach) / (2.0 * KneeCut.KNEE * shin), -1.0, 1.0)) - PI
	var pose := Vector3(atan2(-d.z, down) + bent, atan2(d.x, -d.y), knee).lerp(_free[i], _loose[i])
	_legs[i].basis = Basis.from_euler(Vector3(pose.x, _heading * (1.0 - _loose[i]), pose.y), EULER_ORDER_YZX)
	_shins[i].transform = KneeCut.bent(pose.z)
