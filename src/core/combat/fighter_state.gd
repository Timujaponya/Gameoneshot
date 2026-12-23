class_name FighterState
extends RefCounted
## Bir savaşçının değişen bütün durumu. Kural nesnesi veya düğüm tutmaz;
## to_array/apply_array ağ yayını, geri sarma ve uzlaşma içindir.

enum Action { FREE, ATTACK, DODGE, BLOCK, PARRY, STAGGER, DOWN }

const FIELDS: Array[StringName] = [
	&"id", &"position", &"velocity", &"yaw", &"health", &"stamina", &"poise_taken",
	&"action", &"action_tick", &"action_length", &"attack_index", &"hit_ids",
	&"dodge_direction", &"dodge_chain", &"dodge_chain_ticks", &"exhausted", &"sprinting", &"grounded",
	&"pushed_ticks", &"regen_delay", &"combat_ticks", &"poise_decay_delay", &"stagger_grace",
	&"held_buttons", &"buffered_button", &"buffered_ticks",
	&"kind", &"gear", &"blood_ticks", &"wounds", &"fatigue_ticks", &"channel_tick", &"channel_length",
	&"load", &"drinking", &"chill",
]

var id := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var health := 0.0
var stamina := 0.0
## Biriken poise hasarı; savaşçının poise değerine ulaşınca sendeler (9.7).
var poise_taken := 0.0
var action := Action.FREE
## Eylemin kaçıncı adımında olduğu; başladığı adımda 0.
var action_tick := 0
var action_length := 0
var attack_index := -1
## Bu saldırının daha önce vurduğu savaşçılar: bir saldırı aynı hedefe bir kez isabet eder.
var hit_ids: PackedInt32Array = []
var dodge_direction := Vector2.ZERO
var dodge_chain := 0
var dodge_chain_ticks := 0
var exhausted := false
var sprinting := false
var grounded := true
## Darbeyle geri kayarken yürüme girdisi işlemez.
var pushed_ticks := 0
var regen_delay := 0
var combat_ticks := 0
var poise_decay_delay := 0
var stagger_grace := 0
var held_buttons := 0
var buffered_button := 0
var buffered_ticks := 0
## FighterDef.KINDS içindeki yeri ve kuşandığı eşyaların Item.code değerleri: görünüm ve FighterDef bunlardan çıkar.
var kind := 0
var gear: PackedInt32Array = [0, 0, 0, 0, 0]
## Yerdeyken kalan kan; 0 ise ölüdür (B9 Düşme ve yara).
var blood_ticks := 0
## BodyZones.Zone sırasıyla bölgesel yaralar, 0..1.
var wounds: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
## Kalan öz yorgunluğu (11.2).
var fatigue_ticks := 0
## Basılı tutularak yapılan işin (yardım, bitirme) ilerlemesi; iş yoksa channel_length 0'dır.
var channel_tick := 0
var channel_length := 0
## Taşınan ağırlığın taşıma kapasitesine oranı (9.17).
var load := 0.0
## İçilen iksirin yavaşlatma derecesi: 0 içmiyor, 1 küçük, 2 büyük (9.18).
var drinking := 0
## Üşüme, 0..1 (B17 Sıcaklık): stamina ve can yenilenmesini düşürür.
var chill := 0.0


func to_array() -> Array:
	var values: Array = []
	for field in FIELDS:
		values.append(_own(get(field)))
	return values


func apply_array(values: Array) -> void:
	for i in FIELDS.size():
		set(FIELDS[i], _own(values[i]))


func copy() -> FighterState:
	var other := FighterState.new()
	other.apply_array(to_array())
	return other


func start(new_action: Action, length: int) -> void:
	action = new_action
	action_tick = 0
	action_length = length
	attack_index = -1
	hit_ids.clear()


func in_combat() -> bool:
	return combat_ticks > 0


func is_down() -> bool:
	return action == Action.DOWN


## Kanı bitmiş ya da kanamayan bir varlık düşmüş.
func is_dead() -> bool:
	return is_down() and blood_ticks <= 0


func worst_wound() -> float:
	return Array(wounds).max()


func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


func to_world(local: Vector3) -> Vector3:
	return position + local.rotated(Vector3.UP, yaw)


## Noktanın karakterin baktığı yönle yaptığı yatay açı, [0, PI].
func angle_to_point(point: Vector3) -> float:
	var offset := point - position
	offset.y = 0.0
	return 0.0 if offset.is_zero_approx() else forward().angle_to(offset)


## Diziler başvuruyla taşınır; durumun kopyası kendi dizisini tutmalıdır.
static func _own(value: Variant) -> Variant:
	return value.duplicate() if value is PackedInt32Array or value is PackedFloat32Array else value
