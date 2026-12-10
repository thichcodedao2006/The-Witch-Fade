class_name ShopBinder
extends Node

## Cầu nối Gameplay (EventBus.shop_opened, CutsceneDirector, ItemInventory, EquipmentComponent,
## ExperienceComponent, ShopData) ↔ TWFShopUI.

@export var shop_ui: TWFShopUI
@export var hud: TWFHud

const STAT_META := {
	Constants.Stat.MAX_HEALTH: ["hp", "Máu tối đa"],
	Constants.Stat.MAX_MANA: ["mp", "Mana tối đa"],
	Constants.Stat.SPELL_DAMAGE: ["atk", "Sát thương phép"],
	Constants.Stat.DEFENSE: ["def", "Phòng thủ"],
}
const CATEGORY_LABEL := {
	ItemData.Category.CONSUMABLE: "Vật phẩm tiêu hao",
	ItemData.Category.MATERIAL: "Nguyên liệu",
	ItemData.Category.QUEST: "Vật phẩm nhiệm vụ",
	ItemData.Category.KEY: "Chìa khóa",
}
const CATEGORY_KEY := {
	ItemData.Category.MATERIAL: "material",
	ItemData.Category.CONSUMABLE: "consumable",
	ItemData.Category.QUEST: "quest",
	ItemData.Category.EQUIPMENT: "equipment",
	ItemData.Category.KEY: "key",
}

var _active_shop: ShopData = null
var _active_camera: PhantomCamera3D = null
var _is_open := false
var _is_transitioning := false
var _player_fade: Tween

const PLAYER_FADE_TIME := 0.25

var _player: PlayerCharacter = null
var _inventory: ItemInventory = null
var _equipment: EquipmentComponent = null


func _ready() -> void:
	if hud == null:
		hud = get_parent() as TWFHud
	if shop_ui == null and hud:
		shop_ui = hud.shop_ui
	if shop_ui == null:
		push_warning("ShopBinder: chưa gán 'shop_ui'")
		return
	shop_ui.buy_requested.connect(_on_buy_requested)
	shop_ui.closed.connect(_on_shop_closed)
	EventBus.shop_opened.connect(_on_shop_opened)


func is_shop_open() -> bool:
	return _is_open or _is_transitioning


func _find_player() -> bool:
	if _player and is_instance_valid(_player):
		return true
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if _player == null:
		push_warning("ShopBinder: không tìm thấy Player")
		return false
	_inventory = _player.get_node_or_null("ItemInventory") as ItemInventory
	_equipment = _player.get_node_or_null("EquipmentComponent") as EquipmentComponent
	return true


func _on_shop_opened(shop_data: ShopData, shop_camera: Node3D) -> void:
	if shop_data == null or _is_open or _is_transitioning:
		return
	if not _find_player():
		return
	_is_transitioning = true
	_active_shop = shop_data
	_active_camera = shop_camera as PhantomCamera3D

	if hud and hud.book and hud.book.visible:
		hud.book.close()
	if hud and hud.world_map and hud.world_map.visible:
		hud.world_map.close()

	_player.set_controls_enabled(false)
	EventBus.interact_prompt_hidden.emit()
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	if hud:
		hud.set_gameplay_hud_hidden(true, 0.2)
	_set_player_hidden(true)

	if _active_camera:
		await CutsceneDirector.focus_camera(_active_camera)
		if not is_instance_valid(self):
			return

	_is_transitioning = false
	_is_open = true
	# open_panel() reset bộ lọc / lựa chọn → phải gọi trước set_data() để lưới và chi tiết vẽ lại đúng
	shop_ui.open_panel()
	shop_ui.set_data(_build_view_data())


func _on_shop_closed() -> void:
	if not _is_open or _is_transitioning:
		return
	_is_transitioning = true
	_is_open = false
	var closed_shop := _active_shop
	shop_ui.close_panel()

	_set_player_hidden(false)
	if _active_camera:
		await CutsceneDirector.release_camera()
		if not is_instance_valid(self):
			return

	_active_shop = null
	_active_camera = null
	if hud:
		hud.set_gameplay_hud_hidden(false, 0.25)
	CutsceneDirector.release_world(self)
	CutsceneDirector.unprotect_player(self)
	if _player and is_instance_valid(_player):
		_player.set_controls_enabled(true)
	_is_transitioning = false
	if closed_shop:
		EventBus.shop_closed.emit(closed_shop)


## Ẩn nhân vật khi camera quay trước gian hàng (khung hình chỉ còn shop + chủ tiệm),
## hiện lại khi đóng shop. Mờ dần Sprite3D cho đỡ giật, rồi tắt hẳn cả node Player.
func _set_player_hidden(hidden: bool) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player_fade and _player_fade.is_valid():
		_player_fade.kill()
	var sprite := _player.get_node_or_null("Sprite3D") as SpriteBase3D
	if hidden:
		if sprite == null:
			_player.visible = false
			return
		_player_fade = create_tween()
		_player_fade.tween_property(sprite, "modulate:a", 0.0, PLAYER_FADE_TIME)
		_player_fade.tween_callback(func() -> void:
			_player.visible = false)
	else:
		_player.visible = true
		if sprite == null:
			return
		sprite.modulate.a = 0.0
		_player_fade = create_tween()
		_player_fade.tween_property(sprite, "modulate:a", 1.0, PLAYER_FADE_TIME)


