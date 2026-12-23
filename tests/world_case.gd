class_name WorldCase
extends TestCase
## Bölge kurallarının ortak kurulumu: boş bir alan, iki ruh bağı noktası, A (1) ve B (2) oyuncuları.

const Action := FighterState.Action
const Press := CombatInput.Press
const Type := CombatEvent.Type
const A := 1
const B := 2

var balance: Node
var world: GameWorld
var a: FighterState
var b: FighterState
var log: Array[CombatEvent] = []


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	setup("yellow")


func setup(zone: String, random_seed: int = 1) -> void:
	var layout := RegionLayout.new()
	layout.arena = CombatArena.new()
	layout.arena.half_extent = 100.0
	layout.add_bind_point("Yerleşim", Vector3(0, 0, 60), 4, 3.0)
	layout.add_bind_point("Taş", Vector3(60, 0, 0), 4, 3.0)
	world = GameWorld.new(balance, layout, zone, random_seed)
	a = world.add_player(A)
	b = world.add_player(B)
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -1.4))
	log.clear()


func place(id: int, at: Vector3) -> void:
	world.combat.reset_fighter(id, at, 0.0 if id == A else PI)


func command(buttons: int = 0, move: Vector2 = Vector2.ZERO, aim: float = 0.0) -> CombatInput:
	var input := CombatInput.new()
	input.buttons = buttons
	input.move = move
	input.aim_yaw = aim
	return input


func run(ticks: int, input_a: CombatInput = command(), input_b: CombatInput = command(0, Vector2.ZERO, PI)) -> void:
	for i in ticks:
		log.append_array(world.step({A: input_a, B: input_b}))


func seconds(path: String) -> int:
	return CombatRules.to_ticks(balance.num(path))


## Savaşçıyı yere düşürür. wound: gövdesindeki yara.
func knock_down(id: int, wound: float = 0.0) -> void:
	world.combat.fighters[id].wounds[BodyZones.Zone.TORSO] = wound
	world.combat._lose_health(world.combat.fighters[id], 1000.0, -1, log)


func item(key: String) -> Item:
	return Item.create(ItemCatalog.shared(balance).by_key(key))


func bag(id: int) -> Array[Item]:
	return world.players[id].inventory.bag


func worn_count(id: int) -> int:
	return world.players[id].inventory.worn.filter(func(one: Item) -> bool: return one != null).size()


func corpses() -> Array:
	return world.objects.all.values().filter(func(o: WorldObject) -> bool: return o.kind == WorldObject.Kind.CORPSE)


func count(type: CombatEvent.Type) -> int:
	return log.filter(func(e: CombatEvent) -> bool: return e.type == type).size()
