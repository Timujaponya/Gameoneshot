extends CombatCase
## Poise, vücut bölgesi, zırh, açı bandı, kritik (9.7, 9.24-9.27).

const Zone := BodyZones.Zone
const Band := DamageRules.Band


func _damage(name: String, zone: int, band: Band = Band.SQUARE, critical: float = 1.0) -> float:
	return DamageRules.health_damage(attack_def(name), player_def, zone, band, critical, rules)


func test_poise_builds_up_to_stagger() -> void:
	world._take_poise(b, 30.0, false, A, log)
	check_eq(b.action, Action.FREE, "ilk hafif vuruş")
	world._take_poise(b, 30.0, false, A, log)
	check_eq(b.action, Action.STAGGER, "birikince")


func test_heavy_blow_staggers_at_once() -> void:
	put_in_attack(a, "overhead", 0)
	run(attack_def("overhead").windup + attack_def("overhead").active)
	check_eq(b.action, Action.STAGGER, "tek ağır darbe")


func test_poise_drains_over_time() -> void:
	world._take_poise(b, 30.0, false, A, log)
	run(rules.poise_decay_delay_ticks + 120)
	check_near(b.poise_taken, 0.0, "poise birikimi")


func test_stagger_cannot_be_chained_without_pause() -> void:
	world._take_poise(b, 60.0, false, A, log)
	run(rules.stagger_ticks + 1)
	world._take_poise(b, 60.0, false, A, log)
	check_eq(b.action, Action.FREE, "sendeleme sonrası koruma")
	run(rules.stagger_grace_ticks)
	world._take_poise(b, 60.0, false, A, log)
	check_eq(b.action, Action.STAGGER, "koruma bitince")


func test_phase_changes_poise_damage() -> void:
	var attack := attack_def("overhead")
	var taken: Array[float] = []
	for tick: int in [0, attack.windup, attack.windup + attack.active]:
		setup(5.0)
		put_in_attack(b, "overhead", tick)
		world._take_poise(b, 10.0, false, A, log)
		taken.append(b.poise_taken)
	check(taken[1] < taken[0] and taken[0] < taken[2], "aktif < hazırlık < toparlanma: %s" % [taken])


func test_armor_reduces_and_penetration_offsets() -> void:
	check(_damage("slash_right", Zone.TORSO) < attack_def("slash_right").damage, "zırh etkisiz")
	var slash := _damage("slash_right", Zone.TORSO) / attack_def("slash_right").damage
	var thrust := _damage("thrust", Zone.TORSO) / attack_def("thrust").damage
	check(thrust > slash, "delici saldırı zırhı daha iyi geçmeli")


func test_angle_bands_order_damage() -> void:
	check_eq(DamageRules.band_of(1.0, rules), Band.SQUARE, "dik")
	check_eq(DamageRules.band_of(0.6, rules), Band.OBLIQUE, "eğik")
	check_eq(DamageRules.band_of(0.1, rules), Band.GLANCING, "sıyırma")
	check(_damage("thrust", Zone.TORSO, Band.SQUARE) > _damage("thrust", Zone.TORSO, Band.OBLIQUE)
			and _damage("thrust", Zone.TORSO, Band.OBLIQUE) > _damage("thrust", Zone.TORSO, Band.GLANCING), "bant sırası")


func test_off_centre_thrust_glances() -> void:
	var bands: Array[int] = []
	for side: float in [0.0, 0.2]:
		setup(1.5)
		b.position.x = side
		put_in_attack(a, "thrust", 0)
		run(attack_def("thrust").total())
		bands.append(first(Type.HIT).band)
	check_eq(bands[0], Band.SQUARE, "ortadan")
	check(bands[1] > Band.SQUARE, "kenardan vuruş dik sayıldı")


func test_attacks_reach_every_zone() -> void:
	var zones: Dictionary[int, bool] = {}
	for name: String in ["slash_right", "slash_low", "thrust", "overhead"]:
		for step in 10:
			setup(0.9 + step * 0.1)
			put_in_attack(a, name, 0)
			run(attack_def(name).total())
			if first(Type.HIT):
				zones[first(Type.HIT).zone] = true
	check_eq(zones.size(), 4, "vurulabilen bölge sayısı %s" % [zones.keys()])


func test_critical_only_from_weak_points() -> void:
	check(DamageRules.critical_factor(Zone.HEAD, false, rules) > 1.0, "baş")
	check(DamageRules.critical_factor(Zone.TORSO, true, rules) > 1.0, "arkadan gövde")
	for zone: int in [Zone.TORSO, Zone.ARMS, Zone.LEGS]:
		check_near(DamageRules.critical_factor(zone, false, rules), 1.0, "önden bölge %d" % zone)


func test_damage_has_no_randomness() -> void:
	var seen: Dictionary[float, bool] = {}
	for i in 50:
		setup(1.5)
		put_in_attack(a, "slash_right", 0)
		run(40)
		seen[b.health] = true
	check_eq(seen.size(), 1, "aynı vuruşun farklı sonuç sayısı")


func test_zero_health_puts_fighter_down() -> void:
	b.health = 1.0
	put_in_attack(a, "overhead", 0)
	run(60)
	check(b.is_down(), "yere düşmedi")
	check_eq(count(Type.DOWNED), 1, "düşme olayı")
	run(120, command(), command(Press.LIGHT | Press.DODGE, Vector2(1, 0), PI))
	check(b.is_down(), "yerdeyken eylem yaptı")
