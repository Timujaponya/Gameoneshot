class_name LeaseRows
extends VBoxContainer
## Kiralık lonca binasının sandığı (B15): kira, kiracı ve kilidi. Leases.view'ı çizer; sandığın içini StallPanel gösterir.

const Op := GameWorld.Op


## asked: (op, çantadaki sıra, amount, target).
func _init(view: Dictionary, asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	if view.tenant == "":
		_show_offer(view, asked)
	elif view.mine:
		_show_own(view, asked)
	else:
		_show_other(view, asked)


func _show_offer(view: Dictionary, asked: Callable) -> void:
	UiKit.row_label(self, "Bina boş. Loncana ortak bir sandık, kapısına güçlü bir muhafız ve alarm gelir.")
	UiKit.hint(self, "Lonca kasasından %d depozito ve oyun günü (%d dakika) başına %d kira. Tam güvenli değildir: kilidi zorlanabilir."
			% [int(view.deposit), int(view.day), int(view.rent)])
	if not view.guild:
		UiKit.row_label(self, "Kiralamak için bir loncan olmalı.", UiKit.WARN)
	elif view.has:
		UiKit.row_label(self, "Loncanın zaten kiralık bir binası var.", UiKit.WARN)
	elif not view.may:
		UiKit.row_label(self, "Loncan adına kiralama yetkin yok.", UiKit.WARN)
	else:
		var price := int(view.deposit) + int(view.rent)
		UiKit.row_label(self, "Kasada %d para var." % int(view.purse), UiKit.DIM)
		UiKit.button(self, "Kirala (%d para)" % price, func() -> void: asked.call(Op.RENT_HALL, -1, 0, 0), int(view.purse) >= price)


func _show_own(view: Dictionary, asked: Callable) -> void:
	if int(view.left) > 0:
		UiKit.row_label(self, "%s loncasının binası. Sonraki kira (%d para) %d dakika sonra; kasada %d para var."
				% [view.tenant, int(view.rent), int(view.left), int(view.purse)])
	else:
		UiKit.row_label(self, "Kira ödenmedi: %d dakika içinde kasaya %d para girmezse bina boşaltılır." % [maxi(0, int(view.grace)), int(view.rent)], UiKit.WARN)
	if view.broken:
		UiKit.row_label(self, "Kilit kırık: sandık şu an herkese açık.", UiKit.WARN)
	if view.may:
		UiKit.button(self, "Binayı bırak (depozito kasaya döner)", func() -> void: asked.call(Op.END_LEASE, -1, 0, 0))


func _show_other(view: Dictionary, asked: Callable) -> void:
	UiKit.row_label(self, "%s loncasının binası." % view.tenant)
	if view.open:
		return
	if view.forcing:
		UiKit.row_label(self, "Kilitle uğraşıyorsun. Uzaklaşma; vurulursan bırakırsın.", UiKit.WARN)
		return
	UiKit.hint(self, "Kilidi zorlamak %d saniye sürer, alarmı çaldırır ve suçtur." % int(view.force))
	UiKit.button(self, "Kilidi zorla", func() -> void: asked.call(Op.FORCE_HALL, -1, 0, 0))
