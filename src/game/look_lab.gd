class_name LookLab
extends CombatStage
## Görünüm denemesi: oyunun dünyası, sunucusuz. Yer, saat, hava, mevsim ve kalite tuşla değişir; "--shots=klasör" ile
## aynı kareleri çekip ekran kartındaki süreyi yazar. "look" özelliğiyle dışa aktarılan paket buradan başlar.
##   --shots=klasör [--only=ad,ad] [--quality=0,3] [--map=atlas]
## --map=atlas yeni haritanın zeminini açar; yerler atlastan gelir, kareler ATLAS_SHOTS'taki yerlerdir.

const PLAYER := 1
## Saat adı ve Climate.day değeri.
const HOURS: Array[Array] = [["Akşam", 0.735], ["Gündüz", 0.5], ["Gece", 0.98]]
const WEATHERS: Array[Climate.Kind] = [Climate.Kind.CLEAR, Climate.Kind.OVERCAST, Climate.Kind.FOG, Climate.Kind.RAIN, Climate.Kind.STORM,
	Climate.Kind.DUST, Climate.Kind.ASH]
## Yerinde duran kişiler: tür ya da "folk_" ile sakinin mesleği, oyuncuya göre yeri (-Z önü), yönü (derece).
const CROWD: Array[Array] = [["guard", Vector3(-2.2, 0, -5.0), 160.0], ["folk_healer", Vector3(2.6, 0, -7.0), -150.0], ["ghoul", Vector3(-7.0, 0, -13.0), 190.0],
	["ghoul", Vector3(0.6, 0, -16.0), 170.0], ["wolf", Vector3(7.0, 0, -11.0), 100.0]]
