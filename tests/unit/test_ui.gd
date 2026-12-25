extends TestCase
## Ortak arayüz (B19 Arayüz dili, V-107): tema, pencere iskeleti, oyun ekranının yerleşimi.

const PORT := 24996
## Arayüz %125 iken kalan en dar görünüm.
const NARROW := 1.25

var game: OnlineGame


func _open() -> void:
	var options := LaunchOptions.new()
	options.port = PORT
	options.be_test(true)
	LaunchOptions.current = options
	game = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	for i in 600:
		if game._views.has(game.player_id) and game._hud.admin.visible:
			break
		await tree.physics_frame
	check(game._hud.admin.visible, "oyuncu dünyaya girmedi")


func _close() -> void:
	game.queue_free()
	await tree.process_frame
	LaunchOptions.current = LaunchOptions.new()


func test_the_theme_and_the_code_share_colours() -> void:
	var theme := ThemeDB.get_project_theme()
	check(theme != null, "proje teması yok")
	check_eq(theme.get_color("font_color", "Label").to_html(), UiKit.TEXT.to_html(), "yazı rengi")
	check_eq(theme.get_color("font_color", "Small").to_html(), UiKit.DIM.to_html(), "küçük yazı rengi")
	check_eq(theme.get_color("font_color", "WindowTitle").to_html(), UiKit.TITLE.to_html(), "başlık rengi")
	check(theme.default_font.has_char("ğ".unicode_at(0)) and theme.default_font.has_char("İ".unicode_at(0)), "Türkçe harf yok")


## Temada karşılığı olmayan tür adı sessizce sıradan görünür; burada yakalanır.
func test_every_variation_used_in_code_is_in_the_theme() -> void:
	var theme := ThemeDB.get_project_theme()
	var used := RegEx.create_from_string("theme_type_variation = &\"(\\w+)\"")
	for file in DirAccess.get_files_at("res://src/game"):
		if file.ends_with(".gd"):
			for found in used.search_all(FileAccess.get_file_as_string("res://src/game/" + file)):
				check(theme.get_type_variation_base(found.get_string(1)) != &"", "%s: temada %s yok" % [file, found.get_string(1)])


func test_help_names_only_real_keys() -> void:
	for text: String in [Hud.HELP, OnlineGame.HELP]:
		check(not Keybinds.fill(text).contains("["), "bilinmeyen tuş: " + Keybinds.fill(text))


func test_a_window_closes_from_its_own_button() -> void:
	await _open()
	var hud := game._hud
	game._toggle_admin(false)
	for open: Callable in [game._toggle_panels.bind(true), game._toggle_path.bind(true), game._toggle_map.bind(true), game._toggle_admin.bind(true)]:
		open.call()
		check(hud.has_open_panel(), "pencere açılmadı")
		check(not hud._strip.visible and not hud.mini_map.visible, "üst öğeler pencerenin altında kaldı")
		for window in hud._windows():
			if window.visible:
				window._shut.pressed.emit()
				break
		check(not hud.has_open_panel(), "× kapatmadı")
	await _close()


func test_nothing_overlaps_or_leaves_a_narrow_screen() -> void:
	var old := tree.root.content_scale_factor
	tree.root.content_scale_factor = NARROW
	await _open()
	var hud := game._hud
	var view := Rect2(Vector2.ZERO, tree.root.get_visible_rect().size)
	check(view.size.x < 1100.0, "ekran daralmadı: %s" % view.size)
	game._toggle_admin(false)
	await tree.process_frame
	await tree.process_frame
	hud._arrange()
	var fixed: Array[Control] = [hud._corner, hud._skills, hud._shortcuts, hud._strip, hud.mini_map]
	for i in fixed.size():
		check(view.encloses(fixed[i].get_global_rect()), "%d. öğe taştı: %s" % [i, fixed[i].get_global_rect()])
		for j in i:
			check(not fixed[i].get_global_rect().intersects(fixed[j].get_global_rect()), "%d ile %d çakıştı" % [i, j])
	hud.stall.is_portable = true
	game._toggle_panels(true)
	game._show_panels()
	await tree.process_frame
	await tree.process_frame
	check(hud.bag.visible and hud.stall.visible, "iki pencere açılmadı")
	check(not hud.bag.get_global_rect().intersects(hud.stall.get_global_rect()), "çanta ile iş yeri çakıştı")
	for i in 4:
		hud.add_news("Satın aldın: Demir külçe, 24 para. Terminale teslim edilecek")
	await tree.process_frame
	await tree.process_frame
	check(not hud._stack.get_global_rect().intersects(hud.bag.get_global_rect()), "haber çantayı örttü")
	game._toggle_panels(false)
	for open: Callable in [game._toggle_path.bind(true), game._toggle_map.bind(true), game._toggle_admin.bind(true)]:
		open.call()
		await tree.process_frame
		await tree.process_frame
		for window in hud._windows():
			if window.visible:
				check(view.encloses(window.get_global_rect()), "%s taştı: %s" % [window._title.text, window.get_global_rect()])
				check(not window.get_global_rect().intersects(hud._skills.get_global_rect()), "%s yetenekleri örttü" % window._title.text)
		game._toggle_panels(false)
		game._toggle_path(false)
		game._toggle_map(false)
		game._toggle_admin(false)
	await _close()
	tree.root.content_scale_factor = old


