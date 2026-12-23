class_name CombatInput
extends RefCounted
## Bir savaşçının tek adımlık girdisi. Ağdan gönderilecek tek şey budur (TECH.md).
## Kamera bilgisi taşımaz: yalnızca karakterin dönmek istediği yön vardır (4.1-4).

## SPECIAL yalnızca yaratıkların özel saldırısıdır; oyuncudan kabul edilmez (NetCodec.ALL_BUTTONS).
enum Press { LIGHT = 1, HEAVY = 2, DODGE = 4, BLOCK = 8, PARRY = 16, SPRINT = 32, JUMP = 64, SPECIAL = 128, INTERACT = 256, FINISH = 512, RITUAL = 1024 }

## Dünya düzleminde (x, z) istenen hareket; uzunluğu en çok 1.
var move := Vector2.ZERO
## Karakterin dönmek istediği yön, radyan. 0 = -Z, artı = sola.
var aim_yaw := 0.0
## Basılı tutulan Press bitleri.
var buttons := 0


func holds(button: Press) -> bool:
	return buttons & button != 0
