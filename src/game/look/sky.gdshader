shader_type sky;
uniform vec3 top : source_color;
uniform vec3 rim : source_color;
uniform vec3 cloud : source_color;
uniform vec3 glow : source_color;
// Kapalı havada bulut göğün tamamını tutar.
uniform float cover = 0.0;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(rim, top, pow(up, 0.55));
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	color += glow * (pow(sun, 5.0) * 0.35 + pow(sun, 60.0) * 0.9);
	vec2 p = EYEDIR.xz / (up + 0.18) * 0.11;
	float thick = textureLod(paint, p, 0.0).g * 0.62 + textureLod(paint, p * 2.7, 0.0).g * 0.38;
	float hidden = smoothstep(0.42 - cover * 0.4, 0.66 - cover * 0.4, thick) * smoothstep(0.02, 0.25, up);
	color = mix(color, cloud * mix(1.25, 0.55, smoothstep(0.5, 0.75, thick)) + glow * pow(sun, 8.0) * 0.5, hidden * 0.85);
	COLOR = color;
}
