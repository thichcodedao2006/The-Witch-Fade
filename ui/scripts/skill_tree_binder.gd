class_name SkillTreeBinder
extends Node

## Luật của cây kỹ năng (theo GD "Hệ thống Skill – Chapter 1"):
##  - Mỗi nút tốn 1 điểm kỹ năng (ExperienceComponent: +1 điểm mỗi lần lên cấp).
##  - Nút mở được khi: các nút cha đã học + số điểm đã đầu tư vào hệ ≥ required_points.
##  - UNLOCK → SkillInventory.add_skill · UPGRADE → SkillInventory.upgrade (Lv2)
##  - POWER → +8% sát thương hệ (StatsComponent, modifier PERCENT_ADD) · lưu trong WorldState.
##  - ULT: chỉ kéo vào ô 4. Tạm thời (ult_from_points) mua bằng 1 điểm sau nút cha (Sức mạnh III);
##    tắt ult_from_points khi có rương Tối thượng.
##  - Hệ Mộc, Hỏa mở sẵn; hệ khác mở khi WorldState có cờ "skilltree.element.<hệ>.available".

@export var screen: TWFSkillTree
@export var power_per_node := 0.08
@export var starting_elements: PackedStringArray = ["moc", "hoa"]
## Tạm thời: ô Tối thượng mở bằng điểm (chưa có rương Tối thượng). Tắt → chỉ nhận từ rương.
@export var ult_from_points := true

const ELEM_ENUM := {"kim": Constants.Element.KIM, "moc": Constants.Element.MOC, "thuy": Constants.Element.THUY,
	"hoa": Constants.Element.HOA, "tho": Constants.Element.THO}
const DMG_STAT := {"kim": Constants.Stat.DAMAGE_KIM, "moc": Constants.Stat.DAMAGE_MOC, "thuy": Constants.Stat.DAMAGE_THUY,
	"hoa": Constants.Stat.DAMAGE_HOA, "tho": Constants.Stat.DAMAGE_THO}
const ELEM_COLOR := {"moc": "#1d3a30", "hoa": "#5a1a0e", "tho": "#4a3018", "kim": "#3a3640", "thuy": "#1e2c5c"}
const CATEGORY_NAME := ["Đòn nền", "Tấn công", "Khống chế", "Bẫy / Vùng", "Hỗ trợ / Cơ động", "Tối thượng"]

var _player: PlayerCharacter
var _skills: SkillInventory
var _caster: SkillCaster
var _exp: ExperienceComponent

func _ready() -> void:
	if screen == null:
		screen = get_parent() as TWFSkillTree
	assert(screen != null, "SkillTreeBinder: phải là con của SkillTree hoặc gán 'screen'")
	screen.info_provider = _node_info
	screen.skill_info_provider = _skill_info
	screen.visibility_changed.connect(_refresh_if_open)
	screen.node_unlock_requested.connect(_on_unlock)
	screen.node_basic_requested.connect(_on_basic)
	screen.element_unlock_requested.connect(_on_element_unlock)
	screen.loadout_drop.connect(_on_drop)
	screen.loadout_clear.connect(_on_clear)
	await get_tree().process_frame
	if _find_player():
		_apply_power_all()

func _find_player() -> bool:
	if _player and is_instance_valid(_player):
		return true
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if _player == null:
		return false
	_skills = _player.get_node_or_null("SkillInventory") as SkillInventory
	_caster = _player.skill_caster
	_exp = _player.experience
	if _caster:
		_caster.loadout_changed.connect(_refresh_if_open)
	if _exp:
		_exp.skill_points_changed.connect(_refresh_if_open.unbind(1))
	return true

# =================== Trạng thái ===================

func _elem_of(n: TWFSkillNode) -> String:
	return String(n.get_parent().name).trim_prefix("Tree_")

func _spent(el: String) -> int:
	return int(WorldState.get_flag("skilltree.%s.spent" % el, 0))

func _owned(n: TWFSkillNode) -> bool:
	match n.kind:
		TWFSkillNode.Kind.ROOT:
			return SkillDB.has_skill(n.skill_id) and _element_unlocked(_elem_of(n))
		TWFSkillNode.Kind.UNLOCK, TWFSkillNode.Kind.ULT:
			return _skills != null and _skills.has_skill(n.skill_id)
		TWFSkillNode.Kind.UPGRADE:
			return _skills != null and _skills.get_level(n.skill_id) >= 2
		TWFSkillNode.Kind.POWER:
			return WorldState.is_set("skilltree." + String(n.node_id()))
	return false

func _purchasable(n: TWFSkillNode, nodes: Dictionary) -> bool:
	if n.kind == TWFSkillNode.Kind.ROOT:
		return false
	if n.kind == TWFSkillNode.Kind.ULT and not ult_from_points:
		return false
	if n.kind != TWFSkillNode.Kind.POWER and not SkillDB.has_skill(n.skill_id):
		return false
	if n.kind == TWFSkillNode.Kind.UPGRADE:
		var d := SkillDB.get_skill(n.skill_id)
		if d == null or d.max_level < 2:
			return false
	for pid in n.requires:
		if nodes.has(pid) and not _owned(nodes[pid]):
			return false
	return _spent(_elem_of(n)) >= n.required_points

