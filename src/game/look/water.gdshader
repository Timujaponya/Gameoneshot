shader_type spatial;
// Gölet ve akarsu yüzü: kıyıda sığ ve saydam, ortada koyu; kıyıya ve suya giren her şeye ince köpük oturur.
// Derinlik ekrandaki zeminden okunur, bu yüzden kıyıyı arazinin kendisi çizer.
#include "res://src/game/look/land.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.045, 0.085, 0.09);
uniform vec3 shallow : source_color = vec3(0.16, 0.2, 0.155);
uniform vec3 foam : source_color = vec3(0.5, 0.54, 0.51);
// Akıntının hızı, m/sn; UV metredir ve y akış yönüdür. 0 ise durgun su, dalgayı rüzgâr sürer.
uniform float flow = 0.0;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 world_at;

void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float swell(vec2 p) {
	vec2 drift = flow > 0.0 ? vec2(0.0, -TIME * flow) : look_wind * TIME * 0.02 + TIME * vec2(0.05, 0.03);
	vec2 cross_drift = flow > 0.0 ? drift * 0.7 : -drift.yx * 0.8;
	return texture(paint, (p + drift) * 0.16).r * 0.6 + texture(paint, (p.yx + cross_drift.yx) * 0.37).g * 0.4;
}

void fragment() {
	vec2 p = flow > 0.0 ? UV : world_at.xz;
	float raw = texture(depth_map, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 bed = back.xyz / back.w;
	float depth = max(0.0, dot(VERTEX - bed, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));

	float here = swell(p);
	float step_m = 0.06;
	vec2 slope = vec2(swell(p + vec2(step_m, 0.0)) - here, swell(p + vec2(0.0, step_m)) - here) / step_m;
	float chop = 0.1 + 0.012 * min(length(look_wind), 12.0) + 0.1 * look_wet + (flow > 0.0 ? 0.08 : 0.0);
	// Uzakta küçük dalga titrer; düzleşir.
	chop /= 1.0 + length(VERTEX) * 0.03;
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x * chop, 1.0, -slope.y * chop, 0.0)).xyz);

	float into = smoothstep(0.0, 0.75, depth);
	vec3 color = mix(shallow, deep, into) * mix(0.8, 1.25, here);
	float ragged = texture(paint, p * 0.55 + vec2(TIME * 0.02, -TIME * flow * 0.55)).b;
	float edge = (1.0 - smoothstep(0.01, 0.1 + 0.03 * sin(TIME * 0.9 + p.x * 0.7), depth)) * smoothstep(0.42, 0.68, ragged);
	ALBEDO = mix(color, foam, edge * 0.55);
	ROUGHNESS = mix(0.1, 0.7, edge);
	SPECULAR = 0.55;
	ALPHA = clamp(mix(0.4, 0.94, into) + edge * 0.4, 0.0, 1.0) * smoothstep(0.0, 0.03, depth);
}
