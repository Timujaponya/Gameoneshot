class_name Throttle
extends RefCounted
## Yanlış parola denemelerini yavaşlatır: birkaç yanlıştan sonra bekleme her seferinde ikiye katlanır.
## Anahtar bir ad ya da bir ağ adresidir.

## Bu kadar sessizlikten sonra eski yanlışlar unutulur, saniye.
const FORGET_S := 900.0
const MAX_KEYS := 4096

class Trouble:
	var failures := 0
	var last := 0.0


var free_tries := 0
var longest_wait_s := 0.0
var _known: Dictionary[String, Trouble] = {}


func _init(balance: Node) -> void:
	free_tries = int(balance.num("net.password_tries"))
	longest_wait_s = balance.num("net.password_longest_wait_s")


## Yeniden denemeye kalan saniye; 0 ise denenebilir.
func wait_s(key: String, now: float) -> float:
	var trouble: Trouble = _known.get(key)
	if trouble == null or trouble.failures < free_tries:
		return 0.0
	return maxf(0.0, trouble.last + minf(pow(2.0, trouble.failures - free_tries + 1), longest_wait_s) - now)


func fail(key: String, now: float) -> void:
	if key.is_empty():
		return
	if _known.size() >= MAX_KEYS:
		_forget(now)
	var trouble: Trouble = _known.get(key)
	if trouble == null or now - trouble.last > FORGET_S:
		trouble = Trouble.new()
		_known[key] = trouble
	trouble.failures += 1
	trouble.last = now


func succeed(key: String) -> void:
	_known.erase(key)


## Yer kalmazsa en eskiler de silinir; adres değiştirerek bellek doldurulamaz.
func _forget(now: float) -> void:
	for key: String in _known.keys():
		if now - _known[key].last > FORGET_S:
			_known.erase(key)
	for key: String in _known.keys().slice(0, maxi(0, _known.size() - MAX_KEYS / 2)):
		_known.erase(key)
