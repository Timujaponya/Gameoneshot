shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// Küre: kenarı parlak, ortası saydam zar ya da (fill 1) dolu çekirdek. Arkasındaki savaşçıyı gizlemez.
#include "res://src/game/magic/magic.gdshaderinc"
// Renkler doğrusal gelir (MagicKit.tone).
instance uniform vec4 core = vec4(1.0);
instance uniform vec4 rim = vec4(1.0);
// Tek seferlikte geçen ömür; eksiyse sürekli.
instance uniform float age = -1.0;
instance uniform float fill = 0.0;
instance uniform float seed = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float flow = cloud(vec2(atan(at.x, at.z) * 1.6, at.y * 2.6 - TIME * 0.7) + seed);
	float skin = pow(1.0 - facing, 2.2) * (0.75 + 0.5 * flow);
	float ball = smoothstep(0.0, 0.45, facing) * (0.75 + 0.5 * flow);
	float left = age < 0.0 ? 1.0 : (1.0 - age) * (1.0 - age);
	ALBEDO = mix(rim.rgb, core.rgb, mix(0.8 * smoothstep(0.3, 0.95, flow), smoothstep(0.35, 0.9, facing), fill));
	ALPHA = clamp(mix(skin, ball, fill), 0.0, 1.0) * core.a * left;
}
