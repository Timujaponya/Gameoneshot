class_name Keybinds
extends RefCounted
## Tuş atamaları: varsayılanlar, değiştirme, ekranda okunan adlar. Her işin iki yuvası vardır. Tuşlar klavyedeki
## yerlerine göredir; adları oyuncunun kendi klavyesinden okunur. Fare düğmeleri eksi sayıyla tutulur, 0 boş yuvadır.

## Bir işin geçtiği yer. Aynı tuş ayrı yerlerdeki iki işte bulunabilir.
enum Where { BOTH, WORLD, TRAINING }

const NONE := 0
## Kapatma ve geri dönme her zaman buradadır; başka işe verilmez.
const RESERVED: Array[int] = [KEY_ESCAPE]
const MENU := &"release_mouse"
## Başlık -> işler: [iş, ekrandaki adı, yuvalar, yer].
const GROUPS: Dictionary[String, Array] = {
	"Hareket ve kamera": [
		[&"move_forward", "İleri", [KEY_W, NONE], Where.BOTH],
		[&"move_back", "Geri", [KEY_S, NONE], Where.BOTH],
		[&"move_left", "Sola", [KEY_A, NONE], Where.BOTH],
		[&"move_right", "Sağa", [KEY_D, NONE], Where.BOTH],
		[&"sprint", "Koş", [KEY_SHIFT, NONE], Where.BOTH],
		[&"jump", "Zıpla, basılı tutunca tırman", [KEY_F, NONE], Where.BOTH],
		[&"toggle_camera", "Kamera değiştir", [KEY_V, NONE], Where.BOTH],
		[&"zoom_in", "Yakınlaştır", [-MOUSE_BUTTON_WHEEL_UP, NONE], Where.BOTH],
		[&"zoom_out", "Uzaklaştır", [-MOUSE_BUTTON_WHEEL_DOWN, NONE], Where.BOTH],
	],
	"Dövüş": [
		[&"attack_light", "Hafif saldırı", [-MOUSE_BUTTON_LEFT, NONE], Where.BOTH],
		[&"attack_heavy", "Ağır saldırı", [KEY_R, -MOUSE_BUTTON_MIDDLE], Where.BOTH],
		[&"block", "Block (basılı)", [-MOUSE_BUTTON_RIGHT, NONE], Where.BOTH],
		[&"parry", "Parry", [KEY_Q, NONE], Where.BOTH],
		[&"dodge", "Kaçış", [KEY_SPACE, NONE], Where.BOTH],
		[&"kick", "Tekme, itme", [KEY_CTRL, NONE], Where.BOTH],
		[&"grapple", "Kap", [KEY_N, -MOUSE_BUTTON_XBUTTON1], Where.BOTH],
		[&"throw_weapon", "Silahını fırlat", [KEY_7, -MOUSE_BUTTON_XBUTTON2], Where.BOTH],
		[&"swap_weapon", "Silah değiştir", [KEY_TAB, NONE], Where.BOTH],
		[&"skill_1", "1. yetenek", [KEY_1, NONE], Where.BOTH],
		[&"skill_2", "2. yetenek", [KEY_2, NONE], Where.BOTH],
		[&"skill_3", "3. yetenek", [KEY_3, NONE], Where.BOTH],
		[&"skill_4", "4. yetenek", [KEY_4, NONE], Where.BOTH],
		[&"skill_5", "Silkin", [KEY_X, NONE], Where.BOTH],
		[&"focus", "Odaklan (basılı)", [KEY_Z, NONE], Where.BOTH],
		[&"quick_heal", "Can iksiri", [KEY_5, NONE], Where.WORLD],
		[&"quick_stamina", "Soluk iksiri", [KEY_6, NONE], Where.WORLD],
	],
	"Dünya": [
		[&"interact", "Al, aç, konuş, topla", [KEY_E, NONE], Where.WORLD],
		[&"finish", "Bitir, onar, söndür (basılı)", [KEY_G, NONE], Where.WORLD],
		[&"seize", "Bağla, sürükle, bırak", [KEY_SEMICOLON, NONE], Where.WORLD],
		[&"ritual", "Inner Domain ritüeli (basılı)", [KEY_B, NONE], Where.WORLD],
		[&"ride", "Bin, in, bineği çağır", [KEY_QUOTELEFT, NONE], Where.WORLD],
		[&"gait", "İzini gizle", [KEY_8, NONE], Where.WORLD],
		[&"sign", "İşaret taşı koy", [KEY_0, NONE], Where.WORLD],
		[&"toggle_build", "İnşa kipi", [KEY_O, NONE], Where.WORLD],
		[&"build_stuff", "İnşa malzemesi", [KEY_L, NONE], Where.WORLD],
		[&"dismantle", "Önündekini sök", [KEY_P, NONE], Where.WORLD],
	],
	"Oyuncular": [
		[&"trade", "Takas iste", [KEY_T, NONE], Where.WORLD],
		[&"party", "Gruba çağır, çağrıyı kabul et", [KEY_9, NONE], Where.WORLD],
		[&"invite", "Alanına davet et", [KEY_Y, NONE], Where.WORLD],
		[&"evidence", "Kanıt görüntüsü al", [KEY_J, NONE], Where.WORLD],
		[&"surrender", "Teslim ol", [KEY_U, NONE], Where.WORLD],
	],
	"Ekranlar": [
		[&"toggle_bag", "Çanta", [KEY_I, NONE], Where.WORLD],
		[&"craft", "Elde üretim", [KEY_C, NONE], Where.WORLD],
		[&"toggle_map", "Harita", [KEY_M, NONE], Where.WORLD],
		[&"toggle_path", "Sınıf ve beceriler", [KEY_K, NONE], Where.WORLD],
		[&"toggle_help", "Tuş listesi", [KEY_H, NONE], Where.BOTH],
		[&"toggle_admin", "Test dünyası paneli", [KEY_F10, NONE], Where.WORLD],
	],
	"Antrenman alanı": [
		[&"next_class", "Sınıf değiştir", [KEY_C, NONE], Where.TRAINING],
		[&"next_mastery", "Mastery değiştir", [KEY_M, NONE], Where.TRAINING],
		[&"next_weapon", "Silah takımı", [KEY_F5, NONE], Where.TRAINING],
		[&"reset_training", "Sıfırla", [KEY_T, NONE], Where.TRAINING],
		[&"dummy_fight", "Kukla dövüşür", [KEY_F1, NONE], Where.TRAINING],
		[&"dummy_still", "Kukla durur", [KEY_F2, NONE], Where.TRAINING],
		[&"dummy_guard", "Kukla bloklar", [KEY_F3, NONE], Where.TRAINING],
		[&"dummy_swing", "Kukla düzenli saldırır", [KEY_F4, NONE], Where.TRAINING],
	],
}
const MOUSE_NAMES: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Sol tık", MOUSE_BUTTON_RIGHT: "Sağ tık", MOUSE_BUTTON_MIDDLE: "Orta tık",
	MOUSE_BUTTON_WHEEL_UP: "Tekerlek yukarı", MOUSE_BUTTON_WHEEL_DOWN: "Tekerlek aşağı",
	MOUSE_BUTTON_XBUTTON1: "Yan tuş 1", MOUSE_BUTTON_XBUTTON2: "Yan tuş 2",
}
const KEY_NAMES: Dictionary[int, String] = {
	KEY_SPACE: "Space", KEY_QUOTELEFT: "1'in solu", KEY_ESCAPE: "Esc", KEY_ENTER: "Enter", KEY_BACKSPACE: "Geri silme",
	KEY_UP: "Yukarı ok", KEY_DOWN: "Aşağı ok", KEY_LEFT: "Sol ok", KEY_RIGHT: "Sağ ok",
}
## İşaret tuşlarının İngilizce adı yerine işaretin kendisi. Klavyede harf varsa (Türkçe Q'da Ş) harf yazılır.
const SIGNS: Dictionary[String, String] = {
	"Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".", "Slash": "/", "BackSlash": "\\", "Minus": "-", "Equal": "=",
	"BracketLeft": "[", "BracketRight": "]",
}

