extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/web_graphics_check.gd
# Kiểm tra phần giảm đồ họa cho bản web: đúng thứ cần tắt, không sửa tài nguyên gốc, trời bật lại được.
const HORIZON := Color(0.92, 0.56, 0.32)
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _area(mode: Environment.BGMode) -> Array:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/stylized_sky.gdshader")
	mat.set_shader_parameter(&"sky_horizon_color", HORIZON)
	var env := Environment.new()
	env.background_mode = mode
	env.background_color = Color.BLACK
	env.ssao_enabled = true
	env.glow_enabled = true
	if mode == Environment.BG_SKY:
		env.sky = Sky.new()
		env.sky.sky_material = mat
	var area := Node3D.new()
	var we := WorldEnvironment.new()
	we.environment = env
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	sun.light_color = Color(1, 0.77, 0.54)
	sun.light_energy = 0.58
	area.add_child(we)
	area.add_child(sun)
	root.add_child(area)
	return [area, we, sun, env]


func _run() -> void:
	var a := _area(Environment.BG_SKY)
	var we: WorldEnvironment = a[1]
	WebGraphics.apply(a[0])
	_check(we.environment.background_mode == Environment.BG_COLOR and we.environment.background_color.is_equal_approx(HORIZON),
		"trời động thành màu phẳng của chân trời")
	_check(not we.environment.ssao_enabled and we.environment.glow_enabled, "tắt SSAO, giữ glow")
	var sun: DirectionalLight3D = a[2]
	_check(sun.shadow_enabled, "giữ bóng nắng")
	# Camera chơi cách người chơi 42 m: tầm bóng ngắn hơn khoảng đó thì không còn bóng nào trong hình.
	_check(is_equal_approx(sun.directional_shadow_max_distance, WebGraphics.SUN_SHADOW_DISTANCE) and WebGraphics.SUN_SHADOW_DISTANCE >= 55.0,
		"tầm bóng ngắn lại nhưng vẫn tới chỗ người chơi (%.0f m)" % sun.directional_shadow_max_distance)
	_check(is_equal_approx(sun.light_energy, 0.58) and sun.light_color.is_equal_approx(Color(1, 0.77, 0.54)), "màu nắng giữ nguyên")
	var orig: Environment = a[3]
	_check(orig.background_mode == Environment.BG_SKY and orig.ssao_enabled, "tài nguyên gốc không bị sửa")
	WebGraphics.set_sky(self, true)
	_check(we.environment.background_mode == Environment.BG_SKY and we.environment.sky != null, "cutscene: trời thật trở lại")
	WebGraphics.set_sky(self, false)
	_check(we.environment.background_mode == Environment.BG_COLOR, "xong cutscene: về màu phẳng")
	(a[0] as Node).free()

	var cave := _area(Environment.BG_COLOR)
	WebGraphics.apply(cave[0])
	WebGraphics.set_sky(self, true)
	_check((cave[1] as WorldEnvironment).environment.background_mode == Environment.BG_COLOR
		and (cave[1] as WorldEnvironment).environment.background_color == Color.BLACK, "hang động vốn không có trời: giữ nguyên nền")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
