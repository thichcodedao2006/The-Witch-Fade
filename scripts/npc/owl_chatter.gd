class_name OwlChatter
extends Node

## Điều phối các đoạn popup chat ngắn và tương tác bay của cú theo docs/Owl_PopUp_Chat.md.
## Gắn tự động làm con của Companion: nghe các sự kiện toàn game (lên cấp, combo 4 đòn đánh thường,
## nhận nhiệm vụ từ Chủ Thành, sau intro) và quét định kỳ các vùng gần Player (điểm câu cá, đàn heo,
## cung đường nhiệm vụ A→B / B→C / C→D / D→C).

const F_AFTER_INTRO := "owl_chat.after_intro"
const F_FISHING_SPOT := "owl_chat.fishing_spot"
const F_BOAR_AREA := "owl_chat.boar_area"
const F_FIRST_LEVEL_UP := "owl_chat.first_level_up"
const F_AFTER_CITY_LORD := "owl_chat.after_city_lord"
const F_FIRST_COMBO_4 := "owl_chat.first_basic_combo_4"
const F_REPORT := "owl_chat.report.%s"   # đã nhắc về báo cáo nhiệm vụ này

const F_DISCOVERED_B := "discovered.moc_trade_hamlet"
const F_DISCOVERED_C := "discovered.moc_city"
const F_DISCOVERED_D := "discovered.moc_spirit_forest"
const F_HUD_TUTORIAL_DONE := "tutorial.hud_intro"
const F_BEE_TUTORIAL_DONE := "tutorial.bee_combat"

const Q_PARCEL_AB := &"sq_moc_06"        # Đem bọc quà: Khởi Nguyên (A) → Xóm Giao Thương (B)
const Q_LETTER_BC := &"mq_moc_06"        # Đưa thư giới thiệu: Xóm Giao Thương (B) → Mộc Thành (C)
const Q_ENTER_FOREST_CD := &"mq_moc_06a" # Vào Rừng Mộc Linh: Mộc Thành (C) → Cổng Rừng Mộc Linh (D)
const Q_REPORT_STAG_DC := &"mq_moc_08"   # Xong Mộc Hươu, quay về báo cáo: D → Mộc Thành (C)
const Q_CLAIM_KEY_DC := &"mq_moc_09"     # Nhận Mảnh chìa khóa Mộc tại Mộc Thành (C)

const LINE_AFTER_INTRO := "Hãy đi xung quanh tìm kiếm nguồn năng lượng của vùng đất này."
const LINE_FISHING := "Tới đây bắt cá cho ta đi"
const LINE_WRONG_WAY := "Đi sai đường rồi tên ngốc kia!"
const LINE_LEAD_WAY := "Hãy đi lối này để thực hiện sứ mệnh của ngươi"
const LINE_BOAR_AREA := "Đây là khu vực sinh sôi của loài động vật này. Có thể giết chúng để lấy thêm kinh nghiệm cho chiến đấu"
const LINE_FIRST_LEVEL_UP := "Hãy thử sử dụng điểm kĩ năng của ngươi thu nhận các chiêu thức mới xem"
const LINE_AFTER_CITY_LORD := "Tên con người đấy nói nhiều thật sự."
const LINE_REPORT := "Xong việc rồi đấy. Về gặp [hl]%s[/hl] mà báo cáo đi."
const LINE_FIRST_COMBO_4 := "Khoảng thời gian khi đòn đánh vừa được tung có thể sử dụng lộn để né. Hãy tận dụng nó"

## Tọa độ mốc chính trong levels/level1/wood.tscn:
## A: Thôn Khởi Nguyên | B: Xóm Giao Thương | C: Mộc Thành | D: Cổng Rừng Mộc Linh.
const POS_A := Vector3(362.1, 1.1, 113.1)
const POS_B := Vector3(185.6, 3.9, 182.3)
const POS_C := Vector3(259.5, 4.9, 120.3)
const POS_D := Vector3(158.1, 1.0, 100.0)

