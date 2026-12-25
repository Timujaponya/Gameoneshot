extends LookLab
## Referans sayfasının oyun içi kareleri: oyunun dünyası, ışığı ve yüzeyiyle. game_close yakından, game_play oyunun
## izometrik açısından, oyuncu karşısında. tools/ref_sheets.sh çağırır; tek başına: ... res://tools/ref_sheets/ingame.tscn -- --only=warden

## assets.json "place" -> [yer, bakış (derece), saat sırası, mevsim]. Eski, küçük haritadadır: 2 sn'de kurulur.
const PLACES: Dictionary[String, Array] = {
	"forest": [Vector3(99.0, 0, 183.0), -25.0, 1, Climate.Season.SPRING],
	"steppe": [Vector3(200, 0, 190), 30.0, 1, Climate.Season.SUMMER],
	"mountain": [Vector3(-150, 0, -72), 20.0, 1, Climate.Season.WINTER],
	"volcano": [Vector3(150, 0, -78), 10.0, 1, Climate.Season.SUMMER],
}
const QUALITY := 2
## Boş kalması istenen yarıçap, m.
const CLEAR := 15.0


func _ready() -> void:
	super()
	_shoot_all.call_deferred()


func _shoot_all() -> void:
	_is_posing = true
	set_process_unhandled_input(false)
	Engine.max_fps = 0
	$Facing.scale = Vector3.ZERO
	_hud.visible = false
	_choose(QUALITY)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var wanted := RefList.wanted()
	# Yer değişince dünya yeniden kurulur; aynı yerdekiler art arda çekilir.
	wanted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("place", "forest") < b.get("place", "forest"))
	for asset in wanted:
		if not asset.has("object"):
			await _shoot(asset)
		elif asset.rig == "weapon":
			await _shoot_weapon(asset)
		else:
			await _shoot_object(asset)
	get_tree().quit()


func _shoot(asset: Dictionary) -> void:
	var place: Array = PLACES[asset.get("place", "forest")]
	var def := RefList.def_of(asset)
	var view := RefList.view_of(asset, def, self)
	var big := view.scale.x
	_pose(["", _clearing(place[0]), place[1], CameraRig.Mode.ISOMETRIC, place[2], Climate.Kind.CLEAR, place[3]])
	for i in CROWD.size():
		_views[PLAYER + 1 + i].visible = false
	await _settle()
	var me := world.fighters[PLAYER]
	# Güneş modelin yüzüne yandan vursun.
	var light: Vector3 = -$Sun.global_basis.z
	var yaw := atan2(-light.x, -light.z) + deg_to_rad(35.0)
	var at := me.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * (1.6 + 0.9 * big)
	at.y = _layout.arena.base_height(at.x, at.z)
	_put(PLAYER, me.position, yaw)
	RefList.stand(view, def, rules, at, yaw + PI)
	LookPaint.touch_up(view)
	var size := _size_of(asset)
	var tall := maxf(size.y, size.x * 0.62)
	# Oyunun izometrik kamerasının eğimi, ikisini dolduracak kadar yakından ve güneşin geldiği yandan.
	_camera.snap_to(me.position, yaw)
	var tilt := _camera._camera.global_basis.get_euler().x
	var way := Basis(Vector3.UP, yaw + 0.75) * Basis(Vector3.RIGHT, tilt)
	_drone.fov = 30.0
	_drone.global_transform = Transform3D(way, me.position.lerp(at, 0.55) + Vector3.UP * size.y * 0.42 + way.z * (5.5 + 2.6 * tall))
	_drone.make_current()
	await _save(asset, "game_play")
	# Oyuncunun yanından, onu kareye almadan.
	var eye := at + Vector3(0.45, 0, 1.0).rotated(Vector3.UP, yaw).normalized() * (tall * 1.6 + size.z * 0.35) + Vector3.UP * size.y * 0.72
	eye.y = maxf(eye.y, _layout.arena.base_height(eye.x, eye.z) + 0.6)
	_drone.fov = 42.0
	_drone.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at + Vector3.UP * size.y * 0.5)
	_views[PLAYER].visible = false
	await _save(asset, "game_close")
	_views[PLAYER].visible = true
	view.queue_free()


