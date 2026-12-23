class_name BannerRows
extends VBoxContainer
## Sancağın içi (B15, 9.65): bakım, el koyma ve sahiplik kaydı. Buildings.view'ı çizer.

const Op := GameWorld.Op

var _ask: Callable


func _init(view: Dictionary, drafts: Dictionary, asked: Callable) -> void:
	_ask = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	if view.is_empty():
		return
	if view.claimed:
		UiKit.row_label(self, "Sancağa el konuyor: %d sn daha yanında tek başına kalınırsa yapı el değiştirir." % int(view.left), UiKit.WARN)
	if view.abandoned:
		UiKit.row_label(self, "Terk edilmiş. Kapıları ve sandıkları herkese açık.", UiKit.WARN)
	if view.mine:
		UiKit.label(self, "Bakım", UiKit.TITLE)
		UiKit.row_label(self, "%d parça, günde %d para. Yatırılan %d. Bakım parçadan hızlı büyür; ödenmezse yapı yıpranır." % [
				int(view.size), int(view.upkeep), int(view.funds)], UiKit.WARN if view.unpaid > 0.0 else UiKit.TEXT)
		var line := UiKit.row(self)
		var money := UiKit.number_box(line, 100000, drafts.get("upkeep", int(view.upkeep) * 3))
		money.value_changed.connect(func(now: float) -> void: drafts["upkeep"] = int(now))
		UiKit.button(line, "Kendinden öde", func() -> void: _ask.call(Op.UPKEEP, int(money.value), 0, ""))
		UiKit.button(line, "Kasadan öde (%d)" % int(view.purse), func() -> void: _ask.call(Op.UPKEEP, int(money.value), 1, ""))
	elif view.guild and not view.claiming:
		UiKit.row_label(self, "Bu yapı loncanın değil. El koymak için sancağın yanında %d sn, savunan olmadan kalmalısın. Bedeli geri dönmez."
				% int(view.left), UiKit.DIM)
		UiKit.button(self, "El koy (%d para)" % int(view.cost), func() -> void: _ask.call(Op.CLAIM, 0, 0, ""))
	elif not view.guild:
		UiKit.row_label(self, "El koymak için bir loncan olmalı.", UiKit.DIM)
	UiKit.label(self, "Sahiplik kaydı", UiKit.TITLE)
	for row: Array in view.history:
		UiKit.row_label(self, "Gün %d: %s" % [int(row[0]) + 1, "loncan" if row[1] else "başka bir lonca"], UiKit.DIM)
