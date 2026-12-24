shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Kısa ot: savaşçıyı ve yerdeki eşyayı örtmez (B2 Okunabilirlik). Kümeler kamerayla gezen karelerdedir; yükseklik, biyom
// ve basılmış yer arazi haritalarından okunur. INSTANCE_CUSTOM: r ton, g sıra (seyrelirken büyüğü önce kalkar), b boy.
#include "res://src/game/look/land.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform float reach = 58.0;
// Uzakta kalan pay.
uniform float thin = 0.45;
varying float tall;
varying vec3 mixed;

// Sıra: orman, bataklık, bozkır, dağ, volkanik. Sıklık, boy, dip, uç, kuruyken uç.
const float DENSITY[5] = float[](1.0, 0.5, 0.95, 0.22, 0.08);
const float SIZE[5] = float[](1.0, 1.08, 0.95, 0.75, 0.7);
const vec3 ROOT[5] = vec3[](vec3(0.016, 0.021, 0.010), vec3(0.014, 0.018, 0.009), vec3(0.050, 0.037, 0.016), vec3(0.060, 0.062, 0.055), vec3(0.012, 0.010, 0.010));
const vec3 TIP[5] = vec3[](vec3(0.055, 0.082, 0.030), vec3(0.060, 0.072, 0.026), vec3(0.200, 0.150, 0.062), vec3(0.200, 0.210, 0.190), vec3(0.052, 0.040, 0.036));
const vec3 DRY[5] = vec3[](vec3(0.140, 0.125, 0.052), vec3(0.110, 0.092, 0.042), vec3(0.270, 0.200, 0.095), vec3(0.260, 0.250, 0.210), vec3(0.075, 0.050, 0.040));

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec4 share = land_at(root.xz);
	float parts[5] = float[](max(0.0, 1.0 - dot(share, vec4(1.0))), share.r, share.g, share.b, share.a);
	float density = 0.0;
	float size = 0.0;
	vec3 deep = vec3(0.0);
	vec3 tip = vec3(0.0);
	vec3 dry_tip = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		density += parts[i] * DENSITY[i];
		size += parts[i] * SIZE[i];
		deep += parts[i] * ROOT[i];
		tip += parts[i] * TIP[i];
		dry_tip += parts[i] * DRY[i];
	}
	float lush = (textureLod(paint, root.xz * 0.027, 0.0).g - 0.5) * 2.4;
	float away = distance(CAMERA_POSITION_WORLD.xz, root.xz);
	density *= mix(1.0, thin, smoothstep(9.0, 20.0, away));
	float chance = fract(INSTANCE_CUSTOM.g * 7.31 + INSTANCE_CUSTOM.r * 3.17);
	bool grows = INSTANCE_CUSTOM.g < density && trodden_at(root.xz) < -1.0 + chance * 1.6 + lush * 2.0 && lush > chance * 0.7 - 0.45;
	float keep = grows && is_outdoors(root.xz) ? size * (1.0 + lush * 0.3) * (1.0 - smoothstep(reach - 10.0, reach, away)) : 0.0;
	tall = UV.y;
	// Rüzgâr sert estikçe ot yatar ve hızlı dalgalanır.
	float blow = length(look_wind);
	vec2 way = blow > 0.01 ? look_wind / blow : vec2(1.0, 0.0);
	float gust = textureLod(paint, root.xz * 0.03 - way * TIME * (0.02 + 0.006 * blow), 0.0).g - 0.35;
	float lean = gust * (0.2 + 0.045 * blow) + 0.012 * blow + 0.03 * sin(TIME * 3.0 + root.x * 4.0);
	vec3 local = (VERTEX - root) * keep;
	local.xz += way * clamp(lean, -0.2, 0.45) * tall * tall * min(keep, 1.0);
	VERTEX = vec3(root.x, height_at(root.xz), root.z) + local;
	float dry = textureLod(paint, root.xz * 0.045, 0.0).g + (look_dry - 0.3) * 0.5;
	tip = mix(tip, dry_tip, smoothstep(0.48, 0.78, dry + INSTANCE_CUSTOM.r * 0.15));
	// Islak ot sarı kalmaz.
	tip = mix(tip, deep * 3.0, look_wet * 0.35);
	tip = mix(tip, vec3(0.42, 0.45, 0.48), share.b * look_snow * 0.6);
	mixed = mix(deep, tip, tall) * mix(0.7, 1.3, INSTANCE_CUSTOM.r) * mix(1.0, 0.62, look_wet);
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.35);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = mixed;
	BACKLIGHT = mixed * 0.9;
	ROUGHNESS = mix(0.85, 0.38, look_wet);
	SPECULAR = mix(0.15, 0.4, look_wet);
}
