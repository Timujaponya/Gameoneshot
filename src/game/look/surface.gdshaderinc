// Düz renkli modellerin yüzeyi: parça başına ton, fırça izi, damar, dipte kir, üst yüzde yosun (B20 Malzeme: mat, hafif boyanmış).
// COLOR.r parçanın rastgele tonu, COLOR.g parçanın uzun ekseni (0 x, 0.5 y, 1 z); ModelIslands yazar.
// Üst yüzü örten şey biyoma göredir: yosun, toz, kar, kül. Yağmurda yüzey koyulaşır ve parlar.
#include "res://src/game/look/land.gdshaderinc"
uniform vec3 tone : source_color;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float streak = 0.0;
// Parçaları kaynaşık modelde damarın ekseni; eksiyse COLOR.g geçer.
uniform float axis = -1.0;
uniform float relief = 1.0;
uniform float moss = 0.0;
// Parçadan parçaya ton farkı: sıva tek elden çıkmış görünsün diye kısılır.
uniform float patchy = 1.0;
// Üstünde kar tutması: yan yana dizilen kütüklerin sırtı tutmaz.
uniform float cling = 1.0;
#ifdef SWAY
uniform float sway = 0.09;
#endif
uniform float leaf = 0.0;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float ground_y = -1000.0;
// Dam altındaki yüzey: yağmur, kar ve yosun tutmaz.
instance uniform float roofed = 0.0;
varying vec3 at;
varying vec3 facing;
varying vec3 world_at;
varying vec4 share;
varying float open_sky;
varying vec3 axis_x;
varying vec3 axis_y;
varying vec3 axis_z;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * size;
	facing = NORMAL;
	axis_x = MODEL_MATRIX[0].xyz / size.x;
	axis_y = MODEL_MATRIX[1].xyz / size.y;
	axis_z = MODEL_MATRIX[2].xyz / size.z;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	share = land_at(world_at.xz);
	open_sky = is_outdoors(world_at.xz) ? 1.0 - roofed : 0.0;
#ifdef SWAY
	float reach = clamp(at.y * 0.12, 0.0, 1.0) * (0.7 + 0.09 * length(look_wind));
	vec3 push = vec3(sin(TIME * 0.9 + world_at.x * 0.35), 0.35 * sin(TIME * 2.3 + world_at.z * 1.9 + at.y), cos(TIME * 0.7 + world_at.z * 0.3));
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push) * sway * min(reach * reach, 2.5);
#endif
}

vec3 painted(vec3 p, vec3 w) {
	return texture(paint, p.zy).rgb * w.x + texture(paint, p.xz).rgb * w.y + texture(paint, p.xy).rgb * w.z;
}

// Kabartı yüzün baktığı eksenden okunur. Eğim sabit aralıkla ölçülür; ekran türevi yakın planda dokuma gibi çizgi çizer.
float rise(vec3 p, vec3 stretch, vec3 n) {
	vec3 a = abs(n);
	vec2 far = a.x > a.y && a.x > a.z ? p.zy * 0.35 : (a.y > a.z ? p.xz * 0.35 : p.xy * 0.35);
	vec3 q = p * stretch;
	vec2 near = a.x > a.y && a.x > a.z ? q.zy : (a.y > a.z ? q.xz : q.xy);
	vec3 close = texture(paint, near).rgb;
	return mix(texture(paint, far).r * 0.6 + close.g * 0.4, close.r * 0.5 + close.b * 0.5, streak);
}

void fragment() {
	vec3 w = pow(abs(normalize(facing)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float piece = mix(0.5, COLOR.r, patchy);
	vec3 p = at + piece * vec3(3.1, 5.7, 1.9);
	float lengthwise = axis < 0.0 ? COLOR.g : axis;
	vec3 along = lengthwise < 0.25 ? vec3(0.08, 1.0, 1.0) : (lengthwise < 0.75 ? vec3(1.0, 0.08, 1.0) : vec3(1.0, 1.0, 0.08));
	vec3 broad = painted(p * 0.35, w);
	vec3 stretch = mix(vec3(1.1), along * 2.6, streak);
	vec3 fine = painted(p * stretch, w);
	float height = mix(broad.r * 0.6 + fine.g * 0.4, fine.r * 0.5 + fine.b * 0.5, streak);
	vec3 color = tone * mix(0.72, 1.3, piece) * mix(0.62, 1.42, height);
	// Yer yer soğuk, yer yer sıcak ton.
	color *= mix(vec3(0.9, 0.98, 1.1), vec3(1.12, 1.0, 0.86), broad.g);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float worn = rough + (height - 0.5) * 0.22;
	float grown = moss * (1.0 - roofed) * smoothstep(0.35, 0.85, up.y + (broad.g - 0.5) * 0.9) * smoothstep(0.38, 0.62, broad.g * 0.6 + fine.b * 0.4);
	vec3 cap = mix(vec3(0.045, 0.058, 0.024), vec3(0.036, 0.046, 0.018), share.r);
	cap = mix(cap, vec3(0.140, 0.108, 0.066), share.g);
	cap = mix(cap, vec3(0.062, 0.060, 0.060), share.a);
	color = mix(color, cap * mix(0.6, 1.6, fine.g), grown * (1.0 - share.b));
	float white = share.b * open_sky * cling * smoothstep(0.45, 0.8, up.y + (broad.g - 0.5) * 0.5) * smoothstep(0.0, 0.35, look_snow * 1.2 - 0.25 + (broad.g - 0.5) * 0.8);
	color = mix(color, vec3(0.44, 0.47, 0.51) * mix(0.85, 1.1, fine.g), white);
	worn = mix(worn, 0.95, max(grown, white));
	float soaked = look_wet * open_sky * (1.0 - white) * smoothstep(-0.3, 0.6, up.y);
	color *= mix(1.0, 0.68, soaked);
	worn = mix(worn, worn * 0.5, soaked);
	float low = 1.0 - smoothstep(0.0, 0.85, world_at.y - ground_y + (broad.g - 0.5) * 0.7);
	color = mix(color, color * vec3(0.42, 0.36, 0.3), low * step(-900.0, ground_y));
	if (leaf > 0.0) {
		color *= mix(0.55, 1.5, smoothstep(-0.2, 0.9, up.y));
		BACKLIGHT = color * 1.4 * leaf;
	}
	ALBEDO = color;
	ROUGHNESS = clamp(worn, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.35;
	vec3 n = normalize(facing);
	float here = rise(p, stretch, n);
	vec3 slope = vec3(rise(p + vec3(0.012, 0.0, 0.0), stretch, n), rise(p + vec3(0.0, 0.012, 0.0), stretch, n), rise(p + vec3(0.0, 0.0, 0.012), stretch, n)) - here;
	slope = (slope - n * dot(slope, n)) / 0.012 * 0.03 * relief;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(axis_x * slope.x + axis_y * slope.y + axis_z * slope.z, 0.0)).xyz);
}
