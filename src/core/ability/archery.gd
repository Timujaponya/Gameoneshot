class_name Archery
extends RefCounted
## Yay çekişi (9.33, 9.34). Salınım durumdan hesaplanır; rastgelelik yoktur, nişan çizgisi neyi gösteriyorsa ok oraya gider.


## Kurma bitti mi; kurulmayan silah hep hazırdır (9.36).
static func is_loaded(s: FighterState, def: FighterDef) -> bool:
	return s.loaded >= def.load_ticks.size()


## Atışın gücü, 0..1: arbalet kurulurken gerilir, nişanda beklemek bir şey katmaz.
static func power_of(s: FighterState, def: FighterDef, rules: CombatRules) -> float:
	return draw_of(s, rules) if def.load_ticks.is_empty() else 1.0


static func is_ready(s: FighterState, rules: CombatRules) -> bool:
	return s.action_tick >= rules.draw_min_ticks


## 0..1 çekiş.
static func draw_of(s: FighterState, rules: CombatRules) -> float:
	return clampf(float(s.action_tick) / rules.draw_full_ticks, 0.0, 1.0)


## Tam çekişte fazladan bekleme, 0..1.
static func strain(s: FighterState, rules: CombatRules) -> float:
	return clampf(float(s.action_tick - rules.draw_full_ticks - rules.draw_steady_ticks) / (2.0 * rules.draw_steady_ticks), 0.0, 1.0)


## Okun bakış yönünden sapması, radyan.
static func sway(s: FighterState, def: FighterDef, rules: CombatRules) -> float:
	var size := rules.sway_base
	size += rules.sway_move * minf(1.0, Vector2(s.velocity.x, s.velocity.z).length() / rules.walk_speed)
	size += rules.sway_tired * (1.0 - s.stamina / def.stamina)
	size += rules.sway_wound * FighterStep.wound_effect(s, BodyZones.Zone.ARMS, rules)
	if def.load_ticks.is_empty():
		size += rules.sway_hold * strain(s, rules)
	size *= Edges.cost(s, Edges.Kind.WEAPON)
	return size * (0.7 * sin(s.action_tick * 0.11) + 0.3 * sin(s.action_tick * 0.047 + 1.0))


## Merminin dikey açısı arazinin eğimine uyar; hedefe bakmaz (9.10: otomatik nişan yok).
static func slope(s: FighterState, arena: CombatArena, rules: CombatRules) -> float:
	var ahead := s.position + s.forward() * 10.0
	var rise := arena.base_height(ahead.x, ahead.z) - arena.base_height(s.position.x, s.position.z)
	return clampf(atan2(rise, 10.0), -rules.max_slope, rules.max_slope)
