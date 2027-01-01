class_name ForgeBinder
extends Node

## Cầu nối Gameplay (EventBus.forge_opened, ItemInventory, EquipmentComponent, ForgeData) ↔ TWFForgeUI.

@export var forge_ui: TWFForgeUI
@export var hud: TWFHud
@export var forge: ForgeData

var _is_open := false
var _player: PlayerCharacter
var _inventory: ItemInventory
var _equipment: EquipmentComponent


func _ready() -> void:
	forge_ui.craft_requested.connect(_on_craft_requested)
	forge_ui.closed.connect(_close)
	EventBus.forge_opened.connect(_open)


func is_open() -> bool:
	return _is_open


func _open() -> void:
	while DialogManager.is_running():            # thợ rèn mời xong mới mở
		await DialogManager.dialog_ended
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	_inventory = ItemInventory.of_player(get_tree())
	if _is_open or _player == null or _inventory == null:
		return
	_equipment = _player.get_node_or_null("EquipmentComponent") as EquipmentComponent
	_is_open = true
	if hud.book and hud.book.visible:
		hud.book.close()
	if hud.world_map and hud.world_map.visible:
		hud.world_map.close()
	_player.set_controls_enabled(false)
	EventBus.interact_prompt_hidden.emit()
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	hud.set_gameplay_hud_hidden(true, 0.2)
	_fade_quest_tracker(0.0)
	forge_ui.open_panel(_view_data())


func _close() -> void:
	if not _is_open:
		return
	_is_open = false
	forge_ui.close_panel()
	hud.set_gameplay_hud_hidden(false, 0.25)
	_fade_quest_tracker(1.0)
	CutsceneDirector.release_world(self)
	CutsceneDirector.unprotect_player(self)
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)


func _fade_quest_tracker(alpha: float) -> void:
	create_tween().tween_property(hud.tracker, "modulate:a", alpha, 0.2)


func _on_craft_requested(item_id: StringName, equip_now: bool) -> void:
	if not _is_open:
		return
	for r in forge.recipes:
		if r.item.id != item_id or not r.craft(_inventory):
			continue
		var worn := equip_now and _equipment != null and _equipment.equip(item_id) == &""
		forge_ui.set_data(_view_data())
		forge_ui.show_notice("Đã rèn%s %s!" % [" và mặc" if worn else "", r.item.display_name])


## Chỉ gửi các món đã có bản thiết kế.
func _view_data() -> Dictionary:
	var out: Array[Dictionary] = []
	for r in forge.recipes:
		if not r.is_known(_inventory):
			continue
		var mats: Array[Dictionary] = []
		for id in r.materials:
			var m := ItemDB.get_item(id)
			mats.append({"name": m.display_name, "icon": m.icon, "have": _inventory.amount(id), "need": r.materials[id]})
		out.append({
			"id": r.item.id, "name": r.item.display_name, "icon": r.item.icon, "lore": r.item.description,
			"slot": r.item.slot_key(), "slot_name": EquipmentData.SLOT_NAMES[r.item.slot], "rarity": r.item.rarity_key(),
			"lines": TWFStatFormat.collect_equipment(r.item, _player.stats).lines,
			"materials": mats, "fee": r.fee, "can_afford": _inventory.can_afford(r.fee),
			"crafted": _inventory.has(r.item.id), "can_craft": r.can_craft(_inventory),
		})
	return {"forge_name": forge.forge_name, "gold": _inventory.gold, "entries": out}