const SCAN_INTERVAL := 0.5
const FISHING_TRIGGER_RADIUS := 10.0
const BOAR_TRIGGER_RADIUS := 16.0
const OFF_PATH_DISTANCE := 45.0
const ROUTE_CORRIDOR_DISTANCE := 38.0
const ROUTE_ENDPOINT_MARGIN := 20.0
const WRONG_WAY_COOLDOWN := 45.0
const LEAD_COOLDOWN := 35.0
const INTRO_DELAY_AFTER_HUD := 0.5

var _companion: Companion
var _player: PlayerCharacter
var _caster: SkillCaster
var _connected_basic: Node = null
var _fishing_spots: Array[Node3D] = []
var _is_wood_map := false
var _scan_timer := 0.0
var _wrong_way_cd := 0.0
var _lead_cd := 12.0
var _intro_wait := -1.0
var _is_fishing := false
## Nhiệm vụ vừa xong việc, chờ lúc cú nói được (hết trận boss, hết thoại…) thì nhắc về báo cáo.
var _reports: Array[QuestData] = []

func _ready() -> void:
	_companion = get_parent() as Companion
	DialogManager.dialog_ended.connect(_on_dialog_ended)
	EventBus.area_change_finished.connect(_on_area_change_finished)
	EventBus.fishing_started.connect(_on_fishing_started)
	EventBus.fishing_state_changed.connect(_on_fishing_state_changed)
	EventBus.flag_changed.connect(_on_flag_changed)
	EventBus.quest_progress_changed.connect(_on_quest_progress)
	call_deferred("_bind_scene")

func _bind_scene() -> void:
	_bind_player()
	_refresh_scene_cache()
	if WorldState.is_set(F_HUD_TUTORIAL_DONE) and not WorldState.is_set(F_AFTER_INTRO) \
			and not WorldState.is_set(F_BEE_TUTORIAL_DONE):
		_intro_wait = INTRO_DELAY_AFTER_HUD

func _on_area_change_finished(_area_path: String) -> void:
	call_deferred("_bind_scene")

func _bind_player() -> void:
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if p == null or p == _player:
		return
	_player = p
	if _player.experience and not _player.experience.leveled_up.is_connected(_on_leveled_up):
		_player.experience.leveled_up.connect(_on_leveled_up)
	_caster = _player.get_node_or_null("SkillCaster") as SkillCaster
	if _caster:
		if not _caster.loadout_changed.is_connected(_bind_basic_skill):
			_caster.loadout_changed.connect(_bind_basic_skill)
		_bind_basic_skill()

func _bind_basic_skill() -> void:
	if _connected_basic and is_instance_valid(_connected_basic) \
			and _connected_basic.has_signal(&"combo_step_changed") \
			and _connected_basic.is_connected(&"combo_step_changed", _on_basic_combo_step):
		_connected_basic.disconnect(&"combo_step_changed", _on_basic_combo_step)
	_connected_basic = null
	if _caster == null or _caster.basic == null:
		return
	if _caster.basic.has_signal(&"combo_step_changed"):
		_connected_basic = _caster.basic
		_connected_basic.connect(&"combo_step_changed", _on_basic_combo_step)

func _refresh_scene_cache() -> void:
	_fishing_spots.clear()
	var root := get_tree().current_scene
	if root == null:
		_is_wood_map = false
		return
	_is_wood_map = root.scene_file_path.ends_with("wood.tscn") \
		or root.get_node_or_null("FishingSpots") != null
	var spots_root := root.get_node_or_null("FishingSpots")
	if spots_root:
		for child in spots_root.get_children():
			if child is Node3D:
				_fishing_spots.append(child as Node3D)

func _process(delta: float) -> void:
	if _wrong_way_cd > 0.0:
		_wrong_way_cd -= delta
	if _lead_cd > 0.0:
		_lead_cd -= delta

	if _intro_wait > 0.0 and not WorldState.is_set(F_AFTER_INTRO):
		if _can_chatter():
			_intro_wait -= delta
			if _intro_wait <= 0.0:
				WorldState.set_flag(F_AFTER_INTRO, true)
				_say(LINE_AFTER_INTRO)

	_scan_timer -= delta
	if _scan_timer > 0.0:
		return
	_scan_timer = SCAN_INTERVAL

	if _player == null or not is_instance_valid(_player):
		_bind_player()
		return
	if not _can_chatter():
		return

	if _check_report():
		return
	if _check_fishing_spot():
		return
	if _check_boar_area():
		return
	if _is_wood_map:
		var route := _get_active_route()
		if not route.is_empty():
			if _check_wrong_way(route):
				return
			_check_route_leading(route)

