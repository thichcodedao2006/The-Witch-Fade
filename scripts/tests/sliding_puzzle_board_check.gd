## Self-check bàn ghép tranh trượt: godot --headless --path . -s res://scripts/tests/sliding_puzzle_board_check.gd
## In "SlidingPuzzleBoard: OK" và thoát mã 0 khi mọi kiểm tra qua; sai thì in từng lỗi "FAIL: ..." và thoát mã 1.
extends SceneTree

const CONTROLLER_PATH := "res://scripts/objects/ritual_cave/cave_door_puzzle_controller.gd"
## Độ khó câu đố cửa hang: lời giải ngắn nhất của SCRAMBLE phải nằm trong khoảng này.
const MIN_SOLVE_MOVES := 6
const MAX_SOLVE_MOVES := 8
const ALL_DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var _solved_count := 0
var _failures: Array[String] = []
var _scramble: Array[Vector2i] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Nạp controller lúc chạy (không tham chiếu tĩnh): khi biên dịch script -s, autoload chưa đăng ký tên.
	var ctrl := load(CONTROLLER_PATH) as GDScript
	_expect(ctrl != null, "không nạp được controller")
	_scramble.assign(ctrl.get_script_constant_map().get("SCRAMBLE", []))
	_check_new_board_is_solved()
	_check_only_neighbours_of_empty_move()
	_check_move_toward_empty_direction()
	_check_scramble_is_valid()
	_check_scramble_is_easy()
	_check_reverse_scramble_solves_once()
	_check_reset_solved()
	if _failures.is_empty():
		print("SlidingPuzzleBoard: OK")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		quit(1)


func _check_new_board_is_solved() -> void:
	var b := SlidingPuzzleBoard.new()
	_expect(b.grid_size == 3, "grid mặc định phải 3")
	_expect(b.cells == [0, 1, 2, 3, 4, 5, 6, 7, -1], "trạng thái đã giải sai: %s" % [b.cells])
	_expect(b.is_solved(), "board mới phải ở trạng thái đã giải")
	_expect(b.empty_cell() == 8, "ô trống ban đầu phải là ô 8")


func _check_only_neighbours_of_empty_move() -> void:
	var b := SlidingPuzzleBoard.new()
	_expect(b.can_move(7) and b.can_move(5), "ô 7 và 5 sát ô trống phải trượt được")
	_expect(not b.can_move(0), "ô 0 xa ô trống không được trượt")
	_expect(not b.can_move(4), "ô 4 chéo ô trống không được trượt")
	_expect(not b.can_move(8), "chính ô trống không trượt")
	_expect(not b.can_move(-1) and not b.can_move(9), "ô ngoài bàn không trượt")
	var before := b.cells.duplicate()
	_expect(b.move(0) == false, "move(0) phải trả false")
	_expect(b.cells == before, "move sai không được đổi cells")
	_expect(b.move(7) == true, "move(7) phải trả true")
	_expect(b.cells[8] == 7 and b.cells[7] == -1, "mảnh 7 phải sang ô 8: %s" % [b.cells])


func _check_move_toward_empty_direction() -> void:
	var b := SlidingPuzzleBoard.new()
	# Ô trống ở góc dưới phải: không có mảnh nào bên phải/bên dưới để đẩy sang trái/lên.
	_expect(b.move_toward_empty(Vector2i.LEFT) == false, "LEFT trên board mới phải false")
	_expect(b.move_toward_empty(Vector2i.UP) == false, "UP trên board mới phải false")
	_expect(b.move_toward_empty(Vector2i.RIGHT) == true, "RIGHT: mảnh bên trái ô trống trượt sang phải")
	_expect(b.cells[8] == 7 and b.cells[7] == -1, "RIGHT phải đẩy mảnh 7 sang ô 8: %s" % [b.cells])
	_expect(b.move_toward_empty(Vector2i.DOWN) == true, "DOWN: mảnh phía trên ô trống trượt xuống")
	_expect(b.cells[7] == 4 and b.cells[4] == -1, "DOWN phải đẩy mảnh 4 xuống ô 7: %s" % [b.cells])


func _check_scramble_is_valid() -> void:
	var seq: Array[Vector2i] = _scramble
	_expect(seq.size() >= MIN_SOLVE_MOVES, "SCRAMBLE quá ngắn: %d bước" % seq.size())
	for i in range(1, seq.size()):
		_expect(seq[i] != -seq[i - 1], "SCRAMBLE bước %d đi ngược bước trước" % i)
	var b := SlidingPuzzleBoard.new()
	b.solved.connect(_on_solved)
	_solved_count = 0
	b.apply_directions(seq)
	_expect(not b.is_solved(), "SCRAMBLE không được ra trạng thái đã giải")
	_expect(_solved_count == 0, "apply_directions không được phát solved")
	_expect(b.cells.count(-1) == 1, "luôn đúng 1 ô trống")


func _check_scramble_is_easy() -> void:
	var b := SlidingPuzzleBoard.new()
	b.apply_directions(_scramble)
	_expect(b.cells.slice(0, 3) == [0, 1, 2], "hàng trên cùng phải giữ nguyên làm mốc: %s" % [b.cells])
	var moves := _shortest_solution(b.cells, MAX_SOLVE_MOVES)
	_expect(moves >= MIN_SOLVE_MOVES, "lời giải ngắn nhất phải %d..%d bước, đang %s" % [
		MIN_SOLVE_MOVES, MAX_SOLVE_MOVES, "> %d" % MAX_SOLVE_MOVES if moves < 0 else str(moves)])


## BFS từ trạng thái start; trả số bước ít nhất để giải, hoặc -1 nếu cần nhiều hơn limit bước.
func _shortest_solution(start: Array[int], limit: int) -> int:
	var probe := SlidingPuzzleBoard.new()
	var frontier: Array = [start.duplicate()]
	var seen := {str(start): true}
	for depth in limit + 1:
		var next: Array = []
		for cells: Array[int] in frontier:
			probe.cells.assign(cells)
			if probe.is_solved():
				return depth
			for d in ALL_DIRS:
				probe.cells.assign(cells)
				if probe.move_toward_empty(d) and not seen.has(str(probe.cells)):
					seen[str(probe.cells)] = true
					next.append(probe.cells.duplicate())
		frontier = next
	return -1


func _check_reverse_scramble_solves_once() -> void:
	var seq: Array[Vector2i] = _scramble
	var b := SlidingPuzzleBoard.new()
	b.apply_directions(seq)
	b.solved.connect(_on_solved)
	_solved_count = 0
	var changed_count := [0]
	b.changed.connect(func() -> void: changed_count[0] += 1)
	for i in range(seq.size() - 1, -1, -1):
		_expect(b.move_toward_empty(-seq[i]), "bước đảo %d phải hợp lệ" % i)
	_expect(b.is_solved(), "đảo SCRAMBLE phải về trạng thái đã giải: %s" % [b.cells])
	_expect(_solved_count == 1, "solved phải phát đúng 1 lần, đang %d" % _solved_count)
	_expect(changed_count[0] == seq.size(), "changed phải phát mỗi bước")


func _check_reset_solved() -> void:
	var b := SlidingPuzzleBoard.new()
	b.apply_directions(_scramble)
	b.solved.connect(_on_solved)
	_solved_count = 0
	b.reset_solved()
	_expect(b.is_solved(), "reset_solved phải về trạng thái đã giải")
	_expect(_solved_count == 0, "reset_solved không phát solved")


func _on_solved() -> void:
	_solved_count += 1


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