## İş -> iki yuvası.
static var _slots: Dictionary[StringName, PackedInt32Array] = {}
static var _where: Dictionary[StringName, Where] = {}
static var _token := RegEx.create_from_string("\\[(\\w+)\\]")


static func actions() -> Array[StringName]:
	_prepare()
	return _slots.keys()


static func title_of(action: StringName) -> String:
	for group in GROUPS:
		for row: Array in GROUPS[group]:
			if row[0] == action:
				return row[1]
	return ""


static func slots_of(action: StringName) -> PackedInt32Array:
	_prepare()
	return _slots[action].duplicate()


static func reset() -> void:
	_slots.clear()
	_prepare()
	apply()


## Yalnızca varsayılandan ayrılanlar; ayar dosyasına bu yazılır.
static func changed() -> Dictionary[StringName, PackedInt32Array]:
	_prepare()
	var out: Dictionary[StringName, PackedInt32Array] = {}
	var defaults := _defaults()
	for action in _slots:
		if _slots[action] != defaults[action]:
			out[action] = _slots[action].duplicate()
	return out


## Ayar dosyasından okunanlar. Bozuk ya da artık bilinmeyen satır atlanır.
static func restore(saved: Dictionary) -> void:
	_slots = _defaults()
	for action: Variant in saved:
		if _slots.has(StringName(action)) and saved[action] is PackedInt32Array and saved[action].size() == 2 \
				and Array(saved[action]).all(func(code: int) -> bool: return code == NONE or is_usable(code)):
			_slots[StringName(action)] = saved[action].duplicate()
	apply()