# =================== Sự kiện tức thời ===================

func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == F_HUD_TUTORIAL_DONE and bool(value) and not WorldState.is_set(F_AFTER_INTRO) \
			and not WorldState.is_set(F_BEE_TUTORIAL_DONE):
		_intro_wait = INTRO_DELAY_AFTER_HUD

func _on_quest_progress(quest: QuestData) -> void:
	if not _reports.has(quest) and not WorldState.is_set(F_REPORT % quest.id) \
			and QuestManager.get_report_npc(quest) != &"":
		_reports.append(quest)

func _check_report() -> bool:
	while not _reports.is_empty():
		var quest: QuestData = _reports.pop_front()
		var npc := QuestManager.get_report_npc(quest)      # hỏi lại: có thể đã trả trong lúc chờ
		if npc == &"" or not QuestManager.is_shown(quest):
			continue
		WorldState.set_flag(F_REPORT % quest.id, true)
		_say(LINE_REPORT % DialogManager.npc_name(npc))
		return true
	return false

func _on_leveled_up(_level: int, _points: int) -> void:
	if WorldState.is_set(F_FIRST_LEVEL_UP):
		return
	WorldState.set_flag(F_FIRST_LEVEL_UP, true)
	_say(LINE_FIRST_LEVEL_UP)

func _on_basic_combo_step(step: int, _steps: int) -> void:
	if step < 4 or WorldState.is_set(F_FIRST_COMBO_4):
		return
	WorldState.set_flag(F_FIRST_COMBO_4, true)
	_say(LINE_FIRST_COMBO_4)

func _on_dialog_ended(timeline: String) -> void:
	if timeline != "city_lord_mq03_main" or WorldState.is_set(F_AFTER_CITY_LORD):
		return
	WorldState.set_flag(F_AFTER_CITY_LORD, true)
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(self) and is_inside_tree():
		_say(LINE_AFTER_CITY_LORD)

func _on_fishing_started(_spot: Node3D, _fish: Resource) -> void:
	_is_fishing = true

func _on_fishing_state_changed(state: StringName, _payload: Dictionary) -> void:
	if state == &"closed":
		_is_fishing = false

# =================== Quét vùng & cung đường ===================

## 2. Lại gần điểm câu cá: cú bay 1 vòng quanh điểm câu rồi nói.
func _check_fishing_spot() -> bool:
	if WorldState.is_set(F_FISHING_SPOT) or _is_fishing or _fishing_spots.is_empty():
		return false
	var p := _player.global_position
	for spot in _fishing_spots:
		if not is_instance_valid(spot):
			continue
		if _flat_dist(p, spot.global_position) <= FISHING_TRIGGER_RADIUS:
			WorldState.set_flag(F_FISHING_SPOT, true)
			if _companion and is_instance_valid(_companion):
				_companion.orbit_around(spot.global_position, 2.4, 2.6, 1.8, func() -> void:
					if is_instance_valid(self):
						_say(LINE_FISHING))
			else:
				_say(LINE_FISHING)
			return true
	return false

## 5. Gặp khu vực heo rừng / heo cây: nhắc có thể đánh lấy thêm kinh nghiệm.
func _check_boar_area() -> bool:
	if WorldState.is_set(F_BOAR_AREA):
		return false
	var p := _player.global_position
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var enemy := n as EnemyCharacter
		if enemy == null or enemy.data == null or enemy.data.id != &"boar":
			continue
		if enemy.health and enemy.health.is_dead:
			continue
		if _flat_dist(p, enemy.global_position) <= BOAR_TRIGGER_RADIUS:
			WorldState.set_flag(F_BOAR_AREA, true)
			_say(LINE_BOAR_AREA)
			return true
	return false

