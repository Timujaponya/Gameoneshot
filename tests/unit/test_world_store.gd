extends TestCase
## Dünya veritabanı: satır satır yazma, yarım kalan işlem, bozulma, yeniden yazma, eski JSON kaydı (TECH.md Kalıcı veri).

const PATH := "user://test/depo.kayit"
const OLD := "user://test/depo.json"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	for path: String in [PATH, OLD]:
		for ending: String in ["", ".yeni", ".yedek", ".bozuk"]:
			if FileAccess.file_exists(path + ending):
				DirAccess.remove_absolute(path + ending)


func _world(money: int, name: String = "ada") -> Dictionary:
	return {"map": "world", "day": 0.1 + 0.2, "objects": [[1, 2.5], []], "empty": {}, "players": {name: {"money": money, "text": "Çınar\n\"x\""}, "sabit": {"at": [0.1, -7.25]}}}


## JSON'dan geçmiş hâli: bütün sayılar kesirli okunur.
func _as_read(world: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(world, "", false, true))


func _size(path: String = PATH) -> int:
	return FileAccess.get_file_as_bytes(path).size()


func _open(expected: WorldStore.Load = WorldStore.Load.OK) -> WorldStore:
	var store := WorldStore.new(PATH)
	check_eq(store.read(), expected, "okuma")
	return store


func _put(bytes: PackedByteArray) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_buffer(bytes)


func test_world_returns_exactly() -> void:
	check_eq(WorldStore.new(PATH).read(), WorldStore.Load.NEW, "boş")
	check(WorldStore.new(PATH).write(_world(5)), "yazma")
	check_eq(_open().data, _as_read(_world(5)), "içerik")


func test_only_changes_are_appended() -> void:
	var store := WorldStore.new(PATH)
	var world := _world(5)
	for i in 400:
		world.players["oyuncu%d" % i] = {"money": i * 7919 % 1000, "bag": range(i % 9)}
	store.write(world)
	var whole := _size()
	store.write(world)
	check_eq(_size(), whole, "değişmeyen dünya yazıldı")
	world.players.ada.money = 6
	store.write(world)
	check(_size() > whole and _size() - whole < 400, "tek satır için %d bayt" % (_size() - whole))
	# Yeniden açan sunucu da değişmeyeni yazmaz; silinen satır geri gelmez.
	var again := _open()
	check_eq(again.data, _as_read(world), "içerik")
	var before := _size()
	again.write(world)
	check_eq(_size(), before, "açılınca hepsi yazıldı")
	world.players.erase("sabit")
	world.erase("day")
	again.write(world)
	check_eq(_open().data, _as_read(world), "silinenler")


func test_torn_last_write_falls_back_to_the_one_before() -> void:
	var store := WorldStore.new(PATH)
	store.write(_world(10))
	var good := _size()
	store.write(_world(20))
	var bytes := FileAccess.get_file_as_bytes(PATH)
	for size in range(good, bytes.size()):
		_put(bytes.slice(0, size))
		var read := WorldStore.new(PATH)
		if read.read() != WorldStore.Load.OK or int(read.data.players.ada.money) != 10:
			check(false, "%d. baytta kesilen yazma: %d" % [size, read.state])
			return
	# Yeri ayrılmış, içi yazılmamış son.
	var hollow := bytes.slice(0, good)
	hollow.resize(bytes.size() + 100)
	_put(hollow)
	var store_again := _open()
	check_eq(int(store_again.data.players.ada.money), 10, "boş kuyruk")
	check(store_again.write(_world(30)), "kuyruğun üstüne yazma")
	check_eq(int(_open().data.players.ada.money), 30, "sonraki kayıt")


