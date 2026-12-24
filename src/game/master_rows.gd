class_name MasterRows
extends VBoxContainer
## Efsanevi ustanın tezgâhı (B12): kefiller, boş yer, süren sipariş, takım ve öz bağlama. Grandmaster.view'ı çizer.

const Op := GameWorld.Op


## asked: (Op, bag_index, amount, target)
func _init(view: Dictionary, belongings: NetMessages.Belongings, asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	var needed := int(Balance.num("grandmaster.vouch_towns"))
	var is_trusted: bool = view.vouch.size() >= needed
	UiKit.row_label(self, "\"Benim işim satılık değildir. Tanıdığım demircilerin güvendiğine çalışırım.\"")
	UiKit.row_label(self, "Sana kefil olan demirciler: %s (%d/%d). Kefalet, demirciyle dostluktan gelir." % [", ".join(view.vouch) if view.vouch else "yok",
			view.vouch.size(), needed], UiKit.DIM if is_trusted else UiKit.WARN)
	if not view.mine.is_empty():
		_show_order(view.mine, asked)
		return
	UiKit.row_label(self, "Tezgâhı herkese ortak: %d yer boş. Kişi başına tek sipariş, %d dakikada biter." % [int(view.free),
			ceili(Balance.num("grandmaster.work_s") / 60.0)], UiKit.DIM if int(view.free) > 0 else UiKit.WARN)
	if not is_trusted or int(view.free) <= 0:
		return
	_show_bindings(belongings, asked)
	_show_gear(belongings, asked)


func _show_order(mine: Dictionary, asked: Callable) -> void:
	var name: String = ItemCatalog.shared(Balance).by_id(int(mine.item)).name
	if int(mine.legend) > 0:
		name += " · " + Imbuement.legend(Balance, int(mine.legend)).name
	UiKit.label(self, "Siparişin: " + name, UiKit.TITLE)
	if mine.ready:
		UiKit.button(self, "Teslim al", asked.bind(Op.MASTER_FETCH, -1, 0, 0))
	else:
		UiKit.row_label(self, "Yaklaşık %d dakikaya hazır." % ceili(mine.left / 60.0), UiKit.DIM)


func _show_bindings(belongings: NetMessages.Belongings, asked: Callable) -> void:
	UiKit.label(self, "Öz bağlat", UiKit.TITLE)
	var is_any := false
	for i in belongings.bag.size():
		for k in belongings.bag.size():
			if not Legends.takes_legend(belongings.bag[k], belongings.bag[i], Balance):
				continue
			is_any = true
			var line := UiKit.row(self)
			UiKit.row_label(line, "%s: %s\n    %s" % [Imbuement.legend(Balance, belongings.bag[i].legend.kind).name, UiKit.item_name(belongings.bag[k]),
					BagPanel.risk_text("master", belongings.bag[k])], UiKit.QUALITY[belongings.bag[k].quality])
			UiKit.button(line, "Bağlat (%d)" % int(Balance.num("grandmaster.bind_price")), asked.bind(Op.MASTER_BIND, i, 0, k),
					belongings.money >= Balance.num("grandmaster.bind_price"))
	UiKit.row_label(self, "Ayrıca %d öz kırığı ve %d külçe ister. Öz, son yattığı eşya türüne dönmez." % [int(Balance.num("legends.shards")),
			int(Balance.num("legends.ingots"))] if is_any else "Çantanda efsanevi öz ve onu taşıyacak seçkin bir eşya olmalı.", UiKit.DIM)


func _show_gear(belongings: NetMessages.Belongings, asked: Callable) -> void:
	UiKit.label(self, "%s takım" % Balance.list("quality.names")[int(Balance.num("grandmaster.quality"))], UiKit.TITLE)
	var factor := int(Balance.num("grandmaster.materials_factor"))
	for recipe in RecipeBook.shared(Balance).all:
		if not Grandmaster.makes(recipe):
			continue
		var needs: PackedStringArray = []
		var is_ready := true
		for i in recipe.inputs.size():
			var have := 0
			for item in belongings.bag:
				have += item.count if item.def == recipe.inputs[i] else 0
			is_ready = is_ready and have >= recipe.amounts[i] * factor
			needs.append("%s %d/%d" % [recipe.inputs[i].name.to_lower(), have, recipe.amounts[i] * factor])
		var price := Grandmaster.gear_price(recipe, Balance)
		var line := UiKit.row(self)
		UiKit.row_label(line, "%s\n    %s" % [recipe.output.name, ", ".join(needs)], UiKit.TEXT if is_ready else UiKit.DIM)
		UiKit.button(line, "Ismarla (%d)" % price, asked.bind(Op.MASTER_GEAR, -1, 0, recipe.id), is_ready and belongings.money >= price)
