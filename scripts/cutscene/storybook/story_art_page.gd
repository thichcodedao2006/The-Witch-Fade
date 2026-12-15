class_name StoryArtPage
extends Node2D

## Trang tranh: giấy + tranh minh hoạ (scene StoryArt vẽ trong SubViewport 1000×920) cắt theo khung + viền khung.
## Toạ độ trang 1336×1496 (giống bản video), StoryBook thu về 0.5.

const ART_SIZE := Vector2(1000, 920)
## [ảnh viền, ảnh mặt nạ, vị trí viền, vị trí mặt nạ, khung tranh (x, y, w, h)]
const FRAMES := {
	StoryBook.Frame.ROYAL: ["res://assets/cutscenes/storybook/01_Sach/SB_Frame_Royal.png", "res://assets/cutscenes/storybook/01_Sach/SB_Mask_Royal.png",
		Vector2(134, 153), Vector2(168, 248), Rect2(170, 250, 996, 920)],
	StoryBook.Frame.WREATH: ["res://assets/cutscenes/storybook/01_Sach/SB_Frame_Wreath.png", "res://assets/cutscenes/storybook/01_Sach/SB_Mask_Wreath.png",
		Vector2(209, 180), Vector2(266, 286), Rect2(268, 288, 800, 864)],
	StoryBook.Frame.WOODCUT: ["res://assets/cutscenes/storybook/01_Sach/SB_Frame_Woodcut.png", "res://assets/cutscenes/storybook/01_Sach/SB_Mask_Woodcut.png",
		Vector2(168, 190), Vector2(300, 322), Rect2(300.4, 322.4, 734.4, 725.3)],
}
## Khung khắc gỗ in chồng (nhân màu) lên tranh, ảnh gốc 1100×1160 thu về 1000 px.
const WOODCUT_SCALE := 1000.0 / 1100.0

@onready var parchment: Sprite2D = $Parchment
@onready var viewport: SubViewport = $Viewport
@onready var view: Sprite2D = $View
@onready var frame_sprite: Sprite2D = $Frame

var art: StoryArt
var _setup: Array = []

func setup(side: int, base: Texture2D, region: Rect2, art_scene: PackedScene, frame: int) -> void:
	_setup = [side, base, region, art_scene, frame]
	if is_node_ready():
		_apply()

func _ready() -> void:
	if not _setup.is_empty():
		_apply()

func _apply() -> void:
	var base: Texture2D = _setup[1]
	var region: Rect2 = _setup[2]
	parchment.texture = base
	parchment.region_enabled = true
	parchment.region_rect = region
	parchment.scale = Vector2(2, 2)
	var f: Array = FRAMES[_setup[4]]
	frame_sprite.texture = load(f[0])
	frame_sprite.position = f[2]
	if _setup[4] == StoryBook.Frame.WOODCUT:
		frame_sprite.scale = Vector2(WOODCUT_SCALE, WOODCUT_SCALE)
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/cutscene/storybook/story_multiply.gdshader")
		m.set_shader_parameter(&"amount", 1.0)
		frame_sprite.material = m
	var mask: Texture2D = load(f[1])
	var box: Rect2 = f[4]
	# tranh phủ kín khung (giống drawArtInto): co giãn đều, căn giữa, dư 1%
	var sc := maxf(box.size.x / ART_SIZE.x, box.size.y / ART_SIZE.y) * 1.01
	var pos := box.position + (box.size - ART_SIZE * sc) * 0.5
	view.texture = viewport.get_texture()
	view.position = pos
	view.scale = Vector2(sc, sc)
	var mat := view.material as ShaderMaterial
	mat.set_shader_parameter(&"mask_tex", mask)
	# UV tranh (0..1) → UV mặt nạ
	var mpos: Vector2 = f[3]
	var msize := mask.get_size()
	mat.set_shader_parameter(&"mask_map", Vector4(ART_SIZE.x * sc / msize.x, ART_SIZE.y * sc / msize.y, (pos.x - mpos.x) / msize.x, (pos.y - mpos.y) / msize.y))
	var scene: PackedScene = _setup[3]
	if scene:
		art = scene.instantiate() as StoryArt
		viewport.add_child(art)

func on_shown() -> void:
	if art:
		art.on_shown()
