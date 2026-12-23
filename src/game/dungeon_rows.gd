class_name DungeonRows
extends VBoxContainer
## Kapalı zindanın kapısı (B18): açık mı, çantadaki özlerin hâli ve açacakları zindan. Dungeons.view'ı çizer.

const Op := GameWorld.Op


## asked: (op, çantadaki sıra, amount, target).
func _init(view: Dictionary, bag: Array[Item], asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	if view.open:
		UiKit.row_label(self, "Zindan açık: yaklaşık %d dakika sonra dağılır, içeride %d kişi var." % [ceili(view.left / 60.0), int(view.inside)])
		if view.mine:
			UiKit.button(self, "Gir", func() -> void: asked.call(Op.ENTER_DUNGEON, -1, 0, 0))
		else:
			UiKit.row_label(self, "Başkaları açmış, sana kapalı.", UiKit.WARN)
		return
	UiKit.row_label(self, "Bir zindan özüyle açılır. Yanındaki grubun da girer, en çok %d kişi. Bölgenin kayıp ve dost ateşi kuralları içeride de geçerlidir."
			% int(Balance.num("dungeon.party_max")), UiKit.DIM)
	var has_any := false
	for i in bag.size():
		if not bag[i].def.opens_dungeon:
			continue
		has_any = true
		var line := UiKit.row(self)
		var is_ready := bag[i].durability >= Balance.num("dungeon.opening_cost")
		UiKit.row_label(line, "%s\n    %s. Yaratık ve ganimet kapasitesi %%%d" % [bag[i].def.name, UiKit.condition_text(bag[i]),
				roundi(Dungeons.share_of(bag[i].ceiling, Balance) * 100.0)], UiKit.TEXT if is_ready else UiKit.DIM)
		UiKit.button(line, "Zindanı aç" if is_ready else "Öz yorgun", func() -> void: asked.call(Op.OPEN_DUNGEON, i, 0, 0), is_ready)
	if not has_any:
		UiKit.row_label(self, "Çantanda zindan özü yok. Kazanda öz kırıklarından yapılır, zindan bosslarından da düşebilir.", UiKit.DIM)
