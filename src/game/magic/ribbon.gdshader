shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// Kameraya dönük şerit: yıldırım, bağ ve mermi izi. Yerel -Z boyunca uzanır; UV.x boyu, UV.y eni.
#include "res://src/game/magic/magic.gdshaderinc"
// Renkler doğrusal gelir (MagicKit.tone).
// MagicKit.Weave
const int TAIL = 0;
const int BRAID = 1;
const int FORK = 2;
instance uniform vec4 core = vec4(1.0);
instance uniform vec4 rim = vec4(1.0);
instance uniform float age = 0.0;
instance uniform float reach = 1.0;
instance uniform float size = 0.1;
instance uniform float seed = 0.0;
instance uniform int weave = 0;

vec3 along(float u) {
	vec3 at = vec3(0.0, 0.0, -reach * u);
	if (weave == BRAID) {
		float open = sin(u * PI) * 0.14;
		float turn = u * reach * 2.2 - TIME * 7.0 + seed * PI;
		at += vec3(cos(turn), sin(turn), 0.0) * open;
	} else if (weave == FORK) {
		float jump = floor(TIME * 24.0) + seed * 17.0;
		float step_at = floor(u * 14.0 + 0.5);
		vec2 bend = vec2(chance(step_at + jump), chance(step_at * 1.7 + jump + 5.0)) - 0.5;
		at.xy += bend * sin(u * PI) * min(1.6, reach * 0.12);
	}
	return at;
}

void vertex() {
	float u = UV.x;
	vec3 here = (MODELVIEW_MATRIX * vec4(along(u), 1.0)).xyz;
	vec3 next = (MODELVIEW_MATRIX * vec4(along(min(u + 0.03, 1.0)), 1.0)).xyz;
	vec3 last = (MODELVIEW_MATRIX * vec4(along(max(u - 0.03, 0.0)), 1.0)).xyz;
	vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : here;
	vec3 side = normalize(cross(next - last, eye) + vec3(0.00001));
	// Uzakta bir pikselden incelmez.
	float thick = max(size, length(here) * 0.0018);
	if (weave == TAIL) { thick *= 1.0 - u * 0.85; } else if (weave == FORK) { thick *= 0.65 + 0.35 * sin(u * PI); }
	VERTEX = here + side * (UV.y - 0.5) * 2.0 * thick;
}

void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float heat = 1.0 - smoothstep(0.1, 0.5, d);
	float cover = heat + (1.0 - smoothstep(0.2, 1.0, d)) * 0.55;
	if (weave == TAIL) {
		cover *= pow(1.0 - UV.x, 1.4) * (0.6 + 0.4 * grain(vec2(UV.x * 9.0 - TIME * 8.0, UV.y * 2.0)));
		heat *= 1.0 - UV.x;
	} else if (weave == BRAID) {
		cover *= 0.6 + 0.6 * smoothstep(0.35, 0.8, grain(vec2(UV.x * reach * 1.6 - TIME * 5.0, seed * 7.0)));
	}
	ALBEDO = mix(rim.rgb, core.rgb, heat);
	ALPHA = clamp(cover, 0.0, 1.0) * core.a * (1.0 - age * age);
}
