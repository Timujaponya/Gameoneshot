class_name SoundBank
extends RefCounted
## Oyunun sesleri. Sık duyulanların birkaç kaydı vardır; her çalışta biri seçilir, kulak tekrarı yakalamaz.
## Kayıtlar klasörden bulunur: sfx_<ad>.wav ya da .ogg, birden çoksa sfx_<ad>_1, _2 … Yeni kayıt eklemek kod istemez.
## Şimdikileri assets/audio/source/claude_sounds.py üretir.

const FOLDER := "res://assets/audio"
static var SOUNDS: Dictionary[StringName, Array] = _find()
## Kesintisiz döngüler; döngü ayarı .import dosyasındadır.
const WIND := preload("res://assets/audio/sfx_wind.wav")
const RAIN := preload("res://assets/audio/sfx_rain.wav")
const FIRE := preload("res://assets/audio/sfx_fire.wav")
const WHEEL := preload("res://assets/audio/sfx_wheel.wav")
## Ses yolları (default_bus_layout.tres); her birinin düzeyi ayarlardadır.
const EFFECTS := &"Effects"
const VOICE := &"Voices"
const AMBIENCE := &"Ambience"
## Ses setleri, traits.voice sırasıyla: tok, derin, kısık, ince (B8).
const VOICES: Array[StringName] = [&"voice_full", &"voice_deep", &"voice_hoarse", &"voice_thin"]


static func _find() -> Dictionary[StringName, Array]:
	var found: Dictionary[StringName, Array] = {}
	var files := ResourceLoader.list_directory(FOLDER)
	files.sort()
	for file in files:
		if not file.begins_with("sfx_") or file.get_extension() not in ["wav", "ogg"]:
			continue
		var name := file.get_basename().trim_prefix("sfx_")
		if name.get_slice("_", name.get_slice_count("_") - 1).is_valid_int():
			name = name.left(name.rfind("_"))
		found.get_or_add(StringName(name), []).append(load(FOLDER.path_join(file)))
	return found


static func pick(sound: StringName) -> AudioStream:
	return SOUNDS[sound].pick_random()


static func voice(index: int) -> AudioStream:
	return pick(VOICES[mini(index, VOICES.size() - 1)])


## Yerinde sürekli çalan ses. Yan yana iki kaynak aynı anda başlamasın diye döngünün ortasından girer.
static func add_loop(parent: Node3D, stream: AudioStream, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = AMBIENCE
	player.unit_size = reach * 0.25
	player.max_distance = reach
	player.ready.connect(func() -> void: player.play(randf() * stream.get_length()))
	parent.add_child(player)
	return player
