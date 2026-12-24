class_name GuideRows
extends VBoxContainer
## Rehber masası (10.16): götürebileceği yerler, ne kadar iyi bildiği, ücreti ve yuva haberleri. Guides.view'ı çizer.

const Op := GameWorld.Op


func _init(view: Dictionary, layout: RegionLayout, money: int, ask: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	if view.get("mine", false):
		UiKit.row_label(self, "Rehber seninle yolda. Bırakırsan ödediğin yarı geri gelmez.")
		UiKit.button(self, "Rehberi bırak", func() -> void: ask.call(Op.SEND_OFF, 0, 0, ""))
		return
	if int(view.get("state", 0)) != Guides.State.HOME:
		UiKit.row_label(self, "Rehber burada değil. Dönerse yeniden tutabilirsin.", UiKit.WARN)
		return
	UiKit.row_label(self, "Rehber yolu önünde yürüyerek gösterir. Yarısını şimdi, yarısını varınca ödersin. Dövüşmez; vurulursa kaçar.", UiKit.DIM)
	var line := UiKit.row(self)
	UiKit.row_label(line, "Yakındaki yuvaların bu sabahki hâli\n    Defterine duyum olarak yazılır")
	var price := int(view.get("news", 0))
	UiKit.button(line, "Haber al: %d" % price, func() -> void: ask.call(Op.ASK_NEWS, 0, 0, ""), money >= price)
	UiKit.label(self, "Götürebileceği yerler", UiKit.TITLE)
	for row: Dictionary in view.get("places", []):
		line = UiKit.row(self)
		var id := int(row.id)
		UiKit.row_label(line, "%s\n    %s, %s" % [layout.places[id].name, Hud.RISKS[int(row.zone)].get_slice(" —", 0),
				"yolu iyi biliyor" if row.known else "yalnızca duymuş, yanılabilir"], UiKit.TEXT if row.known else UiKit.DIM)
		UiKit.button(line, "Tut: %d" % int(row.price) if row.price > 0 else "Tut: bedava", func() -> void: ask.call(Op.HIRE_GUIDE, 0, id, ""), money >= int(row.price))
