class_name CombatInput
extends RefCounted
## Bir savaşçının tek adımlık girdisi. Ağdan gönderilecek tek şey budur (TECH.md).
## Kamera bilgisi taşımaz: yalnızca karakterin dönmek istediği yön vardır (4.1-4).

## SPECIAL yalnızca yaratıkların özel saldırısıdır; oyuncudan kabul edilmez (NetCodec.ALL_BUTTONS).
enum Press { LIGHT = 1, HEAVY = 2, DODGE = 4, BLOCK = 8, PARRY = 16, SPRINT = 32, JUMP = 64, SPECIAL = 128, INTERACT = 256, FINISH = 512, RITUAL = 1024,
	SKILL_1 = 2048, SKILL_2 = 4096, SKILL_3 = 8192, SKILL_4 = 16384, SKILL_5 = 32768, SWAP = 65536, FOCUS = 131072,
	KICK = 262144, GRAPPLE = 524288, THROW = 1048576,
	## Bağlama ve sürükleme (B9): dünya kuralıdır, savaş adımı bakmaz.
	SEIZE = 2097152 }

## AbilityBook.Slot sırasıyla.
const SKILLS: Array[Press] = [Press.SKILL_1, Press.SKILL_2, Press.SKILL_3, Press.SKILL_4, Press.SKILL_5]

## Dünya düzleminde (x, z) istenen hareket; uzunluğu en çok 1.
var move := Vector2.ZERO
## Karakterin dönmek istediği yön, radyan. 0 = -Z, artı = sola.
var aim_yaw := 0.0
## Basılı tutulan Press bitleri.
var buttons := 0
## SPECIAL'in başlattığı saldırı (FighterDef.moves); -1 ise türün özel saldırısı. Yalnızca yaratık beyni yazar, ağdan gelmez.
var choice := -1


func holds(button: Press) -> bool:
	return buttons & button != 0
