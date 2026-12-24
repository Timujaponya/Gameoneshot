class_name ItemData
extends RefCounted
## Eşyanın kalıcı kayıttaki biçimi. Tür, sürümle değişebilen numarayla değil anahtarla yazılır.


static func write(item: Item) -> Dictionary:
	var data := {"key": item.def.key, "count": item.count, "cell": [item.cell.x, item.cell.y]}
	if item.quality != 0:
		data.quality = item.quality
	if item.def.wears_out():
		data.merge({"durability": item.durability, "ceiling": item.ceiling, "patches": item.patches})
	if item.def.opens_dungeon:
		data.merge({"durability": item.durability, "ceiling": item.ceiling})
	if item.is_starter:
		data.starter = true
	if item.is_insured:
		data.insured = true
	if item.sheet:
		data.sheet = item.sheet.write()
	if item.mark:
		data.mark = [item.mark.maker, item.mark.words]
	if item.rune:
		data.rune = item.rune
	if item.spell:
		data.spell = item.spell
	if item.legend:
		data.legend = item.legend.write()
	return data


## Kaldırılmış bir eşya türünde null.
static func read(data: Dictionary, catalog: ItemCatalog) -> Item:
	if not catalog.has_key(data.key):
		push_warning("Kayıttaki eşya artık yok: %s" % data.key)
		return null
	var item := Item.create(catalog.by_key(data.key), data.get("durability", 1.0), int(data.count))
	item.cell = Vector2i(int(data.cell[0]), int(data.cell[1]))
	item.quality = int(data.get("quality", 0))
	item.ceiling = data.get("ceiling", 1.0)
	item.patches = int(data.get("patches", 0))
	item.is_starter = data.get("starter", false)
	item.is_insured = data.get("insured", false)
	if data.has("sheet"):
		item.sheet = MapSheet.read(data.sheet)
	if data.has("mark"):
		item.mark = MakerMark.new()
		item.mark.maker = int(data.mark[0])
		item.mark.words = data.mark[1]
	item.rune = int(data.get("rune", 0))
	item.spell = int(data.get("spell", 0))
	if data.has("legend"):
		item.legend = LegendMark.read(data.legend)
	return item


static func write_all(items: Array[Item]) -> Array:
	return items.map(func(item: Item) -> Variant: return write(item) if item else null)


static func read_all(rows: Array, catalog: ItemCatalog) -> Array[Item]:
	var items: Array[Item] = []
	for row: Variant in rows:
		items.append(read(row, catalog) if row else null)
	return items