## Kareler: adı, oyuncunun yeri, bakışı (derece), kamera, saat sırası, hava, mevsim.
const SHOTS: Array[Array] = [
	["kasaba-aksam", Vector3(79.6, 0, 183.6), -35.0, CameraRig.Mode.THIRD_PERSON, 0, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["kasaba-ustten", Vector3(81.2, 0, 179.4), -40.0, CameraRig.Mode.ISOMETRIC, 0, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["orman-gunduz", Vector3(99.0, 0, 183.0), -25.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.SPRING],
	["orman-yagmur", Vector3(-62, 0, 84), 20.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.RAIN, Climate.Season.AUTUMN],
	["bataklik-gunduz", Vector3(-186, 0, 84), 40.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.OVERCAST, Climate.Season.SPRING],
	["bozkir-gunduz", Vector3(200, 0, 190), 30.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["bozkir-toz", Vector3(200, 0, 190), 30.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.DUST, Climate.Season.SUMMER],
	["dag-gunduz", Vector3(-150, 0, -72), 20.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.AUTUMN],
	["dag-tipi", Vector3(-150, 0, -72), 20.0, CameraRig.Mode.THIRD_PERSON, 0, Climate.Kind.STORM, Climate.Season.WINTER],
	["volkanik-gunduz", Vector3(150, 0, -78), 10.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["volkanik-gece", Vector3(66, 0, -76), 10.0, CameraRig.Mode.THIRD_PERSON, 2, Climate.Kind.ASH, Climate.Season.SUMMER],
	["sinir-ustten", Vector3(92, 0, 81), 0.0, CameraRig.Mode.ISOMETRIC, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["golet-gunduz", Vector3(98, 0, 145), 5.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.SPRING],
	["zindan", Vector3.INF, 0.0, CameraRig.Mode.THIRD_PERSON, 0, Climate.Kind.CLEAR, Climate.Season.SPRING],
	["kasaba-gece", Vector3(79.6, 0, 183.6), -35.0, CameraRig.Mode.THIRD_PERSON, 2, Climate.Kind.CLEAR, Climate.Season.SUMMER],
]
## Atlasta çekilen kareler: yerin adı ("#çay": çayın ortası), ona uzaklık (yarıçapın dışına), oradan bakış yönü (derece), saat, hava, mevsim.
const ATLAS_SHOTS: Array[Array] = [
	["Akçapınar", 6.0, 90.0, 1, Climate.Kind.CLEAR, Climate.Season.SPRING],
	["Ulu Göl", 4.0, 200.0, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["#çay", 9.0, 40.0, 1, Climate.Kind.CLEAR, Climate.Season.SPRING],
	["Dörtyol Kulesi", 4.0, 0.0, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["Demirkapı", 6.0, 30.0, 1, Climate.Kind.CLEAR, Climate.Season.AUTUMN],
	["Buzul Doruğu", 0.0, 130.0, 1, Climate.Kind.CLEAR, Climate.Season.AUTUMN],
	["Kızılkum", 6.0, -40.0, 0, Climate.Kind.CLEAR, Climate.Season.SUMMER],
	["Uyuyan Ocak", 2.0, 60.0, 1, Climate.Kind.CLEAR, Climate.Season.SUMMER],
]
const QUALITIES: Array[String] = ["sade", "orta", "yüksek", "en yüksek"]
const HELP := """
# Görünüm denemesi
F1 | kalite: sade, orta, yüksek, en yüksek
F2 | saat: akşam, gündüz, gece
F3 | yazıları gizle, göster
F4 | sıradaki yer
F5 | hava
F6 | mevsim
# Hareket
[walk] | yürü, fareyle bakış yönü
[sprint] | koş
[toggle_camera] | kamera değiştir
[zoom_in] | yakınlaştır, uzaklaştır
[toggle_help] | bu listeyi aç, kapat
[release_mouse] | menü, ayarlar"""

var rules: CombatRules
var world: CombatWorld

var _layout: RegionLayout
var _shots := SHOTS
var _climate := Climate.new(Balance)
var _weather := WeatherView.new()
var _hour := 0
var _place := 0
var _is_posing := false
## Karelerin serbest kamerası.
var _drone := Camera3D.new()


func _ready() -> void:
	Settings.current = Settings.load_from()
	Settings.current.apply(get_window())
	super()
	player_id = PLAYER
	rules = CombatRules.load_from(Balance)
	var from := Time.get_ticks_msec()
	if "--map=atlas" in OS.get_cmdline_user_args():
		_layout = AtlasLayout.build()
		_shots = _atlas_shots()
	else:
		_layout = RegionLayouts.world()
	world = CombatWorld.new(rules, _layout.arena)
	add_child(_weather)
	add_child(_drone)
	_set_up_stage(_layout)
	print("Dünya %d ms'de kuruldu" % (Time.get_ticks_msec() - from))
	_add_fighter(PLAYER, "player")
	for i in CROWD.size():
		_add_fighter(PLAYER + 1 + i, CROWD[i][0])
	_hud.set_texts(HELP, "Rakip", "Rakibin")
	_pose(_shots[0])
	var folder := ""
	var only: PackedStringArray = []
	var wanted: PackedStringArray = ["0", "1", "2", "3"]
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			folder = argument.trim_prefix("--shots=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
		elif argument.begins_with("--quality="):
			wanted = argument.trim_prefix("--quality=").split(",")
	if folder:
		_take_shots.call_deferred(folder, only, wanted)
		return
	_hud.show_help(true)
	_grab_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if _is_posing:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_F1:
				_choose((Settings.current.quality + 1) % QUALITIES.size())
			KEY_F2:
				_hour = (_hour + 1) % HOURS.size()
				_climate.day = HOURS[_hour][1]
			KEY_F3:
				_hud.visible = not _hud.visible
			KEY_F4:
				_place = (_place + 1) % _shots.size()
				_pose(_shots[_place])
			KEY_F5:
				_climate.hold(WEATHERS[(WEATHERS.find(_climate.held) + 1) % WEATHERS.size()])
			KEY_F6:
				_climate.set_season((_climate.season() + 1) % Climate.SEASONS.size() as Climate.Season)
	super(event)


func _physics_process(_delta: float) -> void:
	if _hud.menu.visible or _is_posing:
		return
	_remember(world.fighters)
	var inputs: Dictionary[int, CombatInput] = {}
	for id in world.fighters:
		inputs[id] = CombatInput.new()
		inputs[id].aim_yaw = world.fighters[id].yaw
	inputs[PLAYER] = _controls.read(_camera.screen_yaw(), _camera.aim_yaw)
	_play_events(world.step(inputs), world.fighters, world.defs)
	_play_footsteps(world.fighters[PLAYER])


func _process(delta: float) -> void:
	_draw_fighters(world.fighters, world.defs, rules, delta)
	var at := world.fighters[PLAYER].position
	if _layout.arena.is_in_room(at):
		_weather.hush()
		_light_room(at, delta)
	else:
		var is_snow := _climate.is_snow(_layout, at)
		_weather.show_sky(_climate.sky_over(_layout, at), is_snow, at, delta, _layout.arena.enclosure_at(at) != null)
		_light_world(_climate, _weather.sky, at, is_snow, delta)
	_hud.show_mode("Kalite: %s\n%s, %s, %s\n%d kare/sn" % [QUALITIES[_look.quality], HOURS[_hour][0], Climate.SEASON_NAMES[_climate.season()],
			_climate.sky_text(_layout, at), Engine.get_frames_per_second()])


## Atlasın karelerini SHOTS biçimine çevirir: yerin güneyinden bakılır, hepsi hem arkadan hem üstten.
func _atlas_shots() -> Array[Array]:
	var shots: Array[Array] = []
	for entry in ATLAS_SHOTS:
		var place: RegionLayout.Place
		if entry[0] == "#çay":
			place = RegionLayout.Place.new()
			place.position = _layout.streams[0].points[_layout.streams[0].points.size() / 2]
		else:
			var found := _layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == entry[0])
			if found < 0:
				continue
			place = _layout.places[found]
		var yaw := deg_to_rad(entry[2])
		var at := place.position + Vector3.BACK.rotated(Vector3.UP, yaw) * (place.radius + float(entry[1]) if entry[1] > 0.0 else 0.0)
		for mode: CameraRig.Mode in [CameraRig.Mode.THIRD_PERSON, CameraRig.Mode.ISOMETRIC]:
			var name := "%02d-%s" % [shots.size(), "ustten" if mode == CameraRig.Mode.ISOMETRIC else "arkadan"]
			shots.append([name, at, entry[2], mode, entry[3], entry[4], entry[5]])
	for shell in _layout.arena.enclosures:
		shots.append_array(_shell_shots(shell))
	for i in _layout.places.size():
		shots.append_array(_place_shots(i))
	return shots


## Planı olan yerin kareleri: havadan, kapısından ve meydanından. Adı "yer-3-kapi-arkadan" gibidir; sıra RegionLayout.places'inkidir.
func _place_shots(i: int) -> Array[Array]:
	var shots: Array[Array] = []
	var place := _layout.places[i]
	print("yer-%d: %s" % [i, place.name])
	var middle := place.position
	middle.y = _layout.arena.base_height(middle.x, middle.z)
	var eye := middle + Vector3(0, 0.75, 0.8) * maxf(24.0, place.radius)
	shots.append(["yer-%d-havadan" % i, middle, 0.0, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR, Climate.Season.SPRING,
			Transform3D(Basis.IDENTITY, eye).looking_at(middle)])
	var way: PackedVector3Array = _layout.approaches.get(place.name, PackedVector3Array())
	var spots: Dictionary[String, Vector3] = {"orta": middle}
	if not way.is_empty():
		spots = {"kapi": way[0] + (way[0] - way[1]).normalized() * 6.0, "meydan": way[-1]}
	for name in spots:
		var ahead := (way[1] - way[0]) if name == "kapi" else (way[-1] - way[-2]) if name == "meydan" else Vector3.FORWARD
		for mode: CameraRig.Mode in [CameraRig.Mode.THIRD_PERSON, CameraRig.Mode.ISOMETRIC]:
			shots.append(["yer-%d-%s-%s" % [i, name, "ustten" if mode == CameraRig.Mode.ISOMETRIC else "arkadan"], spots[name],
					rad_to_deg(atan2(-ahead.x, -ahead.z)), mode, 1, Climate.Kind.CLEAR, Climate.Season.SPRING])
	return shots


## Girilebilen yapının kareleri: kapısının önünden ve içinden iki kamerayla, havadan, ocağın önünden. Adı "inn-0-icten-ustten" gibidir.
func _shell_shots(shell: Enclosure) -> Array[Array]:
	var shots: Array[Array] = []
	var door := shell.doors[0]
	var way := door.side().cross(Vector3.UP)
	var probe := door.position + way * 1.5
	if not shell.covers(Vector2(probe.x, probe.z)):
		way = -way
	var yaw := rad_to_deg(atan2(-way.x, -way.z))
	var order := _layout.arena.enclosures.filter(func(one: Enclosure) -> bool: return one.kind == shell.kind).find(shell)
	for is_inside: bool in [false, true]:
		var at := door.position + way * ((9.0 if shell.is_cave() else 2.4) if is_inside else (-15.0 if shell.kind == "inn" else (-9.0 if shell.is_cave() else -5.0)))
		for mode: CameraRig.Mode in [CameraRig.Mode.THIRD_PERSON, CameraRig.Mode.ISOMETRIC]:
			var name := "%s-%d-%s-%s" % [shell.kind, order, "icten" if is_inside else "distan", "ustten" if mode == CameraRig.Mode.ISOMETRIC else "arkadan"]
			shots.append([name, at, yaw, mode, 1, Climate.Kind.CLEAR, Climate.Season.SPRING])
	# Damın bütünü ve ocağın önü, oyuncudan bağımsız kamerayla.
	var middle := Vector3(shell.bounds.get_center().x, shell.level, shell.bounds.get_center().y)
	var free: Dictionary[String, Transform3D] = {
		"havadan": Transform3D(Basis.IDENTITY, middle + (Vector3(0, 0.75, 0) - way * 0.8) * shell.bounds.size.length()).looking_at(middle)}
	if shell.has_hearth:
		var out := (middle - shell.hearth).normalized()
		free["ocak"] = Transform3D(Basis.IDENTITY, shell.hearth + out * 3.2 + Vector3.UP * 1.5).looking_at(shell.hearth + Vector3.UP * 0.7)
	for name in free:
		shots.append(["%s-%d-%s" % [shell.kind, order, name], door.position - way * 5.0, yaw, CameraRig.Mode.THIRD_PERSON, 1, Climate.Kind.CLEAR,
				Climate.Season.SPRING, free[name]])
	return shots


func _choose(quality: int) -> void:
	Settings.current.change(&"quality", quality, get_window())


func _add_fighter(id: int, kind: String) -> void:
	var trade := kind.trim_prefix("folk_") if kind.begins_with("folk_") else ""
	var def := FighterDef.load_from(Balance, Townsfolk.KIND if trade else kind)
	_add_view(world.add_fighter(id, def, Vector3.ZERO, 0.0), def,
			FighterView.for_resident(trade, id) if trade else FighterView.for_kind(def.kind, Color(0.42, 0.2, 0.13)))


## Oyuncuyu ve yanındakileri yerleştirir; saati, havayı ve mevsimi kurar.
func _pose(shot: Array) -> void:
	var at: Vector3 = shot[1]
	if at == Vector3.INF:
		at = _layout.lairs.filter(func(one: RegionLayout.Lair) -> bool: return one.is_closed())[0].center
	var yaw := deg_to_rad(shot[2])
	_put(PLAYER, at, yaw)
	var is_alone := _layout.arena.enclosures.any(func(shell: Enclosure) -> bool: return shell.bounds.grow(20.0).has_point(Vector2(at.x, at.z)))
	for i in CROWD.size():
		_views[PLAYER + 1 + i].visible = not is_alone
		_put(PLAYER + 1 + i, at + (CROWD[i][1] as Vector3).rotated(Vector3.UP, yaw), yaw + deg_to_rad(CROWD[i][2]))
	if shot.size() > 7:
		_drone.global_transform = shot[7]
		_drone.make_current()
	elif _drone.current:
		_drone.clear_current()
	_camera.mode = shot[3]
	_camera.snap_to(world.fighters[PLAYER].position, yaw)
	_hour = shot[4]
	_climate.set_season(shot[6])
	_climate.day = HOURS[_hour][1]
	_climate.hold(shot[5])
	_weather.hush()


func _put(id: int, at: Vector3, yaw: float) -> void:
	var s := world.fighters[id]
	at.y = _layout.arena.base_height(at.x, at.z)
	s.position = at
	s.yaw = yaw
	_previous[id] = s.to_array()


## Aynı kameradan her kalitenin karesi ve ekran kartındaki süresi.
func _take_shots(folder: String, only: PackedStringArray, wanted: PackedStringArray) -> void:
	_is_posing = true
	# Çekim sırasında oynayan fare kamerayı çevirmesin.
	set_process_unhandled_input(false)
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.max_fps = 0
	$Facing.scale = Vector3.ZERO
	_hud.visible = false
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var is_software := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	var lines: PackedStringArray = ["%s, %s" % [RenderingServer.get_video_adapter_name(), get_window().size]]
	for shot in _shots:
		if not only.is_empty() and not shot[0] in only:
			continue
		_pose(shot)
		for quality in wanted:
			_choose(int(quality))
			# Ayarlar dikey eşitlemeyi geri açar; açıkken ölçüm ekranın hızında kalır.
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			# Varılan yer bir kare sonra kurulmaya başlar; is_settled ondan önce eskisini söyler.
			await get_tree().process_frame
			await get_tree().process_frame
			while not _look.is_ready() or not _region.is_settled:
				await get_tree().process_frame
			# Sis ve ortam ışığı birkaç karede oturur; ilk kareler gölgelendiricileri derler.
			for i in 4 if is_software else 150:
				await get_tree().process_frame
			var count := 1 if is_software else 300
			var spent := 0.0
			var from := Time.get_ticks_usec()
			for i in count:
				await get_tree().process_frame
				spent += RenderingServer.viewport_get_measured_render_time_gpu(screen)
			var seconds := (Time.get_ticks_usec() - from) / 1000000.0
			lines.append("%s %s: %.0f kare/sn, ekran kartı %.2f ms, %s" % [shot[0], QUALITIES[int(quality)], count / seconds, spent / count, _load_of(screen)])
			print(lines[-1])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join("%s-%s.png" % [shot[0], quality]))
	var report := FileAccess.open(folder.path_join("olcum.txt"), FileAccess.WRITE)
	report.store_string("\n".join(lines) + "\n")
	get_tree().quit()


## Karenin yükü: görünen ve gölgeye çizilen bin üçgen ile çizim çağrısı. Yazılım çizicide de geçerli bir ölçüdür.
func _load_of(screen: RID) -> String:
	var texts: PackedStringArray = []
	var passes: Dictionary[String, RenderingServer.ViewportRenderInfoType] = {
		"görünen": RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, "gölge": RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW}
	for name in passes:
		texts.append("%s %d bin üçgen %d çağrı" % [name,
				RenderingServer.viewport_get_render_info(screen, passes[name], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
				RenderingServer.viewport_get_render_info(screen, passes[name], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	return ", ".join(texts)
