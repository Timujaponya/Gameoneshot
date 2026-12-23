class_name ItemDef
extends RefCounted
## Bir eşya türünün değişmeyen değerleri.

enum Slot { NONE = -1, WEAPON, HEAD, TORSO, ARMS, LEGS }

const SLOT_KEYS: Array[String] = ["weapon", "head", "torso", "arms", "legs"]

## 1'den başlar; 0 "eşya yok" demektir. Kalıcı kayıtta key kullanılmalıdır, numara sürümle değişebilir.
var id := 0
var key := ""
var name := ""
var slot := Slot.NONE
var weapon := ""
var damage_factor := 1.0
var armor := 0.0
var material := ""
var weight := 0.0
## Sargının bir bölge yarasını azalttığı miktar; 0 ise tedavi eşyası değildir.
var heals_wound := 0.0


func is_wearable() -> bool:
	return slot != Slot.NONE
