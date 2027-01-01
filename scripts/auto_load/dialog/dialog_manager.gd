# res://dialog/dialog_manager.gd  → Autoload "DialogManager" (không đặt class_name)
extends Node

## Cầu nối giữa game và Dialogic:
## - start(): khóa điều khiển người chơi, ẩn gợi ý tương tác, chạy timeline.
## - Hết timeline: mở khóa, phát dialog_ended.
## - Sự kiện Signal trong timeline được dịch thành hành động trong game.
##   Cú pháp: "flag:ten_co"  "unflag:ten_co"  (sau này thêm "quest:id", "item:id:so_luong"…)
## - Hội thoại ngoài cutscene: giữ thế giới (quái, đạn dừng logic, vẫn chạy animation),
##   người chơi không mất máu. Hội thoại trong cutscene: Cutscene.world_mode quyết định.

signal dialog_started(timeline: String)
signal dialog_ended(timeline: String)

## Lớp vẽ của hộp thoại (trên HUD = 10).
@export var dialog_layer := 30
## Nói chuyện (ngoài cutscene) thì dừng quái và đạn, hết thoại chạy tiếp.
@export var hold_world_in_dialog := true

## Ánh xạ tên file .dch -> id SoundCue voice trong SoundLibrary (bus Voice).
const VOICE_CUE_BY_CHARACTER := {
	"witch": &"dialog_voice_main",
	"new_witch": &"dialog_voice_main",
	"entity": &"dialog_voice_entity",
	"old_hag": &"dialog_voice_woman",
	"villager_ganh_nuoc": &"dialog_voice_woman",
	"villager_hai_nam": &"dialog_voice_woman",
	"villager_hang_rau": &"dialog_voice_woman",
	"villager_det_vai": &"dialog_voice_woman",
	"carpenter": &"dialog_voice_man",
	"castle_servant": &"dialog_voice_man",
	"city_lord": &"dialog_voice_man",
	"craftsman": &"dialog_voice_man",
	"equipment_shopkeeper": &"dialog_voice_man",
	"fisherman": &"dialog_voice_man",
	"gate_guard_old": &"dialog_voice_man",
	"gate_guard_young": &"dialog_voice_man",
	"merchant": &"dialog_voice_man",
	"novice_horse_keeper": &"dialog_voice_man",
	"ritual_keeper": &"dialog_voice_woman",
	"repair_foreman": &"dialog_voice_man",
	"repair_apprentice": &"dialog_voice_man",
	"trade_chief": &"dialog_voice_man",
	"trade_horse_keeper": &"dialog_voice_man",
	"trade_sidekick_01": &"dialog_voice_man",
	"trade_sidekick_02": &"dialog_voice_man",
	"village_chief": &"dialog_voice_man",
	"village_scout": &"dialog_voice_man",
	"villager_chan_de": &"dialog_voice_man",
	"villager_ganh_hang": &"dialog_voice_man",
	"blacksmith": &"dialog_voice_man",
	"villager_tieu_phu": &"dialog_voice_man",
}

var current := ""
## NPC đang nói chuyện (NPCCharacter tự gán khi bắt đầu thoại) — dùng cho signal "npc_anim", "shop".
var speaker_npc: Node = null
var _holding_world := false
var _pending_shop_component: ShopComponent = null

func _ready() -> void:
	# Nạp lại danh sách .dch / .dtl trong bộ nhớ (không ghi đè project.godot)
	# để mọi nhân vật & timeline mới tạo hoạt động ngay lần chạy đầu tiên.
	DialogicResourceUtil.update_directory("dch")
	DialogicResourceUtil.update_directory("dtl")
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	Dialogic.signal_event.connect(_on_signal_event)
	if Dialogic.has_subsystem("Text"):
		Dialogic.Text.text_started.connect(_on_dialog_text_started)
		Dialogic.Text.text_finished.connect(_on_dialog_text_finished)
		Dialogic.Text.textbox_visibility_changed.connect(_on_textbox_visibility_changed)

func is_running() -> bool:
	return current != ""

## Dừng thoại đang chạy (bỏ qua cutscene). Đi qua _on_timeline_ended như khi thoại hết bình thường.
func stop() -> void:
	if is_running():
		Dialogic.end_timeline()

