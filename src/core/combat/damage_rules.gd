class_name DamageRules
extends RefCounted
## Hasar hesabı (9.25-9.27). Aynı girdi her zaman aynı sonucu verir; rastgelelik yoktur.

enum Band { SQUARE, OBLIQUE, GLANCING }


static func band_of(facing_cos: float, rules: CombatRules) -> Band:
	if facing_cos >= rules.square_min_cos:
		return Band.SQUARE
	return Band.OBLIQUE if facing_cos >= rules.oblique_min_cos else Band.GLANCING


## Kritik yalnızca zayıf noktadan gelir: baş ya da arkadan gövde (9.25). 1.0 = kritik değil.
static func critical_factor(zone: int, from_behind: bool, rules: CombatRules) -> float:
	if zone == BodyZones.Zone.HEAD:
		return rules.head_critical
	if zone == BodyZones.Zone.TORSO and from_behind:
		return rules.back_critical
	return 1.0


## Zırh delme üç değerden: delme, bölgenin zırhı, açı bandı (9.27).
static func health_damage(attack: AttackDef, target: FighterDef, zone: int, band: Band, critical: float,
		rules: CombatRules, armor_left: float = 1.0) -> float:
	var angle := rules.band_factor[band]
	var armor: float = target.armor[zone] * target.armor_vs[zone].get(attack.damage_type, 1.0) * armor_left
	var remaining := maxf(0.0, armor - attack.penetration * angle)
	var through := rules.armor_half / (rules.armor_half + remaining)
	return attack.damage * angle * rules.zone_factor[zone] * through * critical


## Block'un gücü, 0..1. Stamina azalınca zayıflar (9.8).
static func block_strength(stamina_fraction: float, rules: CombatRules) -> float:
	if stamina_fraction >= rules.block_weak_below:
		return 1.0
	return lerpf(rules.block_weak_strength, 1.0, stamina_fraction / rules.block_weak_below)
