class_name MagicLook
extends RefCounted
## Yeteneğin görünüşü: elementi ve iki rengi. Efektin biçimi buradan, ölçüsü ve süresi kuraldan gelir (B20, S.A1).

## magic.gdshaderinc'teki numaralarla aynı sırada.
enum Element { STEEL, EARTH, FIRE, FROST, STORM, WIND, LIFE, LIGHT, SPIRIT, SHADOW, VENOM, BLOOD }

## Element -> [sıcak renk, kenar rengi, zerre biçimi]. 1'in üstü zengin görünümde ışır.
const PALETTE: Dictionary[Element, Array] = {
	Element.STEEL: [Color(1.0, 0.97, 0.88), Color(0.55, 0.58, 0.62), MagicKit.Grain.SPARK],
	Element.EARTH: [Color(0.6, 0.51, 0.41), Color(0.16, 0.125, 0.1), MagicKit.Grain.SHARD],
	Element.FIRE: [Color(1.9, 1.45, 0.85), Color(0.92, 0.47, 0.17), MagicKit.Grain.FLAME],
	Element.FROST: [Color(1.15, 1.35, 1.45), Color(0.4, 0.58, 0.74), MagicKit.Grain.SHARD],
	Element.STORM: [Color(1.9, 1.85, 2.5), Color(0.5, 0.46, 0.84), MagicKit.Grain.SPARK],
	Element.WIND: [Color(0.92, 1.05, 0.96), Color(0.54, 0.65, 0.6), MagicKit.Grain.SPARK],
	Element.LIFE: [Color(1.0, 1.25, 0.88), Color(0.36, 0.58, 0.36), MagicKit.Grain.DOT],
	Element.LIGHT: [Color(1.55, 1.38, 1.0), Color(0.74, 0.58, 0.33), MagicKit.Grain.DOT],
	Element.SPIRIT: [Color(1.4, 1.27, 1.65), Color(0.47, 0.38, 0.68), MagicKit.Grain.DOT],
	Element.SHADOW: [Color(0.44, 0.38, 0.56), Color(0.12, 0.1, 0.17), MagicKit.Grain.PUFF],
	Element.VENOM: [Color(0.98, 1.1, 0.55), Color(0.36, 0.43, 0.18), MagicKit.Grain.DOT],
	Element.BLOOD: [Color(1.35, 0.72, 0.55), Color(0.52, 0.13, 0.11), MagicKit.Grain.DOT],
}
## Hasar türünün elementi.
const BY_TYPE: Dictionary[String, Element] = {
	"slash": Element.STEEL, "pierce": Element.STEEL, "blunt": Element.EARTH, "fire": Element.FIRE, "cold": Element.FROST,
	"lightning": Element.STORM, "wind": Element.WIND, "essence": Element.SPIRIT,
}
## Hasar türünden anlaşılmayanlar.
const NAMED: Dictionary[String, Element] = {
	"life_tether": Element.LIFE, "life_wave": Element.LIFE, "renewal": Element.LIFE, "elixir_flask": Element.LIFE, "sanctuary": Element.LIGHT,
	"call_herald": Element.LIGHT, "shield_call": Element.LIGHT, "riposte": Element.LIGHT, "break_free": Element.LIGHT,
	"shadow_step": Element.SHADOW, "shadow_gate": Element.SHADOW, "hush": Element.SHADOW, "smoke": Element.SHADOW, "venom_cut": Element.VENOM,
	"plague_bolt": Element.VENOM, "raise_dead": Element.VENOM, "call_wraith": Element.SPIRIT, "call_demon": Element.BLOOD,
	"frenzy": Element.BLOOD, "turret": Element.EARTH, "barricade": Element.EARTH, "call_hound": Element.EARTH,
	"regent_stance": Element.LIGHT, "gate_ward": Element.LIGHT, "forge_crack": Element.FIRE, "black_rock": Element.EARTH,
}
## Şişedeki sıvı iyileştirse de suyun rengindedir: ıslatır.
const FLASK: Array[Color] = [Color(0.95, 1.3, 1.22), Color(0.3, 0.52, 0.5)]

var element := Element.STEEL
var core := Color.WHITE
var rim := Color.WHITE
var grain := MagicKit.Grain.DOT

static var _made: Dictionary[String, MagicLook] = {}


## null: ok, kuşatma mermisi, fırlatılan silah.
static func of(ability: AbilityDef) -> MagicLook:
	if ability == null:
		return plain(Element.EARTH)
	if _made.has(ability.key):
		return _made[ability.key]
	var look := make(element_of(ability))
	if ability.key == "elixir_flask":
		look.core = FLASK[0]
		look.rim = FLASK[1]
	_made[ability.key] = look
	return look


static func element_of(ability: AbilityDef) -> Element:
	if NAMED.has(ability.key):
		return NAMED[ability.key]
	return BY_TYPE[ability.hit.damage_type] if ability.hit else Element.SPIRIT


static func plain(element: Element) -> MagicLook:
	var key := "#%d" % element
	if not _made.has(key):
		_made[key] = make(element)
	return _made[key]


static func make(element: Element) -> MagicLook:
	var look := MagicLook.new()
	look.element = element
	look.core = PALETTE[element][0]
	look.rim = PALETTE[element][1]
	look.grain = PALETTE[element][2]
	return look


## Işık saçan elementler; toprak, çelik, gölge ve zehir çevresini aydınlatmaz.
func is_bright() -> bool:
	return element in [Element.FIRE, Element.FROST, Element.STORM, Element.LIFE, Element.LIGHT, Element.SPIRIT, Element.BLOOD]


## Işığın rengi: kenar renginin parlağı.
func glow() -> Color:
	var color := rim.lerp(core, 0.4)
	return Color(color / maxf(color.r, maxf(color.g, color.b)), 1.0)