func start(timeline: String) -> void:
	if is_running() or timeline == "":
		return
	current = timeline
	_set_player_controls(false)
	_set_world_held(true)
	EventBus.interact_prompt_hidden.emit()
	dialog_started.emit(timeline)
	var layout: Node = Dialogic.start(_resolve_timeline(timeline))
	_raise_layout(layout)

func _resolve_timeline(timeline: String) -> String:
	if "://" in timeline:
		return timeline
	var direct_path := "res://dialog/timelines/%s.dtl" % timeline
	if ResourceLoader.exists(direct_path):
		return direct_path
	return timeline

func _on_timeline_ended() -> void:
	AudioManager.stop_dialog_voice(0.08)
	speaker_npc = null
	var finished := current
	current = ""
	var pending_shop := _pending_shop_component
	_pending_shop_component = null
	_block_player_skills_briefly(0.2)
	_set_player_controls(true)
	_set_world_held(false)
	dialog_ended.emit(finished)
	if pending_shop and is_instance_valid(pending_shop):
		pending_shop.open_shop()

## Giữ thế giới trước rồi mới bảo vệ người chơi (nhả theo thứ tự ngược lại),
## để quái đang bị giữ không bỏ mục tiêu.
func _set_world_held(on: bool) -> void:
	if on:
		if not hold_world_in_dialog or _holding_world or CutsceneDirector.is_playing():
			return
		_holding_world = true
		CutsceneDirector.hold_world(self)
		CutsceneDirector.protect_player(self)
	elif _holding_world:
		_holding_world = false
		CutsceneDirector.release_world(self)
		CutsceneDirector.unprotect_player(self)

## Dịch signal trong timeline thành hành động của game. WorldState là nguồn sự thật.
func _on_signal_event(argument: Variant) -> void:
	var parts := String(argument).split(":")
	match parts[0]:
		"flag":
			WorldState.set_flag(parts[1], true)
		"unflag":
			WorldState.set_flag(parts[1], false)
		"counter":
			WorldState.add_counter(parts[1])
		"item":
			# "item:give:thanh_diep:3"  |  "item:take:thu_gioi_thieu:1"
			var inv := ItemInventory.of_player(get_tree())
			var id := StringName(parts[2])
			var amount: int = int(parts[3]) if parts.size() > 3 else 1
			if inv == null:
				push_warning("DialogManager: không tìm thấy ItemInventory")
			elif parts[1] == "give":
				inv.add(id, amount)
			elif parts[1] == "take":
				inv.remove(id, amount)
		"gold":
			# "gold:50"  |  "gold:-30"
			var inv_g := ItemInventory.of_player(get_tree())
			if inv_g:
				inv_g.add_gold(int(parts[1]))
		"consumable":
			# "consumable:queen_resist"
			if parts.size() > 1 and parts[1] == "queen_resist":
				use_queen_resist_ointment()
		"quest":
			# "quest:start:mq_moc_01" | "quest:complete:mq_moc_01"
			# "quest:objective:mq_moc_01:1"  (đánh dấu mục tiêu FlagObjective)
			var quest_id := StringName(parts[2])
			match parts[1]:
				"start":
					QuestManager.start(quest_id)
				"complete":
					QuestManager.complete(quest_id)
				"objective":
					QuestManager.set_objective_flag(quest_id, int(parts[3]))
				_:
					push_warning("DialogManager: quest chưa hỗ trợ: %s" % argument)
		"npc_anim":
			# "npc_anim:count_coins:1.5" → NPC đang nói chuyện chạy anim 1.5 s, thoại chờ xong mới đi tiếp
			# "npc_anim:hand_over"       → không ghi giây: lấy đúng độ dài animation
			var anim := parts[1] if parts.size() > 1 else ""
			var secs: float = float(parts[2]) if parts.size() > 2 else 0.0
			if speaker_npc and speaker_npc.has_method("play_dialog_anim"):
				secs = speaker_npc.play_dialog_anim(anim, secs)
				if secs > 0.0:
					_pause_dialog_for(secs)
			else:
				push_warning("DialogManager: npc_anim nhưng không có NPC đang nói chuyện")
		"player_anim":
			# "player_anim:cutscene/kneel_rise" → Player chạy animation ngay giữa thoại (cutscene)
			var pl := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
			if pl and pl.has_method("play_anim"):
				pl.play_anim(parts[1])
		"forge":
			# "forge:open" → mở giao diện lò rèn khi thoại kết thúc
			EventBus.forge_opened.emit()
		"shop":
			# "shop:open" → mở ShopComponent gắn trên NPC đang nói chuyện ngay khi thoại kết thúc
			if parts.size() > 1 and parts[1] == "open":
				var comp := _find_shop_component(speaker_npc)
				if comp:
					_pending_shop_component = comp
				else:
					push_warning("DialogManager: shop:open nhưng NPC hiện tại không có ShopComponent")
		_:
			push_warning("DialogManager: signal chưa hỗ trợ: %s" % argument)


