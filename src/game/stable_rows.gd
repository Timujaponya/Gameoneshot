class_name StableRows
extends VBoxContainer
## Ahır (B17): bineklerin, arabaların, satılanlar ve yol muhafızları. Mounts.view'ı çizer.

const Op := GameWorld.Op
const State := Mounts.State
const BLURBS: Array[String] = ["Düz yolda en hızlısı; yamaçta yavaşlar, az yük taşır", "Çok yük taşır; yavaştır, uzaktan göze çarpar",
		"Yamaçta hız yitirmez; düzlükte ağır kalır", "Bataklıkta ve çamurda rahat gider; kuru yerde yavaştır"]


## ask: (op, amount, target, text).
func _init(view: Dictionary, belongings: NetMessages.Belongings, ask: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	UiKit.row_label(self, "Binek sırtında dövüşülmez. 1'in solundaki tuşla bin, in ya da çağır. Yaralanan binek buraya döner, kaybolmaz.", UiKit.DIM)
	var beasts: Array = view.get("beasts", [])
	if not beasts.is_empty():
		UiKit.label(self, "Bineklerin", UiKit.TITLE)
	for row: Dictionary in beasts:
		var line := UiKit.row(self)
		var id := int(row.id)
		var load := ", heybesinde %d kg" % int(row.kg) if int(row.kg) > 0 else ""
		UiKit.row_label(line, "%s\n    %s%s" % [Mounts.NAMES[int(row.kind)], _state_of(row), load], UiKit.WARN if row.hurt else UiKit.TEXT)
		if row.hurt:
			if int(row.left) <= 0:
				var care := int(Balance.num("mounts.care"))
				UiKit.button(line, "Baktır: %d" % care, func() -> void: ask.call(Op.STABLE_CARE, 0, id, ""), belongings.money >= care)
		elif int(row.state) == State.STABLED:
			UiKit.button(line, "Çıkar", func() -> void: ask.call(Op.STABLE_TAKE, 0, id, ""), row.here)
		elif row.near:
			UiKit.button(line, "Bırak", func() -> void: ask.call(Op.STABLE_LEAVE, 0, id, ""))
	var wagons: Array = view.get("wagons", [])
	UiKit.label(self, "Arabalar", UiKit.TITLE)
	if wagons.is_empty():
		UiKit.row_label(self, "Yük arabası takımı tezgâhta yapılır, çantadan önüne kurulur. Ahıra bırakılan araba ve yükü güvendedir.", UiKit.DIM)
	for row: Dictionary in wagons:
		var line := UiKit.row(self)
		var id := int(row.id)
		UiKit.row_label(line, "Yük arabası, %d kg yük\n    %s, %s" % [int(row.kg), ["sağlam", "hasarlı", "dağılmak üzere"][int(row.band)],
				"%s ahırında" % row.town if row.in else "dışarıda"])
		if row.in:
			UiKit.button(line, "Çıkar", func() -> void: ask.call(Op.WAGON_OUT, 0, id, ""), row.town == view.town)
		else:
			UiKit.button(line, "Ahıra teslim et", func() -> void: ask.call(Op.WAGON_IN, 0, id, ""))
	UiKit.label(self, "Yol muhafızı", UiKit.TITLE)
	var hire := UiKit.row(self)
	var wage := int(Balance.num("escorts.price"))
	var most := int(Balance.num("escorts.per_player"))
	UiKit.row_label(hire, "%d para, %d dakika. Yanında %d / %d\n    Sana, bineğine ve arabana saldırana karşı çıkar" % [wage,
			roundi(Balance.num("escorts.contract_s") / 60.0), int(view.escorts), most])
	UiKit.button(hire, "Tut", func() -> void: ask.call(Op.HIRE_ESCORT, 0, 0, ""), belongings.money >= wage and int(view.escorts) < most)
	UiKit.label(self, "Satılık binekler", UiKit.TITLE)
	var has_room := beasts.size() < int(Balance.num("mounts.per_player"))
	for kind in Mounts.KEYS.size():
		var path := "mounts.kinds.%s." % Mounts.KEYS[kind]
		var line := UiKit.row(self)
		var goods: PackedStringArray = []
		var has_goods := true
		for key: String in Balance.keys(path + "goods"):
			var def := ItemCatalog.shared(Balance).by_key(key)
			var need := int(Balance.num(path + "goods." + key))
			var have := 0
			for item in belongings.bag:
				have += item.count if item.def == def else 0
			has_goods = has_goods and have >= need
			goods.append("%s %d/%d" % [def.name.to_lower(), have, need])
		var price := int(Balance.num(path + "price"))
		UiKit.row_label(line, "%s, heybe %d kg\n    %s\n    ya da %s" % [Mounts.NAMES[kind], int(Balance.num(path + "carry_kg")), BLURBS[kind], ", ".join(goods)])
		UiKit.button(line, "Al: %d" % price, func() -> void: ask.call(Op.STABLE_BUY, 0, kind, ""), has_room and belongings.money >= price)
		UiKit.button(line, "Kaynakla al", func() -> void: ask.call(Op.STABLE_BUY, 1, kind, ""), has_room and has_goods)


static func _state_of(row: Dictionary) -> String:
	if row.hurt:
		return "yaralı, %d dakika sonra iyileşir" % ceili(row.left / 60.0) if int(row.left) > 0 else "yaralı, bakım bekliyor"
	if int(row.state) == State.STABLED:
		return "%s ahırında" % row.town
	return "dışarıda"
