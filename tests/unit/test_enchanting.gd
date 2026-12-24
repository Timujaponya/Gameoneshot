extends EconomyCase
## Eşyaya büyü işleme (B10 Onarım ve geliştirme, B12): bedel, tek büyü, savaşta belli tetik ve öz.

const KOR := 1
const AYAZ := 2
const TAS := 4


func _materials(item: Item, number: int) -> void:
	for row: Array in Enchanting.materials_of(item, number, balance):
		var one := Item.create(row[0])
		one.count = row[1]
		give(A, one)


func _ready_to_enchant(key: String, quality: int = 2) -> Item:
	var me := player(A)
	me.money = 1000
	me.growth.xp.fill(world.experience.book.xp_for(int(balance.num("spells.level"))))
	var one := item(key)
	one.quality = quality
	give(A, one)
	return one


func _place(one: Item) -> int:
	return bag(A).find(one)


func test_costs_and_conditions() -> void:
	var sword := _ready_to_enchant("steel_sword", 1)
	_materials(sword, KOR)
	check(not act(A, Op.ENCHANT, 0, KOR, _place(sword)), "sıradan eşya büyü aldı")
	sword.quality = 2
	check(not act(A, Op.ENCHANT, 0, TAS, _place(sword)), "zırh büyüsü silaha işlendi")
	var had := player(A).money
	check(act(A, Op.ENCHANT, 0, KOR, _place(sword)), "işlenmedi")
	check_eq([sword.spell, had - player(A).money, amount_of(A, "beast_heart")], [KOR, int(balance.num("spells.price")), 0], "sonuç ve bedel")
	check_eq(Enchanting.price_of(sword, balance), int(balance.num("spells.price") * balance.num("spells.swap_factor")), "değiştirmek pahalı")
	check(not act(A, Op.ENCHANT, 0, AYAZ, _place(sword)), "malzemesiz değişti")
	_materials(sword, AYAZ)
	check(act(A, Op.ENCHANT, 0, AYAZ, _place(sword)), "değiştirilemedi")
	check_eq(sword.spell, AYAZ, "tek büyü")


func test_level_is_needed() -> void:
	var sword := _ready_to_enchant("steel_sword")
	player(A).growth.xp.fill(0.0)
	_materials(sword, KOR)
	check(not act(A, Op.ENCHANT, 0, KOR, _place(sword)) and was_told(A, Note.SPELL_LEVEL), "seviyesiz işlendi")


func _arm(key: String, spell: int) -> void:
	var one := _ready_to_enchant(key)
	one.spell = spell
	check(act(A, Op.WEAR, _place(one)), "kuşanılmadı")


func _strike(button: int) -> void:
	run(1, command(button))
	run(70)


func test_heavy_blow_spends_essence_and_burns() -> void:
	_arm("steel_sword", KOR)
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -1.4))
	var spell := Spell.by_number(balance, KOR)
	a.essence = spell.essence + 1.0
	_strike(Press.LIGHT)
	check(count(Type.HIT) > 0 and b.effects[spell.status] == 0, "hafif vuruş tetikledi")
	_strike(Press.HEAVY)
	check(b.effects[spell.status] > 0, "ağır vuruş yakmadı")
	check(a.essence < spell.essence, "öz harcanmadı")
	b.effects = Effects.none()
	b.health = 100.0
	a.essence = 0.0
	a.essence_delay = 100000
	_strike(Press.HEAVY)
	check_eq(b.effects[spell.status], 0, "özsüz tetiklendi")


func test_armor_answers_a_hard_blow_only() -> void:
	_arm("iron_cuirass", TAS)
	var spell := Spell.by_number(balance, TAS)
	a.essence = 100.0
	world.combat._answer_blow(a, spell.from_damage - 1.0)
	check_eq(a.effects[spell.status], 0, "hafif darbe")
	world.combat._answer_blow(a, spell.from_damage + 1.0)
	check(a.effects[spell.status] > 0, "ağır darbe")
	check(absf(100.0 - spell.essence - a.essence) < 0.01, "öz bedeli")
	world.combat._answer_blow(a, spell.from_damage + 1.0)
	check(absf(100.0 - spell.essence - a.essence) < 0.01, "sürerken yeniden harcadı")


func test_spell_travels_with_the_item() -> void:
	var sword := _ready_to_enchant("steel_sword")
	sword.spell = AYAZ
	sword.rune = 2
	var code := sword.code(0.3)
	check_eq([Item.spell_in(code), Item.rune_in(code), Item.legend_in(code)], [AYAZ, 2, 0], "kuşanma kodu")
	check_eq(ItemData.read(JSON.parse_string(JSON.stringify(ItemData.write(sword))), ItemCatalog.shared(balance)).spell, AYAZ, "kayıt")
	var out := StreamPeerBuffer.new()
	NetCodec._put_item(out, sword)
	var reader := NetCodec.Reader.new(out.data_array)
	var back := NetCodec._read_item(reader, ItemCatalog.shared(balance))
	check_eq([back.spell, back.rune, reader.is_done()], [AYAZ, 2, true], "paket")
