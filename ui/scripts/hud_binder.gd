class_name HudBinder
extends Node

## Cầu nối DUY NHẤT giữa gameplay và HUD.
## UI/ không biết gameplay tồn tại; scripts/ không biết HUD tồn tại.
## Muốn thay bộ UI khác thì chỉ sửa file này.

@export var hud: TWFHud
@export_group("Chữ phản ứng")
## id phản ứng → chữ hiện ra. Không có trong bảng: không hiện chữ.
@export var reaction_texts: Dictionary[StringName, String] = {
	&"burst": "BÙNG NỔ!",
	&"fire_burn": "BÙNG CHÁY!",
	&"entangle_burn": "BÙNG CHÁY!",
	&"toxic_gas": "KHÍ ĐỘC!",
}
@export var reaction_colors: Dictionary[StringName, Color] = {
	&"burst": Color("#FF6A2B"),
	&"fire_burn": Color("#FFB347"),
	&"entangle_burn": Color("#FFB347"),
	&"toxic_gas": Color("#8BE36B"),
}
## Độ cao chữ so với chân mục tiêu (m). Cao hơn số sát thương (1 m) để không đè nhau.
@export var reaction_height := 2.4
## Chữ hiện sau hình chừng này giây.
@export var reaction_delays: Dictionary[StringName, float] = {
	&"burst": 0.18,
	&"fire_burn": 0.26,
	&"entangle_burn": 0.26,
	&"toxic_gas": 0.15,
}
## Cỡ chữ mặc định. Bùng nổ lấy cỡ và độ cao theo BurstTier trong burst.tres.
@export var reaction_font_size := 40

## Từ khóa đường dẫn scene thuộc dungeon / hang động: tự ẩn minimap và khóa phím M.
const MAP_DISABLED_PATH_KEYWORDS: PackedStringArray = [
	"cave",
	"dungeon",
	"interior",
]

var _player: PlayerCharacter
var _inventory: ItemInventory
var _boss: EnemyCharacter = null
var _suppress_fish_toast: StringName = &""
## Đang ở bếp nướng cá: khóa Sổ và Bản đồ, không hiện thông báo "+1" vì bảng kết quả đã nói rồi.
var _grilling := false
## Dấu nhiệm vụ trên minimap: quét group QUEST_TARGET mỗi quest_marker_interval giây.
var quest_marker_interval := 0.25
var _quest_marker_timer := 0.0
var _quest_marker_ids := {}
## NPC đang chờ người chơi, gần nhất: {pos: Vector3, npc_id, dist}. {} = không có.
var _guide := {}
var _guide_npc: StringName = &""
var _guide_portrait: Texture2D
## Vùng khám phá người chơi đang đứng trong (mới nhất ở cuối). Nhãn tên dưới minimap = vùng mới nhất,
## không đứng trong vùng nào thì để trống.
var _zone_stack: Array = []
	
