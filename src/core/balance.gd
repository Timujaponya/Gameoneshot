extends Node
## data/balance/ altındaki JSON dosyalarından denge değerlerini okur.
##
## Her dosyanın üst düzey anahtarları bir bölümdür; aynı bölüm iki dosyada bulunamaz.
## Değerlere noktalı yolla erişilir: Balance.num("dodge.iframe_s").
## Eksik ya da yanlış türde bir değer sessizce geçilmez, hata olarak yazılır.

const BALANCE_DIR := "res://data/balance"

var _values: Dictionary = {}


func _init() -> void:
	reload()


func reload() -> void:
	_values.clear()
	for file_name: String in ResourceLoader.list_directory(BALANCE_DIR):
		if file_name.get_extension() == "json":
			_load_file(BALANCE_DIR.path_join(file_name))
	if _values.is_empty():
		push_error("Denge değerleri bulunamadı: %s" % BALANCE_DIR)


func has_value(path: String) -> bool:
	return _find(path) != null


func num(path: String) -> float:
	var value: Variant = _find(path)
	if value is float or value is int:
		return value
	push_error("Denge değeri sayı değil veya yok: %s" % path)
	return 0.0


## [en az, en çok] biçimindeki değeri Vector2(en az, en çok) olarak döndürür.
func num_range(path: String) -> Vector2:
	var value: Variant = _find(path)
	if value is Array and value.size() == 2:
		return Vector2(value[0], value[1])
	push_error("Denge değeri aralık değil veya yok: %s" % path)
	return Vector2.ZERO


func _find(path: String) -> Variant:
	var current: Variant = _values
	for key: String in path.split("."):
		if not (current is Dictionary and current.has(key)):
			return null
		current = current[key]
	return current


func _load_file(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Denge dosyası okunamadı: %s" % path)
		return
	for section: String in parsed:
		if _values.has(section):
			push_error("Denge bölümü iki dosyada tanımlı: %s (%s)" % [section, path])
			continue
		_values[section] = parsed[section]
