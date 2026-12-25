shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// Büyünün zerreleri: tek ağdaki kareler, yerleri yalnızca yaştan ve saatten hesaplanır. Bir öbek bir çizim çağrısıdır.
#include "res://src/game/magic/magic.gdshaderinc"
// Renkler doğrusal gelir (MagicKit.tone).
// MagicKit.Motion
const int BURST = 0;
const int RING = 1;
const int RISE = 2;
const int GATHER = 3;
const int JET = 4;
const int ORBIT = 5;
const int WAKE = 6;
const int FALL = 7;
// MagicKit.Grain
const int DOT = 0;
const int SPARK = 1;
const int SHARD = 2;
const int FLAKE = 3;
const int PUFF = 4;
const int FLAME = 5;
instance uniform vec4 core = vec4(1.0);
instance uniform vec4 rim = vec4(1.0);
// Tek seferlikte geçen ömür; eksiyse süreklidir ve TIME ile döner.
instance uniform float age = -1.0;
instance uniform float amount = 24.0;
instance uniform float wide = 1.0;
instance uniform float reach = 1.0;
instance uniform float size = 0.1;
instance uniform float pace = 1.0;
instance uniform float half_arc = 3.1416;
instance uniform float seed = 0.0;
instance uniform int motion = 0;
instance uniform int grain_kind = 0;
uniform sampler2D flames : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D smoke : source_color, filter_linear_mipmap, repeat_disable;
varying float life;
varying flat float own;

vec3 place(float t, vec3 luck, float id) {
	float turn = (luck.x * 2.0 - 1.0) * half_arc;
	vec3 out_way = vec3(sin(turn), 0.0, -cos(turn));
	if (motion == BURST) {
		vec3 way = normalize(out_way * (0.35 + luck.y) + vec3(0.0, 0.25 + luck.z, 0.0));
		return way * wide * (0.4 + 0.6 * luck.y) * (1.0 - pow(1.0 - t, 3.0)) - vec3(0.0, reach * t * t, 0.0);
	}
	if (motion == RING) {
		return out_way * wide * (0.25 + 0.75 * (1.0 - pow(1.0 - t, 2.5)) * (0.8 + 0.2 * luck.y)) + vec3(0.0, reach * luck.z * sin(t * 2.4), 0.0);
	}
	if (motion == RISE || motion == FALL) {
		float up = motion == RISE ? t : 1.0 - t;
		vec3 sway = vec3(sin(t * 5.0 + id), 0.0, cos(t * 4.0 + id * 1.7)) * 0.12;
		return out_way * wide * sqrt(luck.y) + sway * wide + vec3(0.0, reach * up * (0.6 + 0.4 * luck.z), 0.0);
	}
	if (motion == GATHER) {
		vec3 from = normalize(vec3(out_way.x, luck.z * 2.0 - 0.8, out_way.z));
		float in_part = pow(1.0 - t, 1.6);
		float swirl = in_part * 1.8;
		from.xz = mat2(vec2(cos(swirl), sin(swirl)), vec2(-sin(swirl), cos(swirl))) * from.xz;
		return from * wide * in_part;
	}
	if (motion == JET) {
		float along = reach * t * (0.8 + 0.2 * luck.y);
		float lean = turn * (0.85 + 0.15 * sin(TIME * 5.0 + id));
		return vec3(sin(lean) * along, (luck.z - 0.45) * 0.22 * along + 0.25 * t * t, -cos(lean) * along);
	}
	if (motion == ORBIT) {
		float spin = luck.x * TAU + TIME * 2.6 * pace;
		return vec3(sin(spin) * wide, reach * (luck.z - 0.5) + 0.04 * sin(TIME * 5.0 + id), cos(spin) * wide);
	}
	// WAKE: +Z'ye, merminin gerisine.
	return vec3((luck.x - 0.5) * wide * (0.4 + t), (luck.y - 0.5) * wide * (0.4 + t) - 0.15 * t * t, reach * t);
}