func _ready() -> void:
	if hud == null:
		hud = get_parent() as TWFHud
	if hud == null:
		push_error("HudBinder: phải là con của HUD, hoặc gán hud trong Inspector")
		set_process(false)
		return

	# --- Thứ HUD không giữ được tham chiếu: nghe EventBus ---
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.interact_prompt_shown.connect(_on_prompt_shown)
	EventBus.interact_prompt_hidden.connect(_on_prompt_hidden)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.item_changed.connect(_on_item_changed)
	EventBus.quest_started.connect(_on_quest_started)
	EventBus.quest_completed.connect(_on_quest_completed)
	EventBus.quest_progress_changed.connect(_on_quest_progress)
	EventBus.quest_tracked_changed.connect(_on_tracked_changed)
	EventBus.area_change_finished.connect(_redraw_tracker.unbind(1))   # sau load save / đổi map
	EventBus.boss_fight_started.connect(_on_boss_fight_started)
	EventBus.boss_fight_ended.connect(_on_boss_fight_ended)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.owl_hint_requested.connect(_on_owl_hint_requested)
	EventBus.owl_prompt_shown.connect(_on_owl_prompt_shown)
	EventBus.owl_prompt_hidden.connect(_on_owl_prompt_hidden)
	EventBus.fishing_state_changed.connect(_on_fishing_state_changed)
	EventBus.grill_state_changed.connect(_on_grill_state_changed)
	if hud.grill_ui:
		hud.grill_ui.action.connect(EventBus.grill_action_requested.emit)
	EventBus.flag_changed.connect(_on_flag_changed)
	EventBus.area_change_finished.connect(_refresh_consumable_slot.unbind(1))
	EventBus.area_change_finished.connect(_refresh_map_availability.unbind(1))
	for s in hud.quick_slots:
		if s:
			s.use_requested.connect(_use_quick_slot)
	EventBus.reaction_triggered.connect(_on_reaction_triggered)
	EventBus.discovery_zone_entered.connect(_on_discovery_zone_entered)
	EventBus.discovery_zone_exited.connect(_on_discovery_zone_exited)
	EventBus.area_change_started.connect(_on_area_change_started.unbind(1))

	await get_tree().process_frame            # chờ Player, HUD @onready và các component _ready xong
	if hud.owl_bubble:
		hud.owl_bubble.can_show = _can_use_items
	if hud.book:
		# Chỉ mở sổ khi đang chơi bình thường: mở lúc chuyển map / cutscene / hội thoại thì
		# các bước đó kết thúc sẽ set PLAYING → bỏ pause trong khi sổ vẫn mở.
		# Trong trận đấu Boss (cú tạm biến mất): khóa mở Sổ Phù Thủy để không đổi chiêu/trang bị.
		hud.book.can_open = func() -> bool:
			return GameManager.state == Constants.GameState.PLAYING \
				and not GameManager.is_changing_area() \
				and not CutsceneDirector.is_playing() \
				and not DialogManager.is_running() \
				and _boss == null \
				and not _grilling \
				and not hud.is_shop_open()
		hud.book.open_denied.connect(_on_book_open_denied)
		if hud.book_button:
			hud.book.set_dock_control(hud.book_button)
			hud.book_button.pressed.connect(func(): hud.book.toggle("Túi đồ"))
	bind_player(get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter)
	_redraw_tracker()
	_refresh_consumable_slot()
	_refresh_map_availability()
	_setup_world_map.call_deferred()      # đợi HUD gán xong @onready

# =================== Thuộc về Player: nối trực tiếp ===================

func bind_player(p: PlayerCharacter) -> void:
	if p == null:
		return
	_player = p
	_inventory = p.get_node_or_null("ItemInventory") as ItemInventory

	if p.health:
		p.health.health_changed.connect(hud.set_hp)
		hud.set_hp(p.health.current, p.health.max_health)     # vẽ ngay, đừng đợi lần đổi đầu
	if p.mana:
		p.mana.mana_changed.connect(hud.set_mana)
		hud.set_mana(p.mana.current, p.mana.max_mana)
	if p.stamina:
		p.stamina.stamina_changed.connect(hud.set_stamina)
		p.stamina.denied.connect(hud.flash_stamina_denied)
		hud.set_stamina(p.stamina.current, p.stamina.max_stamina)
	if p.dash:
		hud.set_stamina_threshold(p.dash.stamina_cost)    # thanh xám khi không đủ dash
	if p.experience:
		p.experience.xp_changed.connect(hud.set_xp)
		p.experience.level_changed.connect(hud.set_level)
		# Vẽ ngay giá trị đang có (WorldState giữ cấp / XP qua hồi sinh, đổi khu, load save).
		# Không chờ signal: ExperienceComponent phát _emit_all ở cuối frame đầu, TRƯỚC khi
		# binder này kịp nối (binder đợi 1 process_frame) → HUD kẹt ở cấp 1.
		hud.set_level(p.experience.get_level())
		hud.set_xp(p.experience.get_xp(), p.experience.xp_to_next())
		_refresh_point_dot()
	if p.skill_caster:
		hud.bind_skills(p.skill_caster)
	if _inventory:
		hud.set_gold(_inventory.gold)
		if not _inventory.new_items_changed.is_connected(_on_new_items_changed):
			_inventory.new_items_changed.connect(_on_new_items_changed)
		_on_new_items_changed(_inventory.has_new_items())

func _on_new_items_changed(has_new: bool) -> void:
	if hud.book_button:
		hud.book_button.set_has_new(has_new)
	if hud.book:
		hud.book.set_tab_new("Túi đồ", has_new)

func _process(delta: float) -> void:
	# Mũi tên chỉ NPC chạy cả trong hang (nơi minimap tắt) nên quét dấu trước khi xét minimap.
	_quest_marker_timer -= delta
	var sync := _quest_marker_timer <= 0.0
	if sync:
		_quest_marker_timer = quest_marker_interval
		_sync_quest_markers()
	_update_quest_guide()
	if not hud.is_map_enabled():
		return
	if _player and is_instance_valid(_player):
		hud.minimap.set_player_position(
			Vector2(_player.global_position.x, _player.global_position.z))
		var f := _player.forward()
		hud.minimap.set_player_heading(Vector2(f.x, f.z))
	if sync:
		_sync_place_labels()

