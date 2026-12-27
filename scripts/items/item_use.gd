class_name ItemUse
extends RefCounted

## Dùng một vật phẩm tiêu hao của người chơi (túi đồ, ô dùng nhanh Q / E).
## Trả về "" nếu dùng thành công, ngược lại là lý do (để hiện thông báo).

## cooldown_group -> thời điểm (ms, Time.get_ticks_msec) được dùng lại
static var _ready_at: Dictionary = {}
## cooldown_group -> tổng thời gian hồi (giây) của lần dùng gần nhất, để vẽ vòng hồi
static var _duration: Dictionary = {}


static func can_use(id: StringName) -> bool:
	var data := ItemDB.get_item(id)
	if data is ConsumableData:
		return true
	return id == &"thuoc_mo_khang_ong"


## Số giây còn lại trước khi dùng lại được món này (0 = sẵn sàng).
static func cooldown_left(id: StringName) -> float:
	var data := ItemDB.get_item(id) as ConsumableData
	if data == null:
		return 0.0
	return maxf(0.0, (float(_ready_at.get(data.cooldown_group, 0)) - Time.get_ticks_msec()) / 1000.0)


## Tỉ lệ thời gian hồi còn lại 0..1 (1 = vừa dùng xong).
static func cooldown_ratio(id: StringName) -> float:
	var data := ItemDB.get_item(id) as ConsumableData
	if data == null:
		return 0.0
	var total: float = float(_duration.get(data.cooldown_group, 0.0))
	return 0.0 if total <= 0.0 else clampf(cooldown_left(id) / total, 0.0, 1.0)


static func use(player: PlayerCharacter, id: StringName) -> String:
	if player == null or not is_instance_valid(player):
		return "Không tìm thấy nhân vật"
	var inv := player.get_node_or_null("ItemInventory") as ItemInventory
	if inv == null or not inv.has(id):
		return "Đã hết vật phẩm"

	if id == &"thuoc_mo_khang_ong":
		if WorldState.is_set("moc.buff.queen_resist"):
			return "Thuốc mỡ vẫn đang có hiệu lực"
		return "" if DialogManager.use_queen_resist_ointment() else "Chưa dùng được lúc này"

	var data := ItemDB.get_item(id) as ConsumableData
	if data == null:
		return "Vật phẩm này không dùng được"
	if cooldown_left(id) > 0.0:
		return "Chưa hồi xong (%.1fs)" % cooldown_left(id)

	var hp := player.health
	var mp := player.mana
	var need_hp := data.heal_health > 0.0 and hp != null and not hp.is_dead and hp.current < hp.max_health
	var need_mp := data.restore_mana > 0.0 and mp != null and mp.current < mp.max_mana
	var food := player.get_node_or_null("FoodEffectComponent") as FoodEffectComponent
	var need_buff := data.buff_percent != 0.0 and food != null and not food.has_buff(data)
	if not need_hp and not need_mp and not need_buff:
		if data.heal_health > 0.0 and data.restore_mana <= 0.0:
			return "Máu đang đầy"
		if data.restore_mana > 0.0 and data.heal_health <= 0.0:
			return "Mana đang đầy"
		return "Máu và mana đang đầy"

	if not inv.remove(id, 1):
		return "Đã hết vật phẩm"
	if food != null and (data.over_seconds > 0.0 or data.buff_percent != 0.0):
		food.eat(data)
	if data.over_seconds <= 0.0:
		if need_hp:
			hp.heal(data.heal_health)
		if need_mp:
			mp.restore(data.restore_mana)
	if data.cooldown > 0.0:
		_ready_at[data.cooldown_group] = Time.get_ticks_msec() + int(data.cooldown * 1000.0)
		_duration[data.cooldown_group] = data.cooldown
	return ""
