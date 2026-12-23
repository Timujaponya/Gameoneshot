class_name Growth
extends RefCounted
## Bir karakterin yolu ve biriken gelişimi. Hiçbir şey azalmaz: ölüm ya da sınıf değiştirmek XP götürmez (B8, 11.2).

## AbilityBook sıraları; 0 seçilmemiş.
var path := 0
var mastery := 0
## Bütün anlamlı faaliyetlerin toplamı (keşif XP'si Chart'tadır ve ayrıca eklenir).
var general := 0.0
## Yoldaşın kendi birikimi (B8 Beastmaster); çağrılmadığında da durur.
var companion := 0.0
## SkillBook.all sırasıyla.
var xp: PackedFloat32Array = []
var surpass: PackedInt32Array = []
var craft: PackedInt32Array = []
## Meslek başına alınmış dönüm noktası ödülü sayısı (B8).
var milestones: PackedInt32Array = []
var loadouts: Array[Loadout] = []


func _init(book: SkillBook) -> void:
	xp.resize(book.all.size())
	surpass.resize(book.all.size())
	craft.resize(book.all.size())
	milestones.resize(book.all.size())
	for i in Loadout.COUNT:
		loadouts.append(Loadout.new())


func general_level(book: SkillBook, explored: int) -> int:
	return book.general_level(general + explored)


func level(skill: SkillBook.Skill, book: SkillBook) -> int:
	return book.level_of(xp[skill.index])


## Aşımla birlikte işleyen seviye. Puan yalnızca doğal sınıra varmış beceride işler.
func effective_level(skill: SkillBook.Skill, book: SkillBook) -> float:
	var natural := level(skill, book)
	return natural + (book.surpassed(surpass[skill.index]) if natural >= book.cap else 0.0)


func free_surpass(book: SkillBook, explored: int) -> int:
	return general_level(book, explored) - _sum(surpass)


func free_craft(book: SkillBook, explored: int) -> int:
	return book.craft_points(general_level(book, explored)) - _sum(craft)


## on_path: sınıfla birlikte değişecekse yeni sınıf; 0 şimdiki.
func is_mastery_open(book: SkillBook, wanted: int, abilities: AbilityBook, on_path: int = 0) -> bool:
	var wanted_path := on_path if on_path != 0 else path
	var branch := abilities.mastery_of(wanted)
	if branch == null or branch.ability == null or branch.path != wanted_path:
		return false
	for skill in book.all:
		if skill.path == wanted_path:
			return level(skill, book) >= book.mastery_from
	return false


## Becerilerin, sınıfın ve tek aktif mastery'nin savaşa etkisi (B8, 9.15).
func edges(book: SkillBook, abilities: AbilityBook, weapon: String) -> PackedFloat32Array:
	var found := Edges.none()
	for skill in book.all:
		if skill.edge < 0 or (skill.weapon and skill.weapon != weapon) or (skill.path != 0 and skill.path != path):
			continue
		found[skill.edge] += effective_level(skill, book) * skill.per_level
	var chosen := abilities.path_of(path)
	if chosen:
		found[chosen.passive] += chosen.passive_share
	var branch := abilities.mastery_of(mastery)
	if branch and branch.path == path:
		found[branch.passive] += branch.passive_share
	return found


static func _sum(points: PackedInt32Array) -> int:
	var total := 0
	for one in points:
		total += one
	return total