## Chỉ mũi tên về NPC đang chờ; ẩn khi đang thoại / mở bảng / đánh boss hoặc NPC đã ở giữa màn hình.
func _update_quest_guide() -> void:
	if hud.quest_guide == null:
		return
	var cam := get_viewport().get_camera_3d()
	if _guide.is_empty() or cam == null or _boss != null or not _can_use_items():
		hud.quest_guide.clear()
		return
	var from := _player.global_position
	var to: Vector3 = _guide["pos"]
	if not cam.is_position_behind(to) and hud.quest_guide.covers(
			TWFUI.screen_to_local(hud.world_layer, cam.unproject_position(to))):
		hud.quest_guide.clear()
		return
	if _guide["npc_id"] != _guide_npc:
		_guide_npc = _guide["npc_id"]
		_guide_portrait = DialogManager.npc_portrait(_guide_npc)
	# Đo hướng bằng một bước 1 m cạnh người chơi: điểm ở xa có thể nằm sau camera, chiếu ra sai.
	var step := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	hud.quest_guide.point(cam.unproject_position(from + step) - cam.unproject_position(from),
		Vector2(to.x - from.x, to.z - from.z).length(), _guide_portrait)

func _setup_world_map() -> void:
	if hud.world_map == null:
		return
	hud.world_map.can_open = func() -> bool:
		return hud.is_map_enabled() \
			and GameManager.state == Constants.GameState.PLAYING \
			and not DialogManager.is_running() \
			and not CutsceneDirector.is_playing() \
			and not (hud.book and hud.book.visible) \
			and not _grilling \
			and not hud.is_shop_open() \
			and not _picture_panel_open()
	if hud.book:
		hud.book.opened.connect(func(_page: String) -> void: hud.world_map.close())

func _refresh_map_availability() -> void:
	var enabled := hud.map_enabled and not _is_map_disabled_area()
	hud.set_map_enabled(enabled)

func _is_map_disabled_area() -> bool:
	var area_path := GameManager.current_area_path
	if area_path.is_empty():
		var cur := get_tree().current_scene
		if cur:
			area_path = cur.scene_file_path
	var lower := area_path.to_lower()
	for kw in MAP_DISABLED_PATH_KEYWORDS:
		if kw in lower:
			return true
	return false

func _on_book_open_denied() -> void:
	if _boss != null and is_instance_valid(_boss) \
			and GameManager.state == Constants.GameState.PLAYING \
			and not CutsceneDirector.is_playing() \
			and not DialogManager.is_running():
		hud.whisper("Không thể mở Sổ Phù Thủy khi đang giao chiến với Boss!", 2.2)

## Vẽ dấu nhiệm vụ (QuestIndicator trên NPC, QuestTarget trong level) và dấu cửa hàng (ShopMapMarker) lên minimap.
func _sync_quest_markers() -> void:
	var seen := {}
	_guide = {}
	var has_player := _player != null and is_instance_valid(_player)
	for n in get_tree().get_nodes_in_group(Constants.Groups.QUEST_TARGET):
		if not n.has_method("get_minimap_marker"):
			continue
		var m: Dictionary = n.get_minimap_marker()
		if m.is_empty():
			continue
		var id := "quest_%d" % n.get_instance_id()
		hud.minimap.set_marker(id, m["kind"], m["pos"], m.get("pinned", true), m.get("color", Color.WHITE))
		seen[id] = true
		if has_player and m.get("npc_id", &"") != &"":
			var dist := _player.global_position.distance_to(m["world"])
			if _guide.is_empty() or dist < _guide["dist"]:
				_guide = {"pos": m["world"], "npc_id": m["npc_id"], "dist": dist}
	for id in _quest_marker_ids.keys():
		if not seen.has(id):
			hud.minimap.remove_marker(id)
	_quest_marker_ids = seen

