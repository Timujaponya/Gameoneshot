// Arazinin haritaları ve havanın ortak sayıları (LookLand, LookAir yazar). Bütün yüzeyler aynı yeri aynı biyomda görür.
// look_land: rgba bataklık, bozkır, dağ, volkanik payı; kalanı orman. look_wear: 0.5 üstü basılmış yer.
global uniform sampler2D look_land;
global uniform sampler2D look_height;
global uniform sampler2D look_wear;
// Haritanın yarı genişliği; 0 ise harita yoktur (antrenman, giriş ekranı).
global uniform float look_edge;
global uniform float look_wet;
global uniform float look_snow;
global uniform float look_dry;
global uniform vec2 look_wind;

const float LAND_STEP = 2.0;

// Haritanın dışı (Inner Domain, kapalı zindan) çatı altıdır: orman sayılır, yağmur ve kar düşmez.
bool is_outdoors(vec2 p) { return look_edge > 0.0 && max(abs(p.x), abs(p.y)) < look_edge; }

vec4 land_at(vec2 p) {
	if (!is_outdoors(p)) { return vec4(0.0); }
	vec2 count = vec2(textureSize(look_land, 0));
	vec2 at = clamp((p + look_edge) / LAND_STEP, vec2(0.0), count - 1.001);
	ivec2 cell = ivec2(at);
	vec2 into = fract(at);
	return mix(mix(texelFetch(look_land, cell, 0), texelFetch(look_land, cell + ivec2(1, 0), 0), into.x),
			mix(texelFetch(look_land, cell + ivec2(0, 1), 0), texelFetch(look_land, cell + ivec2(1, 1), 0), into.x), into.y);
}

// Zemin ağının üçgeniyle aynı yükseklik: ot havada durmaz.
float height_at(vec2 p) {
	vec2 count = vec2(textureSize(look_height, 0));
	vec2 at = clamp((p + look_edge) / LAND_STEP, vec2(0.0), count - 1.001);
	ivec2 cell = ivec2(at);
	vec2 into = fract(at);
	float right = texelFetch(look_height, cell + ivec2(1, 0), 0).r;
	float down = texelFetch(look_height, cell + ivec2(0, 1), 0).r;
	if (into.x + into.y < 1.0) {
		float here = texelFetch(look_height, cell, 0).r;
		return here + into.x * (right - here) + into.y * (down - here);
	}
	float across = texelFetch(look_height, cell + ivec2(1, 1), 0).r;
	return across + (1.0 - into.x) * (down - across) + (1.0 - into.y) * (right - across);
}

// Basılmışlık, metre: artı ise yol ya da meydan.
float trodden_at(vec2 p) {
	if (look_edge <= 0.0) { return 1.2; }
	vec2 at = clamp(p + look_edge - 0.5, vec2(0.0), vec2(textureSize(look_wear, 0)) - 1.001);
	ivec2 cell = ivec2(at);
	vec2 into = fract(at);
	float worn = mix(mix(texelFetch(look_wear, cell, 0).r, texelFetch(look_wear, cell + ivec2(1, 0), 0).r, into.x),
			mix(texelFetch(look_wear, cell + ivec2(0, 1), 0).r, texelFetch(look_wear, cell + ivec2(1, 1), 0).r, into.x), into.y);
	return worn * 12.0 - 6.0;
}
