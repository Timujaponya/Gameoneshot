class_name CombatCase
extends TestCase
## Savaş testlerinin ortak kurulumu: A (1) kaynakta -Z'ye bakar, B (2) karşısında ona bakar.

const Action := FighterState.Action
const Press := CombatInput.Press
const Type := CombatEvent.Type
const A := 1
const B := 2

var balance: Node
var rules: CombatRules
var player_def: FighterDef
var world: CombatWorld
var a: FighterState
var b: FighterState
var log: Array[CombatEvent] = []


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	rules = CombatRules.load_from(balance)
	player_def = FighterDef.load_from(balance, "player")
	setup(1.5)


func setup(distance: float) -> void:
	world = CombatWorld.new(rules, CombatArena.new())
	a = world.add_fighter(A, player_def, Vector3.ZERO, 0.0)
	b = world.add_fighter(B, player_def, Vector3(0, 0, -distance), PI)
	log.clear()


func command(buttons: int = 0, move: Vector2 = Vector2.ZERO, aim: float = 0.0) -> CombatInput:
	var input := CombatInput.new()
	input.buttons = buttons
	input.move = move
	input.aim_yaw = aim
	return input


## Verilen girdiyi ticks adım boyunca basılı tutar.
func run(ticks: int, input_a: CombatInput = command(), input_b: CombatInput = command(0, Vector2.ZERO, PI)) -> void:
	for i in ticks:
		log.append_array(world.step({A: input_a, B: input_b}))


func count(type: CombatEvent.Type) -> int:
	return log.filter(func(e: CombatEvent) -> bool: return e.type == type).size()


func first(type: CombatEvent.Type) -> CombatEvent:
	for event in log:
		if event.type == type:
			return event
	return null


func attack_def(name: String) -> AttackDef:
	for attack in player_def.attacks:
		if attack.name == name:
			return attack
	return null


## Savaşçıyı doğrudan bir saldırının verilen adımına koyar.
func put_in_attack(s: FighterState, name: String, tick: int) -> void:
	var attack := attack_def(name)
	s.start(Action.ATTACK, attack.total())
	s.attack_index = player_def.attacks.find(attack)
	s.action_tick = tick
