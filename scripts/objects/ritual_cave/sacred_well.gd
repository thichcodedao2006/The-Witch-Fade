class_name SacredWell
extends Node3D

## Giếng Thiêng chứa Nước Thần trong Mật thất (Khoang 3 — MQ-MOC-06B).
## Bấm E để lấy vật phẩm nhiệm vụ Nước Thần (nuoc_than) và bật cờ moc.sacred_water.obtained.

signal water_collected(by: Node3D)

@export var item_id: StringName = &"nuoc_than"
@export var collected_flag: String = "moc.sacred_water.obtained"
@export var prompt_before: String = "Lấy Nước Thần"
@export var prompt_after: String = "Giếng Thiêng (đã lấy Nước Thần)"

@export_group("Tham chiếu Node")
@export var interactable: Interactable
@export var well_light: OmniLight3D
@export var sparkle_particles: GPUParticles3D

var _collected: bool = false


func _ready() -> void:
	_collected = collected_flag != "" and WorldState.is_set(collected_flag)
	if interactable != null:
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)
	_refresh_state()


func _on_interacted(by: Node3D) -> void:
	if _collected:
		EventBus.toast_requested.emit(null, "Giếng Thiêng", "Bạn đã lấy đủ Nước Thần cho nghi lễ rồi.", "normal")
		return

	var inv := ItemInventory.of_player(get_tree())
	if inv != null and ItemDB.get_item(item_id) != null:
		inv.add(item_id, 1)

	_collected = true
	if collected_flag != "":
		WorldState.set_flag(collected_flag, true)

	_refresh_state()
	_play_collect_pulse()

	var item_data := ItemDB.get_item(item_id)
	EventBus.toast_requested.emit(
		item_data.icon if item_data != null else null,
		"Nhận Nước Thần",
		"Thứ nước linh thiêng dùng cho nghi lễ triệu hiện Mộc Hươu.",
		"normal"
	)
	water_collected.emit(by)


func _refresh_state() -> void:
	if interactable != null:
		interactable.prompt_text = prompt_after if _collected else prompt_before
	if well_light != null:
		well_light.light_energy = 1.45 if _collected else 2.35


func _play_collect_pulse() -> void:
	if well_light == null:
		return
	var tw := create_tween()
	tw.tween_property(well_light, "light_energy", 4.2, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(well_light, "light_energy", 1.45, 0.65).set_trans(Tween.TRANS_SINE)