func _on_buy_requested(item_id_str: String, equip_now: bool) -> void:
	if not _is_open or _active_shop == null or not _find_player() or _inventory == null:
		return
	var item_id := StringName(item_id_str)
	var entry := _active_shop.find_entry(item_id)
	if entry == null or entry.item == null or not entry.is_unlocked():
		return

	var remaining := _active_shop.get_remaining_stock(entry)
	if remaining == 0:
		return

	var player_lv := _player.experience.get_level() if _player.experience else 1
	var eq_data := entry.item as EquipmentData
	if eq_data and player_lv < eq_data.required_level:
		return

	var price := entry.get_price()
	if not _inventory.can_afford(price):
		return
	if not _inventory.spend_gold(price):
		return

	_inventory.add(item_id, 1)
	_active_shop.record_purchase(item_id, 1)

	var equipped_ok := false
	if equip_now and eq_data and _equipment:
		equipped_ok = _equipment.equip(item_id) == &""

	EventBus.toast_requested.emit(
		entry.item.icon,
		entry.item.display_name,
		"Đã mua & trang bị (-%s vàng)" % TWFUI.fmt_int(price) if equipped_ok \
			else "Đã mua (-%s vàng)" % TWFUI.fmt_int(price),
		"normal"
	)
	shop_ui.set_data(_build_view_data())


func _build_view_data() -> Dictionary:
	var gold := _inventory.gold if _inventory else 0
	var player_lv := _player.experience.get_level() if _player and _player.experience else 1
	var list: Array = []
	if _active_shop:
		for entry in _active_shop.entries:
			if entry == null or entry.item == null or not entry.is_unlocked():
				continue
			list.append(_entry_dict(entry, gold, player_lv))
	return {
		"shop_name": _active_shop.shop_name if _active_shop else "Cửa Hàng Trang Bị",
		"gold": gold,
		"player_level": player_lv,
		"entries": list,
	}


func _entry_dict(entry: ShopEntry, gold: int, player_lv: int) -> Dictionary:
	var item := entry.item
	var price := entry.get_price()
	var remaining := _active_shop.get_remaining_stock(entry)
	var sold_out := remaining == 0
	var owned := _inventory != null and _inventory.has(item.id)
	var eq := item as EquipmentData
	var is_eq := eq != null

	var base := {
		"id": String(item.id),
		"name": item.display_name,
		"icon": item.icon,
		"lore": item.description,
		"category": CATEGORY_KEY.get(item.category, "material"),
		"category_name": CATEGORY_LABEL.get(item.category, "Vật phẩm"),
		"is_equipment": is_eq,
		"price": price,
		"remaining_stock": remaining,
		"sold_out": sold_out,
		"owned": owned,
		"can_afford": gold >= price,
		"level_ok": true,
		"equipped": _equipment != null and _equipment.is_equipped(item.id),
		"locked": false,
		"new": false,
		"lines": [],
		"compare_name": "",
		"compare_lines": [],
	}

	if is_eq:
		var mods := _collect_mods(eq)
		var cur := _equipment.get_equipped(eq.slot) if _equipment else null
		var cur_mods := _collect_mods(cur) if cur else {}
		var cmp := _compare_mods(mods.map, cur_mods.map if cur else {})
		base["slot"] = eq.slot_key()
		base["slot_name"] = EquipmentData.SLOT_NAMES[eq.slot]
		base["rarity"] = eq.rarity_key()
		base["level"] = eq.item_level
		base["req_level"] = eq.required_level
		base["upgrade"] = eq.upgrade
		base["level_ok"] = player_lv >= eq.required_level
		base["lines"] = mods.lines
		base["compare_name"] = cur.display_name if cur else ""
		base["compare_lines"] = cmp
	else:
		base["count"] = 1
		base["lines"] = [item.description] if item.description != "" else []
		base["lore"] = ""

	return base


func _collect_mods(eq: EquipmentData) -> Dictionary:
	var lines: Array = []
	var map := {}
	if eq == null:
		return {"lines": lines, "map": map}
	for m in eq.modifiers:
		if m == null:
			continue
		var meta: Array = STAT_META.get(m.stat, ["", "Chỉ số"])
		var key: String = meta[0]
		var stat_label: String = meta[1]
		var pct := m.op != Constants.ModifierOp.FLAT
		var v := m.value * (100.0 if pct else 1.0)
		if m.op == Constants.ModifierOp.MULTIPLY:
			v = (m.value - 1.0) * 100.0
		var num := str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
		var sign_txt := "+" if v >= 0.0 else ""
		lines.append("%s%s%s %s" % [sign_txt, num, "%" if pct else "", stat_label])
		if key != "":
			map[key] = float(map.get(key, 0.0)) + v
	return {"lines": lines, "map": map}


func _compare_mods(new_map: Dictionary, cur_map: Dictionary) -> Array:
	var out: Array = []
	var stat_names := {"hp": "Máu tối đa", "mp": "Mana tối đa", "atk": "Sát thương phép", "def": "Phòng thủ"}
	var keys := {}
	for k in new_map:
		keys[k] = true
	for k in cur_map:
		keys[k] = true
	for k in keys:
		var dv: float = float(new_map.get(k, 0.0)) - float(cur_map.get(k, 0.0))
		if is_zero_approx(dv):
			continue
		var abs_v := absf(dv)
		var num := str(roundi(abs_v)) if is_equal_approx(abs_v, roundf(abs_v)) else "%.1f" % abs_v
		var txt := "%s %s%s" % [stat_names.get(k, k), "+" if dv > 0.0 else "−", num]
		out.append([txt, dv > 0.0])
	return out
