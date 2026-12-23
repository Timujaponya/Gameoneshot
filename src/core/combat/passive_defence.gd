class_name PassiveDefence
extends RefCounted
## Bağlantısı kopan karakterin sınırlı pasif savunması (B9 Bağlantı kopması): olduğu yerde durur,
## baktığı yöne block tutar. Dönmez, kaçmaz, parry veya saldırı yapmaz.


static func think(me: FighterState) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	input.buttons = CombatInput.Press.BLOCK
	return input
