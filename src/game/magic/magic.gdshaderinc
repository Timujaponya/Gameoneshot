// Büyü gölgelendiricilerinin ortak gürültüsü ve desen numaraları (MagicLook.Element ile aynı sıra).
const int STEEL = 0;
const int EARTH = 1;
const int FIRE = 2;
const int FROST = 3;
const int STORM = 4;
const int WIND = 5;
const int LIFE = 6;
const int LIGHT_ = 7;
const int SPIRIT = 8;
const int SHADOW = 9;
const int VENOM = 10;
const int BLOOD = 11;

float chance(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float chance2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(chance2(cell), chance2(cell + vec2(1.0, 0.0)), part.x),
			mix(chance2(cell + vec2(0.0, 1.0)), chance2(cell + vec2(1.0, 1.0)), part.x), part.y);
}

float cloud(vec2 p) { return grain(p) * 0.55 + grain(p * 2.1 + 7.3) * 0.3 + grain(p * 4.3 + 1.7) * 0.15; }