## Xác định tuyến đường nhiệm vụ đang hoạt động (chỉ dẫn đường / báo đi sai khi người chơi
## thực sự đang có nhiệm vụ yêu cầu di chuyển đến địa điểm tiếp theo).
func _get_active_route() -> Dictionary:
	# A → B: Đã nhận nhiệm vụ đem bọc quà từ Thôn Khởi Nguyên sang Xóm Giao Thương.
	if QuestManager.is_active(Q_PARCEL_AB):
		return {
			"from": POS_A,
			"to": POS_B,
			"check_wrong_way": not WorldState.is_set(F_DISCOVERED_B),
		}
	# B → C: Đã nhận Thư giới thiệu, cần tới cổng Mộc Thành trình lính canh.
	if QuestManager.is_active(Q_LETTER_BC) and _is_objective_pending(Q_LETTER_BC, 0):
		return {
			"from": POS_B,
			"to": POS_C,
			"check_wrong_way": not WorldState.is_set(F_DISCOVERED_C),
		}
	# C → D: Chủ thành đã cho phép vào Rừng Mộc Linh, đi tới Cổng Rừng Mộc Linh.
	if QuestManager.is_active(Q_ENTER_FOREST_CD):
		return {
			"from": POS_C,
			"to": POS_D,
			"check_wrong_way": not WorldState.is_set(F_DISCOVERED_D),
		}
	# D → C: Đã hạ Mộc Hươu, quay từ Cổng Rừng Mộc Linh về Mộc Thành báo cáo Chủ thành.
	if QuestManager.is_ready(Q_REPORT_STAG_DC) or QuestManager.is_active(Q_CLAIM_KEY_DC):
		return {
			"from": POS_D,
			"to": POS_C,
			"check_wrong_way": true,
		}
	return {}

func _is_objective_pending(quest_id: StringName, objective_index: int) -> bool:
	var quest := QuestDB.get_quest(quest_id)
	if quest == null or objective_index < 0 or objective_index >= quest.objectives.size():
		return false
	return not quest.objectives[objective_index].is_complete(quest.id, objective_index)

## 3. Đi lệch tuyến đường chính của nhiệm vụ đang làm (vd. A → B khi giao bọc quà).
func _check_wrong_way(route: Dictionary) -> bool:
	if _wrong_way_cd > 0.0 or not bool(route.get("check_wrong_way", false)):
		return false
	var a: Vector3 = route.from
	var b: Vector3 = route.to
	var p := _player.global_position
	if _flat_dist(p, a) < 28.0 or _flat_dist(p, b) < 28.0:
		return false
	var dist := _dist_to_segment_xz(p, a, b)
	if dist > OFF_PATH_DISTANCE:
		_wrong_way_cd = WRONG_WAY_COOLDOWN
		_say(LINE_WRONG_WAY)
		return true
	return false

## 4. Trên tuyến đường nhiệm vụ hiện tại: cú bay vượt lên phía trước dẫn đường.
func _check_route_leading(route: Dictionary) -> bool:
	if _lead_cd > 0.0 or _companion == null or _companion.has_maneuver():
		return false
	var vel_xz := Vector2(_player.velocity.x, _player.velocity.z)
	if vel_xz.length() < 1.5:
		return false
	var move_dir := vel_xz.normalized()
	var p := _player.global_position
	var a: Vector3 = route.from
	var b: Vector3 = route.to
	if _flat_dist(p, a) < ROUTE_ENDPOINT_MARGIN or _flat_dist(p, b) < ROUTE_ENDPOINT_MARGIN:
		return false
	if _dist_to_segment_xz(p, a, b) > ROUTE_CORRIDOR_DISTANCE:
		return false
	var to_dest := Vector2(b.x - p.x, b.z - p.z).normalized()
	if move_dir.dot(to_dest) >= 0.45:
		_lead_cd = LEAD_COOLDOWN
		_companion.lead_toward(b, 4.8, 3.6, 1.8)
		_say(LINE_LEAD_WAY)
		return true
	return false

# =================== Tiện ích ===================

func _can_chatter() -> bool:
	if _companion == null or not is_instance_valid(_companion) or not _companion.visible:
		return false
	if GameManager.state != Constants.GameState.PLAYING or GameManager.is_changing_area():
		return false
	if CutsceneDirector.is_playing() or DialogManager.is_running() or TutorialOverlay.active != null:
		return false
	return true

func _say(text: String) -> void:
	EventBus.owl_hint_requested.emit(text)

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _dist_to_segment_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p2.distance_to(a2)
	var t := clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)
