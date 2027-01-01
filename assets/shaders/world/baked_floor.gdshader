shader_type spatial;
render_mode specular_disabled;

// Sàn hang ong ở gói điện thoại: màu như vật liệu gốc, ánh sáng các đèn đứng yên đã tính sẵn (xem BakedLight).

#include "res://assets/shaders/world/baked_light.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform vec4 albedo_color : source_color = vec4(1.0);

void vertex() {
	v_baked_light = baked_light(CUSTOM0);
}

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb * albedo_color.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = add_baked_light(vec3(0.0), ALBEDO, v_baked_light);
}