func test_damage_in_the_middle_is_not_hidden() -> void:
	var store := WorldStore.new(PATH)
	store.write(_world(10))
	var first := _size()
	store.write(_world(20))
	store.write(_world(30))
	var bytes := FileAccess.get_file_as_bytes(PATH)
	for at: int in [first + 2, first + 20, first + WorldStore.HEADER + WorldStore.DIGEST + 3]:
		var broken := bytes.duplicate()
		broken[at] ^= 0x40
		_put(broken)
		_open(WorldStore.Load.DAMAGED)
	# Sahibi isterse sağlam kısım açılır, bozuk dosya durur.
	var read := _open(WorldStore.Load.DAMAGED)
	check(read.accept_damage(), "onarma")
	check_eq(int(read.data.players.ada.money), 10, "sağlam kısım")
	check(read.write(read.data), "yazma")
	check_eq([_open().data, FileAccess.file_exists(PATH + ".bozuk")], [read.data, true], "onarılan kayıt")
	# Aradan çıkarılan işlem de fark edilir: özetler zincirlidir.
	store = WorldStore.new(PATH)
	store.read()
	store.write(_world(40))
	var second := _size()
	store.write(_world(50))
	store.write(_world(60))
	bytes = FileAccess.get_file_as_bytes(PATH)
	var third := second + WorldStore.HEADER + WorldStore.DIGEST + bytes.decode_u32(second)
	_put(bytes.slice(0, second) + bytes.slice(third))
	_open(WorldStore.Load.DAMAGED)


func test_newer_version_is_refused() -> void:
	WorldStore.new(PATH).write(_world(1))
	var bytes := FileAccess.get_file_as_bytes(PATH)
	check(bytes.size() > 0, "yazılmadı")
	FileAccess.open(OLD, FileAccess.WRITE).store_string('{"version": 99, "world": {}}')
	DirAccess.remove_absolute(PATH)
	_open(WorldStore.Load.TOO_NEW)


func test_file_is_rewritten_when_it_swells() -> void:
	var store := WorldStore.new(PATH)
	var dice := RandomNumberGenerator.new()
	var world := _world(0)
	var largest := 0
	var is_shrunk := false
	for i in 40:
		# Sıkışmayan içerik.
		var noise := PackedByteArray()
		for k in 3000:
			noise.append(dice.randi() % 256)
		world.players.ada.noise = Marshalls.raw_to_base64(noise).repeat(1) + str(i)
		world.players["b%d" % (i % 3)] = {"noise": Marshalls.raw_to_base64(noise.slice(0, 1500)) + "z", "i": i}
		var before := _size() if i > 0 else 0
		store._end = store._end if i < 20 else maxi(store._end, WorldStore.REWRITE_FROM * int(i == 20))
		check(store.write(world), "%d. yazma" % i)
		is_shrunk = is_shrunk or _size() < before
		largest = maxi(largest, _size())
	check(is_shrunk, "dosya yenilenmedi")
	check(FileAccess.file_exists(PATH + ".yedek"), "eskisi saklanmadı")
	check_eq(_open().data, _as_read(world), "içerik")
	# İki ad değişikliği arasında kesilme: ana dosya yok, yan dosya tam.
	DirAccess.rename_absolute(PATH, PATH + ".yeni")
	var read := _open()
	check_eq(read.data, _as_read(world), "yan dosyadan dönüş")
	check(read.write(world), "yazma")
	check_eq(_open().data, _as_read(world), "yeniden kurulan")


func test_old_json_save_is_taken_in_and_left_alone() -> void:
	var text := JSON.stringify({"version": 23, "world": _world(77)}, "", false, true)
	FileAccess.open(OLD, FileAccess.WRITE).store_string(text)
	var store := _open()
	check_eq(store.data, _as_read(_world(77)), "eski kayıt")
	check(store.write(_world(78)), "yazma")
	check_eq(int(_open().data.players.ada.money), 78, "yeni kayıt öncelikli")
	check_eq(FileAccess.get_file_as_string(OLD), text, "eski dosyaya dokunuldu")


func test_another_writer_is_noticed() -> void:
	var one := WorldStore.new(PATH)
	one.write(_world(1))
	var two := _open()
	two.write(_world(2))
	check(not one.write(_world(3)), "iki sunucu aynı dosyaya yazdı")
	check_eq(int(_open().data.players.ada.money), 2, "kayıt bozuldu")


func test_background_write_keeps_the_moment_it_was_asked() -> void:
	var store := WorldStore.new(PATH)
	var world := _world(1)
	store.begin(world)
	world.players.ada.money = 99
	check(store.finish(), "yazma")
	check_eq(int(_open().data.players.ada.money), 1, "sonradan değişen yazıldı")
