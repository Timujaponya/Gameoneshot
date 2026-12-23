extends CombatCase
## Antrenman kuklası: saldırır, savunur, geri döner; oyuncuyla aynı kurallara uyar.

var brain: DummyBrain


func _fight(ticks: int, mode: DummyBrain.Mode, input: CombatInput = command()) -> void:
	setup(3.0)
	brain = DummyBrain.new(balance, b.position)
	brain.set_mode(mode)
	for i in ticks:
		a.health = 100.0
		run(1, input, brain.think(b, a))


func test_fight_mode_approaches_and_uses_every_move() -> void:
	var seen: Dictionary[int, bool] = {}
	setup(5.0)
	brain = DummyBrain.new(balance, b.position)
	for i in 60 * 30:
		a.health = 100.0
		a.position = Vector3.ZERO
		run(1, command(), brain.think(b, a))
		seen[b.action] = true
	for action: int in [Action.ATTACK, Action.BLOCK, Action.PARRY]:
		check(seen.has(action), "kukla eylemi hiç yapmadı: %d" % action)
	check(count(Type.HIT) >= 5, "30 sn'de isabet: %d" % count(Type.HIT))


func test_still_mode_never_acts() -> void:
	_fight(300, DummyBrain.Mode.STILL)
	check_eq(count(Type.ATTACK_STARTED), 0, "saldırı")
	check(b.position.distance_to(Vector3(0, 0, -3)) < 0.2, "yerinden ayrıldı")


func test_guard_mode_blocks() -> void:
	_fight(30, DummyBrain.Mode.GUARD)
	check_eq(b.action, Action.BLOCK, "eylem")


func test_returns_home_when_foe_leaves() -> void:
	_fight(120, DummyBrain.Mode.SWING)
	a.position = Vector3(20, 0, 20)
	for i in 300:
		run(1, command(), brain.think(b, a))
	check(b.position.distance_to(brain.home) < 0.3, "eve dönmedi")
