class_name CombatRules
extends RefCounted
## Bütün savaşçılar için ortak denge değerleri. Süreler yüklenirken adıma çevrilir.

const TICK_RATE := 60
const DT := 1.0 / TICK_RATE

var in_combat_ticks := 0
var buffer_ticks := 0
var rest_health_fraction := 0.0

var walk_speed := 0.0
var sprint_speed := 0.0
var block_speed := 0.0
var backward_factor := 0.0
var acceleration := 0.0
var air_acceleration := 0.0
## Darbeyle savrulan savaşçının yavaşlaması.
var stagger_friction := 0.0
var push_ticks := 0
var gravity := 0.0
var jump_speed := 0.0
var turn_rate := 0.0
var push_share := 0.0

var regen_combat := 0.0
var regen_rest := 0.0
var regen_delay_ticks := 0
var block_regen_factor := 0.0
var exhausted_until := 0.0
var sprint_cost := 0.0
var jump_cost := 0.0

var dodge_iframe_ticks := 0
var dodge_recovery_ticks := 0
var dodge_cost_fraction := 0.0
var dodge_max_chain := 0
var dodge_chain_reset_ticks := 0
var dodge_distance := 0.0
var dodge_recovery_distance := 0.0
var dodge_weight_distance := 0.0
var dodge_weight_cost := 0.0

var block_raise_ticks := 0
var block_half_arc := 0.0
var block_reduction := 0.0
var block_poise_factor := 0.0
var block_weak_below := 0.0
var block_weak_strength := 0.0
var block_break_ticks := 0

var parry_startup_ticks := 0
var parry_window_ticks := 0
var parry_recovery_ticks := 0
var parry_half_arc := 0.0
var parry_cost := 0.0
var parry_stagger_ticks := 0

var poise_decay_delay_ticks := 0
var poise_decay := 0.0
var poise_instant := 0.0
var stagger_ticks := 0
var stagger_grace_ticks := 0
## AttackDef.Phase sırasıyla.
var poise_phase_factor: PackedFloat32Array = []

var revive_health := 0.0
var heavy_wound := 0.0
var wound_effect_from := 0.0
## BodyZones.Zone sırasıyla.
var wound_zone: PackedFloat32Array = []
var wound_type: Dictionary[String, float] = {}
var wound_stamina_regen := 0.0
var wound_health_regen := 0.0
var wound_attack_cost := 0.0
var wound_speed := 0.0
var wound_heal := 0.0
var fatigue_stamina_regen := 0.0
## Tam üşümede yenilenmeden giden pay (B17 Sıcaklık).
var chill_stamina_regen := 0.0
var chill_health_regen := 0.0
var fatigue_health := 0.0

var load_dodge_distance := 0.0
var load_dodge_cost := 0.0
var load_sprint_cost := 0.0
var load_over_speed := 0.0
var load_min_speed := 0.0
## FighterState.drinking sırasıyla.
var drink_speed: PackedFloat32Array = []

var armor_half := 0.0
var square_min_cos := 0.0
var oblique_min_cos := 0.0
## DamageRules.Band sırasıyla.
var band_factor: PackedFloat32Array = []
## BodyZones.Zone sırasıyla.
var zone_factor: PackedFloat32Array = []
var head_critical := 0.0
var back_critical := 0.0
var back_half_arc := 0.0


static func to_ticks(seconds: float) -> int:
	return roundi(seconds * TICK_RATE)


