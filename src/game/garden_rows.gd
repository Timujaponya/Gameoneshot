class_name GardenRows
extends VBoxContainer
## Inner Domain'deki ekim yatağının içi (B7). Garden.view'ı çizer.

const Op := GameWorld.Op


func _init(view: Dictionary, belongings: NetMessages.Belongings, ask: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	UiKit.row_label(self, "Ektiğin sen yokken de büyür, bakım istemez, çürümez. Açık dünyada toplamaktan yavaştır; ürünü sıradan kalitededir.", UiKit.DIM)
	var free := 0
	var ripe := 0
	for plot: Array in view.plots:
		var left := int(plot[1])
		free += int(left < 0)
		ripe += int(left == 0)
		if left >= 0:
			var crop := ItemCatalog.shared(Balance).by_id(int(plot[0]))
			UiKit.row_label(self, "%s: %s" % [crop.name, "olgun" if left == 0 else "%d dakika sonra olgun" % ceili(left / 60.0)],
					UiKit.TEXT if left == 0 else UiKit.DIM)
	var line := UiKit.row(self)
	UiKit.row_label(line, "%d yatak boş" % free if free > 0 else "Boş yatak yok")
	UiKit.button(line, "Olgunları topla", func() -> void: ask.call(Op.REAP, 0, 0, ""), ripe > 0)
	UiKit.label(self, "Ek", UiKit.TITLE)
	for crop in Garden.crops(Balance):
		var have := 0
		for item in belongings.bag:
			have += item.count if item.def == crop else 0
		var path := "garden.crops.%s." % crop.key
		line = UiKit.row(self)
		UiKit.row_label(line, "%s   (çantanda %d)\n    yatak başına 1 eker, %d dakikada %d alırsın" % [crop.name, have,
				roundi(Balance.num(path + "grow_s") / 60.0), int(Balance.num(path + "yield"))], UiKit.TEXT if have > 0 else UiKit.DIM)
		var many := mini(free, have)
		UiKit.button(line, "Ek", func() -> void: ask.call(Op.SOW, 1, crop.id, ""), many > 0)
		if many > 1:
			UiKit.button(line, "%d yatağa ek" % many, func() -> void: ask.call(Op.SOW, many, crop.id, ""))
