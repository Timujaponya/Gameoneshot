class_name Relations
extends RefCounted
## İki savaşçının birbirine ne olduğu; yalnızca durumlarına bakar. CombatWorld de istemci de bunu kullanır.


## Çağrının sahibi; çağrı değilse kendisi.
static func lord_of(s: FighterState) -> int:
	return s.master if s.master != 0 else s.id


## Kendisi, çağrıları ve partisi. Yaratıklar kendi aralarında dosttur.
static func is_friend(a: FighterState, b: FighterState) -> bool:
	return lord_of(a) == lord_of(b) or a.party != 0 and a.party == b.party