## Ghi tên các DiscoveryZone đã khám phá lên minimap; gỡ tên của vùng không còn (đổi map).
func _sync_place_labels() -> void:
	var seen := {}
	for z in get_tree().get_nodes_in_group(Constants.Groups.DISCOVERY_ZONE):
		var zone := z as DiscoveryZone
		if zone == null or not zone.show_on_map or zone.area_name == "" or not zone.is_discovered():
			continue
		var id := "place_%d" % zone.get_instance_id()
		hud.minimap.set_place_label(id, zone.area_name, zone.get_map_position())
		seen[id] = true
	for id in hud.minimap.get_place_ids():
		if not seen.has(id):
			hud.minimap.remove_place_label(id)

# =================== Nghe EventBus ===================

func _on_discovery_zone_entered(z: Node, show_banner: bool) -> void:
	var zone := z as DiscoveryZone
	if zone == null:
		return
	if show_banner and zone.area_name != "":
		hud.area_banner.show_banner(zone.area_name, zone.sub_text, "", -1.0)
	_sync_place_labels()                       # tên hiện lên bản đồ ngay, không đợi lượt quét
	if zone.set_area_label and zone.area_name != "":
		_zone_stack.erase(zone)
		_zone_stack.append(zone)
		hud.minimap.set_area_name(zone.area_name)

func _on_discovery_zone_exited(z: Node) -> void:
	if not _zone_stack.has(z):
		return
	_zone_stack.erase(z)
	_zone_stack = _zone_stack.filter(func(x): return is_instance_valid(x))
	hud.minimap.set_area_name(_zone_stack.back().area_name if not _zone_stack.is_empty() else "")

## Đổi map: bỏ hết vùng đang đứng, nhãn tên khu vực về trống.
func _on_area_change_started() -> void:
	_zone_stack.clear()
	hud.minimap.set_area_name("")

func _on_damage_dealt(target: Node, result: DamageResult) -> void:
	var node := target as Node3D
	if node == null:
		return
	var kind := "thuong"
	match result.relation:
		ElementChart.Relation.COUNTERS:  kind = "khac_che"
		ElementChart.Relation.COUNTERED: kind = "bi_tru"
	if result.packet and result.packet.is_reaction:
		kind = "chi_mang"
	
	var h: Variant = node.get("damage_number_height")   # quái to (boss) tự khai báo độ cao số
	var up := float(h) if h != null else 1.0
	hud.spawn_damage(node.global_position + Vector3.UP * up, int(roundi(result.amount)), kind)

func _on_prompt_shown(anchor: Node3D, text: String, name_text: String) -> void:
	var key := TWFSkillSlot.key_label(&"interact")
	hud.prompt.show_for(anchor, text, name_text, key if key != "" else "F")

func _on_prompt_hidden() -> void:
	hud.prompt.hide()

## Chủ thể trong signal cho phép lọc đúng túi đồ của Player —
## rương hay cửa hàng dùng chung ItemInventory sẽ không làm HUD nhảy số.
func _on_gold_changed(inventory: Node, total: int, _delta: int) -> void:
	if inventory == _inventory:
		hud.set_gold(total)

func _on_item_changed(inventory: Node, item_id: StringName, _total: int, delta: int) -> void:
	if inventory != _inventory:
		return
	if item_id == &"thuoc_mo_khang_ong":
		_refresh_consumable_slot()
	if delta <= 0:
		return
	if item_id == _suppress_fish_toast:
		_suppress_fish_toast = &""
		return
	if _grilling or hud.is_shop_open():
		return
	var data := ItemDB.get_item(item_id)
	if data:
		hud.toast(data.icon, data.display_name, "+%d" % delta)

func _on_quest_started(quest: QuestData) -> void:
	if QuestManager.is_shown(quest):
		hud.show_quest_banner("new", quest.title)
	# Tracker được vẽ qua quest_tracked_changed, không vẽ ở đây.

func _on_quest_completed(quest: QuestData) -> void:
	# Quest ẩn cũng báo — đây là lúc duy nhất người chơi biết đến nó.
	hud.show_quest_banner("done", quest.title, _reward_text(quest))

## _evaluate() phát signal này cho MỌI quest active ở MỖI lần đổi cờ,
## nên chỉ vẽ lại khi đúng quest đang theo dõi.
func _on_quest_progress(quest: QuestData) -> void:
	if quest == QuestManager.get_tracked():
		_show_tracker(quest)

func _on_tracked_changed(quest: QuestData) -> void:
	if quest:
		_show_tracker(quest)
	else:
		hud.tracker.visible = false

