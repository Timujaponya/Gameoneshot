shader_type spatial;
render_mode cull_disabled;
// Balık yeri: yüzeye vuran balıkların açtığı halkalar ve altta dönen gölgeleri. Bol yerde balık da halka da çoktur.
uniform float half_size = 1.3;
uniform int fish = 2;
// Balık oltadayken şamandıranın çevresinde art arda açılan parlak halkalar.
uniform bool is_bite = false;
uniform vec3 foam : source_color = vec3(0.72, 0.82, 0.8);
// Düz: aradeğerlenirse chance pikselden piksele başka sayı verir, halka parçalanır.
varying flat float own;

void vertex() { own = fract(NODE_POSITION_WORLD.x * 0.37 + NODE_POSITION_WORLD.z * 0.73); }

float chance(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * half_size;
	float light = 0.0;
	float shade = 0.0;
	if (is_bite) {
		float d = length(p);
		for (int i = 0; i < 3; i++) {
			float age = fract(TIME * 1.5 + float(i) / 3.0);
			light += (1.0 - smoothstep(0.0, max(0.09, fwidth(d) * 2.0), abs(d - age * half_size * 0.9))) * (1.0 - age);
		}
		light += 0.35 * (1.0 - smoothstep(0.1, 0.24 + 0.05 * sin(TIME * 23.0), d));
	}
	for (int i = 0; i < (is_bite ? 0 : fish); i++) {
		float k = float(i) + own * 7.0;
		float rings = i < 3 ? 1.0 : 0.0;
		float beat = TIME * 0.42 + chance(k) * 9.0;
		float age = fract(beat);
		float turn = chance(floor(beat) + k) * TAU;
		vec2 from = vec2(cos(turn), sin(turn)) * half_size * 0.26 * chance(floor(beat) * 1.7 + k);
		float d = length(p - from);
		float reach = age * half_size * 0.58;
		// Uzaktan bakınca halka bir pikselden incelmesin, yoksa kesik kesik görünür.
		float thick = max(0.06 + 0.03 * age, fwidth(d) * 1.6);
		for (int j = 0; j < 2; j++) {
			float at = reach - float(j) * 0.2;
			light += at > 0.0 ? (1.0 - smoothstep(0.0, thick, abs(d - at))) * (1.0 - age) * (j == 0 ? 0.8 : 0.4) * rings : 0.0;
		}
		// Gölge: gövde bir elips, kuyruk salınır.
		float way = i % 2 == 0 ? 1.0 : -1.0;
		float angle = TIME * 0.45 * way + k * 2.4;
		float ring = half_size * (0.34 + 0.2 * chance(k + 3.0));
		vec2 rel = p - vec2(cos(angle), sin(angle)) * ring;
		vec2 ahead = vec2(-sin(angle), cos(angle)) * way;
		vec2 body = vec2(dot(rel, ahead), dot(rel, vec2(-ahead.y, ahead.x)));
		body.y += 0.05 * sin(TIME * 5.0 + k) * smoothstep(0.05, -0.25, body.x);
		float torso = 1.0 - smoothstep(0.6, 1.1, length(body / vec2(0.2, 0.06)));
		float tail = step(-0.3, body.x) * step(body.x, -0.17) * (1.0 - smoothstep(0.0, 0.03, abs(body.y) - (-0.15 - body.x) * 0.5));
		shade = max(shade, max(torso, tail * 0.8));
	}
	light = min(light, 1.0);
	ALBEDO = mix(vec3(0.012, 0.02, 0.022), foam, light);
	ROUGHNESS = 0.35;
	ALPHA = max(light * (is_bite ? 0.95 : 0.6), shade * 0.5) * smoothstep(1.0, 0.85, length(p) / half_size);
}