func _find_shop_component(node: Node) -> ShopComponent:
	if node == null or not is_instance_valid(node):
		return null
	if node is ShopComponent:
		return node as ShopComponent
	for child in node.get_children():
		if child is ShopComponent:
			return child as ShopComponent
	return null

func _set_player_controls(on: bool) -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if player and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)

## Chặn cast chiêu ngắn sau khi đóng thoại để cú click chuột/bấm phím tắt hộp thoại không vô tình tung chiêu.
func _block_player_skills_briefly(seconds: float) -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if player and player.has_method("block_skills"):
		player.block_skills(&"dialog_end", seconds)


## Kích hoạt Thuốc Mỡ Sáp Thảo Dược (-20% sát thương Ong Chúa suốt trận Boss).
func use_queen_resist_ointment() -> bool:
	if WorldState.is_set("moc.buff.queen_resist"):
		return false
	var inv := ItemInventory.of_player(get_tree())
	if inv == null or not inv.has(&"thuoc_mo_khang_ong"):
		return false
	if not inv.remove(&"thuoc_mo_khang_ong", 1):
		return false
	WorldState.set_flag("moc.buff.queen_resist", true)
	var data := ItemDB.get_item(&"thuoc_mo_khang_ong")
	EventBus.toast_requested.emit(
		data.icon if data else null,
		"Đã thoa Thuốc Mỡ Sáp",
		"Giảm 20% sát thương từ Ong Chúa",
		"normal"
	)
	return true

## Đặt mọi CanvasLayer của giao diện hội thoại lên trên HUD.
func _raise_layout(layout: Node) -> void:
	if layout == null:
		return
	if layout is CanvasLayer:
		(layout as CanvasLayer).layer = dialog_layer
	for c in layout.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).layer = dialog_layer


## Ẩn khung thoại và dừng timeline trong seconds giây (chờ animation của NPC chạy xong).
func _pause_dialog_for(seconds: float) -> void:
	AudioManager.stop_dialog_voice(0.05)
	if Dialogic.has_subsystem("Text"):
		Dialogic.Text.hide_textbox()
	Dialogic.paused = true
	await get_tree().create_timer(seconds).timeout
	Dialogic.paused = false


func _on_dialog_text_started(info: Dictionary) -> void:
	var cue_id := _voice_cue_for_speaker(info.get("character"))
	if cue_id == &"":
		AudioManager.stop_dialog_voice(0.05)
		return
	AudioManager.play_dialog_voice(cue_id)


func _on_dialog_text_finished(_info: Dictionary) -> void:
	AudioManager.stop_dialog_voice(0.08)


func _on_textbox_visibility_changed(visible: bool) -> void:
	if not visible:
		AudioManager.stop_dialog_voice(0.05)


func _voice_cue_for_speaker(character: Variant) -> StringName:
	if character == null:
		return &""
	var char_id := ""
	if character is Resource:
		var res_path := (character as Resource).resource_path
		if res_path != "":
			char_id = res_path.get_file().get_basename()
	elif character is String or character is StringName:
		char_id = String(character)
	if char_id == "":
		return &""
	return VOICE_CUE_BY_CHARACTER.get(char_id, &"")

# =================== Tra cứu nhân vật ===================
## npc_id (NPCData) trùng tên file .dch nên dùng lại được tên và chân dung của hội thoại.

func npc_name(npc_id: StringName) -> String:
	var c := DialogicResourceUtil.get_character_resource(npc_id)
	return c.display_name if c else ""

func npc_portrait(npc_id: StringName) -> Texture2D:
	var c := DialogicResourceUtil.get_character_resource(npc_id)
	if c == null:
		return null
	var portrait: Dictionary = c.portraits.get(c.default_portrait, {})
	var path := str(portrait.get("export_overrides", {}).get("image", "")).trim_prefix('"').trim_suffix('"')
	return load(path) if ResourceLoader.exists(path) else null