func _on_reaction_triggered(target: Node, reaction_id: StringName, pos: Vector3, stacks: int) -> void:
	var text: String = reaction_texts.get(reaction_id, "")
	if text == "":
		return
	var node := target as Node3D
	var at := node.global_position if node else pos
	var tier := BurnBurst.DEFAULT.get_tier(stacks) if reaction_id == BurnBurst.DEFAULT.id else null
	at += Vector3.UP * (tier.text_height if tier else reaction_height)
	var delay: float = reaction_delays.get(reaction_id, 0.0)
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if not is_inside_tree() or not is_instance_valid(hud):
			return
	hud.spawn_reaction_text(at, text, reaction_colors.get(reaction_id, Color("#FF8A3D")),
		tier.text_size if tier else reaction_font_size)

func _redraw_tracker() -> void:
	_on_tracked_changed(QuestManager.get_tracked())

func _show_tracker(quest: QuestData) -> void:
	var rows: Array = []
	for i in QuestManager.get_visible_indices(quest):
		var obj: QuestObjective = quest.objectives[i]
		var progress := ""
		if obj.shows_counter():
			progress = "%d/%d" % [obj.get_progress(quest.id, i), obj.get_required()]
		rows.append({ "text": obj.description, "progress": progress,
			"done": obj.is_complete(quest.id, i) })
	var npc := QuestManager.get_report_npc(quest)
	if npc != &"" and QuestManager.is_ready(quest.id):
		rows.append({ "text": "Quay về gặp %s" % DialogManager.npc_name(npc) })
	var header := "Nhiệm vụ chính" if quest.type == QuestData.Type.MAIN else "Nhiệm vụ phụ"
	hud.tracker.set_quest(header, quest.title, rows)

func _reward_text(quest: QuestData) -> String:
	var parts: PackedStringArray = []
	if quest.reward_gold > 0:
		parts.append("+%d vàng" % quest.reward_gold)
	for item_id in quest.reward_items:
		var data := ItemDB.get_item(item_id)
		var item_name := data.display_name if data else String(item_id)
		parts.append("%s ×%d" % [item_name, quest.reward_items[item_id]])
	return "  ·  ".join(parts)

# =================== Thanh máu Boss ===================

func _on_boss_fight_started(boss: Node) -> void:
	var e := boss as EnemyCharacter
	if e == null or e == _boss or hud.boss == null:
		return
	_unbind_boss()
	_boss = e
	if hud.owl_bubble:
		hud.owl_bubble.clear()
	if hud.book and hud.book.is_open():
		hud.book.close()
	if hud.world_map and hud.world_map.visible:
		hud.world_map.close()
	if hud.book_button and hud.book_button.book_icon:
		hud.book_button.book_icon.modulate = Color(0.55, 0.55, 0.55, 0.85)
	var boss_name := e.data.display_name if (e.data and e.data.display_name != "") else String(e.name)
	var phase_percents: Array = []
	if e.data:
		for p in e.data.phases:
			if p:
				phase_percents.append(p.below_health_ratio * 100.0)
	hud.boss.show_boss(boss_name, phase_percents)
	var armor := hud.boss.get_node_or_null("Armor") as CanvasItem
	if armor:
		armor.visible = false
	if e.health:
		e.health.health_changed.connect(_on_boss_hp_changed)
		hud.boss.set_hp(e.health.current, e.health.max_health)

func _on_boss_hp_changed(cur: float, max_value: float) -> void:
	if hud.boss:
		hud.boss.set_hp(cur, max_value)

func _on_boss_fight_ended(boss: Node) -> void:
	if boss != _boss:
		return
	_unbind_boss()
	if hud.book_button and hud.book_button.book_icon:
		hud.book_button.book_icon.modulate = Color.WHITE
	if hud.boss:
		hud.boss.visible = false

func _unbind_boss() -> void:
	if _boss and is_instance_valid(_boss) and _boss.health \
			and _boss.health.health_changed.is_connected(_on_boss_hp_changed):
		_boss.health.health_changed.disconnect(_on_boss_hp_changed)
	_boss = null


# =================== Câu cá & Thông báo chung ===================

func _on_toast_requested(icon: Texture2D, text: String, sub_text: String, kind: String) -> void:
	hud.toast(icon, text, sub_text, kind)


func _on_owl_hint_requested(text: String) -> void:
	if hud.owl_bubble and _boss == null:
		hud.owl_bubble.say(text)


func _on_owl_prompt_shown(text: String) -> void:
	if hud.owl_bubble and _boss == null:
		hud.owl_bubble.show_prompt(text)


