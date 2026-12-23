class_name Effects
extends RefCounted
## Savaşçının üstündeki süreli etkiler: kontrol ve azalan verim (9.1-9.3), element etkileşimi (9.5).

enum Status { BURN, POISON, FROST, SLOW, WET, SUNDER, ROOT, STUN, RESIST, COUNTER, WARD, PLAGUE, SILENCE }

const KEYS: Array[String] = ["burn", "poison", "frost", "slow", "wet", "sunder", "root", "stun", "resist", "counter", "ward", "plague",
		"silence"]
const NAMES: Array[String] = ["yanıyor", "zehirli", "donmuş", "yavaşladı", "ıslak", "zırhı gevşek", "köklendi", "sersem", "dirençli", "karşı duruşta",
		"korunuyor", "vebalı", "susturuldu"]
const COUNT := 13
## Ortak direnç paylaşan sert kontroller (9.2).
const HARD: Array[Status] = [Status.ROOT, Status.STUN, Status.SILENCE]
## Arındırmanın sildikleri.
const FOUL: Array[Status] = [Status.BURN, Status.POISON, Status.PLAGUE]
## Sürekli hasarın işlendiği aralık.
const HURT_EVERY := 30


## Dengedeki {ad: saniye} sözlüğü; yoksa boş.
static func read(balance: Node, path: String) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	if balance.has_value(path):
		for key in balance.keys(path):
			if not KEYS.has(key):
				push_error("Bilinmeyen etki: %s" % key)
				continue
			found[KEYS.find(key)] = CombatRules.to_ticks(balance.num(path + "." + key))
	return found


static func none() -> PackedInt32Array:
	return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]


## Etkilerin yürüyüşe payı; köklenmişken 0.
static func pace(s: FighterState, rules: CombatRules) -> float:
	if s.effects[Status.ROOT] > 0:
		return 0.0
	var factor := 1.0
	if s.effects[Status.FROST] > 0:
		factor = rules.frost_speed
	if s.effects[Status.SLOW] > 0:
		factor = minf(factor, rules.slow_speed)
	return factor


static func is_controlled(s: FighterState) -> bool:
	return s.effects[Status.ROOT] > 0 or s.effects[Status.STUN] > 0


## Vebalıda her iyileşme zayıf işler.
static func healing(s: FighterState, rules: CombatRules) -> float:
	return rules.plague_heal if s.effects[Status.PLAGUE] > 0 else 1.0


## Her adımda: süreler azalır, kontrolsüz geçen sürede direnç sıfırlanır.
static func count_down(s: FighterState) -> void:
	for status in COUNT:
		if s.effects[status] > 0:
			s.effects[status] -= 1
	if s.control_ticks > 0:
		s.control_ticks -= 1
		if s.control_ticks == 0:
			s.control_step = 0


## Etkiyi uygular; gerçekten işleyen adım sayısını döndürür. STUN'ı eyleme çeviren çağırandır.
static func apply(s: FighterState, status: Status, ticks: int, def: FighterDef, rules: CombatRules) -> int:
	if status in HARD:
		ticks = _resisted(s, ticks, def, rules)
	if ticks > 0:
		s.effects[status] = maxi(s.effects[status], ticks)
	return ticks


## Sert kontrolde azalan verim: art arda gelen her biri kısalır, sonra bağışıklık başlar (9.1, 9.2).
static func _resisted(s: FighterState, ticks: int, def: FighterDef, rules: CombatRules) -> int:
	if s.effects[Status.RESIST] > 0:
		return 0
	var share := rules.control_steps[mini(s.control_step, rules.control_steps.size() - 1)]
	s.control_step += 1
	s.control_ticks = rules.control_window_ticks
	if s.control_step >= rules.control_steps.size():
		s.effects[Status.RESIST] = rules.control_immune_ticks
		s.control_step = 0
	return roundi(ticks * share * def.control_taken)


## Elementin hedefteki etkiyle karşılaşması. Hasar çarpanını döndürür; added'e sonradan eklenecek, blocked'a
## bu vuruşta işlemeyecek etkileri yazar.
static func mix(s: FighterState, element: String, rules: CombatRules, added: Dictionary[int, int], blocked: Array[int]) -> float:
	match element:
		"lightning":
			if s.effects[Status.WET] > 0:
				s.effects[Status.WET] = 0
				added[Status.STUN] = rules.shock_stun_ticks
				return rules.shock_factor
		"cold":
			if s.effects[Status.WET] > 0 or s.effects[Status.FROST] > 0:
				s.effects[Status.WET] = 0
				s.effects[Status.FROST] = 0
				added[Status.STUN] = rules.freeze_stun_ticks
				blocked.append(Status.FROST)
			s.effects[Status.BURN] = 0
		"fire":
			if s.effects[Status.FROST] > 0:
				s.effects[Status.FROST] = 0
				added[Status.WET] = rules.melt_wet_ticks
				blocked.append(Status.BURN)
			elif s.effects[Status.WET] > 0:
				blocked.append(Status.BURN)
				return rules.steam_factor
		"wind":
			if s.effects[Status.BURN] > 0:
				added[Status.BURN] = rules.gust_burn_ticks
	return 1.0