## Silah oyuncunun elinde: kuşanılabileni oyunun kendi duruşuyla, ötekiler kılıcın yerinde.
func _shoot_weapon(asset: Dictionary) -> void:
	var place: Array = PLACES[asset.get("place", "forest")]
	var def := FighterDef.load_from(Balance, "player")
	def.weapon = asset.get("held", "longsword")
	def.blade_length = Balance.num("weapons.%s.blade_length" % def.weapon)
	def.shield_radius = 0.4 if def.weapon == "sword_shield" else 0.0
	var view := FighterView.for_name("player", RefList.CLOAK)
	view.solidity = 1.0
	add_child(view)
	view.setup(def)
	if not asset.has("held"):
		for child in view._sword.get_children():
			child.free()
		view._sword.add_child(RefObject.build(asset))
	_pose(["", _clearing(place[0]), place[1], CameraRig.Mode.ISOMETRIC, place[2], Climate.Kind.CLEAR, place[3]])
	for i in CROWD.size():
		_views[PLAYER + 1 + i].visible = false
	await _settle()
	var me := world.fighters[PLAYER]
	var light: Vector3 = -$Sun.global_basis.z
	var yaw := atan2(-light.x, -light.z) + deg_to_rad(35.0)
	var at := me.position
	RefList.stand(view, def, rules, at, yaw + PI)
	LookPaint.touch_up(view)
	# Kalkanın karesinde kılıç onu örtmesin.
	if def.shield_radius > 0.0:
		view._sword.visible = false
	_views[PLAYER].visible = false
	# Silahın eli (sağ) kameraya yakın.
	var facing := Basis(Vector3.UP, yaw + PI)
	_camera.snap_to(me.position, yaw)
	var tilt := _camera._camera.global_basis.get_euler().x
	var way := Basis(Vector3.UP, yaw + float(asset.get("view_yaw", 0.5))) * Basis(Vector3.RIGHT, tilt)
	_drone.fov = 30.0
	_drone.global_transform = Transform3D(way, at + Vector3.UP * 1.0 + way.z * 7.0)
	_drone.make_current()
	await _save(asset, "game_play")
	# Uzun silahın ucu kareden taşmasın.
	var back := float(asset.get("back", maxf(1.0, def.blade_length * 1.15)))
	var eye := at + facing * Vector3(1.5 * back, 1.45, -1.8 * back)
	_drone.fov = 42.0
	_drone.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at + Vector3.UP * 1.05 + facing * Vector3(0.15, 0, -0.35))
	await _save(asset, "game_close")
	_views[PLAYER].visible = true
	view.queue_free()


## Yapı açık yerde, yanında oyuncu.
func _shoot_object(asset: Dictionary) -> void:
	var place: Array = PLACES[asset.get("place", "forest")]
	var model := RefObject.build(asset)
	add_child(model)
	_pose(["", _clearing(place[0]), place[1], CameraRig.Mode.ISOMETRIC, place[2], Climate.Kind.CLEAR, place[3]])
	for i in CROWD.size():
		_views[PLAYER + 1 + i].visible = false
	await _settle()
	var me := world.fighters[PLAYER]
	var light: Vector3 = -$Sun.global_basis.z
	var yaw := atan2(-light.x, -light.z) + deg_to_rad(35.0)
	var size := _size_of(asset)
	var long := maxf(size.x, size.z)
	var at := me.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * (2.0 + long * 0.55)
	at.y = _layout.arena.base_height(at.x, at.z)
	# Modelin önü oyuncuya ve kameraya döner.
	# Tek parçanın pivotu kutusunun ortasında olabilir; altı yere oturur. Dizilen yapının sıfırı zemindir.
	var lift := 0.0
	if asset.object.has("glb"):
		lift = -RefObject.box_of(RefObject.meshes(model)).position.y
	model.position = at + Vector3.UP * lift
	model.rotation.y = yaw + deg_to_rad(float(asset.get("front", 0)) - 25.0)
	LookPaint.dress(model)
	_put(PLAYER, me.position, yaw)
	var tall := maxf(size.y, long * 0.7)
	_camera.snap_to(me.position, yaw)
	var tilt := _camera._camera.global_basis.get_euler().x
	var way := Basis(Vector3.UP, yaw + 0.55) * Basis(Vector3.RIGHT, tilt)
	_drone.fov = 35.0
	_drone.global_transform = Transform3D(way, me.position.lerp(at, 0.7) + Vector3.UP * size.y * 0.35 + way.z * (7.0 + 1.9 * tall))
	_drone.make_current()
	await _save(asset, "game_play")
	var eye := at + Vector3(0.45, 0, 1.0).rotated(Vector3.UP, yaw).normalized() * (tall * 1.25 + long * 0.45 + 1.5) + Vector3.UP * maxf(1.7, size.y * 0.55)
	eye.y = maxf(eye.y, _layout.arena.base_height(eye.x, eye.z) + 1.2)
	_drone.fov = 45.0
	_drone.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at + Vector3.UP * size.y * 0.42)
	await _save(asset, "game_close")
	model.queue_free()


## Yerin en yakınındaki boşluk: kaya ve ağaç modeli örtmesin.
func _clearing(near: Vector3) -> Vector3:
	for step in 400:
		var at := near + Vector3(0.0, 0.0, 1.2 * sqrt(step)).rotated(Vector3.UP, step * 2.4)
		if _layout.arena.boxes_in(Rect2(at.x, at.z, 0, 0).grow(CLEAR)).is_empty():
			return at
	return near


## Varılan yer kurulurken çizilmez: yazılım çizicide bir kare saniyeler sürer.
func _settle() -> void:
	get_viewport().disable_3d = true
	for i in 3:
		await get_tree().process_frame
	while not _look.is_ready() or not _region.is_settled:
		await get_tree().process_frame
	get_viewport().disable_3d = false


## Stüdyo karelerinin yazdığı ölçü; yoksa insan boyu.
func _size_of(asset: Dictionary) -> Vector3:
	var path := RefList.folder_of(asset).path_join("measure.json")
	if not FileAccess.file_exists(path):
		return Vector3(1.0, 1.9, 0.6)
	var found: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Vector3(found.width, found.height, found.depth)


func _save(asset: Dictionary, name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := RefList.folder_of(asset).path_join(name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print(path)
