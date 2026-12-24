class_name FallCard
extends GameWindow
## İlk ölümden sonra ne kaybedildiğini ve neden kaybedildiğini anlatır (B19 İlk otuz dakika: kayıp anlaşılır olmalı).

func _ready() -> void:
	build("Öldün ve uyandın", Place.MIDDLE, Vector2(520, 0))


## lost: cesette kalanların adları. zone: ölünen bölge. way: cesede giden kaba yön.
func open(lost: PackedStringArray, zone: int, way: String) -> void:
	UiKit.clear(body)
	UiKit.row_label(body, "Cesedinde kaldı: %s." % ", ".join(lost) if not lost.is_empty() else "Üstünde kaybedecek bir şey yoktu.")
	var share := Balance.num_range("equipment_loss." + RiskZones.KEYS[zone])
	UiKit.row_label(body, "%s ölen, çantasındaki her şeyi ve kuşandıklarının %%%d–%d'ini (en az bir parça) bırakır. Başlangıç takımının eksiği bedava yenilendi." % [
			["Yeşil bölgede", "Sarı bölgede", "Kırmızı bölgede", "Siyah bölgede"][zone], roundi(share.x * 100.0), roundi(share.y * 100.0)])
	UiKit.row_label(body, "Cesedinin yeri: %s. Yaklaşık %d dakika durur; gidip alabilirsin, ama yoldan geçen de alabilir." % [
			way, roundi(Balance.num("world_objects.corpse_life_s") / 60.0)])
	UiKit.hint(body, "Bir süre yorgunsun: canının üst sınırı düşük. Değerli eşyanı Inner Domain'indeki sandıkta sakla.")
	UiKit.primary(body, "Anladım", func() -> void: closed.emit()).custom_minimum_size.y = 38
	visible = true