func test_the_story_card_keeps_clear_of_first_steps_and_the_mini_map() -> void:
	var old := tree.root.content_scale_factor
	for scale: float in [1.0, NARROW]:
		tree.root.content_scale_factor = scale
		await _open()
		var hud := game._hud
		game._toggle_admin(false)
		game.client.command(Admin.Order.FIRST_STEPS, 0, 0, "")
		for i in 180:
			if hud.first_steps.visible:
				break
			await tree.physics_frame
		check(hud.first_steps.visible, "ilk adımlar açılmadı")
		hud.story_card.tell("Kuyunun dibindeki ses", "Uzun bir hikâye anı, birkaç satıra yayılır ve ekranın üstünde bir süre durur. ".repeat(2))
		for i in 4:
			await tree.process_frame
		var view := Rect2(Vector2.ZERO, tree.root.get_visible_rect().size)
		var card := hud.story_card.get_global_rect()
		check(hud.story_card.visible, "kart görünmedi")
		check(view.encloses(card), "ölçek %s: kart taştı: %s" % [scale, card])
		for other: Control in [hud.first_steps, hud.mini_map, hud._strip]:
			check(not card.intersects(other.get_global_rect()), "ölçek %s: kart %s ile çakıştı: %s / %s" % [scale, other.get_script(), card, other.get_global_rect()])
		await _close()
	tree.root.content_scale_factor = old


func test_map_names_never_cover_each_other_or_the_marks() -> void:
	var within := Vector2(520, 520)
	# Kalabalık bir köşe: iç içe dört yer, biri haritanın kenarında.
	var anchors: PackedVector2Array = [Vector2(200, 200), Vector2(212, 202), Vector2(206, 212), Vector2(230, 196), Vector2(3, 3)]
	var sizes: PackedVector2Array = []
	var marks: Array[Rect2] = []
	for at in anchors:
		sizes.append(Vector2(90, 17))
		marks.append(Rect2(at - Vector2.ONE * 3.5, Vector2.ONE * 7.0))
	var spots := MapView.placed(anchors, sizes, within, marks)
	for i in spots.size():
		check(spots[i].has_area(), "%d. ada yer bulunamadı" % i)
		check(Rect2(Vector2.ZERO, within).encloses(spots[i]), "%d. ad haritadan taştı: %s" % [i, spots[i]])
		for mark in marks:
			check(not spots[i].intersects(mark), "%d. ad bir işareti örttü" % i)
		for j in i:
			check(not spots[i].intersects(spots[j]), "%d ile %d. ad üst üste" % [i, j])
	# Yalnız bir ad bildik yerinde, işaretinin üstünde durur.
	var alone := MapView.placed([Vector2(100, 100)], [Vector2(60, 17)], within)[0]
	check(alone.end.y <= 100.0 and absf(alone.get_center().x - 100.0) <= 1.0, "tek ad yerinde değil: %s" % alone)


## Ana menüde yazan sürüm, PROGRESS.md'ye yazılan son Windows paketinin gerisinde kalmaz.
func test_the_menu_version_keeps_up_with_the_last_package() -> void:
	var row := RegEx.create_from_string("\\| v([0-9.]+) Windows paketi")
	var packages := row.search_all(FileAccess.get_file_as_string("res://docs/PROGRESS.md"))
	check(not packages.is_empty(), "PROGRESS.md'de paket satırı yok")
	var last := packages[-1].get_string(1)
	var shown: String = ProjectSettings.get_setting("application/config/version")
	check(shown.naturalnocasecmp_to(last) >= 0, "menüde %s yazıyor, son paket %s" % [shown, last])


func test_world_signs_stay_out_of_the_screens_own_text() -> void:
	await _open()
	var hud := game._hud
	game._toggle_admin(false)
	for i in 10:
		await tree.process_frame
	check(not hud.covered().is_empty(), "üst sırada dolu yer yok")
	var camera := game.get_viewport().get_camera_3d()
	var sign := Label3D.new()
	sign.text = "Yargıç Aldemir"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	game.add_child(sign)
	WorldSigns.add(sign)
	await tree.process_frame
	sign.global_position = camera.project_position(hud._strip.get_global_rect().get_center(), 8.0)
	WorldSigns.tidy(camera, hud.covered())
	check(not sign.visible, "bölge başlığının altında kaldı")
	sign.global_position = camera.project_position(hud.get_viewport().get_visible_rect().get_center(), 8.0)
	WorldSigns.tidy(camera, hud.covered())
	check(sign.visible, "boş yerde gizli kaldı")
	var place := WorldSigns.place_of(sign, camera)
	check(place.size.x > place.size.y and place.size.x < 600.0, "yazının yeri: %s" % place)
	await _close()
