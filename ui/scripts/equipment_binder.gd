class_name EquipmentBinder
extends Node

## Cầu nối Player (StatsComponent, ItemInventory, EquipmentComponent, ExperienceComponent)
## ↔ TWFEquipmentScreen. Đổ dữ liệu mỗi lần trang Túi đồ được mở.

@export var screen: TWFEquipmentScreen
## Số ô tối đa của túi đồ (chỉ để hiển thị).
@export var capacity := 40
## Mốc để vẽ độ dài thanh chỉ số (giá trị = mốc → đầy thanh).
@export var stat_caps := {"hp": 400.0, "mp": 300.0, "st": 200.0, "atk": 200.0, "def": 50.0}

const STAT_OF := {
	"hp": Constants.Stat.MAX_HEALTH, "mp": Constants.Stat.MAX_MANA,
	"atk": Constants.Stat.SPELL_DAMAGE, "def": Constants.Stat.DEFENSE,
}

var _player: PlayerCharacter
var _equipment: EquipmentComponent
var _inventory: ItemInventory

func _ready() -> void:
	if screen == null:
		screen = get_parent() as TWFEquipmentScreen
	assert(screen != null, "EquipmentBinder: phải là con của Equipment hoặc gán 'screen'")
	screen.visibility_changed.connect(_refresh_if_open)
	screen.equip_requested.connect(_on_equip)
	screen.unequip_requested.connect(_on_unequip)
	screen.lock_toggled.connect(_on_lock)

func _find_player() -> bool:
	if _player and is_instance_valid(_player):
		return true
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if _player == null:
		push_warning("EquipmentBinder: không tìm thấy Player")
		return false
	_inventory = _player.get_node_or_null("ItemInventory") as ItemInventory
	_equipment = _player.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if _equipment == null:
		push_warning("EquipmentBinder: Player chưa có node EquipmentComponent – 6 ô trang bị sẽ trống")
	else:
		_equipment.equipment_changed.connect(_refresh_if_open.unbind(2))
	return true

func _refresh_if_open() -> void:
	if screen.is_visible_in_tree() and _find_player():
		screen.set_data(_build())

func _on_equip(item_id: String) -> void:
	if _equipment == null:
		push_warning("EquipmentBinder: chưa có EquipmentComponent")
		return
	var data := ItemDB.get_item(StringName(item_id)) as EquipmentData
	var lv := _player.experience.get_level() if _player.experience else 1
	if data and lv < data.required_level:
		return
	var reason := _equipment.equip(StringName(item_id))
	if reason != &"":
		push_warning("Không mặc được %s: %s" % [item_id, reason])
	_refresh_if_open()

func _on_unequip(slot_key: String) -> void:
	if _equipment:
		_equipment.unequip(EquipmentData.SLOT_KEYS.find(slot_key) as EquipmentData.Slot)
	_refresh_if_open()

func _on_lock(item_id: String) -> void:
	var f := "equip.lock." + item_id
	WorldState.set_flag(f, not WorldState.is_set(f))
	_refresh_if_open()

func _build() -> Dictionary:
	var stats := _player.stats
	var xpc := _player.experience
	var d := {
		"name": "Phù thủy",
		"level": xpc.get_level() if xpc else 1,
		"xp": xpc.get_xp() if xpc else 0,
		"xp_needed": xpc.xp_to_next() if xpc else 0,
		"capacity": capacity,
	}
	var st := {}
	for k in ["hp", "mp", "atk", "def"]:
		var v := stats.get_value(STAT_OF[k]) if stats else 0.0
		st[k] = {"text": str(roundi(v)), "frac": v / float(stat_caps.get(k, 100.0)), "raw": v}
	var stamina := _player.stamina.max_stamina if _player.stamina else 0.0
	st["st"] = {"text": str(roundi(stamina)), "frac": stamina / float(stat_caps.get("st", 200.0)), "raw": stamina}
	# Game chưa có chỉ số Chí mạng / Tốc đánh / Giảm hồi chiêu.
	for k in ["crit", "spd", "cdr"]:
		st[k] = {"text": "—", "frac": 0.0, "raw": 0.0}
	d["stats"] = st
	d["resist"] = {}          # chưa có kháng theo hệ trong StatsComponent
	var eq := {}
	var items: Array = []
	if _inventory:
		for entry in _inventory.get_entries():
			var data := entry.data as EquipmentData
			if data == null:
				continue
			var it := _item_dict(data)
			items.append(it)
			if it.equipped:
				eq[it.slot] = it
	d["equipped"] = eq
	d["items"] = items
	return d

func _item_dict(data: EquipmentData) -> Dictionary:
	var lines: Array = []
	var mods := {}
	for m in data.modifiers:
		if m == null:
			continue
		var key := _stat_key(m.stat)
		var pct := m.op != Constants.ModifierOp.FLAT
		var v := m.value * (100.0 if pct else 1.0)
		if m.op == Constants.ModifierOp.MULTIPLY:
			v = (m.value - 1.0) * 100.0
		lines.append("%s %+d%s" % [_stat_name(m.stat), roundi(v), "%" if pct else ""])
		if key != "" and not pct:
			mods[key] = float(mods.get(key, 0.0)) + m.value
	return {
		"id": String(data.id), "name": data.display_name, "slot": data.slot_key(), "rarity": data.rarity_key(),
		"level": data.item_level, "req_level": data.required_level, "upgrade": data.upgrade, "icon": data.icon,
		"equipped": _equipment != null and _equipment.is_equipped(data.id),
		"locked": WorldState.is_set("equip.lock." + String(data.id)), "new": false,
		"lines": lines, "mods": mods, "lore": data.description,
	}

func _stat_key(stat: Constants.Stat) -> String:
	for k in STAT_OF:
		if STAT_OF[k] == stat:
			return k
	return ""

func _stat_name(stat: Constants.Stat) -> String:
	match stat:
		Constants.Stat.MAX_HEALTH: return "Máu"
		Constants.Stat.MAX_MANA: return "Mana"
		Constants.Stat.MANA_REGEN: return "Hồi mana"
		Constants.Stat.SPELL_DAMAGE: return "Tấn công"
		Constants.Stat.DEFENSE: return "Phòng thủ"
		Constants.Stat.MOVE_SPEED: return "Tốc chạy"
		Constants.Stat.DAMAGE_DEALT: return "Sát thương"
		Constants.Stat.DAMAGE_TAKEN: return "Sát thương nhận"
		Constants.Stat.DAMAGE_KIM: return "Sát thương Kim"
		Constants.Stat.DAMAGE_MOC: return "Sát thương Mộc"
		Constants.Stat.DAMAGE_THUY: return "Sát thương Thủy"
		Constants.Stat.DAMAGE_HOA: return "Sát thương Hỏa"
		Constants.Stat.DAMAGE_THO: return "Sát thương Thổ"
	return "Chỉ số"
