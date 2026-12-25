shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Yere düşen büyü izi: zemine serilen teker. q'nun boyu 1, kuralın kullandığı yarıçaptır; renk onun dışına taşmaz
// (B2 Okunabilirlik). Zeminin eğimi kenardaki sekiz yükseklikten gelir. Derinlik dokusu kullanılmaz: kenar yumuşatma
// açıkken bazı sürücülerde boş geliyor.
#include "res://src/game/magic/magic.gdshaderinc"
// Renkler doğrusal gelir (MagicKit.tone).
// İz, otun ve küçük tümseklerin altında kalmasın diye derinlikte bu kadar öne alınır, m.
const float LIFT = 0.4;
const int WAVE = 0;
const int GROUND = 1;
const int CHARGE = 2;
instance uniform vec4 core = vec4(1.0);
instance uniform vec4 rim = vec4(1.0);
// Kurulu alanın sınırı: dost düz, düşman dişli halka (B19). a 0 ise yok.
instance uniform vec4 edge = vec4(0.0);
instance uniform float is_foe = 0.0;
// WAVE'de geçen ömür, CHARGE'da dolan pay.
instance uniform float age = 0.0;
instance uniform float half_arc = 3.1416;
instance uniform float seed = 0.0;
instance uniform float wide = 1.0;
instance uniform int element = 0;
instance uniform int mode = 0;
// Kenarın ortaya göre yüksekliği, m: yerel -Z'den başlayıp +X'e dönen sekiz yön (MagicViews._settle).
instance uniform vec4 rise_a = vec4(0.0);
instance uniform vec4 rise_b = vec4(0.0);
varying vec2 spot;

float rise_of(int i) { return i < 4 ? rise_a[i] : rise_b[i - 4]; }

void vertex() {
	spot = VERTEX.xz;
	vec2 q = spot;
	float turn = fract(atan(q.x, -q.y) / TAU + 1.0) * 8.0;
	int from = int(floor(turn)) % 8;
	VERTEX.y += mix(rise_of(from), rise_of((from + 1) % 8), fract(turn)) * length(q) + 0.04;
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : normalize(at);
	vec4 near = PROJECTION_MATRIX * vec4(at - eye * min(LIFT, length(at) * 0.5), 1.0);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

// En yakın iki hücre merkezine uzaklık farkı: kristal ve kabuk çatlakları.
float facets(vec2 p) {
	vec2 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(y));
			float d = length(at + vec2(chance2(at), chance2(at + 31.7)) - p);
			if (d < first) { second = first; first = d; } else if (d < second) { second = d; }
		}
	}
	return second - first;
}

// Merkezden dışarı uzanan kırık çizgiler.
float rays(float angle, float r, float count, float jag) {
	float a = angle / TAU * count + (grain(vec2(r * 5.0, seed * 3.1 + floor(angle / TAU * count))) - 0.5) * jag;
	float id = mod(floor(a), count);
	float reach = 0.55 + 0.45 * chance(id + seed);
	float d = abs(fract(a) - 0.5) / count * TAU * r;
	return (1.0 - smoothstep(0.0, 0.035 * (1.15 - r) + 0.006, d)) * (1.0 - smoothstep(reach - 0.12, reach, r));
}

float line(float d, float thick) { return 1.0 - smoothstep(0.0, thick, abs(d)); }

// x: örtme, y: çekirdek rengin payı.
vec2 wave(vec2 q, float r, float angle) {
	float front = 1.0 - pow(1.0 - min(1.0, age * 1.7), 3.0);
	float left = 1.0 - smoothstep(0.35, 1.0, age);
	float inside = 1.0 - smoothstep(front - 0.02, front, r);
	float rough = cloud(q * wide * 1.6 + seed);
	if (element == EARTH) {
		float crack = rays(angle, r, 13.0, 1.1);
		float web = (1.0 - smoothstep(0.02, 0.09, facets(q * wide * 1.3 + seed))) * (1.0 - smoothstep(0.1, 0.55, r));
		float dust = line(r - front, 0.22) * rough * (1.0 - age);
		return vec2(max(max(crack, web) * inside * left, dust * 0.8), dust * 1.2);
	}
	if (element == FIRE || element == BLOOD) {
		float lick = smoothstep(0.3, 0.75, rough + 0.35 - abs(r - front * 0.92) * 2.2);
		float coal = smoothstep(0.52, 0.8, cloud(q * wide * 3.0 - seed)) * inside * left;
		return vec2(max(lick * (1.0 - age), max(coal, inside * 0.35 * left)), max(lick, coal) * (1.0 - age * 0.7));
	}
	if (element == FROST) {
		float cut = facets(q * wide * 1.9 + seed);
		float vein = 1.0 - smoothstep(0.02, 0.1, cut);
		float star = rays(angle, r, 17.0, 0.25);
		float ice = (0.16 + 0.4 * rough * rough + vein * (0.2 + 0.5 * rough) + star * 0.6) * inside;
		return vec2(ice * left + line(r - front, 0.08) * (1.0 - age), vein * 0.5 * rough + star * 0.8);
	}
	if (element == STORM) {
		float jump = floor(TIME * 22.0);
		vec2 bent = q * wide * 1.5 + vec2(grain(q * wide * 4.0 + jump), grain(q * wide * 4.0 - jump)) * 0.5;
		float fork = line(grain(bent + seed + jump * 0.37) - 0.5, 0.05) * step(age, 0.75);
		float burn = (1.0 - smoothstep(0.0, 0.75, r + rough * 0.3)) * left;
		return vec2(max(fork * inside, burn * 0.65), fork * 1.5);
	}
	if (element == WIND) {
		float turn = angle * 3.0 / TAU + r * 1.6 - age * 1.4;
		float streak = smoothstep(0.62, 0.9, grain(vec2(turn * 5.0, r * 9.0 + seed)));
		return vec2((streak * 0.8 + line(r - front, 0.12) * 0.6) * inside * (1.0 - age), streak);
	}
	if (element == LIFE || element == LIGHT_) {
		float rings = (line(r - front, 0.12 / max(wide, 1.0)) + line(r - front * 0.8, 0.06 / max(wide, 1.0)) * 0.6) * (0.45 + 0.9 * rough);
		float petal = smoothstep(0.45, 1.0, cos(angle * 8.0 + seed)) * smoothstep(0.1, 0.9, r) * inside * 0.45;
		return vec2((rings + petal + inside * 0.16) * (1.0 - age), rings);
	}
	if (element == SHADOW || element == VENOM) {
		float pool = 1.0 - smoothstep(front * 0.85 - 0.25, front, r + rough * 0.45);
		float bead = 1.0 - smoothstep(0.1, 0.3, facets(q * wide * 2.4 + seed));
		return vec2(pool * left * 0.85, element == VENOM ? bead * 0.8 : line(r + rough * 0.45 - front * 0.9, 0.12));
	}
	if (element == SPIRIT) {
		float wisp = line(r + (rough - 0.5) * 0.35 - front * 0.9, 0.16);
		return vec2((wisp + inside * 0.15) * (1.0 - age), wisp * wisp);
	}
	return vec2(line(r - front, 0.14) * rough * (1.0 - age), 0.3);
}

