shader_type spatial;
render_mode unshaded, cull_disabled;
// Öz kapısının içindeki dalgalı perde.
uniform vec3 tone : source_color;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = at.xy * 0.32;
	float slow = texture(paint, p + vec2(0.0, TIME * 0.03)).g;
	float swirl = texture(paint, p * 1.7 + vec2(slow * 0.6, -TIME * 0.06)).g;
	float thread = pow(1.0 - abs(swirl - 0.5) * 2.0, 6.0);
	ALBEDO = tone * (0.12 + slow * 0.35 + thread * 1.5);
	ALPHA = 0.72;
}
