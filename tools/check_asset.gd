extends Node
## tools/check_asset.sh'nin işi: aday dosyayı yerine geçeceği modelin kaydıyla karşılaştırır ya da kayıtları yazar.


func _ready() -> void:
	var words: PackedStringArray = []
	var is_writing := false
	for argument in OS.get_cmdline_user_args():
		if argument == "--write":
			is_writing = true
		else:
			words.append(argument)
	get_tree().quit(_write(words) if is_writing else _check(words))


func _check(words: PackedStringArray) -> int:
	if words.is_empty():
		print("Kullanım: tools/check_asset.sh yeni.glb chr_wanderer")
		return 2
	var path := words[0]
	var name := words[1] if words.size() > 1 else path.get_file().get_basename()
	var found: PackedStringArray
	if path.get_extension() in ["png", "jpg", "webp"]:
		var image := Image.load_from_file(path)
		found = AssetCheck.texture(ImageTexture.create_from_image(image) if image else null, path.get_file())
	else:
		var spec: Dictionary = AssetCheck.specs().get(name, {})
		if spec.is_empty():
			print("%s yeni bir ad: yalnızca türünün genel sınırlarına bakılır" % name)
		found = AssetCheck.model(LookBook.open_file(path), name, spec)
	if FileAccess.get_file_as_bytes(path).size() > AssetCheck.FILE_MAX:
		found.append("hata: dosya 5 MB'ı geçiyor")
	for line in found:
		print("  ", line)
	var errors := Array(found).filter(func(line: String) -> bool: return line.begins_with("hata")).size()
	print("%s, %s yerine: %s" % [path.get_file(), name, "UYMUYOR, %d hata" % errors if errors else "uyuyor"])
	return 1 if errors else 0


## Adı verilen modellerin kaydını yeniler; ad yoksa kaydı olmayanları ekler, dosyası silinenleri çıkarır.
func _write(names: PackedStringArray) -> int:
	var old := AssetCheck.specs() if FileAccess.file_exists(AssetCheck.SPECS) else {}
	var code := AssetCheck.code()
	var lines: PackedStringArray = []
	for file in DirAccess.get_files_at("res://assets/models"):
		if file.get_extension() != "glb":
			continue
		var name := file.get_basename()
		if name in names or not old.has(name):
			old[name] = AssetCheck.spec_of(LookBook.model(name), name, code)
			print("yazıldı: ", name)
		# JSON'dan okunan sayı kesirlidir; tam sayıya dönmezse dokunulmayan satırlar da değişir.
		old[name].triangles = int(old[name].triangles)
		lines.append('\t\t"%s": %s' % [name, JSON.stringify(old[name], "", false)])
	var note := "Modellerin yerine geçecek dosyadan beklenenler (AssetCheck): kutu, düğüm ve pivot, oyunun boyadığı malzeme, en çok üçgen. Elle yazılmaz: tools/check_asset.sh --write [ad]."
	var out := FileAccess.open(AssetCheck.SPECS, FileAccess.WRITE)
	out.store_string('{\n\t"_kural": "%s",\n\t"models": {\n%s\n\t}\n}\n' % [note, ",\n".join(lines)])
	return 0
