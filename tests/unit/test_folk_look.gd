extends TestCase
## Sakinlerin görünüşü (B18 NPC toplumu, B20 Siluet, V-134): kıyafet mesleği söyler, yüz sakinin numarasından çıkar.

const Trait := CharacterSheet.Trait

var balance: Node


func before_each() -> void:
	balance = tree.root.get_node("Balance")


func test_every_trade_has_its_own_clothes() -> void:
	var seen: Array[PackedScene] = []
	for trade in Townsfolk.TRADES:
		var view := FighterView.for_resident(trade, Townsfolk.FIRST_ID)
		check(view.outfit != null and view.outfit not in seen, trade + " başkasının kıyafetinde")
		seen.append(view.outfit)
		view.free()


func test_the_client_finds_the_trade_from_the_number() -> void:
	# Mesleği ağdan gelmez: sunucunun verdiği numara iki haritada da aynı kişiyi göstermeli.
	for map: RegionLayouts.Map in [RegionLayouts.Map.WORLD, RegionLayouts.Map.ATLAS]:
		var layout := RegionLayouts.build(map)
		var folk := Townsfolk.new(balance, layout, 1)
		check(not folk.all.is_empty(), "%d. harita: sakin yok" % map)
		for one in folk.all:
			check_eq(FolkLook.trade_of(one.id, layout), one.trade, "%d. harita: %d numaranın mesleği" % [map, one.id])
		check_eq(FolkLook.trade_of(1, layout), "", "oyuncu sakin sayıldı")
		check_eq(FolkLook.trade_of(Townsfolk.FIRST_ID + folk.all.size(), layout), "", "haritada yeri olmayan sakin")


func test_faces_are_steady_and_known_to_the_character_sheet() -> void:
	for trade in Townsfolk.TRADES:
		var faces: Array[PackedByteArray] = []
		for id in range(Townsfolk.FIRST_ID, Townsfolk.FIRST_ID + 30):
			var look := FolkLook.face_of(trade, id)
			check_eq(look, FolkLook.face_of(trade, id), trade + ": yüzü değişti")
			check_eq(look.size(), CharacterSheet.KEYS.size(), trade + ": özellik sayısı")
			for i in look.size():
				check(look[i] < CharacterSheet.options(balance, i).size(), "%s: %s seçeneği yok" % [trade, CharacterSheet.KEYS[i]])
			check_eq(look[Trait.BEARD], 0, trade + ": sakal")
			if look not in faces:
				faces.append(look)
		check(faces.size() > 10, "%s: 30 kişide yalnızca %d yüz" % [trade, faces.size()])


func test_a_resident_wears_a_face_and_all_the_clothes() -> void:
	# Başı açık sakinde modelin kapalı başı çizilmez; başlık ona bağlı olduğundan düğümü durur.
	var rules := CombatRules.load_from(balance)
	var def := FighterDef.load_from(balance, Townsfolk.KIND)
	for trade in Townsfolk.TRADES:
		var view := FighterView.for_resident(trade, Townsfolk.FIRST_ID)
		tree.root.add_child(view)
		view.setup(def)
		var head: MeshInstance3D = view._motion.neck.get_node("Head")
		check(head.mesh == null and head.is_visible_in_tree(), trade + ": baş")
		check(view._motion.neck.find_child("Skull", true, false) != null, trade + ": yüzü yok")
		var clothes: Node3D = view.outfit.instantiate()
		for part in clothes.find_children("*", "MeshInstance3D", true, false):
			# Bacak dizden kesilir, baldırdaki parça onunla gider; adı değişmez.
			check(view.find_child(part.name, true, false) != null, "%s: %s giyilmedi" % [trade, part.name])
		clothes.free()
		var s := FighterState.new()
		s.kind = def.kind
		s.gear = def.gear.duplicate()
		s.health = def.health
		for action: FighterState.Action in [FighterState.Action.FREE, FighterState.Action.STAGGER, FighterState.Action.DOWN]:
			s.action = action
			for i in 20:
				s.action_tick = i
				view.show_state(s.to_array(), s, def, rules, 1.0, 1.0 / 60.0)
		view.queue_free()
