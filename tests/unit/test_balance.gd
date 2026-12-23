extends TestCase
## Denge dosyasının yüklenmesi ve GDD'deki sayısal kararlarla tutarlılığı.

const ZONES: Array[String] = ["green", "yellow", "red", "black"]

var balance: Node


func before_each() -> void:
	balance = tree.root.get_node("Balance")


func test_dodge_values_match_gdd() -> void:
	check_near(balance.num("dodge.iframe_s"), 0.25, "dokunulmazlık")
	check_near(balance.num("dodge.iframe_s") + balance.num("dodge.recovery_s"), 0.55, "toplam süre")


func test_friendly_fire_never_drops_with_risk() -> void:
	var previous := 0.0
	for zone in ZONES:
		var current: float = balance.num("friendly_fire.%s" % zone)
		check(current >= previous and current <= 1.0, "%s dost ateşi sırası bozuk" % zone)
		previous = current


func test_every_zone_has_equipment_loss() -> void:
	var previous := Vector2.ZERO
	for zone in ZONES:
		var loss: Vector2 = balance.num_range("equipment_loss.%s" % zone)
		check(loss.x > 0.0, "%s kayıpsız olamaz (Bölüm 9)" % zone)
		check(loss.x <= loss.y and loss.x >= previous.y, "%s kayıp aralığı bozuk" % zone)
		previous = loss
	check_eq(previous, Vector2.ONE, "siyah bölge kaybı")


func test_missing_value_is_reported_as_absent() -> void:
	check(not balance.has_value("dodge.yok"), "olmayan değer var görünüyor")
	check(not balance.has_value("yok.yok"), "olmayan bölüm var görünüyor")
