shader_type spatial;
// Vadinin zemini: yosunlu toprak, aşınmış çamur yol ve yağmur birikintisi. Kontrast düşük kalır (B20 Hiyerarşi).
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 map_tone : source_color;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
// Kasaba ortası (x, z) ve aşınmış alanın yarıçapı.
uniform vec3 town;
uniform vec2 road[6];
uniform float wet = 0.6;
varying vec3 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// Zeminin kabartısı. Eğim dokudan sabit aralıkla ölçülür; ekran türevi yakın planda çizgi çizer.
float rise(vec2 p, float mud) {
	float fine = texture(paint, p * 0.55).g;
	return mix(fine * 0.5 + texture(paint, p * 1.3).b * 0.12, texture(paint, p * 0.55).r * 0.4 + texture(paint, p * 0.13).b * 0.6 + texture(paint, p * 1.3).r * 0.12, mud);
}

void fragment() {
	vec2 p = at.xz;
	vec3 wide = texture(paint, p * 0.021).rgb;
	vec3 mid = texture(paint, p * 0.13).rgb;
	vec3 fine = texture(paint, p * 0.55).rgb;
	// Karo tekrarı, döndürülmüş ikinci örnekle kırılır.
	vec3 one = texture(map, p * 0.25).rgb;
	vec3 two = texture(map, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.17).rgb;
	vec3 grain = mix(one, two, smoothstep(0.35, 0.65, mid.g)) / map_tone;
	float light = dot(grain, vec3(0.33));

	float trodden = town.z - length(p - town.xy);
	float way = 1e3;
	for (int i = 0; i < 5; i++) { way = min(way, to_line(p, road[i], road[i + 1])); }
	trodden = max(trodden, 2.3 - way);
	float mud = smoothstep(-1.6, 2.2, trodden + (mid.g - 0.5) * 7.0 + (fine.g - 0.5) * 2.0);

	vec3 moss = mix(vec3(0.024, 0.036, 0.017), vec3(0.056, 0.064, 0.028), wide.g) * mix(vec3(light), grain, 0.5);
	vec3 soil = mix(vec3(0.034, 0.027, 0.021), vec3(0.075, 0.059, 0.044), mid.g * 0.6 + fine.r * 0.4) * mix(vec3(light), grain, 0.35);
	vec3 color = mix(moss, soil, mud) * mix(0.75, 1.2, fine.g);

	float low = texture(paint, p * 0.085 + 0.37).g * 0.8 + mid.b * 0.2;
	float pool = wet * mud * smoothstep(0.40, 0.35, low);
	float damp = wet * mud * smoothstep(0.5, 0.37, low);
	color *= mix(1.0, 0.55, damp);
	ALBEDO = mix(color, vec3(0.012, 0.012, 0.011), pool * 0.8);
	ROUGHNESS = mix(mix(0.95, 0.72, damp), 0.08, smoothstep(0.4, 0.9, pool));
	SPECULAR = mix(0.2, 0.5, pool);
	float here = rise(p, mud);
	vec2 slope = vec2(rise(p + vec2(0.025, 0.0), mud), rise(p + vec2(0.0, 0.025), mud)) - here;
	vec3 lean = vec3(-slope.x, 0.0, -slope.y) / 0.025 * mix(0.1, 0.0, smoothstep(0.2, 0.7, pool));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lean, 0.0)).xyz);
	AO = mix(0.75, 1.0, smoothstep(0.2, 0.55, here));
}
