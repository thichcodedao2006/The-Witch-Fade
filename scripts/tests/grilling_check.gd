extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/grilling_check.gd
# Kiểm luật chín của trò nướng cá, dữ liệu 4 loài, 5 món nhận được và phần hồi máu dần.
const FISH_DIR := "res://resources/grilling/"
const FOOD_DIR := "res://resources/items/consumables/"
const STEP := 1.0 / 60.0
## Giữ phím xoay đều: nhấc được từ giây nào, hỏng từ giây nào (loài không có lửa bùng).
const WINDOWS := {"ca_ro_suoi": [10.7, 20.2], "ca_chep_rung": [14.5, 19.3], "ca_loc_bac": [8.7, 14.2]}
## Món → [máu, mana]
const FOODS := {
	"ca_ro_suoi_nuong": [20.0, 0.0], "ca_chep_rung_nuong": [25.0, 0.0], "ca_loc_bac_nuong": [35.0, 15.0],
	"ca_moc_linh_nuong": [50.0, 0.0], "ca_chay_sem": [5.0, 0.0],
}
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _fish(id: String) -> GrillFishData:
	return load(FISH_DIR + id + ".tres") as GrillFishData


## Xoay với lực cố định tới khi cháy. Trả về [giây nhấc được, giây hỏng], -1 = không bao giờ.
func _play(id: String, input: float, rng_seed := 5) -> Array:
	var c := GrillCooking.new(_fish(id), 14.0, 1.3, 3.14, 1.0 / 3.0, rng_seed)
	var open := -1.0
	while c.time < 60.0:
		c.step(STEP, input)
		var r := c.result()
		if r == GrillCooking.Result.GOLDEN and open < 0.0:
			open = c.time
		if r == GrillCooking.Result.BURNT:
			return [open, c.time]
	return [open, -1.0]


func _run() -> void:
	_check_cooking()
	_check_stock()
	_check_foods()
	_check_healing()
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)


func _check_cooking() -> void:
	for id in WINDOWS:
		var w := _play(id, 1.0)
		var want: Array = WINDOWS[id]
		_check(absf(w[0] - want[0]) <= 0.3 and absf(w[1] - want[1]) <= 0.3,
			"%s xoay đều: nhấc được từ %.1f, hỏng từ %.1f (cần %.1f và %.1f)" % [id, w[0], w[1], want[0], want[1]])
	for id in ["ca_ro_suoi", "ca_chep_rung", "ca_loc_bac", "ca_moc_linh"]:
		_check(_play(id, 0.0)[0] < 0.0, "%s để yên một chỗ thì không bao giờ vàng đều" % id)
	var open := 0
	for s in range(1, 41):
		var w := _play("ca_moc_linh", 1.0, s * 7919)
		if w[0] > 0.0 and w[1] > w[0]:
			open += 1
	_check(open == 40, "ca_moc_linh lửa bùng kiểu nào cũng có lúc nhấc được (%d/40)" % open)

	var c := GrillCooking.new(_fish("ca_ro_suoi"), 14.0, 1.3, 3.14, 1.0 / 3.0, 1)
	for i in 120:
		c.step(STEP, 1.0)
	_check(c.result() == GrillCooking.Result.RAW, "nhấc sớm thì cá còn sống")
	var s3 := c.shares()
	_check(is_equal_approx(s3.x + s3.y + s3.z, 1.0), "phần sống, vàng, cháy cộng lại bằng cả con")

	var d := GrillCooking.new(_fish("ca_ro_suoi"), 14.0, 1.3, 3.14, 1.0 / 3.0, 1)
	var a0 := d.angle
	for i in 60:
		d.step(STEP, 0.0, 0.05)
	_check(absf(d.angle - a0 - 3.0) < 0.001, "kéo chuột 3 rad thì gậy xoay đúng 3 rad")

	var e := GrillCooking.new(_fish("ca_ro_suoi"), 14.0, 1.3, 3.14, 1.0 / 3.0, 1)
	for i in 60:
		e.step(STEP, 1.0)
	var a1 := e.angle
	for i in 120:
		e.step(STEP, 1.0)
	_check(absf(e.angle - a1 - TAU) < 0.1, "giữ phím 2 giây thì xoay đúng một vòng")

	var top := 0
	var f := GrillCooking.new(_fish("ca_ro_suoi"), 14.0, 1.3, 3.14, 1.0 / 3.0, 1)
	for i in 300:
		f.step(STEP, 0.0)
	for i in GrillCooking.SIDES:
		if f.heat[i] > f.heat[top]:
			top = i
	var facing := top * TAU / GrillCooking.SIDES + f.angle
	_check(cos(facing) < -0.6 and sin(facing) > 0.3, "mặt đang chín hướng xuống lửa và chếch về phía người chơi")


