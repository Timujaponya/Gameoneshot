class_name RefList
extends RefCounted
## Referans sayfası istenen modeller (docs/reference/sheets/assets.json) ve onları oyundaki gibi kuran ortak kod.

const PATH := "res://docs/reference/sheets/assets.json"
const CLOAK := Color(0.42, 0.2, 0.13)
const DT := 1.0 / 60.0


## --only=ad,ad süzer, --part=1/3 böler.
static func wanted() -> Array[Dictionary]:
	var only: PackedStringArray = []
	var part := 0
	var parts := 1
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",", false)
		elif argument.begins_with("--part="):
			part = int(argument.trim_prefix("--part=").get_slice("/", 0)) - 1
			parts = int(argument.get_slice("/", 1))
	var found: Array[Dictionary] = []
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(PATH)).assets
	for i in all.size():
		if (only.is_empty() or all[i].id in only) and i % parts == part:
			found.append(all[i])
	return found


static func folder_of(asset: Dictionary) -> String:
	var folder := "out/ref"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			folder = argument.trim_prefix("--out=")
	folder = folder.path_join(asset.id)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


static func def_of(asset: Dictionary) -> FighterDef:
	return FighterDef.load_from(Balance, asset.get("rules", asset.kind))


## Görünüm, oyundaki takımı ve boyuyla. scale, dünyada henüz olmayanın tasarlanan boyudur; is_solid saydam çizileni de dolu verir.
static func view_of(asset: Dictionary, def: FighterDef, parent: Node, is_solid: bool = false) -> FighterView:
	var kind: String = asset.kind
	var view := FighterView.for_resident(kind.trim_prefix("folk_"), 1) if kind.begins_with("folk_") else FighterView.for_name(kind, CLOAK)
	if is_solid:
		view.solidity = 1.0
	parent.add_child(view)
	view.setup(def)
	# Kalkan ayrı modeldir ve göğsü örter.
	if view._shield:
		view._shield.visible = false
	if asset.has("scale"):
		view.scale = Vector3.ONE * float(asset.scale)
	return view


## Dövüşe hazır duruş; yaratık ve silahlı kişi silahını kaldırır.
static func stand(view: FighterView, def: FighterDef, rules: CombatRules, at: Vector3, yaw: float) -> void:
	var s := FighterState.new()
	s.kind = def.kind
	s.gear = def.gear.duplicate()
	s.health = def.health
	s.position = at
	s.yaw = yaw
	view.global_position = at
	for i in 60:
		view.show_state(s.to_array(), s, def, rules, 1.0, DT)
