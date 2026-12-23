class_name Scatter
extends RefCounted
## Çevrede duran doğaçlama silahlar (9.50): kesilecek ağacın yakınında dal, cevherin yakınında kaya. Alınana dek
## dünyanın parçasıdır (WorldObject PROP); alınan, bir süre sonra yeniden belirir.

class Spot:
	var def: ItemDef
	var position := Vector3.ZERO
	var object_id := 0
	var regrow_at := 0


## Alınan silah bu uzaklığa götürülünce değil, süre dolunca yenilenir; yerinde duran yenisini beklemez.
const EVERY_TICKS := 60

var spots: Array[Spot] = []

var _regrow_ticks := 0


func _init(balance: Node, layout: RegionLayout) -> void:
	_regrow_ticks = CombatRules.to_ticks(balance.num("scatter.regrow_s"))
	var every := int(balance.num("scatter.every"))
	var away: float = balance.num("scatter.distance")
	var catalog := ItemCatalog.shared(balance)
	for i in layout.sites.size():
		var site := layout.sites[i]
		if i % every != 0 or not balance.has_value("scatter.near." + site.kind) or layout.arena.is_in_room(site.position):
			continue
		var spot := Spot.new()
		spot.def = catalog.by_key(balance.text("scatter.near." + site.kind))
		# Kaynağın elle uzanılan alanının dışında: E önce kaynağı toplar.
		var at := layout.arena.push_out(site.position + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * away, 0.3, 1.0)
		at.y = layout.arena.ground_height(at + Vector3.UP * 3.0)
		spot.position = at
		spots.append(spot)


func step(objects: WorldObjects, tick: int) -> void:
	if tick % EVERY_TICKS != 1:
		return
	for spot in spots:
		if spot.object_id != 0:
			if not objects.all.has(spot.object_id):
				spot.object_id = 0
				spot.regrow_at = tick + _regrow_ticks
		elif spot.regrow_at <= tick:
			spot.object_id = objects.stand(Item.create(spot.def), spot.position).id