vec2 ground(vec2 q, float r, float angle) {
	float slow = cloud(q * wide * 1.4 + vec2(TIME * 0.12, -TIME * 0.09) + seed);
	float fade = 1.0 - smoothstep(0.75, 1.0, r);
	if (element == FIRE) {
		float vein = 1.0 - smoothstep(0.04, 0.2, facets(q * wide * 2.2 + seed));
		float beat = 0.6 + 0.4 * sin(TIME * 3.0 + slow * 9.0);
		return vec2((0.45 + vein * 0.5) * fade, vein * beat);
	}
	if (element == SHADOW || element == VENOM) {
		float ink = 1.0 - smoothstep(0.55, 0.95, r + slow * 0.35);
		return vec2(ink * 0.8, line(r + slow * 0.35 - 0.75, 0.12) * 0.7);
	}
	if (element == FROST) {
		float vein = 1.0 - smoothstep(0.02, 0.12, facets(q * wide * 2.6 + seed));
		return vec2((0.25 + 0.55 * vein) * fade, vein);
	}
	if (element == EARTH) { return vec2(rays(angle, r, 9.0, 1.4) * 0.9, 0.0); }
	if (element == LIFE || element == LIGHT_) {
		float beat = fract(TIME * 0.5);
		float ripple = line(r - beat, 0.06) * (1.0 - beat);
		float star = line(abs(sin(angle * 4.0 + TIME * 0.15)) * r - 0.52, 0.02) * step(r, 0.86);
		float inner = line(r - 0.88, 0.014);
		return vec2(0.1 + 0.08 * slow + ripple * 0.35 + star * 0.35 + inner * 0.5, ripple + inner);
	}
	return vec2(0.1 * slow, 0.0);
}

// Toplanan büyünün çemberi: dolan pay kadar çizilir, dönen parçalı halkalar.
vec2 charge(float r, float angle) {
	float drawn = step(fract(angle / TAU + 0.5), age);
	float thin = 0.035 / max(wide, 0.6);
	float outer = line(r - 0.95, thin) * drawn;
	float turn = angle + TIME * 0.9;
	float inner = line(r - 0.95 + thin * 5.0, thin * 0.7) * step(0.35, fract(turn * 6.0 / TAU));
	float marks = line(r - 0.95 + thin * 2.5, thin * 1.6) * step(0.8, fract((angle - TIME * 0.4) * floor(6.0 + wide * 6.0) / TAU));
	float glow = (1.0 - r) * 0.25 * age;
	return vec2((outer + (inner + marks) * smoothstep(0.1, 0.5, age) + glow) * 0.9, outer + marks);
}

void fragment() {
	vec2 q = spot;
	float r = length(q);
	float angle = atan(q.x, -q.y);
	if (r > 1.0 || abs(angle) > half_arc + 0.02) { discard; }
	vec2 paint = mode == WAVE ? wave(q, r, angle) : (mode == GROUND ? ground(q, r, angle) : charge(r, angle));
	float cover = clamp(paint.x, 0.0, 1.0) * core.a;
	vec3 color = mix(rim.rgb, core.rgb, clamp(paint.y, 0.0, 1.0));
	if (edge.a > 0.0) {
		float teeth = is_foe * 0.09 * abs(fract(angle * floor(wide * 5.0 + 3.0) / TAU) * 2.0 - 1.0);
		float thick = 0.09 / wide;
		float ring = smoothstep(1.0 - thick - teeth * 1.6, 1.0 - thick * 0.5 - teeth * 1.6, r) * edge.a;
		color = mix(color, edge.rgb, ring);
		cover = max(cover, ring);
	}
	float side = half_arc > 3.1 ? 1.0 : 1.0 - smoothstep(half_arc - 0.06, half_arc, abs(angle));
	ALBEDO = color;
	ALPHA = cover * side * (1.0 - smoothstep(0.98, 1.0, r));
}