func _element_unlocked(el: String) -> bool:
	return el in starting_elements or WorldState.is_set("skilltree.element." + el)

func _refresh_if_open() -> void:
	if not screen.is_visible_in_tree() or not _find_player():
		return
	screen.set_points(_exp.get_skill_points() if _exp else 0)
	for el in ELEM_ENUM:
		screen.set_element_state(el, _element_unlocked(el), WorldState.is_set("skilltree.element.%s.available" % el))
	var by_tree := {}
	for n in screen.all_nodes():
		var el := _elem_of(n)
		if not by_tree.has(el): by_tree[el] = {}
		by_tree[el][n.node_id()] = n
	for el in by_tree:
		for n in by_tree[el].values():
			n.set_icon(_icon_of(n))
			if _owned(n):
				n.set_state(TWFSkillNode.State.OWNED)
			elif _purchasable(n, by_tree[el]):
				n.set_state(TWFSkillNode.State.AVAILABLE)
			else:
				n.set_state(TWFSkillNode.State.LOCKED)
			n.set_active_basic(n.kind == TWFSkillNode.Kind.ROOT and _is_current_basic(n.skill_id))
	screen.redraw_links()
	for i in 4:
		var data: SkillData = null
		if _caster and i < _caster.equipped.size() and _caster.equipped[i]:
			data = _caster.equipped[i].data
		screen.set_loadout(i, data)

func _icon_of(n: TWFSkillNode) -> Texture2D:
	match n.kind:
		TWFSkillNode.Kind.POWER:
			return TWFSkillIcons.essence_icon() if n.power_tier >= 3 and _elem_of(n) == "moc" else TWFSkillIcons.power_icon(n.power_tier)
	var d := SkillDB.get_skill(n.skill_id)
	return TWFSkillIcons.get_icon(d) if d else TWFSkillIcons.by_id(n.skill_id)

# =================== Hành động ===================

func _on_unlock(n: TWFSkillNode) -> void:
	if not _find_player() or _exp == null or _skills == null:
		n.reject()
		return
	var nodes := {}
	for c in n.get_parent().get_children():
		if c is TWFSkillNode: nodes[c.node_id()] = c
	if not _purchasable(n, nodes) or not _exp.spend_skill_points(1):
		n.reject()
		return
	match n.kind:
		TWFSkillNode.Kind.UNLOCK, TWFSkillNode.Kind.ULT: _skills.add_skill(n.skill_id, &"skill_tree")
		TWFSkillNode.Kind.UPGRADE: _skills.upgrade(n.skill_id)
		TWFSkillNode.Kind.POWER: WorldState.set_flag("skilltree." + String(n.node_id()), true)
	var el := _elem_of(n)
	WorldState.add_counter("skilltree.%s.spent" % el)
	_apply_power(el)
	n.play_unlock()
	_refresh_if_open()

## Nhấp nút gốc (đòn nền) của một hệ → đổi đòn đánh thường (chuột trái).
func _on_basic(n: TWFSkillNode) -> void:
	if not _find_player() or _caster == null or not _owned(n):
		n.reject()
		return
	if _is_current_basic(n.skill_id):
		return
	var reason := _caster.set_basic(n.skill_id)
	if reason != &"":
		push_warning("Không đổi được đòn nền sang %s: %s" % [n.skill_id, reason])
		n.reject()
		return
	n.play_unlock()
	_refresh_if_open()

func _is_current_basic(id: StringName) -> bool:
	return _caster != null and _caster.basic != null and _caster.basic.skill_id == id

func _on_element_unlock(el: String) -> void:
	if not WorldState.is_set("skilltree.element.%s.available" % el):
		return
	WorldState.set_flag("skilltree.element." + el, true)
	var m: TWFElementMedallion = screen.medallions.get(el)
	if m: m.play_unlock()
	_refresh_if_open()

func _on_drop(slot: int, id: StringName) -> void:
	if _caster == null:
		return
	var reason := _caster.equip(slot, id)
	if reason != &"":
		push_warning("Không gắn được %s vào ô %d: %s" % [id, slot + 1, reason])
	_refresh_if_open()

func _on_clear(slot: int) -> void:
	if _caster:
		_caster.unequip(slot)
	_refresh_if_open()

## +8% sát thương hệ cho mỗi nút Sức mạnh đã học (một modifier cho mỗi hệ).
func _apply_power(el: String) -> void:
	if _player == null or _player.stats == null:
		return
	var count := 0
	for n in screen.nodes_of(el):
		if n.kind == TWFSkillNode.Kind.POWER and WorldState.is_set("skilltree." + String(n.node_id())):
			count += 1
	var src := StringName("skill_tree_power_" + el)
	_player.stats.remove_by_source(src)
	if count > 0:
		_player.stats.add_modifier(DMG_STAT[el], Constants.ModifierOp.PERCENT_ADD, power_per_node * count, src)

