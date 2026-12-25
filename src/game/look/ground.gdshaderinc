// Bütün biyomların zemini: örtü (yosun, çamur, kuru ot, kar, kül), basılınca çıkan toprak, dik yamaçta kaya, yağmurda
// birikinti. Kontrast düşük kalır (B20 Hiyerarşi).
#include "res://src/game/look/land.gdshaderinc"
uniform sampler2D maps[5] : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tones[5] : source_color;
#ifdef MAPPED
// Zemin dokularının kabartı haritaları (tex_ground_*_normal). Dizide hint_normal olmaz; haritası olmayan biyoma düz doku verilir.
uniform sampler2D bumps[5] : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
// Mağaranın üstündeki örtü: altındaki basılmış zemin ona geçmez.
instance uniform float covered = 0.0;
varying vec3 at;
varying vec4 share;
varying float up;

// Sıra: orman, bataklık, bozkır, dağ, volkanik. Örtünün koyu ve açık tonu, altındaki toprağın koyu ve açık tonu.
const vec3 COVER_LOW[5] = vec3[](vec3(0.024, 0.036, 0.017), vec3(0.017, 0.024, 0.013), vec3(0.088, 0.066, 0.030), vec3(0.30, 0.335, 0.38), vec3(0.027, 0.027, 0.029));
const vec3 COVER_HIGH[5] = vec3[](vec3(0.056, 0.064, 0.028), vec3(0.040, 0.049, 0.020), vec3(0.150, 0.112, 0.052), vec3(0.47, 0.50, 0.54), vec3(0.062, 0.060, 0.061));
const vec3 SOIL_LOW[5] = vec3[](vec3(0.034, 0.027, 0.021), vec3(0.022, 0.020, 0.014), vec3(0.070, 0.050, 0.031), vec3(0.070, 0.070, 0.072), vec3(0.016, 0.015, 0.015));
const vec3 SOIL_HIGH[5] = vec3[](vec3(0.075, 0.059, 0.044), vec3(0.050, 0.044, 0.030), vec3(0.128, 0.094, 0.060), vec3(0.135, 0.132, 0.130), vec3(0.044, 0.038, 0.036));
// Yağmur yağmazken de duran ıslaklık.
const float DAMP[5] = float[](0.22, 0.9, 0.0, 0.0, 0.0);

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	share = CUSTOM0;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

// Zeminin kabartısı. Eğim dokudan sabit aralıkla ölçülür; ekran türevi yakın planda çizgi çizer. İki örnek ayrı açıda
// durur ve sık yinelenmez; yoksa zeminde kumaş gibi düzenli bir desen çıkar.
float rise(vec2 p, float mud) {
	vec2 q = vec2(p.x * 0.55 + p.y * 0.83, p.y * 0.55 - p.x * 0.83) * 0.43 + 0.21;
	return mix(texture(paint, p * 0.29).g * 0.9 + texture(paint, q).g * 0.45, texture(paint, p * 0.29).b * 0.35 + texture(paint, q).b * 0.2, mud);
}

