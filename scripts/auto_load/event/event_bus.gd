extends Node

# --- Combat ---
#signal damage_dealt(source: Node, target: Node, amount: float, element: Constants.Element)
signal damage_dealt(target: Node, result: DamageResult)
signal status_applied(target: Node, status_id: StringName, stacks: int)
signal status_removed(target: Node, status_id: StringName)
signal reaction_triggered(target: Node, reaction_id: StringName, position: Vector3, stacks: int)
signal skill_cast(caster: Node, skill_id: StringName)
signal entity_died(entity: Node, killer: Node)
signal boss_fight_started(boss: Node)
signal boss_fight_ended(boss: Node)

# --- World ---
signal interactable_triggered(interactable: Node, by: Node)
signal flag_changed(flag: String, value: Variant)

# --- Game Flow ---
signal game_state_changed(old_state: Constants.GameState, new_state: Constants.GameState)
signal area_change_started(area_path: String)
signal area_change_finished(area_path: String)
## DiscoveryZone: người chơi vào / ra vùng. show_banner = lần đầu đến (hoặc vùng bật banner_every_time).
signal discovery_zone_entered(zone: Node, show_banner: bool)
signal discovery_zone_exited(zone: Node)

# --- Interaction ---
signal interact_prompt_shown(anchor: Node3D, text: String, name_text: String)
signal interact_prompt_hidden

# --- Inventory ---
signal item_changed(inventory: Node, item_id: StringName, total: int, delta: int)
signal gold_changed(inventory: Node, total: int, delta: int)

# --- Quest ---
signal quest_started(quest: QuestData)
signal quest_progress_changed(quest: QuestData)
signal quest_completed(quest: QuestData)
signal quest_tracked_changed   # ô theo dõi chính hoặc phụ vừa đổi, hỏi lại QuestManager.get_tracked()

# --- Exp ---
## Cộng XP cho Player. source: kẻ địch bị hạ, QuestData…
signal xp_granted(amount: int, source: Object)

# --- Cutscene ---
signal cutscene_started(cutscene: Node)
signal cutscene_ended(cutscene: Node)

# --- Fishing & Notifications ---
signal fishing_started(spot: Node3D, fish: Resource)
signal fishing_state_changed(state: StringName, payload: Dictionary)
signal fishing_ended(success: bool, fish: Resource)
signal toast_requested(icon: Texture2D, text: String, sub_text: String, kind: String)

# --- Nướng cá ---
## Bếp (GrillSpot) báo giao diện: entering, picking, cooking, message, result, leaving, closed.
signal grill_state_changed(state: StringName, payload: Dictionary)
## Giao diện gửi thao tác chuột về bếp: select (int), turn (-1..1), confirm, back.
signal grill_action_requested(action: StringName, value: Variant)

# --- Shop ---
signal shop_opened(shop_data: ShopData, shop_camera: Node3D)
signal shop_closed(shop_data: ShopData)
## Người chơi bấm vào cái cân của sạp thu mua cá / giao diện sạp vừa đóng. FishStallBinder (HUD) nghe và phát.
## Thợ rèn mở lò (signal "forge:open" trong thoại). ForgeBinder trên HUD nghe.
signal forge_opened
signal fish_stall_opened
signal fish_stall_closed

# --- Picture puzzle ---
## Mở panel xem tranh cỡ lớn (chỉ để ngắm). PicturePanelBinder (HUD) nghe.
signal picture_view_requested(texture: Texture2D)
## Mở panel ghép tranh trượt trên board của bên gọi. PicturePanelBinder (HUD) nghe.
signal sliding_puzzle_requested(board: SlidingPuzzleBoard, texture: Texture2D)
## Panel tranh (xem hoặc ghép) vừa đóng hẳn, điều khiển đã trả lại cho người chơi.
signal picture_panel_closed

# --- Cú ---
## Câu nhắc ngắn của cú, hiện trong bong bóng, không dừng game.
signal owl_hint_requested(text: String)
## Câu hướng dẫn của cú: giữ trong bong bóng tới khi owl_prompt_hidden (tutorial chờ người chơi làm theo).
signal owl_prompt_shown(text: String)
signal owl_prompt_hidden