static func is_usable(code: int) -> bool:
	return MOUSE_NAMES.has(-code) if code < 0 else code != NONE and not RESERVED.has(code)


## Tuşu yuvaya koyar. Tuş aynı yerdeki başka işteyse iki iş tuşlarını değişir; değişemiyorsa öteki boş kalır.
## Değişen öteki işleri döndürür.
static func bind(action: StringName, slot: int, code: int) -> Array[StringName]:
	_prepare()
	var touched: Array[StringName] = []
	if code != NONE and not is_usable(code):
		return touched
	var old := _slots[action][slot]
	if old == code:
		return touched
	_slots[action][slot] = code
	if code != NONE:
		for other in _slots:
			for i in 2:
				if _slots[other][i] != code or (other == action and i == slot) or not _meets(action, other):
					continue
				_slots[other][i] = NONE
				if other == action:
					continue
				if old != NONE and _holder(old, other) == &"":
					_slots[other][i] = old
				touched.append(other)
	apply()
	return touched


## Atamaları motorun girdi haritasına yazar.
static func apply() -> void:
	_prepare()
	for action in _slots:
		_write(action, _slots[action])
	_write(MENU, [KEY_ESCAPE])


## Olayın tuşu ya da düğmesi; başka bir olaysa NONE.
static func code_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	return -event.button_index if event is InputEventMouseButton else NONE


static func name_of(code: int) -> String:
	if code == NONE:
		return "boş"
	if code < 0:
		return MOUSE_NAMES.get(-code, "Fare %d" % -code)
	if KEY_NAMES.has(code):
		return KEY_NAMES[code]
	var label := code
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(code as Key)
	var text := OS.get_keycode_string(label as Key)
	text = text if text else OS.get_keycode_string(code as Key)
	return SIGNS.get(text, text)


## İşin ilk dolu yuvasının adı.
static func key(action: StringName) -> String:
	if action == MENU:
		return KEY_NAMES[KEY_ESCAPE]
	_prepare()
	var slots := _slots[action]
	return name_of(slots[0] if slots[0] != NONE else slots[1])


## Yürüme tuşları bir arada: "WASD".
static func walk_keys() -> String:
	var names: Array[String] = [key(&"move_forward"), key(&"move_left"), key(&"move_back"), key(&"move_right")]
	return ("" if names.all(func(one: String) -> bool: return one.length() == 1) else ", ").join(names)


## fill'in RichTextLabel için olanı: tuşlar vurgulanır, metindeki öteki köşeli ayraçlar biçim sayılmaz.
static func fill_rich(text: String) -> String:
	return fill(text, true)


## Metindeki [iş] yerlerine oyuncunun o iş için kullandığı tuşu koyar; [walk] yürüme tuşlarıdır.
static func fill(text: String, is_rich: bool = false) -> String:
	if not text.contains("["):
		return text
	_prepare()
	var out := ""
	var from := 0
	for found in _token.search_all(text):
		var action := StringName(found.get_string(1))
		if action != &"walk" and action != MENU and not _slots.has(action):
			continue
		var keys := walk_keys() if action == &"walk" else key(action)
		if is_rich:
			out += _plain(text.substr(from, found.get_start() - from)) + "[b][color=#f0dcb4]%s[/color][/b]" % _plain(keys)
		else:
			out += text.substr(from, found.get_start() - from) + keys
		from = found.get_end()
	return out + (_plain(text.substr(from)) if is_rich else text.substr(from))


static func _plain(text: String) -> String:
	return text.replace("[", "[lb]")


static func _prepare() -> void:
	if _slots.is_empty():
		_slots = _defaults()


static func _defaults() -> Dictionary[StringName, PackedInt32Array]:
	var out: Dictionary[StringName, PackedInt32Array] = {}
	for group in GROUPS:
		for row: Array in GROUPS[group]:
			out[row[0]] = PackedInt32Array(row[2])
			_where[row[0]] = row[3]
	return out


static func _meets(a: StringName, b: StringName) -> bool:
	return _where[a] == Where.BOTH or _where[b] == Where.BOTH or _where[a] == _where[b]


## Bu tuşu, verilen işle aynı yerde kullanan başka iş; yoksa boş.
static func _holder(code: int, beside: StringName) -> StringName:
	for other in _slots:
		if other != beside and _slots[other].has(code) and _meets(other, beside):
			return other
	return &""


static func _write(action: StringName, codes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for code: int in codes:
		if code < 0:
			var click := InputEventMouseButton.new()
			click.button_index = -code as MouseButton
			InputMap.action_add_event(action, click)
		elif code != NONE:
			var press := InputEventKey.new()
			press.physical_keycode = code as Key
			InputMap.action_add_event(action, press)
