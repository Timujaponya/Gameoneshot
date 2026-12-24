class_name Census
extends RefCounted
## Dünyanın nüfusu: hesap başına tek karakter, herkese benzersiz ve kalıcı bir ad (B8 Tek karakter).

## Karakter numaraları iki aralıktadır: ilki yaratık numaralarının altında, ikincisi hepsinin üstünde.
## Sonu, olay paketindeki işaretli 16 bitin en büyüğüdür.
const HIGH_FIRST := 10000
const HIGH_LAST := 32767


## Bu numara bir oyuncu karakterinin mi; yaratık, muhafız ve öteki kurulan savaşçılarınki değildir.
static func is_player(number: int) -> bool:
	return number > 0 and number < Creatures.FIRST_ID or number >= HIGH_FIRST and number <= HIGH_LAST


## Hiçbir karakterin taşımadığı en küçük numara; hepsi doluysa 0.
static func free_number(world: GameWorld) -> int:
	var taken: Dictionary[int, bool] = {}
	for player in everyone(world):
		taken[player.number] = true
	for number in range(1, Creatures.FIRST_ID):
		if not taken.has(number):
			return number
	for number in range(HIGH_FIRST, HIGH_LAST + 1):
		if not taken.has(number):
			return number
	return 0


static func everyone(world: GameWorld) -> Array[WorldPlayer]:
	var all: Array[WorldPlayer] = []
	all.assign(world.players.values() + world.away.values())
	return all


## Hesabın bu dünyada adı konmuş bir karakteri var mı. Aşama 8'den önceki karakterlerin adı yoktur.
static func has_character(world: GameWorld, account: String) -> bool:
	var player := world.find_account(account) if account else null
	return player != null and player.sheet != null


## Bu adı taşıyan; benzer yazılışlar aynı sayılır. Yoksa null.
static func named(world: GameWorld, name: String) -> WorldPlayer:
	var key := CharacterSheet.alike(name)
	for player in everyone(world):
		if player.sheet and CharacterSheet.alike(player.sheet.name) == key:
			return player
	return null


static func refusal(world: GameWorld, account: String, sheet: CharacterSheet, balance: Node) -> CharacterSheet.Refusal:
	var problem := sheet.problem(balance)
	if problem != CharacterSheet.Refusal.NONE:
		return problem
	var key := CharacterSheet.alike(sheet.name)
	for player in everyone(world):
		if player.account != account and player.sheet and CharacterSheet.alike(player.sheet.name) == key:
			return CharacterSheet.Refusal.NAME_TAKEN
	return CharacterSheet.Refusal.NONE
