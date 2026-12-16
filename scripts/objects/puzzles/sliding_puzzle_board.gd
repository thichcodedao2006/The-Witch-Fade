class_name SlidingPuzzleBoard
extends RefCounted

## Logic thuần của bàn ghép tranh trượt N×N (không phụ thuộc scene / UI).
## cells[i] = id mảnh đang nằm ở ô i (đánh số theo hàng, trái → phải, trên → dưới), -1 = ô trống.
## Đã giải: cells[i] == i, ô cuối (góc dưới phải) trống.

signal changed
signal solved

var grid_size: int
var cells: Array[int] = []


func _init(size: int = 3) -> void:
	assert(size >= 2, "SlidingPuzzleBoard: grid_size phải >= 2")
	grid_size = size
	_fill_solved()


func empty_cell() -> int:
	return cells.find(-1)


func can_move(cell: int) -> bool:
	if cell < 0 or cell >= cells.size():
		return false
	var e := empty_cell()
	if cell == e:
		return false
	var c := _coords(cell)
	var ec := _coords(e)
	return absi(c.x - ec.x) + absi(c.y - ec.y) == 1


func move(cell: int) -> bool:
	if not can_move(cell):
		return false
	_swap_with_empty(cell)
	changed.emit()
	if is_solved():
		solved.emit()
	return true


## dir là hướng mảnh di chuyển: mảnh nằm ở (ô trống − dir) trượt vào ô trống.
func move_toward_empty(dir: Vector2i) -> bool:
	var cell := _cell_toward_empty(dir)
	if cell < 0:
		return false
	return move(cell)


## Áp một chuỗi bước (dùng để xáo). Không phát solved.
func apply_directions(dirs: Array[Vector2i]) -> void:
	for d in dirs:
		var cell := _cell_toward_empty(d)
		assert(cell >= 0, "SlidingPuzzleBoard: bước xáo %s không hợp lệ" % [d])
		if cell >= 0:
			_swap_with_empty(cell)
	changed.emit()


func is_solved() -> bool:
	var last := cells.size() - 1
	for i in last:
		if cells[i] != i:
			return false
	return cells[last] == -1


## Về trạng thái đã giải (vd. tải save cửa đã mở). Không phát solved.
func reset_solved() -> void:
	_fill_solved()
	changed.emit()


## Ghép xong ngay lập tức (nút "Hoàn thành" để test).
## Khác reset_solved(): có phát solved → CaveDoorPuzzleController mở cửa như khi người chơi tự ghép.
func force_solve() -> void:
	if is_solved():
		return
	_fill_solved()
	changed.emit()
	solved.emit()


func _fill_solved() -> void:
	var count := grid_size * grid_size
	cells.resize(count)
	for i in count:
		cells[i] = i
	cells[count - 1] = -1


func _cell_toward_empty(dir: Vector2i) -> int:
	var src := _coords(empty_cell()) - dir
	if src.x < 0 or src.y < 0 or src.x >= grid_size or src.y >= grid_size:
		return -1
	return src.y * grid_size + src.x


func _swap_with_empty(cell: int) -> void:
	var e := empty_cell()
	cells[e] = cells[cell]
	cells[cell] = -1


func _coords(cell: int) -> Vector2i:
	return Vector2i(cell % grid_size, cell / grid_size)
