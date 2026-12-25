shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Silahla biçilen yay: soldan sağa döner, ucu yeteneğin yarıçapındadır. UV.x yay boyunca, UV.y içten dışa.
#include "res://src/game/magic/magic.gdshaderinc"
// Renkler doğrusal gelir (MagicKit.tone).
instance uniform vec4 core = vec4(1.0);
instance uniform vec4 rim = vec4(1.0);
instance uniform float age = 0.0;
instance uniform float half_arc = 1.0;
instance uniform float wide = 1.0;
// Yayın dönüşünün ömürdeki payı; kalanında iz söner.
instance uniform float swing = 0.5;
instance uniform float inner = 0.45;
instance uniform float seed = 0.0;

void vertex() {
	float turn = mix(-half_arc, half_arc, UV.x);
	float r = mix(inner, 1.0, UV.y) * wide;
	float lift = 0.12 * sin(UV.x * PI) * (1.0 - UV.y);
	VERTEX = vec3(sin(turn) * r, lift, -cos(turn) * r);
}

void fragment() {
	float head = min(1.0, age / swing);
	float behind = head - UV.x;
	float length_left = mix(0.75, 0.35, smoothstep(swing, 1.0, age));
	float trail = step(0.0, behind) * (1.0 - smoothstep(0.0, length_left, behind));
	float rough = grain(vec2(UV.y * 11.0 + seed, UV.x * 3.0));
	float lip = smoothstep(0.8, 0.97, UV.y) * (1.0 - smoothstep(0.985, 1.0, UV.y));
	float body = smoothstep(0.0, 0.85, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y)) * (0.35 + 0.65 * rough);
	ALBEDO = mix(rim.rgb, core.rgb, clamp(lip + trail * trail * 0.5, 0.0, 1.0));
	ALPHA = clamp(body * 0.6 + lip, 0.0, 1.0) * trail * smoothstep(0.0, 0.07, UV.x) * core.a * (1.0 - smoothstep(swing, 1.0, age));
}