func _check_stock() -> void:
	_check(GrillCooking.free_count(1, 1) == 0, "nhiệm vụ cần 1, có đúng 1 thì không được nướng")
	_check(GrillCooking.free_count(3, 2) == 1, "có 3, nhiệm vụ cần 2 thì nướng được 1")
	_check(GrillCooking.free_count(0, 2) == 0, "không có cá thì không âm")
	_check(GrillCooking.free_count(4, 0) == 4, "không có nhiệm vụ thì nướng được hết")


func _check_foods() -> void:
	var ids := {}
	for f in DirAccess.get_files_at(FISH_DIR):
		if not f.ends_with(".tres"):
			continue
		var fish := load(FISH_DIR + f) as GrillFishData
		_check(fish != null and fish.mesh != null and fish.raw_id != &"" and FOODS.has(String(fish.cooked_id)),
			"%s có mô hình, cá sống và món nhận được" % f)
		ids[fish.cooked_id] = true
		_check(FileAccess.file_exists("res://resources/items/fishing/%s.tres" % fish.raw_id), "%s trỏ tới cá có thật" % f)
	_check(ids.size() == 4, "bốn loài cho bốn món khác nhau")
	for id in FOODS:
		var it := load(FOOD_DIR + id + ".tres") as ConsumableData
		var want: Array = FOODS[id]
		_check(it != null and String(it.id) == id and it.heal_health == want[0] and it.restore_mana == want[1], "%s hồi %d máu, %d mana" % [id, want[0], want[1]])
		_check(it.value == 0 and it.over_seconds == 8.0 and it.cooldown == 8.0 and it.cooldown_group == &"food" and it.icon != null,
			"%s không bán được, hồi trong 8 giây, chờ riêng với bình thuốc, có icon" % id)
	var linh := load(FOOD_DIR + "ca_moc_linh_nuong.tres") as ConsumableData
	_check(linh.buff_stat == Constants.Stat.DAMAGE_MOC and is_equal_approx(linh.buff_percent, 0.05) and linh.buff_seconds == 120.0, "Cá Mộc Linh nướng tăng 5% sát thương hệ Mộc trong 2 phút")
	for id in ["binh_hoi_mau_nho", "binh_hoi_mau_lon", "binh_hoi_mana"]:
		var p := load(FOOD_DIR + id + ".tres") as ConsumableData
		_check(p.over_seconds == 0.0 and p.buff_percent == 0.0 and p.cooldown_group == &"potion", "%s vẫn hồi ngay như trước" % id)


func _check_healing() -> void:
	var body := Node3D.new()
	var hp := HealthComponent.new()
	var mp := ManaComponent.new()
	var stats := StatsComponent.new()
	var food := FoodEffectComponent.new()
	food.health = hp
	food.mana = mp
	food.stats = stats
	mp.regen_enabled = false
	for n in [hp, mp, stats, food]:
		body.add_child(n)
		n.set_physics_process(false)             # test tự đẩy thời gian
	root.add_child(body)
	hp.current = 10.0
	mp.current = 10.0
	food.eat(load(FOOD_DIR + "ca_loc_bac_nuong.tres"))
	_tick(food, 4.0)
	_check(absf(hp.current - 27.5) <= 2.3 and absf(mp.current - 17.5) <= 1.0, "sau 4 giây được nửa phần (máu %.1f, mana %.1f)" % [hp.current, mp.current])
	_tick(food, 4.2)
	_check(is_equal_approx(hp.current, 45.0) and is_equal_approx(mp.current, 25.0), "sau 8 giây được đủ 35 máu và 15 mana (máu %.2f, mana %.2f)" % [hp.current, mp.current])
	_check(not food.is_healing(), "hồi xong thì dừng")
	_tick(food, 3.0)
	_check(is_equal_approx(hp.current, 45.0), "không hồi lố")

	hp.current = 10.0
	food.eat(load(FOOD_DIR + "ca_ro_suoi_nuong.tres"))
	_tick(food, 1.0)
	hp.take_damage(999.0)
	_tick(food, 8.0)
	_check(hp.is_dead and hp.current <= 0.0 and not food.is_healing(), "chết giữa chừng thì thôi hồi")
	hp.reset()

	var linh := load(FOOD_DIR + "ca_moc_linh_nuong.tres") as ConsumableData
	var before := stats.get_element_damage(Constants.Element.MOC)
	food.eat(linh)
	_check(is_equal_approx(stats.get_element_damage(Constants.Element.MOC), before * 1.05) and food.has_buff(linh), "ăn Cá Mộc Linh: sát thương Mộc +5%")
	stats._physics_process(119.0)
	_check(food.has_buff(linh), "giây 119 vẫn còn hiệu lực")
	stats._physics_process(2.0)
	_check(not food.has_buff(linh) and is_equal_approx(stats.get_element_damage(Constants.Element.MOC), before), "hết 2 phút thì trở lại như cũ")
	body.queue_free()


func _tick(food: FoodEffectComponent, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		food._physics_process(STEP)
