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
## Zırhın hareket cezası payı (B3 Kaçış); taşınan ağırlık kg'dır.
var weight := 0.0
var kg := 0.0
## Çantada kapladığı kareler.
var grid := Vector2i.ONE
var stack := 1
## Temel değer; fiyatlar bundan çıkar (B11).
var value := 0
## Sağlam eşyanın dayanıklılık puanı; 0 ise aşınmaz (4.1-3).
var toughness := 0.0
## Hızlandırdığı toplama işi ("mining"), yoksa boş.
var tool := ""
## Kalitesinin artırılabildiği yer.
var station := ""
## Sargının bir bölge yarasını azalttığı miktar; 0 ise tedavi eşyası değildir.
var heals_wound := 0.0
## potions.kinds içindeki ad.
var potion := ""
## Arazide acil onarım yapar (9.57).
var repairs := false
## Kuşanınca eklenen sıcaklık, °C (B17 Sıcaklık).
var warmth := 0.0
## Kullanınca kamp kurar (10.12).
var pitches := false
## Kullanınca kurulan kuşatma aracı (SiegeEngine.KEYS), yoksa boş (9.59).
var engine := ""
## Kuşatma aracına işlenen koruma mührü mü (9.62).
var wards := false
## Hangi atışa takılır: "arrow" yaya, "bolt" arbalete (9.32); mermi değilse boş.
var ammo := ""

## Üstüne harita çizilir (10.2).
var is_parchment := false
## Taşıyan, yönünü ve yerini daha iyi bilir (10.3).
var is_compass := false
## Kurulunca halat ya da köprü olur: Rigs.KEYS (10.10); yoksa boş.
var rig := ""
## Taşıyan izini silebilir ya da ters basabilir (10.8).
var hides_trail := false
## Zindan özü mü: durability enerjisi, ceiling bütünlüğüdür (B7, B18).
var opens_dungeon := false
## Kullanınca öğreten planın tarifi (B12), yoksa boş.
var teaches := ""
## Bağlanmamış efsanevi öz mü (B10).
var is_legend := false


func is_ammo() -> bool:
	return not ammo.is_empty()


func is_wearable() -> bool:
	return slot != Slot.NONE


func wears_out() -> bool:
	return toughness > 0.0
