class_name MakerMark
extends RefCounted
## Üstadın yaptığı yüksek sınıf eşyadaki imza (B12 Sözleşmeler ve imza). Güç ya da değer katmaz; bir kez atılır, silinmez.

## Yapanın kalıcı numarası (WorldPlayer.number).
var maker := 0
## Yapanın imza sözü; olmayabilir.
var words := ""


static func of(player: WorldPlayer) -> MakerMark:
	var mark := MakerMark.new()
	mark.maker = player.number
	mark.words = player.motto if player.motto_state == WorldPlayer.Motto.ALLOWED else ""
	return mark


## Bu meslekte adını eşyaya yazacak kadar usta mı.
static func is_master(player: WorldPlayer, trade: String, book: SkillBook, balance: Node) -> bool:
	var skill := book.by_key(trade)
	return skill != null and player.growth.level(skill, book) >= int(balance.num("signature.master_level"))


## Mesleklerinden birinde usta mı; imza sözünü yalnızca ustalar yazar.
static func is_any_master(player: WorldPlayer, book: SkillBook, balance: Node) -> bool:
	return book.all.any(func(skill: SkillBook.Skill) -> bool: return skill.is_trade and is_master(player, skill.key, book, balance))
