extends SceneTree
## Test çalıştırıcısı.
##   godot --headless --path . -s res://tests/run_tests.gd [-- süzgeç]
## Süzgeç verilirse yalnızca "dosya::test" adı süzgeci içeren testler çalışır.
## Bir test başarısızsa ya da hiç test bulunamazsa çıkış kodu 1'dir.

const UNIT_DIR := "res://tests/unit"

var _catcher := ErrorCatcher.new()
var _passed := 0
var _failed := 0


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _run() -> void:
	# Autoload'lar ağaca eklensin.
	await process_frame
	var args := OS.get_cmdline_user_args()
	var filter: String = args[0] if not args.is_empty() else ""
	_report("başlangıç", _catcher.take_errors(), false)
	for file_name: String in DirAccess.get_files_at(UNIT_DIR):
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			await _run_file(file_name, filter)
	print("%d geçti, %d başarısız" % [_passed, _failed])
	OS.remove_logger(_catcher)
	quit(0 if _failed == 0 and _passed > 0 else 1)


func _run_file(file_name: String, filter: String) -> void:
	var script: GDScript = load(UNIT_DIR.path_join(file_name))
	if script == null or not script.can_instantiate():
		_report(file_name, ["betik yüklenemedi"] + Array(_catcher.take_errors()), true)
		return
	for method: Dictionary in script.get_script_method_list():
		var test_name := "%s::%s" % [file_name.get_basename(), method.name]
		if not method.name.begins_with("test_") or (filter and not test_name.contains(filter)):
			continue
		var test: TestCase = script.new()
		test.tree = self
		await test.before_each()
		await test.call(method.name)
		var problems := test.failures + _catcher.take_errors()
		if test.assertions == 0:
			problems.append("hiç denetim yapmadı")
		_report(test_name, problems, true)


func _report(test_name: String, problems: PackedStringArray, count_pass: bool) -> void:
	if problems.is_empty():
		if count_pass:
			_passed += 1
			print("  GEÇTİ  ", test_name)
		return
	_failed += 1
	print("  KALDI  ", test_name)
	for problem: String in problems:
		print("         - ", problem)
