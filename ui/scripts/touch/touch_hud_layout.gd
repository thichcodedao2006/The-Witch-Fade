class_name TWFTouchHudLayout
extends Control
## Chỗ đứng của các khối HUD gốc khi chơi bằng cảm ứng.
## Mỗi con là một khung mẫu TRÙNG TÊN với khối trong HUD/Root (PlayerFrame, Minimap…);
## muốn dời khối nào thì chỉnh khung mẫu đó trong touch_controls.tscn.
## Rời chế độ cảm ứng: trả lại đúng chỗ cũ.

const SIDES: Array[Side] = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]

## Khối bản máy tính không dùng khi chơi cảm ứng.
@export var hidden_blocks: Array[StringName] = [&"SkillBar"]
## Khe giữa 2 ô dùng nhanh.
@export var quick_items_separation := 11

var _saved: Dictionary = {}          # Control -> {anchors, offsets, scale}
var _hidden: Array[CanvasItem] = []

func _ready() -> void:
	visible = false

func apply(root: Control, on: bool) -> void:
	if on == not _saved.is_empty():
		return
	if on:
		_move_blocks(root)
	else:
		_restore_blocks()
	var quick := root.get_node_or_null(^"QuickItems") as HBoxContainer
	if quick:
		if on:
			_saved[quick]["separation"] = quick.get_theme_constant(&"separation")
			quick.add_theme_constant_override(&"separation", quick_items_separation)
	var toasts := root.get_node_or_null(^"ToastStack") as BoxContainer
	if toasts:
		toasts.alignment = BoxContainer.ALIGNMENT_BEGIN if on else BoxContainer.ALIGNMENT_END

func _move_blocks(root: Control) -> void:
	for sample: Control in get_children():
		var block := root.get_node_or_null(NodePath(sample.name)) as Control
		if block == null:
			push_warning("TWFTouchHudLayout: HUD không có khối '%s'" % sample.name)
			continue
		_saved[block] = {"anchors": _anchors(block), "offsets": _offsets(block), "scale": block.scale}
		_place(block, _anchors(sample), _offsets(sample), sample.scale)
	for block_name in hidden_blocks:
		var block := root.get_node_or_null(NodePath(block_name)) as CanvasItem
		if block and block.visible:
			block.visible = false
			_hidden.append(block)

func _restore_blocks() -> void:
	for block: Control in _saved:
		var s: Dictionary = _saved[block]
		_place(block, s["anchors"], s["offsets"], s["scale"])
		if s.has("separation"):
			block.add_theme_constant_override(&"separation", s["separation"])
	_saved.clear()
	for block in _hidden:
		block.visible = true
	_hidden.clear()

func _place(c: Control, anchors: Array[float], offsets: Array[float], new_scale: Vector2) -> void:
	for side in SIDES:
		c.set_anchor(side, anchors[side], true)
	for side in SIDES:
		c.set_offset(side, offsets[side])
	c.scale = new_scale

func _anchors(c: Control) -> Array[float]:
	var out: Array[float] = []
	for side in SIDES:
		out.append(c.get_anchor(side))
	return out

func _offsets(c: Control) -> Array[float]:
	var out: Array[float] = []
	for side in SIDES:
		out.append(c.get_offset(side))
	return out
