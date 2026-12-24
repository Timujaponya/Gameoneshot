class_name Face
extends RefCounted
## Yaratımda seçilen yüz, saç ve sakal (B8 Karakter yaratımı). Modellerin sıfırı başın ortasıdır; yüzün önü -Z.
## Yer ve ölçü chr_wanderer.glb başlığına göredir.

const Trait := CharacterSheet.Trait
const CENTER := Vector3(0, 1.67, -0.015)
const HEADS: Array[PackedScene] = [
	preload("res://assets/models/chr_head_square.glb"), preload("res://assets/models/chr_head_round.glb"),
	preload("res://assets/models/chr_head_long.glb"), preload("res://assets/models/chr_head_gaunt.glb"),
]
## Saçın ve sakalın oturması için hazır yüzün kafa eni, boyu ve çene eni.
const SHAPES: Array[Vector3] = [Vector3(1.0, 1.0, 1.0), Vector3(1.075, 0.95, 1.06), Vector3(0.94, 1.08, 0.86), Vector3(0.96, 1.03, 0.85)]
const HAIR: Array[PackedScene] = [
	preload("res://assets/models/chr_hair_short.glb"), preload("res://assets/models/chr_hair_shaved.glb"), preload("res://assets/models/chr_hair_long.glb"),
	preload("res://assets/models/chr_hair_bun.glb"), preload("res://assets/models/chr_hair_crest.glb"), preload("res://assets/models/chr_hair_braid.glb"),
]
## İlki sakalsız.
const BEARDS: Array[PackedScene] = [
	null, preload("res://assets/models/chr_beard_stubble.glb"), preload("res://assets/models/chr_beard_short.glb"),
	preload("res://assets/models/chr_beard_long.glb"), preload("res://assets/models/chr_beard_moustache.glb"), preload("res://assets/models/chr_beard_goatee.glb"),
]
## Vücut tipinin eni ve derinliği. Yalnızca görünüştür; isabet kutusu aynıdır.
const BODIES: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(1.13, 1.16), Vector2(0.9, 0.9)]


## Boyanmamış yüz; rengi tint() verir.
static func build(look: PackedByteArray) -> Node3D:
	var root := Node3D.new()
	root.position = CENTER
	var kind := mini(look[Trait.FACE], SHAPES.size() - 1)
	var shape := SHAPES[kind]
	var jaw := 1.0 + 0.1 * (look[Trait.JAW] - CharacterSheet.MIDDLE)
	var head := _add(root, HEADS[kind])
	(head.find_child("Jaw") as Node3D).scale.x = jaw
	(head.find_child("Nose") as Node3D).scale = Vector3.ONE * (1.0 + 0.2 * (look[Trait.NOSE] - CharacterSheet.MIDDLE))
	for side: String in ["L", "R"]:
		(head.find_child("Brow_" + side) as Node3D).position.y = 0.004 * (CharacterSheet.MIDDLE - look[Trait.BROW])
	_add(root, HAIR[mini(look[Trait.HAIR], HAIR.size() - 1)]).scale = Vector3(shape.x, shape.y, 1.0)
	var beard := mini(look[Trait.BEARD], BEARDS.size() - 1)
	if beard > 0:
		_add(root, BEARDS[beard]).scale = Vector3(shape.z * jaw, shape.y, 1.0)
	return root


## Malzemenin adına göre rengi; adı bilinmeyen kendi rengini korur.
static func tint(material: StandardMaterial3D, look: PackedByteArray, balance: Node) -> Color:
	var skin := CharacterSheet.color_of(balance, look, Trait.SKIN)
	var hair := CharacterSheet.color_of(balance, look, Trait.HAIR_COLOR)
	match material.resource_name.trim_prefix("mat_"):
		"skin":
			return skin
		"skin_dark":
			return skin.darkened(0.12)
		"skin_light":
			return skin.lightened(0.03)
		"lip":
			return skin.lerp(Color(0.35, 0.12, 0.1), 0.55)
		"iris":
			return CharacterSheet.color_of(balance, look, Trait.EYES)
		"hair":
			return hair
		"hair_dark":
			return hair.darkened(0.2)
	return material.albedo_color


static func _add(root: Node3D, scene: PackedScene) -> Node3D:
	var part: Node3D = scene.instantiate()
	root.add_child(part)
	return part