func _on_owl_prompt_hidden() -> void:
	if hud.owl_bubble:
		hud.owl_bubble.hide_prompt()


func _on_fishing_state_changed(state: StringName, payload: Dictionary) -> void:
	match state:
		&"casting":
			hud.set_fishing_hud_hidden(true)
		&"result":
			var suppress_id := StringName(payload.get("suppress_toast_id", &""))
			if suppress_id != &"":
				_suppress_fish_toast = suppress_id
		&"discovery":
			if hud.fish_discovery:
				hud.fish_discovery.show_discovery(payload)
		&"discovery_closed":
			if hud.fish_discovery:
				hud.fish_discovery.dismiss()
		&"closed":
			_suppress_fish_toast = &""
			if hud.fish_discovery:
				hud.fish_discovery.dismiss()
			hud.set_fishing_hud_hidden(false)

	if hud.fishing_ui:
		hud.fishing_ui.show_state(state, payload)


func _on_grill_state_changed(state: StringName, payload: Dictionary) -> void:
	match state:
		&"entering":
			_grilling = true
			if hud.world_map and hud.world_map.visible:
				hud.world_map.close()
			hud.set_gameplay_hud_hidden(true, 0.2)
		&"closed":
			_grilling = false
			hud.set_gameplay_hud_hidden(false, 0.25)
	if hud.grill_ui:
		hud.grill_ui.show_state(state, payload)


# =================== Ô trạng thái buff Thuốc Mỡ Sáp ===================
# Thuốc mỡ giờ dùng qua 2 ô dùng nhanh Q / E như mọi vật phẩm tiêu hao;
# ConsumableSlot chỉ còn báo buff đang có hiệu lực.

func _on_flag_changed(flag_name: String, _value: Variant) -> void:
	if flag_name == "moc.buff.queen_resist":
		_refresh_consumable_slot()
	elif flag_name == ExperienceComponent.F_POINTS:   # lên cấp, thưởng nhiệm vụ, tiêu điểm đều đi qua cờ này
		_refresh_point_dot()

## Chấm đỏ trên nút Sổ Phù Thủy khi còn điểm kỹ năng chưa dùng.
func _refresh_point_dot() -> void:
	if hud.book_button:
		hud.book_button.set_has_points(int(WorldState.get_flag(ExperienceComponent.F_POINTS, 0)) > 0)


func _refresh_consumable_slot() -> void:
	if hud.consumable_slot == null:
		return
	var active := WorldState.is_set("moc.buff.queen_resist")
	var data := ItemDB.get_item(&"thuoc_mo_khang_ong")
	hud.consumable_slot.set_state(0, active, data.icon if data else null)


# =================== 2 ô dùng nhanh vật phẩm (Q / E) ===================

func _can_use_items() -> bool:
	if _player == null or not is_instance_valid(_player) or not _player.controls_enabled:
		return false
	if GameManager.state != Constants.GameState.PLAYING or DialogManager.is_running():
		return false
	if CutsceneDirector.is_playing():
		return false
	if hud.book and hud.book.visible:
		return false
	if hud.is_shop_open():
		return false
	if _picture_panel_open():
		return false
	return true


## Người chơi đang tự điều khiển nhân vật, không bảng nào che (điều khiển cảm ứng hỏi mỗi frame).
func can_play() -> bool:
	return _can_use_items() and not _grilling


## Đang mở panel xem / ghép tranh (câu đố cửa hang): chặn Sổ, Bản đồ, dùng vật phẩm nhanh.
func _picture_panel_open() -> bool:
	return hud.picture_binder != null and hud.picture_binder.is_open()


func _use_quick_slot(index: int) -> void:
	if not _can_use_items():
		return
	var slot: TWFQuickItemSlot = hud.quick_slots[index] if index < hud.quick_slots.size() else null
	var id := QuickSlots.get_id(index)
	if id == &"":
		if slot:
			slot.flash(false)
		return
	var err := ItemUse.use(_player, id)
	if slot:
		slot.flash(err == "")
	if err == "":
		ItemFlyVfx.drink(_player, ItemDB.get_item(id) as ConsumableData)
	if err != "":
		var data := ItemDB.get_item(id)
		hud.toast(data.icon if data else null, data.display_name if data else "Ô dùng nhanh", err)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	for i in QuickSlots.COUNT:
		if event.is_action_pressed(QuickSlots.ACTIONS[i]):
			if _can_use_items():
				_use_quick_slot(i)
				get_viewport().set_input_as_handled()
			return
