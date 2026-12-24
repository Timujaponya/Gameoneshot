class_name FallCard
extends PanelContainer
## İlk ölümden sonra ne kaybedildiğini ve neden kaybedildiğini anlatır (B19 İlk otuz dakika: kayıp anlaşılır olmalı).

signal closed

var _column := VBoxContainer.new()


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	_column.custom_minimum_size.x = 460
	_column.add_theme_constant_override("separation", 10)
	add_child(_column)


## lost: cesette kalanların adları. zone: ölünen bölge. way: cesede giden kaba yön.
func open(lost: PackedStringArray, zone: int, way: String) -> void:
	UiKit.clear(_column)
	UiKit.label(_column, "Öldün ve uyandın", UiKit.TITLE, 20)
	UiKit.row_label(_column, "Cesedinde kaldı: %s." % ", ".join(lost) if not lost.is_empty() else "Üstünde kaybedecek bir şey yoktu.")
	var share := Balance.num_range("equipment_loss." + RiskZones.KEYS[zone])
	UiKit.row_label(_column, "%s ölen, çantasındaki her şeyi ve kuşandıklarının %%%d–%d'ini (en az bir parça) bırakır. Başlangıç takımının eksiği bedava yenilendi." % [
			["Yeşil bölgede", "Sarı bölgede", "Kırmızı bölgede", "Siyah bölgede"][zone], roundi(share.x * 100.0), roundi(share.y * 100.0)])
	UiKit.row_label(_column, "Cesedinin yeri: %s. Yaklaşık %d dakika durur; gidip alabilirsin, ama yoldan geçen de alabilir." % [
			way, roundi(Balance.num("world_objects.corpse_life_s") / 60.0)])
	UiKit.row_label(_column, "Bir süre yorgunsun: canının üst sınırı düşük. Değerli eşyanı Inner Domain'indeki sandıkta sakla.", UiKit.DIM)
	UiKit.button(_column, "Anladım", func() -> void: closed.emit()).custom_minimum_size.y = 38
	visible = true
	size = Vector2.ZERO
