class_name FirstStepsPanel
extends PanelContainer
## Sol üstte ilk otuz dakikanın sıradaki işi (B19 İlk otuz dakika). Yalnızca öneridir; ayarlardan kapatılır.

const Step := FirstSteps.Step
## [ne yapılacağı, nasıl ya da neden].
const TEXTS: Dictionary[int, Array] = {
	Step.PATH: ["Sınıfını seç", "[toggle_path] ile yolunu aç. Sınıfını sonra şehirde değiştirebilirsin."],
	Step.WALK: ["Yürü ve ruh taşından uzaklaş", "[walk] yürütür, [sprint] koşturur. Baktığın yön, vurduğun yöndür."],
	Step.CAMERA: ["Kameranı değiştir", "[toggle_camera] üstten görünüm ile üçüncü şahıs arasında geçer. İkisinde de aynı dövüşürsün."],
	Step.DODGE: ["Bir kaçış yap", "[dodge] seni kısa süre vurulmaz yapar. Erken değil, darbe gelirken bas."],
	Step.ABILITY: ["Bir yeteneğini kullan", "[skill_1] ve [skill_2] sınıfınındır, [skill_4] silahının. Kimi anında çıkar, kimi hazırlanırken kesilebilir."],
	Step.FIGHT: ["Kuru Dere'de bir gulyabani öldür", "Gulyabani vurmadan önce gerilir: o sırada kaç ya da [block] ile karşıla."],
	Step.FALL: ["Unutulmuş Mezarlık'a gir", "Üç gulyabani birden. Düşebilirsin; bu takım ucuz, kaybı küçük olur."],
	Step.GATHER: ["Şifalı ot topla", "Otun yanında [interact] tuşunu basılı tut. Bir sargıya iki ot gider."],
	Step.CRAFT: ["Sargı bezi yap", "[craft] ile elde üretim açılır. Sargı ağır yarayı hafifletir."],
	Step.DOMAIN: ["Inner Domain'ine gir", "Şehirdeki kapıdan ya da her yerde [ritual] basılı tutarak girilir. Orası yalnızca senindir; sandığındakiler ölünce düşmez."],
	Step.BOARD: ["Şehirde görev panosuna bak", "Panonun önünde [interact]. İşleri oyuncular ve kasabalar verir."],
	Step.BORDER: ["Sarı bölgenin sınırını gör", "Sınırın ötesinde ölen, kuşandıklarının yarısına kadarını bırakır. Geçip geçmemek sana kalmış."],
}

var _title := Label.new()
var _way: Label
var _hint: Label
var _shown := -2


func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = 290
	add_child(column)
	_title = UiKit.row_label(column, "", UiKit.TITLE)
	_title.add_theme_font_size_override("font_size", 16)
	_way = UiKit.row_label(column, "")
	_hint = UiKit.row_label(column, "", UiKit.DIM)
	_hint.add_theme_font_size_override("font_size", 13)


## way: işin yerine giden kaba yön; boşsa yazılmaz.
func show_step(step: int, way: String) -> void:
	_way.text = way.left(1).to_upper() + way.substr(1)
	_way.visible = way != ""
	if step != _shown and step != FirstSteps.NONE:
		_title.text = "%d/%d  %s" % [step + 1, Step.size(), TEXTS[step][0]]
		_hint.text = Keybinds.fill(TEXTS[step][1])
	_shown = step
	# İçerik kısalınca panel de kısalsın.
	size = Vector2.ZERO


## Tuşlar değişince yazı yenilensin.
func forget() -> void:
	_shown = -2
