class_name MenuScene
extends Node3D
## Giriş ekranının arkasındaki sahne: gece, yıkıntılar arasında ateş başında bekleyen bir gezgin. Yalnızca görüntüdür.

const PROPS: Dictionary[String, Array] = {
	"prop_ruin_pillar": [[Vector3(4.6, 0, -4.2), 0.3], [Vector3(0.9, 0, -6.4), 1.1]],
	"prop_ruin_wall": [[Vector3(6.6, 0, -2.2), 1.9], [Vector3(2.9, 0, -7.6), 0.15]],
	"prop_tree_dead": [[Vector3(-1.6, 0, -8.5), 0.7], [Vector3(7.6, 0, -8.0), 2.2], [Vector3(-6.0, 0, -11.0), 4.0]],
	"prop_soulstone": [[Vector3(-0.6, 0, -4.6), 0.4]],
	"prop_campfire": [[Vector3(2.4, 0, -1.6), 0.0]],
	"prop_bedroll": [[Vector3(4.2, 0, -1.4), 1.2]],
}
const FIRE := Vector3(2.4, 0.35, -1.6)

var _wanderer: FighterView
var _state := FighterState.new()
var _def: FighterDef
var _rules: CombatRules
var _look := RichLook.new()
var _world := WorldEnvironment.new()
var _plain: Environment
var _moon := DirectionalLight3D.new()


func _ready() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.035, 0.045, 0.058)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.36, 0.45, 0.58)
	air.ambient_light_energy = 0.55
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.fog_enabled = true
	air.fog_light_color = Color(0.05, 0.065, 0.085)
	air.fog_density = 0.055
	_plain = air
	add_child(_world)
	add_child(_look)
	_moon.rotation_degrees = Vector3(-38, 152, 0)
	_moon.light_color = Color(0.55, 0.68, 0.9)
	_moon.light_energy = 0.55
	_moon.shadow_enabled = true
	add_child(_moon)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_texture = preload("res://assets/textures/tex_ground_moss_dirt_albedo.png")
	soil.uv1_scale = Vector3(15, 15, 1)
	soil.roughness = 0.95
	ground.material_override = soil
	add_child(ground)
	LookPaint.dress_ground(ground)
	for file in PROPS:
		var model: PackedScene = load("res://assets/models/%s.glb" % file)
		for spot: Array in PROPS[file]:
			var made: Node3D = model.instantiate()
			made.position = spot[0]
			made.rotation.y = spot[1]
			add_child(made)
			LookPaint.dress(made, true)
	add_child(Blaze.over(FIRE, Vector3(0.35, 0.3, 0.35), true))
	_add_wanderer()
	Settings.current.changed.connect(_apply_settings)
	_apply_settings()
	var camera := Camera3D.new()
	camera.fov = 42.0
	add_child(camera)
	camera.look_at_from_position(Vector3(-0.9, 1.7, 4.6), Vector3(0.7, 1.25, -2.4))


## Kalite seçeneği giriş ekranında da görünür.
func _apply_settings() -> void:
	_look.set_quality(Settings.current.quality, _moon)
	_world.environment = _look.air.environment if _look.quality > 0 else _plain
	Settings.current.apply_to_stage(_moon, _world.environment)
	if _look.quality > 0:
		_look.air.light(_moon, 1.0, Climate.Air.new())
	LookPaint.touch_up(_wanderer)


func _add_wanderer() -> void:
	_rules = CombatRules.load_from(Balance)
	_def = FighterDef.load_from(Balance, GameWorld.PLAYER_KIND)
	_state.health = _def.health
	_state.grounded = true
	_state.gear = _def.gear.duplicate()
	_wanderer = FighterView.for_kind(_def.kind, Color(0.42, 0.2, 0.13))
	add_child(_wanderer)
	_wanderer.setup(_def)
	_wanderer.position = Vector3(1.25, 0, -2.3)


func _process(delta: float) -> void:
	_wanderer.show_state(_state.to_array(), _state, _def, _rules, 1.0, delta)
	_wanderer.position = Vector3(1.25, 0, -2.3)
	# Ateşe dönük, yüzü yarı kameraya.
	_wanderer.rotation.y = -2.25
