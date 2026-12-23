class_name Edges
extends RefCounted
## Gelişim, sınıf pasifi ve mastery'nin savaşa etkisi: her biri bir oran, 0.08 = %8 iyi (B8).
## Sunucu hesaplar, FighterState.edges ile istemcinin tahminine gider.

enum Kind { WEAPON, ABILITY, RUN, DODGE, GUARD, POISE, ESSENCE }

const KEYS: Array[String] = ["weapon", "ability", "run", "dodge", "guard", "poise", "essence"]
const NAMES: Array[String] = ["silah hasarı", "yetenek gücü", "koşma verimi", "kaçış verimi", "savunma verimi", "poise", "öz yenilenmesi"]


static func none() -> PackedFloat32Array:
	return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


## Verim bedeli azaltır.
static func cost(s: FighterState, kind: Kind) -> float:
	return 1.0 / (1.0 + s.edges[kind])


static func gain(s: FighterState, kind: Kind) -> float:
	return 1.0 + s.edges[kind]
