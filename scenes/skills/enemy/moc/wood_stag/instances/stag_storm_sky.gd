class_name StagStormSky
extends Node3D

## Bầu không khí GĐ3 của Mộc Hươu (môi trường, giữ suốt GĐ3), tên cũ giữ nguyên cho WoodStag:
## - Ánh sáng: mặt trời (DirectionalLight3D trong map) và ánh sáng môi trường ngả màu tím tối theo density.
##   Mặt trời được thêm vào group "sun" để ScreenFX.dim_world giảm được độ sáng (map test chưa có group này).
##   Trả lại màu gốc khi tan / bị xóa.
## - Sương: 2 lớp mặt phẳng nằm ngang bám theo người chơi (stag_ground_mist.gdshader): lớp sát đất đậm hơn,
##   lớp cao hơn mỏng và trôi nhanh hơn. Mép tròn mờ dần, mỏng hơn ngay quanh người chơi.
## WoodStag tạo bằng StagStormSky.create(boss); set_density() để kéo tới / tan; flash() khi sét đánh.

const MIST_SHADER := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_ground_mist.gdshader")
const MIST_SHADER_MOBILE := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_ground_mist_mobile.gdshader")
## Ảnh nhiễu cho shader bản điện thoại: cạnh (điểm ảnh) và số ô nhiễu mỗi cạnh (khớp NOISE_CELLS trong shader).
const NOISE_SIZE := 256
const NOISE_CELLS := 16

@export var mist_color := Color(0.30, 0.22, 0.42)
## Lớp sát đất / lớp cao: độ cao (m), độ đục, số ô noise mỗi mét, gió (m/s theo ô noise).
@export var low_height := 0.08
@export var low_opacity := 0.42
@export var low_scale := 0.11
@export var high_height := 0.9
@export var high_opacity := 0.16
@export var high_scale := 0.07
## Bán kính sương quanh người chơi (m) và vùng mỏng ngay quanh người chơi.
@export var outer_m := 18.0
@export var inner_m := 3.0
@export var inner_alpha := 0.45
## Màu mặt trời và ánh sáng môi trường khi density = 1.
@export var sun_tint := Color(0.55, 0.45, 0.85)
@export var ambient_tint := Color(0.36, 0.30, 0.52)

var follow: Node3D
var _density := 0.0
var _flash := 0.0
var _mists: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _suns: Array[DirectionalLight3D] = []
var _sun_color: Array[Color] = []
var _env: Environment
var _env_color := Color.WHITE
var _tw: Tween

static func create(boss: Node3D) -> StagStormSky:
	var s := StagStormSky.new()
	s.follow = boss
	boss.get_parent().add_child(s)
	return s

func _ready() -> void:
	_add_mist(low_height, low_opacity, low_scale, Vector2(0.05, 0.025), 0.0)
	_add_mist(high_height, high_opacity, high_scale, Vector2(-0.09, 0.04), 3.7)
	var scene := get_tree().current_scene
	if scene:
		for n in scene.find_children("*", "DirectionalLight3D", true, false):
			var l := n as DirectionalLight3D
			_suns.append(l)
			_sun_color.append(l.light_color)
			if not l.is_in_group(ScreenFX.SUN_GROUP):
				l.add_to_group(ScreenFX.SUN_GROUP)
	var world := get_viewport().find_world_3d()
	_env = world.environment if world else null
	if _env:
		_env_color = _env.ambient_light_color
	_apply()

func _add_mist(h: float, opacity: float, sc: float, wind: Vector2, seed_v: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(outer_m * 2.2, outer_m * 2.2)
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = MIST_SHADER_MOBILE if MobileWeb.active() else MIST_SHADER
	if MobileWeb.active():
		mat.set_shader_parameter(&"noise_tex", noise_texture())
	mat.render_priority = -1          # vẽ trước sprite trong suốt: sương nằm dưới nhân vật, không chập chờn
	mat.set_shader_parameter(&"opacity", opacity)
	mat.set_shader_parameter(&"mist_scale", sc)
	mat.set_shader_parameter(&"wind", wind)
	mat.set_shader_parameter(&"seed", seed_v)
	mat.set_shader_parameter(&"mist_color", mist_color)
	mat.set_shader_parameter(&"outer_m", outer_m)
	mat.set_shader_parameter(&"inner_m", inner_m)
	mat.set_shader_parameter(&"inner_alpha", inner_alpha)
	mi.material_override = mat
	mi.set_meta(&"h", h)
	add_child(mi)
	_mists.append(mi)
	_mats.append(mat)

static var _noise: ImageTexture = null

## Cùng kiểu nhiễu với hàm fbm của shader gốc (value noise 4 bậc), dựng một lần, lát kín.
static func noise_texture() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_VALUE
		n.frequency = float(NOISE_CELLS) / NOISE_SIZE
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		n.fractal_lacunarity = 2.07
		n.fractal_gain = 0.5
		_noise = ImageTexture.create_from_image(n.get_seamless_image(NOISE_SIZE, NOISE_SIZE, false, false, 0.1, false))
	return _noise

## Kéo tới (d = 1) / mỏng đi / tan (0) trong time giây.
func set_density(d: float, time := 1.0) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "_density", d, maxf(time, 0.01))

## Tan hết rồi tự hủy.
func stop(time := 1.5) -> void:
	set_density(0.0, time)
	_tw.tween_callback(queue_free)

## Sét lóe: sương sáng tím rồi tắt dần.
func flash(strength := 1.0, fade := 0.3) -> void:
	_flash = maxf(_flash, strength)
	var tw := create_tween()
	tw.tween_property(self, "_flash", 0.0, fade)

func _process(_delta: float) -> void:
	_apply()

func _exit_tree() -> void:
	for i in _suns.size():
		if is_instance_valid(_suns[i]):
			_suns[i].light_color = _sun_color[i]
	if _env:
		_env.ambient_light_color = _env_color

func _center() -> Vector3:
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if p:
		return p.global_position
	return follow.global_position if is_instance_valid(follow) else global_position

func _apply() -> void:
	var c := _center()
	for i in _mists.size():
		var mi := _mists[i]
		mi.global_position = Vector3(c.x, c.y + float(mi.get_meta(&"h")), c.z)
		var mat := _mats[i]
		mat.set_shader_parameter(&"density", _density)
		mat.set_shader_parameter(&"flash", _flash)
		mat.set_shader_parameter(&"center", c)
	for i in _suns.size():
		if is_instance_valid(_suns[i]):
			_suns[i].light_color = _sun_color[i].lerp(sun_tint, _density).lerp(Color(0.85, 0.75, 1.0), _flash * 0.5)
	if _env:
		_env.ambient_light_color = _env_color.lerp(ambient_tint, _density)