void fragment() {
	vec2 p = at.xz;
	vec3 wide = texture(paint, p * 0.021).rgb;
	vec3 mid = texture(paint, p * 0.13).rgb;
	vec3 fine = texture(paint, p * 0.55).rgb;
	float parts[5] = float[](max(0.0, 1.0 - dot(share, vec4(1.0))), share.r, share.g, share.b, share.a);
	// Biyomlar düz bir çizgide değil, lekeler hâlinde geçer.
	float whole = 0.0;
	for (int i = 0; i < 5; i++) {
		if (parts[i] > 0.004) {
			parts[i] *= exp2((texture(paint, p * 0.07 + float(i) * 0.37).g - 0.5) * 14.0);
			whole += parts[i];
		}
	}
	mat2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 near_x = dFdx(p);
	vec2 near_y = dFdy(p);
	float tread = mix(trodden_at(p), -5.0, covered);
	// Dik yamaçta örtü tutunmaz.
	float steep = smoothstep(0.86, 0.70, up + (mid.g - 0.5) * 0.25);
	float loose = smoothstep(-1.6, 2.2, tread + (mid.g - 0.5) * 7.0 + (fine.g - 0.5) * 2.0);
	vec3 color = vec3(0.0);
	float mud = 0.0;
	float water = 0.0;
	float snow = 0.0;
#ifdef MAPPED
	vec2 bump = vec2(0.0);
#endif
	for (int i = 0; i < 5; i++) {
		if (parts[i] <= 0.004) { continue; }
		float part = parts[i] / whole;
		// Karo tekrarı, döndürülmüş ikinci örnekle kırılır.
		vec3 one = textureGrad(maps[i], p * 0.25, near_x * 0.25, near_y * 0.25).rgb;
		vec3 two = textureGrad(maps[i], turned * p * 0.17, turned * near_x * 0.17, turned * near_y * 0.17).rgb;
		vec3 grain = mix(one, two, smoothstep(0.35, 0.65, mid.g)) / tones[i];
#ifdef MAPPED
		vec2 bump_one = textureGrad(bumps[i], p * 0.25, near_x * 0.25, near_y * 0.25).xy * 2.0 - 1.0;
		vec2 bump_two = textureGrad(bumps[i], turned * p * 0.17, turned * near_x * 0.17, turned * near_y * 0.17).xy * 2.0 - 1.0;
		// Dokunun yeşili yukarı, zeminin v'si aşağı bakar; ikinci örnek geri döndürülür.
		bump += part * mix(vec2(bump_one.x, -bump_one.y), vec2(bump_two.x, -bump_two.y) * turned, smoothstep(0.35, 0.65, mid.g));
#endif
		float light = dot(grain, vec3(0.33));
		float bare = max(loose, steep);
		if (i == 1) { bare = max(bare, smoothstep(0.60, 0.44, wide.g * 0.5 + mid.g * 0.5) * 0.95); }
		if (i == 3) {
			// Karın kalınlığı mevsimle ve yağışla değişir; inceyse altından taş görünür.
			float hold = look_snow * 1.25 - 0.15 + (wide.g - 0.5) * 0.9 + (mid.g - 0.5) * 0.6 - loose * 0.55 - steep * 0.9;
			bare = 1.0 - smoothstep(0.12, 0.42, hold);
			snow = part * (1.0 - bare);
		}
		// Külün dokusu griye çekilir; kumaş gibi kahverengi durmasın.
		if (i == 4) { grain = mix(vec3(light), grain, 0.3); }
		vec3 cover = mix(COVER_LOW[i], COVER_HIGH[i], wide.g) * mix(vec3(light), grain, i == 3 ? 0.2 : 0.5);
		// Kuru mevsimde yosun sararır.
		if (i < 3) { cover = mix(cover, dot(cover, vec3(0.4, 0.5, 0.1)) * vec3(1.5, 1.05, 0.5), look_dry * 0.55); }
		vec3 soil = mix(SOIL_LOW[i], SOIL_HIGH[i], mid.g * 0.6 + fine.r * 0.4) * mix(vec3(light), grain, 0.35);
		color += part * mix(cover, soil, bare);
		mud += part * bare;
		water += part * (i == 3 ? 0.35 * look_wet * bare : max(DAMP[i], look_wet)) * (1.0 - steep);
	}
	color *= mix(mix(0.75, 1.2, fine.g), mix(0.92, 1.06, fine.g), snow);

	float low = texture(paint, p * 0.085 + 0.37).g * 0.8 + mid.b * 0.2;
	// Yağmur çukurları örtünün altında da doldurur.
	float hollow = max(mud, look_wet * (1.0 - snow));
	float pool = water * hollow * smoothstep(0.42 + 0.07 * look_wet, 0.36 + 0.07 * look_wet, low);
	float damp = max(water * mud * smoothstep(0.5, 0.37, low), look_wet * 0.9 * (1.0 - snow));
	color *= mix(1.0, 0.55, damp);
	ALBEDO = mix(color, vec3(0.012, 0.012, 0.011), pool * 0.8);
	ROUGHNESS = mix(mix(0.95, 0.38, damp), 0.08, smoothstep(0.4, 0.9, pool));
	SPECULAR = mix(mix(0.2, 0.42, damp), 0.7, pool);
	float here = rise(p, mud);
	vec2 slope = vec2(rise(p + vec2(0.04, 0.0), mud), rise(p + vec2(0.0, 0.04), mud)) - here;
	vec3 lean = vec3(-slope.x, 0.0, -slope.y) / 0.04 * mix(0.1, 0.0, smoothstep(0.2, 0.7, pool)) * mix(1.0, 0.45, snow) * mix(1.0, 0.4, damp);
#ifdef MAPPED
	lean += vec3(bump.x, 0.0, bump.y) * (1.0 - smoothstep(0.2, 0.7, pool)) * mix(1.0, 0.45, snow);
#endif
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lean, 0.0)).xyz);
	AO = mix(mix(0.75, 1.0, smoothstep(0.2, 0.55, fine.g)), 1.0, snow * 0.7);
}
