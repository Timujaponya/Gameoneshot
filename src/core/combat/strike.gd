class_name Strike
extends RefCounted
## Uygulanmayı bekleyen tek bir isabet: kılıçtan, yetenekten, mermiden ya da tuzaktan.

## Hasarı veren savaşçı.
var source := 0
## Darbenin geldiği yer: savunma yönü, sırt vuruşu ve itme buna göredir.
var origin := Vector3.ZERO
var attack: AttackDef
var contact: BladeSweep.Contact
## Gelişim ve silahtan gelen hasar payı.
var power := 1.0
## CombatEvent.ability: 0 silah, ARROW ok, gerisi yetenek.
var ability := 0
## Vuruş kılıçlaysa saldıran; parry onu sendeletir, engel onun savuruşunu durdurur.
var swing: FighterState
var projectile: Projectile
## Kaçışın dokunulmazlığı ve parry yalnızca anlık vuruşlara işler (B3 Kaçış).
var can_evade := true
## Patlama ve gökten inen etki zayıf nokta aramaz (9.25).
var can_crit := true
## Verilen hasarın bu payı vurana can olur.
var drain := 0.0


func can_parry() -> bool:
	return swing != null and not attack.is_area() or (projectile != null and projectile.engine == 0)
