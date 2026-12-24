shader_type spatial;
render_mode cull_disabled;
// Kısa ot: savaşçıyı ve yerdeki eşyayı örtmez (B2 Okunabilirlik).
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying float tall;
varying vec3 mixed;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	tall = UV.y;
	float gust = texture(paint, root.xz * 0.03 + TIME * vec2(0.035, 0.02)).g - 0.35;
	vec3 push = vec3(gust * 0.32 + 0.03 * sin(TIME * 3.0 + root.x * 4.0), 0.0, gust * 0.2);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push * tall * tall;
	float dry = texture(paint, root.xz * 0.045).g;
	vec3 tip = mix(vec3(0.055, 0.082, 0.03), vec3(0.14, 0.125, 0.052), smoothstep(0.48, 0.78, dry + INSTANCE_CUSTOM.r * 0.15));
	mixed = mix(vec3(0.016, 0.021, 0.01), tip, tall) * mix(0.7, 1.3, INSTANCE_CUSTOM.r);
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.35);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = mixed;
	BACKLIGHT = mixed * 0.9;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
