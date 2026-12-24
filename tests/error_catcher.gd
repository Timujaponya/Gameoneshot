class_name ErrorCatcher
extends Logger
## Motorun yazdığı hataları toplar. GDScript'te çalışma zamanı hatası testi durdurur
## ama istisna fırlatmaz; hatalar yakalanmazsa yarıda kalan test geçmiş görünür.

## Karşı taraf kapanınca ya da el sıkışma tutmayınca motorun yazdığı; durum taşıyıcıya kopma olarak da gelir ve orada sınanır.
const EXPECTED_FILES: Array[String] = ["modules/mbedtls/packet_peer_mbed_dtls.cpp"]

var _mutex := Mutex.new()
var _errors: PackedStringArray = []


func take_errors() -> PackedStringArray:
	_mutex.lock()
	var taken := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return taken


func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING or EXPECTED_FILES.has(file):
		return
	_mutex.lock()
	_errors.append("%s (%s:%d)" % [rationale if rationale else code, file, line])
	_mutex.unlock()
