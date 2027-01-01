// Ánh sáng đèn đứng yên đã tính sẵn ở từng đỉnh, chỉ cho gói điện thoại (xem scripts/utils/baked_light.gd).
// Trình vẽ Compatibility coi ALBEDO, EMISSION là màu sRGB rồi tự đổi sang tuyến tính, nên phải cộng ở thang tuyến tính rồi đổi
// ngược lại. Cộng thẳng vào EMISSION thì ánh sáng chỉ còn khoảng một phần ba.

uniform float baked_scale = 1.0;
varying vec3 v_baked_light;

vec3 baked_to_linear(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 add_baked_light(vec3 emission, vec3 albedo, vec3 light) {
	vec3 sum = baked_to_linear(emission) + baked_to_linear(albedo) * light;
	return max(vec3(1.055) * pow(sum, vec3(0.416666667)) - vec3(0.055), vec3(0.0));
}

vec3 baked_light(vec4 custom) {
	return custom.rgb * custom.rgb * baked_scale;
}
