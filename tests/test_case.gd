class_name TestCase
extends RefCounted
## Birim testlerin temel sınıfı. Adı "test_" ile başlayan her yöntem bir testtir.
## Her test yeni bir örnekte çalışır; before_each her testten önce çağrılır.

## Testin eriştiği sahne ağacı (düğüm gerektiren testler için).
var tree: SceneTree
var failures: PackedStringArray = []
var assertions: int = 0


func before_each() -> void:
	pass


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, what: String = "değer") -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	check(same, "%s: beklenen %s, gelen %s" % [what, var_to_str(expected), var_to_str(actual)])


func check_near(actual: float, expected: float, what: String = "değer", tolerance: float = 0.0001) -> void:
	check(absf(actual - expected) <= tolerance, "%s: beklenen %f, gelen %f" % [what, expected, actual])