func _apply_power_all() -> void:
	for el in ELEM_ENUM:
		_apply_power(el)

# =================== Tooltip ===================

func _skill_info(id: StringName) -> Dictionary:
	var d := SkillDB.get_skill(id)
	if d == null:
		return {}
	var lv := _skills.get_level(id) if _skills else 0
	return _info_for(d, maxi(lv, d.min_level), lv > 0, "", true)

func _node_info(n: TWFSkillNode) -> Dictionary:
	var el := _elem_of(n)
	var owned := n.state == TWFSkillNode.State.OWNED
	var status := ""
	var good := owned
	match n.state:
		TWFSkillNode.State.OWNED: status = "Đã học"
		TWFSkillNode.State.AVAILABLE: status = "%s để mở · 1 điểm" % ["Chạm giữ" if TWFTouch.is_active() else "Giữ chuột trái"]
		TWFSkillNode.State.LOCKED:
			status = "Cần %d điểm đã đầu tư vào hệ" % n.required_points if n.required_points > 0 else "Cần mở nút trước"
	if n.kind == TWFSkillNode.Kind.POWER:
		return {"name": n.caption, "code": "", "header_color": Color(ELEM_COLOR.get(el, "#1d3a30")), "icon": _icon_of(n),
			"type_line": "%s · Sức mạnh" % TWFSkillTree.ELEM_NAME.get(el, ""), "level_line": "+%d%% sát thương kỹ năng hệ %s" % [roundi(power_per_node * 100), TWFSkillTree.ELEM_NAME.get(el, "")],
			"status_line": status, "status_good": good, "rows": [], "desc": "", "footer": ""}
	var d := SkillDB.get_skill(n.skill_id)
	if d == null:
		return {"name": n.caption, "code": "", "header_color": Color(ELEM_COLOR.get(el, "#1d3a30")), "icon": _icon_of(n),
			"type_line": "Chưa có dữ liệu kỹ năng", "level_line": "", "status_line": "Chưa mở trong bản demo", "status_good": false,
			"rows": [], "desc": "", "footer": ""}
	var lv := _skills.get_level(n.skill_id) if _skills else 0
	var show_lv := 2 if n.kind == TWFSkillNode.Kind.UPGRADE else maxi(lv, d.min_level)
	if n.kind == TWFSkillNode.Kind.ULT and not owned and not ult_from_points:
		status = "Nhận từ rương Tối thượng"
	var is_root := n.kind == TWFSkillNode.Kind.ROOT
	if is_root and owned:
		status = "Đang dùng làm đòn đánh thường" if _is_current_basic(n.skill_id) else "Đòn nền · chưa dùng"
	var info := _info_for(d, show_lv, owned, status, good)
	if is_root and owned:
		var touch := TWFTouch.is_active()
		info["footer"] = ("%s trong trận: đòn đánh thường" % ["Quả cầu lớn" if touch else "Chuột trái"]) \
			if _is_current_basic(n.skill_id) \
			else ("%s để đổi thành đòn đánh thường" % ["Chạm" if touch else "Nhấp chuột trái"])
	info["header_color"] = Color(ELEM_COLOR.get(el, "#1d3a30"))
	return info

func _info_for(d: SkillData, lv: int, owned: bool, status: String, good: bool) -> Dictionary:
	var rows: Array = [["Power", _n(d.get_power(lv))]]
	if d.get_mana_cost(lv) > 0: rows.append(["Mana", _n(d.get_mana_cost(lv))])
	if d.get_cooldown(lv) > 0: rows.append(["Hồi chiêu", "%s s" % _n(d.get_cooldown(lv))])
	if d.target_range > 0: rows.append(["Tầm", "%s m" % _n(d.target_range)])
	var lv2 := ""
	if d.max_level >= 2 and lv < 2:
		lv2 = "Lv2: Power %s · Hồi chiêu %s s" % [_n(d.get_power(2)), _n(d.get_cooldown(2))]
	var el_name := ""
	for k in ELEM_ENUM:
		if ELEM_ENUM[k] == d.element: el_name = TWFSkillTree.ELEM_NAME[k]
	return {"name": d.display_name, "code": "", "icon": TWFSkillIcons.get_icon(d),
		"type_line": "%s · %s" % [el_name, CATEGORY_NAME[clampi(d.category, 0, CATEGORY_NAME.size() - 1)]],
		"level_line": "Cấp %d / %d" % [lv, d.max_level],
		"status_line": status if status != "" else ("Đã học" if owned else "Chưa học"), "status_good": good,
		"rows": rows, "lv2": lv2, "desc": d.description, "skill": d, "skill_level": lv,
		"footer": "Kéo thả vào thanh kỹ năng để sử dụng" if owned and not d.is_basic() else ""}

func _n(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v).replace(".", ",")
