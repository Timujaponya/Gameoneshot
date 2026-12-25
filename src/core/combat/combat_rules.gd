class_name CombatRules
extends RefCounted
## Bütün savaşçılar için ortak denge değerleri. Süreler yüklenirken adıma çevrilir.

const TICK_RATE := 60
const DT := 1.0 / TICK_RATE
## 9.26: kesici, delici, ezici, elementler ve öz.
const DAMAGE_TYPES: Array[String] = ["slash", "pierce", "blunt", "fire", "cold", "lightning", "wind", "essence"]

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
## Tırmanma (10.10): hız, saniyelik soluk, asılı durma ve halatın payı, halatsız çıkılan en büyük yükseklik.
var climb_speed := 0.0
var climb_cost := 0.0
var climb_hang := 0.0
var climb_rope := 0.0
var climb_free := 0.0
var climb_reach := 0.0
var climb_least := 0.0
## İz gizlerken yürüyüş hızı çarpanı.
var gait_speed := 1.0
## Dörtnalın binicinin soluğundan yediği pay (B17 Binekler).
var gallop_cost := 1.0
var turn_rate := 0.0
## 1 m/sn rüzgârın atışa verdiği ivme ve okta sürüklenmenin başladığı yol (9.30).
var siege_windage := 0.0
var shot_windage := 0.0
var shot_windage_from := 0.0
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
## Esir ya da ceset sürükleyenin yürüyüş payı (B9).
var drag_speed := 1.0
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
## Tam üşümede ve tam bunalmada yenilenmeden giden pay (B17 Sıcaklık).
var chill_stamina_regen := 0.0
var chill_health_regen := 0.0
var heat_stamina_regen := 0.0
var heat_health_regen := 0.0
var fatigue_health := 0.0

var load_dodge_distance := 0.0
var load_dodge_cost := 0.0
var load_sprint_cost := 0.0
var load_over_speed := 0.0
var load_min_speed := 0.0
## FighterState.drinking sırasıyla.
var drink_speed: PackedFloat32Array = []

var book: AbilityBook
var interrupted_cooldown := 0.0
var cast_grace_ticks := 0
var cast_hold_ticks := 0
var cast_hold_max_ticks := 0
var cast_break_poise := 0.0

var essence_combat := 0.0
var essence_rest := 0.0
var essence_delay_ticks := 0
var focus_factor := 0.0
var focus_stamina_factor := 0.0
var focus_poise := 0.0

var control_steps: PackedFloat32Array = []
var control_window_ticks := 0
var control_immune_ticks := 0

var burn_per_s := 0.0
var poison_per_s := 0.0
var frost_speed := 0.0
var slow_speed := 0.0
var sunder_armor := 0.0
var ward_damage := 1.0
var plague_heal := 1.0
var plague_range := 0.0
var shock_factor := 0.0
var shock_stun_ticks := 0
var freeze_stun_ticks := 0
var melt_wet_ticks := 0
var steam_factor := 0.0
var gust_burn_ticks := 0
var gust_range := 0.0

var draw_min_ticks := 0
var draw_full_ticks := 0
var draw_steady_ticks := 0
var draw_cost := 0.0
var draw_hold_cost := 0.0
var draw_move := 0.0
var load_move := 0.0
var loose_ticks := 0
## Yeni çekilmiş yayın hasar payı; tam çekişte 1.
var weak_draw := 0.0
var shot_rise := 0.0
var sway_base := 0.0
var sway_move := 0.0
var sway_tired := 0.0
var sway_wound := 0.0
var sway_hold := 0.0
var max_slope := 0.0
var swap_ticks := 0
## Küçük silahı elden bırakmanın süre payı (9.47).
var stow_small := 1.0
var stow_large := 1.0
var throw_ticks := 0
var throw_release_ticks := 0
var throw_life := 0
var throw_rise := 0.0
var disarm_cost := 0.0
var disarm_stamina := 0.0
var disarm_craft := 0.0

## Yakın dövüş ve boğuşma (9.40-9.44).
var brawl_damage := 0.0
var brawl_expert := 0
var brawl_master := 1.0
var grab_windup_ticks := 0
var grab_ticks := 0
var grab_cost := 0.0
var grab_range := 0.0
var grab_half_arc := 0.0
var grab_max_mass := 0.0
var hold_ticks := 0
var hold_full_hands := 1.0
var hold_cost := 0.0
var hold_move := 0.0
var hold_turn := 0.0
var hold_distance := 0.0
var hold_pull := 0.0
var struggle_step := 0.0
var struggle_cost := 0.0
var struggle_tired := 0.0
var struggle_craft := 0.0
var struggle_beast := 0.0
var reverse_ticks := 0
var reverse_craft := 0.0
var escape_stagger_ticks := 0
var grip_break_poise := 0.0
var knee_ticks := 0
var knee: AttackDef
var toss: AttackDef
var slam: AttackDef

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
	for key: String in ["speed", "cost", "hang", "rope", "free", "reach", "least"]:
		r.set("climb_" + key, balance.num("climbing." + key))
	r.gait_speed = balance.num("tracks.gait_speed")
	r.gallop_cost = balance.num("mounts.gallop_cost")
	r.siege_windage = balance.num("windage.siege")
	r.shot_windage = balance.num("windage.shot")
	r.shot_windage_from = balance.num("windage.shot_from")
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
	r.drag_speed = balance.num("custody.drag_speed")
	r.wound_effect_from = balance.num("wounds.effect_from")
	for zone: String in BodyZones.KEYS:
		r.wound_zone.append(balance.num("wounds.zone_" + zone))
	for type: String in DAMAGE_TYPES:
		r.wound_type[type] = balance.num("wounds.type_" + type)
	r.wound_stamina_regen = balance.num("wounds.head_stamina_regen")
	r.wound_health_regen = balance.num("wounds.torso_health_regen")
	r.wound_attack_cost = balance.num("wounds.arms_attack_cost")
	r.wound_speed = balance.num("wounds.legs_speed")
	r.wound_heal = balance.num("wounds.heal_per_s")
	r.fatigue_stamina_regen = balance.num("fatigue.stamina_regen_penalty")
	r.chill_stamina_regen = balance.num("climate.stamina_loss")
	r.chill_health_regen = balance.num("climate.health_loss")
	r.heat_stamina_regen = balance.num("climate.heat_stamina_loss")
	r.heat_health_regen = balance.num("climate.heat_health_loss")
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
	r._load_abilities(balance)
	r._load_grapple(balance)
	return r


