class_name Mendable
extends RefCounted
## Dünyada duran, aşınan ve onarılan şey: yapı parçası ya da kuşatma aracı (4.1-3, 9.55–9.57).

## 0 kırık, 1 sağlam; tavan onarımla düşer ve geri gelmez.
var durability := 1.0
var ceiling := 1.0
var patches := 0


## Gözle görülen hâli (9.55): 0 sağlam, 1 çatlak, 2 çökmek üzere.
func band() -> int:
	return 0 if durability > 0.66 else (1 if durability > 0.33 else 2)


func can_mend(is_patch: bool, balance: Node) -> bool:
	return ceiling - _loss(is_patch, balance) >= balance.num("condition.ceiling_min") and durability < after_mend(is_patch, balance) - 0.02


## Güvendeyken tavana kadar yeniler, tavanı az düşürür; savaşta azalan verimli yama tavanı çok düşürür (9.56, 9.57).
func mend(is_patch: bool, balance: Node) -> void:
	var goal := after_mend(is_patch, balance)
	ceiling -= _loss(is_patch, balance)
	durability = goal
	if is_patch:
		patches += 1


func after_mend(is_patch: bool, balance: Node) -> float:
	var top := ceiling - _loss(is_patch, balance)
	return minf(top, durability + balance.num("condition.patch_gain") * pow(balance.num("condition.patch_decay"), patches)) if is_patch else top


func _loss(is_patch: bool, balance: Node) -> float:
	if is_patch:
		return balance.num("condition.patch_ceiling_loss") * (1.0 + balance.num("condition.patch_growth") * patches)
	return balance.num("condition.ceiling_loss")
