class_name DeathRules
extends RefCounted
## Gerçek ölümde nelerin cesette kaldığı (B9 Ekipman kaybı, 11.1).


## Kuşanılanlardan bölge oranınca rastgele yuva, çantanın tamamı. Dönenler envanterden çıkar.
## Hiçbir bölge kayıpsız değildir: kuşanılan bir şey varsa en az biri düşer.
## is_covered(Item): sigorta bu parçayı koruyor mu (B9 Sigorta); çantayı korumaz.
static func take_losses(inventory: Inventory, share: Vector2, random: RandomNumberGenerator,
		is_covered: Callable) -> Array[Item]:
	var lost: Array[Item] = []
	var slots: Array[int] = []
	for slot in inventory.worn.size():
		if inventory.worn[slot]:
			slots.append(slot)
	var count := 0
	if not slots.is_empty():
		count = clampi(roundi(slots.size() * random.randf_range(share.x, share.y)), 1, slots.size())
	for i in count:
		var slot: int = slots.pop_at(random.randi_range(0, slots.size() - 1))
		if is_covered.call(inventory.worn[slot]):
			continue
		inventory.worn[slot].is_insured = false
		lost.append(inventory.worn[slot])
		inventory.worn[slot] = null
	# Eşyalar oyuncuyla ışınlanmaz (11.1): taşınanların hepsi cesette kalır.
	for item in inventory.bag:
		item.is_insured = false
	lost.append_array(inventory.bag)
	inventory.bag.clear()
	return lost
