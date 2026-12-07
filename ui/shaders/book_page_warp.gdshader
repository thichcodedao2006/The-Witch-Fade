shader_type canvas_item;
render_mode unshaded;

// Shader uốn cong nội dung trang sách (chữ, icon, khung) bám theo độ cong mặt giấy
// của BK_Base.png + đổ bóng chiều sâu gần gáy sách. Gắn trên SubViewportContainer phủ đúng PAGE_RECT.

// Biên độ cong dọc theo tỉ lệ chiều cao trang (0.022 ≈ 16px trên khung 748px -> khớp đường cong BK_Base.png).
uniform float arch_strength : hint_range(0.0, 0.06) = 0.022;
// Độ tối bóng gáy sách áp lên chữ/icon gần khe giữa.
uniform float spine_shadow : hint_range(0.0, 0.5) = 0.22;
// Độ thu phối cảnh ngang cực nhẹ sát gáy sách (mô phỏng trang nghiêng sâu xuống khe gáy).
uniform float spine_foreshorten : hint_range(0.0, 0.08) = 0.020;

void fragment() {
	vec2 p = UV; // [0..1] chính xác trên toàn vùng 2 trang giấy; x = 0.5 là gáy sách

	float side = p.x < 0.5 ? -1.0 : 1.0;
	float s = clamp(abs(p.x - 0.5) * 2.0, 0.0, 1.0); // 0 = sát gáy, 1 = mép ngoài

	// Đường cong vồng giấy khớp viền mực BK_Base.png:
	// s = 0 (gáy): võng xuống · s ≈ 0.30 (đỉnh vồng): nâng cao nhất · s = 1 (mép ngoài): hạ nhẹ về 0
	float arch = sin(pow(s, 0.62) * PI);

	// Uốn dọc bám theo đường cong trang (căn giữa quanh 0.45 để không lệch cảm giác bấm chuột)
	float dy = (arch - 0.45) * arch_strength;

	// Thu phối cảnh ngang nhẹ gần gáy sách
	float spine_slope = pow(1.0 - smoothstep(0.0, 0.28, s), 2.0);
	float dx = side * spine_slope * spine_foreshorten * 0.5;

	vec2 warped_uv = p + vec2(dx, dy);
	if (warped_uv.x < 0.0 || warped_uv.x > 1.0 || warped_uv.y < 0.0 || warped_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 c = texture(TEXTURE, warped_uv);
		// Bóng chiều sâu gần gáy + ánh sáng nhẹ trên đỉnh vồng giấy
		float shade = mix(1.0 - spine_shadow, 1.0, smoothstep(0.0, 0.24, s));
		shade += 0.025 * smoothstep(0.14, 0.34, s) * (1.0 - smoothstep(0.34, 0.68, s));
		c.rgb *= shade;
		COLOR = c;
	}
}