static func load_from(balance: Node) -> CombatRules:
	var r := CombatRules.new()
	var ticks := func(path: String) -> int: return to_ticks(balance.num(path))
	var half_arc := func(path: String) -> float: return deg_to_rad(balance.num(path) * 0.5)

	r.in_combat_ticks = ticks.call("combat.in_combat_s")
	r.buffer_ticks = ticks.call("combat.input_buffer_s")
	r.rest_health_fraction = balance.num("combat.rest_health_fraction_per_s")

	for key: String in ["walk_speed", "sprint_speed", "block_speed", "backward_factor", "acceleration",
			"air_acceleration", "stagger_friction", "gravity", "jump_speed", "push_share"]:
		r.set(key, balance.num("movement." + key))
	r.push_ticks = ticks.call("movement.push_s")
	r.turn_rate = deg_to_rad(balance.num("movement.turn_deg_per_s"))

	r.regen_combat = balance.num("stamina.regen_combat_per_s")
	r.regen_rest = balance.num("stamina.regen_rest_per_s")
	r.regen_delay_ticks = ticks.call("stamina.regen_delay_s")
	r.block_regen_factor = balance.num("stamina.block_regen_factor")
	r.exhausted_until = balance.num("stamina.exhausted_until_fraction")
	r.sprint_cost = balance.num("stamina.sprint_per_s")
	r.jump_cost = balance.num("stamina.jump_cost")

	r.dodge_iframe_ticks = ticks.call("dodge.iframe_s")
	r.dodge_recovery_ticks = ticks.call("dodge.recovery_s")
	r.dodge_cost_fraction = balance.num("dodge.stamina_fraction")
	r.dodge_max_chain = int(balance.num("dodge.max_chain"))
	r.dodge_chain_reset_ticks = ticks.call("dodge_motion.chain_reset_s")
	r.dodge_distance = balance.num("dodge_motion.distance")
	r.dodge_recovery_distance = balance.num("dodge_motion.recovery_distance")
	r.dodge_weight_distance = balance.num("dodge_motion.weight_distance_penalty")
	r.dodge_weight_cost = balance.num("dodge_motion.weight_cost_penalty")

	r.block_raise_ticks = ticks.call("block.raise_s")
	r.block_half_arc = half_arc.call("block.arc_deg")
	r.block_reduction = balance.num("block.damage_reduction")
	r.block_poise_factor = balance.num("block.poise_factor")
	r.block_weak_below = balance.num("block.weak_below_fraction")
	r.block_weak_strength = balance.num("block.weak_strength")
	r.block_break_ticks = ticks.call("block.break_stagger_s")

	r.parry_startup_ticks = ticks.call("parry.startup_s")
	r.parry_window_ticks = ticks.call("parry.window_s")
	r.parry_recovery_ticks = ticks.call("parry.recovery_s")
	r.parry_half_arc = half_arc.call("parry.arc_deg")
	r.parry_cost = balance.num("parry.stamina_cost")
	r.parry_stagger_ticks = ticks.call("parry.attacker_stagger_s")

	r.poise_decay_delay_ticks = ticks.call("poise.decay_delay_s")
	r.poise_decay = balance.num("poise.decay_per_s")
	r.poise_instant = balance.num("poise.instant_stagger_at")
	r.stagger_ticks = ticks.call("poise.stagger_s")
	r.stagger_grace_ticks = ticks.call("poise.grace_s")
	for phase: String in ["windup", "active", "recovery"]:
		r.poise_phase_factor.append(balance.num("poise.%s_factor" % phase))

	r.revive_health = balance.num("downed.revive_health_fraction")
	r.heavy_wound = balance.num("downed.heavy_wound")
	r.wound_effect_from = balance.num("wounds.effect_from")
	for zone: String in BodyZones.KEYS:
		r.wound_zone.append(balance.num("wounds.zone_" + zone))
	for type: String in ["slash", "pierce", "blunt"]:
		r.wound_type[type] = balance.num("wounds.type_" + type)
	r.wound_stamina_regen = balance.num("wounds.head_stamina_regen")
	r.wound_health_regen = balance.num("wounds.torso_health_regen")
	r.wound_attack_cost = balance.num("wounds.arms_attack_cost")
	r.wound_speed = balance.num("wounds.legs_speed")
	r.wound_heal = balance.num("wounds.heal_per_s")
	r.fatigue_stamina_regen = balance.num("fatigue.stamina_regen_penalty")
	r.chill_stamina_regen = balance.num("climate.stamina_loss")
	r.chill_health_regen = balance.num("climate.health_loss")
	r.fatigue_health = balance.num("fatigue.health_penalty")

	r.load_dodge_distance = balance.num("bag.dodge_distance_penalty")
	r.load_dodge_cost = balance.num("bag.dodge_cost_penalty")
	r.load_sprint_cost = balance.num("bag.sprint_cost_penalty")
	r.load_over_speed = balance.num("bag.over_speed")
	r.load_min_speed = balance.num("bag.min_speed")
	for factor: float in balance.list("potions.slow_speed"):
		r.drink_speed.append(factor)

	for key: String in ["armor_half", "square_min_cos", "oblique_min_cos", "head_critical", "back_critical"]:
		r.set(key, balance.num("damage." + key))
	r.back_half_arc = half_arc.call("damage.back_arc_deg")
	for band: String in ["square", "oblique", "glancing"]:
		r.band_factor.append(balance.num("damage.%s_factor" % band))
	for zone: String in BodyZones.KEYS:
		r.zone_factor.append(balance.num("damage.zone_" + zone))
	return r
