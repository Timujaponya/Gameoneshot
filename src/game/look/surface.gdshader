shader_type spatial;
// Düz renkli modellerin yüzeyi: parça başına ton, fırça izi, damar, dipte kir, üst yüzde yosun (B20 Malzeme: mat, hafif boyanmış).
// COLOR.r parçanın rastgele tonu, COLOR.g parçanın uzun ekseni (0 x, 0.5 y, 1 z); ModelIslands yazar.
uniform vec3 tone : source_color;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float streak = 0.0;
uniform float relief = 1.0;
uniform float moss = 0.0;
uniform float sway = 0.0;
uniform float leaf = 0.0;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float ground_y = -1000.0;
varying vec3 at;
varying vec3 facing;
varying vec3 world_at;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * size;
	facing = NORMAL;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float reach = clamp(at.y * 0.12, 0.0, 1.0);
		vec3 push = vec3(sin(TIME * 0.9 + world_at.x * 0.35), 0.35 * sin(TIME * 2.3 + world_at.z * 1.9 + at.y), cos(TIME * 0.7 + world_at.z * 0.3));
		VERTEX += (inverse(mat3(MODEL_MATRIX)) * push) * sway * reach * reach;
	}
}

vec3 painted(vec3 p, vec3 w) {
	return texture(paint, p.zy).rgb * w.x + texture(paint, p.xz).rgb * w.y + texture(paint, p.xy).rgb * w.z;
}

vec3 bump(vec3 view, vec3 normal, float height, float strength) {
	vec3 dx = dFdx(view);
	vec3 dy = dFdy(view);
	vec3 r1 = cross(dy, normal);
	vec3 r2 = cross(normal, dx);
	float area = dot(dx, r1);
	vec3 slope = sign(area) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(abs(area) * normal - strength * slope);
}

void fragment() {
	vec3 w = pow(abs(normalize(facing)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float piece = COLOR.r;
	vec3 p = at + piece * vec3(3.1, 5.7, 1.9);
	vec3 along = COLOR.g < 0.25 ? vec3(0.08, 1.0, 1.0) : (COLOR.g < 0.75 ? vec3(1.0, 0.08, 1.0) : vec3(1.0, 1.0, 0.08));
	vec3 broad = painted(p * 0.35, w);
	vec3 fine = painted(p * mix(vec3(1.1), along * 2.6, streak), w);
	float height = mix(broad.r * 0.6 + fine.g * 0.4, fine.r * 0.5 + fine.b * 0.5, streak);
	vec3 color = tone * mix(0.72, 1.3, piece) * mix(0.62, 1.42, height);
	// Yer yer soğuk, yer yer sıcak ton.
	color *= mix(vec3(0.9, 0.98, 1.1), vec3(1.12, 1.0, 0.86), broad.g);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float worn = rough + (height - 0.5) * 0.22;
	float grown = moss * smoothstep(0.35, 0.85, up.y + (broad.g - 0.5) * 0.9) * smoothstep(0.38, 0.62, broad.g * 0.6 + fine.b * 0.4);
	color = mix(color, vec3(0.045, 0.058, 0.024) * mix(0.6, 1.6, fine.g), grown);
	worn = mix(worn, 0.95, grown);
	float low = 1.0 - smoothstep(0.0, 0.85, world_at.y - ground_y + (broad.g - 0.5) * 0.7);
	color = mix(color, color * vec3(0.42, 0.36, 0.3), low * step(-900.0, ground_y));
	if (leaf > 0.0) {
		color *= mix(0.55, 1.5, smoothstep(-0.2, 0.9, up.y));
		BACKLIGHT = color * 1.4 * leaf;
	}
	ALBEDO = color;
	ROUGHNESS = clamp(worn, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.35;
	NORMAL = bump(VERTEX, NORMAL, height, 0.028 * relief);
}
