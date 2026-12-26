shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying float h;
void vertex() {
	h = UV.y;
	float ph = floor(TIME * 9.0) * 1.7 + UV.x * 5.0;
	VERTEX.x += sin(ph + h * 4.0) * 0.13 * h;
	VERTEX.z += cos(ph * 1.3 + h * 3.0) * 0.10 * h;
	VERTEX.y *= 1.0 + 0.14 * sin(ph * 0.9);
}
void fragment() { ALBEDO = COLOR.rgb; }