func _load_grapple(balance: Node) -> void:
	for key: String in ["brawl_damage", "brawl_master", "grab_cost", "grab_range", "grab_max_mass", "hold_full_hands", "hold_cost",
			"hold_move", "hold_distance", "hold_pull", "struggle_step", "struggle_cost", "struggle_tired", "struggle_craft",
			"struggle_beast", "disarm_cost", "disarm_stamina", "disarm_craft", "reverse_craft", "grip_break_poise"]:
		set(key, balance.num("grapple." + key))
	brawl_expert = int(balance.num("grapple.brawl_expert"))
	hold_turn = deg_to_rad(balance.num("grapple.hold_turn"))
	grab_half_arc = deg_to_rad(balance.num("grapple.grab_arc")) * 0.5
	for key: String in ["grab_windup", "grab", "hold", "reverse", "escape_stagger", "knee"]:
		set(key + "_ticks", to_ticks(balance.num("grapple.%s_s" % key)))
	knee = AttackDef.load_blow(balance, "grapple.knee", 1.0)
	toss = AttackDef.load_blow(balance, "grapple.toss", 1.0)
	slam = AttackDef.load_blow(balance, "grapple.slam", 1.0)


func _load_abilities(balance: Node) -> void:
	book = AbilityBook.shared(balance)
	interrupted_cooldown = balance.num("casting.interrupted_cooldown")
	cast_grace_ticks = to_ticks(balance.num("casting.move_grace_s"))
	cast_hold_ticks = to_ticks(balance.num("casting.hold_s"))
	cast_hold_max_ticks = to_ticks(balance.num("casting.hold_max_s"))
	cast_break_poise = balance.num("casting.break_poise")
	essence_combat = balance.num("essence.regen_combat_per_s")
	essence_rest = balance.num("essence.regen_rest_per_s")
	essence_delay_ticks = to_ticks(balance.num("essence.regen_delay_s"))
	for key: String in ["focus_factor", "focus_stamina_factor", "focus_poise"]:
		set(key, balance.num("essence." + key))
	control_steps = PackedFloat32Array(balance.list("control.steps"))
	control_window_ticks = to_ticks(balance.num("control.window_s"))
	control_immune_ticks = to_ticks(balance.num("control.immune_s"))
	for key: String in ["burn_per_s", "poison_per_s", "frost_speed", "slow_speed", "sunder_armor", "ward_damage", "plague_heal", "plague_range"]:
		set(key, balance.num("statuses." + key))
	for key: String in ["shock_factor", "steam_factor", "gust_range"]:
		set(key, balance.num("elements." + key))
	for key: String in ["shock_stun", "freeze_stun", "melt_wet", "gust_burn"]:
		set(key + "_ticks", to_ticks(balance.num("elements.%s_s" % key)))
	draw_min_ticks = to_ticks(balance.num("archery.min_s"))
	draw_full_ticks = to_ticks(balance.num("archery.full_s"))
	draw_steady_ticks = to_ticks(balance.num("archery.steady_s"))
	loose_ticks = to_ticks(balance.num("archery.loose_s"))
	draw_cost = balance.num("archery.draw_stamina")
	draw_hold_cost = balance.num("archery.hold_stamina_per_s")
	draw_move = balance.num("archery.move")
	load_move = balance.num("archery.load_move")
	weak_draw = balance.num("archery.weak_draw")
	shot_rise = deg_to_rad(balance.num("archery.rise"))
	max_slope = deg_to_rad(balance.num("archery.max_slope"))
	for key: String in ["sway_base", "sway_move", "sway_tired", "sway_wound", "sway_hold"]:
		set(key, deg_to_rad(balance.num("archery." + key)))
	swap_ticks = to_ticks(balance.num("combat.swap_s"))
	stow_small = balance.num("throwing.stow_small")
	stow_large = balance.num("throwing.stow_large")
	throw_ticks = to_ticks(balance.num("throwing.length_s"))
	throw_release_ticks = to_ticks(balance.num("throwing.release_s"))
	throw_life = to_ticks(balance.num("throwing.life_s"))
	throw_rise = deg_to_rad(balance.num("throwing.rise"))
