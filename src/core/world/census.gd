class_name Census
extends RefCounted
## Dünyanın nüfusu: hesap başına tek karakter, herkese benzersiz ve kalıcı bir ad (B8 Tek karakter).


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
