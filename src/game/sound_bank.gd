class_name SoundBank
extends RefCounted
## Oyunun sesleri. Sık duyulanların birkaç kaydı vardır; her çalışta biri seçilir, kulak tekrarı yakalamaz.
## Dosyaları assets/audio/source/claude_sounds.py üretir.

const SOUNDS: Dictionary[StringName, Array] = {
	&"block": [
		preload("res://assets/audio/sfx_block_1.wav"),
		preload("res://assets/audio/sfx_block_2.wav"),
		preload("res://assets/audio/sfx_block_3.wav"),
	],
	&"cast": [preload("res://assets/audio/sfx_cast.wav")],
	&"charge": [preload("res://assets/audio/sfx_charge.wav")],
	&"critical": [preload("res://assets/audio/sfx_critical.wav")],
	&"crumble": [preload("res://assets/audio/sfx_crumble.wav")],
	&"denied": [preload("res://assets/audio/sfx_denied.wav")],
	&"dodge": [preload("res://assets/audio/sfx_dodge_1.wav"), preload("res://assets/audio/sfx_dodge_2.wav")],
	&"down": [preload("res://assets/audio/sfx_down.wav")],
	&"drink": [preload("res://assets/audio/sfx_drink.wav")],
	&"fish_bite": [preload("res://assets/audio/sfx_fish_bite_1.wav"), preload("res://assets/audio/sfx_fish_bite_2.wav")],
	&"fish_pull": [preload("res://assets/audio/sfx_fish_pull.wav")],
	&"growl": [
		preload("res://assets/audio/sfx_growl_1.wav"),
		preload("res://assets/audio/sfx_growl_2.wav"),
		preload("res://assets/audio/sfx_growl_3.wav"),
	],
	&"heal": [preload("res://assets/audio/sfx_heal.wav")],
	&"hit": [
		preload("res://assets/audio/sfx_hit_1.wav"),
		preload("res://assets/audio/sfx_hit_2.wav"),
		preload("res://assets/audio/sfx_hit_3.wav"),
	],
	&"hit_heavy": [preload("res://assets/audio/sfx_hit_heavy_1.wav"), preload("res://assets/audio/sfx_hit_heavy_2.wav")],
	&"hit_wood": [preload("res://assets/audio/sfx_hit_wood_1.wav"), preload("res://assets/audio/sfx_hit_wood_2.wav")],
	&"howl": [preload("res://assets/audio/sfx_howl.wav")],
	&"loot": [preload("res://assets/audio/sfx_loot_1.wav"), preload("res://assets/audio/sfx_loot_2.wav")],
	&"parry": [preload("res://assets/audio/sfx_parry_1.wav"), preload("res://assets/audio/sfx_parry_2.wav")],
	&"ram": [preload("res://assets/audio/sfx_ram.wav")],
	&"rod_cast": [preload("res://assets/audio/sfx_rod_cast.wav")],
	&"rod_reel": [preload("res://assets/audio/sfx_rod_reel.wav")],
	&"shot": [preload("res://assets/audio/sfx_shot_1.wav"), preload("res://assets/audio/sfx_shot_2.wav")],
	&"skin": [
		preload("res://assets/audio/sfx_skin_1.wav"),
		preload("res://assets/audio/sfx_skin_2.wav"),
		preload("res://assets/audio/sfx_skin_3.wav"),
	],
	&"stagger": [preload("res://assets/audio/sfx_stagger.wav")],
	&"step": [
		preload("res://assets/audio/sfx_step_1.wav"),
		preload("res://assets/audio/sfx_step_2.wav"),
		preload("res://assets/audio/sfx_step_3.wav"),
		preload("res://assets/audio/sfx_step_4.wav"),
	],
	&"swing": [
		preload("res://assets/audio/sfx_swing_1.wav"),
		preload("res://assets/audio/sfx_swing_2.wav"),
		preload("res://assets/audio/sfx_swing_3.wav"),
	],
	&"swing_heavy": [preload("res://assets/audio/sfx_swing_heavy_1.wav"), preload("res://assets/audio/sfx_swing_heavy_2.wav")],
	&"voice_deep": [preload("res://assets/audio/sfx_voice_deep_1.wav"), preload("res://assets/audio/sfx_voice_deep_2.wav")],
	&"voice_full": [preload("res://assets/audio/sfx_voice_full_1.wav"), preload("res://assets/audio/sfx_voice_full_2.wav")],
	&"voice_hoarse": [preload("res://assets/audio/sfx_voice_hoarse_1.wav"), preload("res://assets/audio/sfx_voice_hoarse_2.wav")],
	&"voice_thin": [preload("res://assets/audio/sfx_voice_thin_1.wav"), preload("res://assets/audio/sfx_voice_thin_2.wav")],
	&"wall": [preload("res://assets/audio/sfx_wall_1.wav"), preload("res://assets/audio/sfx_wall_2.wav")],
}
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


static func pick(sound: StringName) -> AudioStreamWAV:
	return SOUNDS[sound].pick_random()


static func voice(index: int) -> AudioStreamWAV:
	return pick(VOICES[mini(index, VOICES.size() - 1)])


## Yerinde sürekli çalan ses. Yan yana iki kaynak aynı anda başlamasın diye döngünün ortasından girer.
static func add_loop(parent: Node3D, stream: AudioStreamWAV, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = AMBIENCE
	player.unit_size = reach * 0.25
	player.max_distance = reach
	player.ready.connect(func() -> void: player.play(randf() * stream.get_length()))
	parent.add_child(player)
	return player
