class_name TWFStatFormat
extends RefCounted

## Chuẩn hóa tên, định dạng dòng thuộc tính và so sánh chỉ số trang bị dùng chung
## cho cả Túi đồ (EquipmentBinder / TWFEquipmentScreen) và Cửa hàng (ShopBinder).

const ROW_KEY_OF := {
	Constants.Stat.MAX_HEALTH: "hp",
	Constants.Stat.MAX_MANA: "mp",
	Constants.Stat.SPELL_DAMAGE: "atk",
	Constants.Stat.DEFENSE: "def",
}

static func stat_name(stat: Constants.Stat) -> String:
	match stat:
		Constants.Stat.MAX_HEALTH: return "Máu tối đa"
		Constants.Stat.MAX_MANA: return "Mana tối đa"
		Constants.Stat.MANA_REGEN: return "Hồi mana"
		Constants.Stat.SPELL_DAMAGE: return "Sát thương phép"
		Constants.Stat.DEFENSE: return "Phòng thủ"
		Constants.Stat.MOVE_SPEED: return "Tốc chạy"
		Constants.Stat.DAMAGE_DEALT: return "Sát thương gây ra"
		Constants.Stat.DAMAGE_TAKEN: return "Sát thương nhận"
		Constants.Stat.DAMAGE_KIM: return "Sát thương hệ Kim"
		Constants.Stat.DAMAGE_MOC: return "Sát thương hệ Mộc"
		Constants.Stat.DAMAGE_THUY: return "Sát thương hệ Thủy"
		Constants.Stat.DAMAGE_HOA: return "Sát thương hệ Hỏa"
		Constants.Stat.DAMAGE_THO: return "Sát thương hệ Thổ"
		Constants.Stat.ATTACK_SPEED: return "Tốc độ đánh"
		Constants.Stat.COOLDOWN: return "Hồi chiêu kỹ năng"
		Constants.Stat.POISON_DAMAGE: return "Sát thương Độc"
		Constants.Stat.POISON_DURATION: return "Thời gian Độc"
		Constants.Stat.ENTANGLE_DURATION: return "Thời gian Quấn quanh"
	return "Chỉ số"

static func row_key(stat: Constants.Stat) -> String:
	return String(ROW_KEY_OF.get(stat, ""))

static func fmt_num(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v

static func format_signed(v: float, pct: bool) -> String:
	var sign_txt := "+" if v >= 0.0 else "−"
	return "%s%s%s" % [sign_txt, fmt_num(absf(v)), "%" if pct else ""]

## Trích xuất thông tin chỉ số từ một EquipmentData:
## - lines: Array[String] dạng "+20 Sát thương phép", "+10% Sát thương hệ Mộc"
## - row_mods: Dictionary {row_key: float} cho thanh xem trước trên Bảng nhân vật
## - cmp_entries: Dictionary {"<stat>:<0|1>": {"stat": int, "pct": bool, "val": float}}
static func collect_equipment(eq: EquipmentData, stats: StatsComponent = null) -> Dictionary:
	var lines: Array = []
	var row_mods := {}
	var cmp_entries := {}
	if eq == null:
		return {"lines": lines, "row_mods": row_mods, "cmp_entries": cmp_entries}
	for m in eq.modifiers:
		if m == null:
			continue
		var pct := m.op != Constants.ModifierOp.FLAT
		var display_val := m.value * (100.0 if pct else 1.0)
		if m.op == Constants.ModifierOp.MULTIPLY:
			display_val = (m.value - 1.0) * 100.0
		lines.append("%s %s" % [format_signed(display_val, pct), stat_name(m.stat)])
		var cmp_key := "%d:%d" % [int(m.stat), 1 if pct else 0]
		if cmp_entries.has(cmp_key):
			cmp_entries[cmp_key]["val"] = float(cmp_entries[cmp_key]["val"]) + display_val
		else:
			cmp_entries[cmp_key] = {"stat": m.stat, "pct": pct, "val": display_val}
		var rkey := row_key(m.stat)
		if rkey != "":
			var flat_delta := m.value
			if pct:
				var base_val := stats.get_base(m.stat) if stats else (100.0 if m.stat == Constants.Stat.SPELL_DAMAGE else 0.0)
				flat_delta = base_val * (m.value if m.op == Constants.ModifierOp.PERCENT_ADD else (m.value - 1.0))
			row_mods[rkey] = float(row_mods.get(rkey, 0.0)) + flat_delta
	return {"lines": lines, "row_mods": row_mods, "cmp_entries": cmp_entries}

## So sánh hai tập cmp_entries → Array[[text, is_positive(bool)]].
## Định dạng thống nhất: "+20 Sát thương phép", "−10% Sát thương hệ Mộc".
static func compare_entries(new_entries: Dictionary, cur_entries: Dictionary) -> Array:
	var out: Array = []
	var all_keys: Array = []
	for k in new_entries:
		all_keys.append(k)
	for k in cur_entries:
		if not all_keys.has(k):
			all_keys.append(k)
	for k in all_keys:
		var meta: Dictionary = new_entries.get(k, cur_entries.get(k, {}))
		var stat: Constants.Stat = meta.get("stat", Constants.Stat.MAX_HEALTH)
		var pct: bool = bool(meta.get("pct", false))
		var nv: float = float((new_entries.get(k, {}) as Dictionary).get("val", 0.0))
		var cv: float = float((cur_entries.get(k, {}) as Dictionary).get("val", 0.0))
		var dv := nv - cv
		if is_zero_approx(dv):
			continue
		var positive := dv < 0.0 if stat in [Constants.Stat.DAMAGE_TAKEN, Constants.Stat.COOLDOWN] else dv > 0.0
		out.append(["%s %s" % [format_signed(dv, pct), stat_name(stat)], positive])
	return out
