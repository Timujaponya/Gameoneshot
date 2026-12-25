extends TestCase
## Referans sayfalarının verisi (docs/reference/sheets): modelin adı değişince ya da silinince sayfa sessizce eskimesin.


func test_every_sheet_points_at_a_living_model() -> void:
	var assets: Array = JSON.parse_string(FileAccess.get_file_as_string("res://docs/reference/sheets/assets.json")).assets
	var brief: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/reference/sheets/brief.json"))
	var seen: Array[String] = []
	for asset: Dictionary in assets:
		var id: String = asset.id
		check(id not in seen, "%s iki kez yazılmış" % id)
		seen.append(id)
		if asset.has("object"):
			_check_object(asset)
		else:
			check(ResourceLoader.exists("res://assets/models/" + asset.file), "%s: %s yok" % [id, asset.file])
			check(asset.get("rules", asset.kind) in FighterDef.KINDS, "%s: tür yok" % id)
			check(asset.kind in FighterDef.KINDS or FighterView.OUTFITS.has(asset.kind) or FighterView.FOES.has(asset.kind) or PreyShape.MODELS.has(asset.kind)
					or MountShape.MODELS.has(asset.kind), "%s: görünüm yok" % id)
		check(brief.rig.has(asset.rig) and brief.prompt_pose.has(asset.rig), "%s: iskelet türü yok" % id)
		# Metinden 3B yapan araçların sınırı 600 harf.
		var prompt := "%s. %s %s" % [asset.prompt, brief.prompt_pose[asset.rig], brief.prompt_style]
		check(prompt.length() <= 600, "%s: istek metni %d harf" % [id, prompt.length()])
	check(seen.size() >= 30, "sayfa listesi okunamadı")


## Savaşçı olmayan: kurulabilmeli ve adı geçen her model dosyası durmalı.
func _check_object(asset: Dictionary) -> void:
	var parts: Array[String] = []
	var made: Node3D = RefObject.build(asset, parts)
	check(not RefObject.meshes(made).is_empty(), "%s: çizilecek ağ yok" % asset.id)
	for name in parts:
		check(ResourceLoader.exists("res://assets/models/%s.glb" % name), "%s: %s yok" % [asset.id, name])
	made.free()
