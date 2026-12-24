class_name RecipeRows
extends VBoxContainer
## İş yerinin tarifleri (B12): yapılabilenler önce, eksiği olanlar neyi beklediğiyle ve nasıl öğrenileceğiyle birlikte altta.
## Yerleşim atölyesinde itibar ve atölye görevleri de yazılır (Workshops.view).

const Op := GameWorld.Op
const Lack := Lore.Lack

var _stall: NetMessages.Stall
var _bag: Array[Item] = []
var _lore: Lore
var _growth: Growth
var _asked: Callable


## asked: (Op, bag_index, amount, target)
func _init(stall: NetMessages.Stall, bag: Array[Item], lore: Lore, growth: Growth, asked: Callable) -> void:
	_stall = stall
	_bag = bag
	_lore = lore
	_growth = growth
	_asked = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	if not stall.view.is_empty() and stall.kind != "workshop":
		_show_standing()
	var locked: Array[RecipeBook.Recipe] = []
	for recipe in RecipeBook.shared(Balance).all:
		if not _is_made_here(recipe):
			continue
		if _lack_of(recipe) in [Lack.NONE, Lack.PLAN]:
			_show_recipe(recipe)
		else:
			locked.append(recipe)
	UiKit.hint(self, "Üretim garantilidir. İyi malzeme ve ustalık en düşük kaliteyi yükseltir.")
	if not locked.is_empty():
		UiKit.heading(self, "Henüz yapamadıkların")
	for recipe in locked:
		_show_locked(recipe)


func _is_made_here(recipe: RecipeBook.Recipe) -> bool:
	match _stall.kind:
		"camp":
			return Campsites.CRAFTS.has(recipe.station)
		"workshop":
			return recipe.station in ["forge", "bench"]
	return recipe.station == _stall.kind


func _count_of(def: ItemDef) -> int:
	return _bag.reduce(func(sum: int, item: Item) -> int: return sum + (item.count if item.def == def else 0), 0)


func _lack_of(recipe: RecipeBook.Recipe) -> Lack:
	var skill := SkillBook.shared(Balance).by_key(recipe.trade)
	var level := _growth.level(skill, SkillBook.shared(Balance)) if skill else 0
	return _lore.lack_of(recipe, level, _count_of(recipe.plan) if recipe.plan else 0, _stall.kind == "workshop" or _stall.view.get("is_trusted", false))


func _show_standing() -> void:
	var view := _stall.view
	var plain: String = Balance.list("quality.names")[int(Balance.num("workshop.plain_quality"))]
	if view.is_home:
		UiKit.hint(self, "Kendi aletlerin sade: takım en çok %s olur. Yüksek kalite yerleşimdeki atölyelerin işi." % plain)
		return
	var needed := int(Balance.num("workshop.trusted_at"))
	if view.is_trusted:
		UiKit.row_label(self, "Atölye itibarın %d: gelişmiş araçlar ve yüksek kalite sana açık" % int(view.renown), UiKit.GOOD)
	else:
		UiKit.row_label(self, "Atölye itibarın %d / %d. Dolana dek takım en çok %s olur" % [int(view.renown), needed, plain])
		UiKit.hint(self, "İtibar değerli üretimle ve atölye görevleriyle artar; aynı şeyi yinelemek az kazandırır.")
	if view.orders.is_empty():
		return
	UiKit.heading(self, "Atölye görevi")
	for order: Dictionary in view.orders:
		var def := ItemCatalog.shared(Balance).by_id(int(order.item))
		var quality := int(order.quality)
		var have: int = _bag.reduce(func(sum: int, item: Item) -> int:
			return sum + (item.count if item.def == def and item.quality >= quality and not item.is_starter else 0), 0)
		var line := UiKit.entry(self)
		UiKit.picture(line, UiKit.item_icon(def))
		UiKit.needs_label(line, "%s%s, %d dk içinde" % [def.name, " (en az %s)" % Balance.list("quality.names")[quality] if quality > 0 else "",
				ceili(order.left / 60.0)], [["%d/%d" % [have, int(order.count)], have >= int(order.count)]] as Array[Array])
		UiKit.button(line, "Teslim et (%d)" % int(order.reward), _asked.bind(Op.DELIVER_WORK, -1, 0, int(order.id)), have >= int(order.count))


func _show_recipe(recipe: RecipeBook.Recipe) -> void:
	var needs: Array[Array] = []
	var is_ready := true
	for i in recipe.inputs.size():
		var have := _count_of(recipe.inputs[i])
		is_ready = is_ready and have >= recipe.amounts[i]
		needs.append(["%s %d/%d" % [recipe.inputs[i].name.to_lower(), have, recipe.amounts[i]], have >= recipe.amounts[i]])
	if recipe.plan:
		var plans := _count_of(recipe.plan)
		is_ready = is_ready and plans > 0
		needs.append(["%s %d/1" % [recipe.plan.name.to_lower(), plans], plans > 0])
	var line := UiKit.entry(self)
	UiKit.picture(line, UiKit.item_icon(recipe.output))
	UiKit.needs_label(line, "%s%s" % [recipe.output.name, " x%d" % recipe.count if recipe.count > 1 else ""], needs)
	if _stall.kind == "camp" and recipe.station == "cauldron" and _stall.fuel_seconds <= 0:
		UiKit.label(line, "ateş gerek", UiKit.DIM)
		return
	UiKit.button(line, "Üret", _asked.bind(Op.CRAFT, -1, 0, recipe.id), is_ready)


func _show_locked(recipe: RecipeBook.Recipe) -> void:
	var line := UiKit.entry(self)
	UiKit.picture(line, UiKit.item_icon(recipe.output))
	var lack := _lack_of(recipe)
	var skill := SkillBook.shared(Balance).by_key(recipe.trade)
	var reason := ""
	match lack:
		Lack.LEVEL:
			reason = "%s %d gerek" % [skill.name, recipe.level]
		Lack.TRUST:
			reason = "Yerleşim atölyesinde itibar gerek"
		Lack.UNKNOWN:
			reason = ways_of(recipe)
	UiKit.row_label(line, "%s\n    %s" % [recipe.output.name, reason], UiKit.DIM)
	if lack != Lack.UNKNOWN or recipe.study == null:
		return
	var place := _bag.find_custom(func(item: Item) -> bool: return item.def == recipe.study and not item.is_starter)
	UiKit.button(line, "Birini sök (%d/%d)" % [_lore.studied.get(recipe.output.key, 0), recipe.study_count], _asked.bind(Op.STUDY, place, 0, recipe.id),
			place >= 0 and _growth.level(skill, SkillBook.shared(Balance)) >= recipe.level)


## Nadir tarifin nereden öğrenileceği.
static func ways_of(recipe: RecipeBook.Recipe) -> String:
	var ways: PackedStringArray = []
	if recipe.study:
		ways.append("%d %s sök" % [recipe.study_count, recipe.study.name.to_lower()])
	if recipe.teacher:
		ways.append("dostun olan %s öğretir (%d para)" % [FolkRows.TRADES[recipe.teacher], recipe.price])
	if recipe.secret:
		ways.append("%s bir sır saklıyor" % recipe.secret)
	for key in Balance.keys("items"):
		if ItemCatalog.shared(Balance).by_key(key).teaches == recipe.output.key:
			ways.append("güçlü yaratıklarda %s" % ItemCatalog.shared(Balance).by_key(key).name.to_lower())
	return "Öğrenmek için: " + "; ".join(ways)