void vertex() {
	float id = UV2.x;
	own = chance(id * 1.37 + seed);
	vec3 luck = vec3(own, chance(id * 2.71 + seed + 4.0), chance(id * 3.93 + seed + 9.0));
	bool is_loop = age < 0.0;
	life = is_loop ? fract(TIME * pace * (0.75 + 0.5 * luck.z) + luck.y) : clamp(age * (1.0 + 0.45 * luck.z), 0.0, 1.0);
	vec3 at = (MODELVIEW_MATRIX * vec4(place(life, luck, id), 1.0)).xyz;
	float grow = size * (0.6 + 0.8 * luck.z);
	float turn = grain_kind == PUFF || grain_kind == SHARD || grain_kind == FLAKE ? own * TAU + life * (own - 0.5) * 4.0 : 0.0;
	vec2 up = vec2(-sin(turn), cos(turn));
	float stretch = 1.0;
	if (grain_kind == SPARK || (grain_kind == FLAME && motion == JET)) {
		vec2 dash = (at - (MODELVIEW_MATRIX * vec4(place(max(0.0, life - 0.04), luck, id), 1.0)).xyz).xy;
		up = length(dash) > 0.0005 ? normalize(dash) : up;
		stretch = grain_kind == SPARK ? 3.2 : 1.35;
	}
	if (grain_kind == PUFF || motion == JET) {
		grow *= 0.45 + 1.1 * life;
	} else if (motion == GATHER) {
		grow *= 0.4 + 0.6 * sin(life * PI);
	} else if (motion != ORBIT) {
		grow *= 1.0 - 0.7 * life * life;
	}
	if (id >= amount || life >= 1.0) { grow = 0.0; }
	vec2 corner = vec2(VERTEX.x, VERTEX.y * stretch) * grow;
	at.xy += up * corner.y + vec2(up.y, -up.x) * corner.x;
	VERTEX = at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float shown = motion == ORBIT ? 1.0 : smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.55, 1.0, life));
	float heat = 1.0 - smoothstep(0.0, 0.55, d);
	float cover = 1.0 - smoothstep(0.35, 1.0, d);
	vec3 tone = vec3(1.0);
	if (grain_kind == DOT) {
		cover = cover * cover + heat;
	} else if (grain_kind == SPARK) {
		cover = (1.0 - smoothstep(0.2, 0.5 - 0.3 * p.y * -1.0, abs(p.x))) * (1.0 - smoothstep(0.6, 1.0, abs(p.y)));
		heat = 1.0 - life * 0.8;
	} else if (grain_kind == SHARD) {
		float skew = abs(p.x) * 2.2 + abs(p.y);
		cover = 1.0 - smoothstep(0.86, 0.96, skew);
		heat = step(0.0, p.x) * 0.75 + 0.15;
	} else if (grain_kind == FLAKE) {
		float a = atan(p.y, p.x);
		float arm = 1.0 - smoothstep(0.1, 0.26, abs(sin(a * 3.0)) * d);
		cover = arm * (1.0 - smoothstep(0.75, 1.0, d));
		heat = 0.7;
	} else if (grain_kind == PUFF) {
		vec4 puff = texture(smoke, UV);
		tone = puff.rgb;
		cover = puff.a * 0.55;
		heat = (1.0 - life) * 0.6;
	} else {
		float frame = mod(floor(TIME * 14.0 + own * 16.0), 16.0);
		vec2 cell = vec2(mod(frame, 4.0), floor(frame / 4.0));
		vec4 fire = texture(flames, (cell + clamp(UV, 0.01, 0.99)) * 0.25);
		// Dokunun kendi sıcaklığı, büyünün renklerine çevrilir.
		heat = smoothstep(0.14, 0.72, fire.g);
		cover = fire.a;
	}
	ALBEDO = mix(rim.rgb, core.rgb, clamp(heat, 0.0, 1.0)) * tone;
	ALPHA = clamp(cover, 0.0, 1.0) * shown * core.a;
}
