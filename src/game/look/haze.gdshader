shader_type fog;
// Yere yakın, seyrek ve dalgalı pus. Kutusu kamerayla gezer; bulutu dünyada durur, rüzgârla kayar.
#include "res://src/game/look/land.gdshaderinc"
uniform sampler3D cloud : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.009;
uniform vec3 drift;

void fog() {
	float above = WORLD_POSITION.y - (look_edge > 0.0 ? height_at(WORLD_POSITION.xz) : 0.0);
	float thick = texture(cloud, (WORLD_POSITION - drift) * vec3(0.011, 0.03, 0.011)).r;
	DENSITY = amount * smoothstep(0.25, 0.75, thick) * exp(-max(above, 0.0) * 0.7);
}
