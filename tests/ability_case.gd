class_name AbilityCase
extends CombatCase
## Yetenek testlerinin kurulumu: sınıf ve mastery adıyla seçilir, yetenek yuvasından kullanılır.

const Status := Effects.Status
const Slot := AbilityBook.Slot

var book: AbilityBook


func before_each() -> void:
	super()
	book = rules.book


func be(s: FighterState, path: String, mastery: String = "") -> void:
	s.path = book.paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == path)
	s.mastery = maxi(0, book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool: return m != null and m.key == mastery))


func arm(id: int, weapon: String, spare: String = "") -> void:
	var gear := world.defs[id].gear.duplicate()
	gear[ItemDef.Slot.WEAPON] = ItemCatalog.shared(balance).by_key(weapon).id if weapon else 0
	gear[Inventory.SPARE] = ItemCatalog.shared(balance).by_key(spare).id if spare else 0
	world.change_def(id, FighterDef.for_gear(balance, 0, gear))


func skill(slot: int) -> CombatInput:
	return command(CombatInput.SKILLS[slot])


## A yuvadaki yeteneği basar ve ticks adım bekler.
func use(slot: int, ticks: int, input_b: CombatInput = command(0, Vector2.ZERO, PI)) -> void:
	run(2, skill(slot), input_b)
	run(ticks - 2, command(), input_b)


## A'nın yeteneğini uzunluğu kadar çalıştırır.
func use_fully(key: String, extra: int = 4) -> void:
	var ability := book.by_key(key)
	use(book.slot_of(a, world.defs[A], ability), ability.total() + extra)


func dealt() -> float:
	return log.filter(func(e: CombatEvent) -> bool: return e.type == Type.HIT and e.target == B) \
			.reduce(func(sum: float, e: CombatEvent) -> float: return sum + e.damage, 0.0)
