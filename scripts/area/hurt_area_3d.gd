class_name HurtArea3D
extends Area3D

signal hit_received(result: DamageResult, dealt: float)

@export var element: Constants.Element = Constants.Element.NONE
## Hệ số điểm yếu, vd. lõi boss = 2.0
@export var damage_multiplier := 1.0

var health: HealthComponent
var stats: StatsComponent
var status: StatusComponent

func _ready() -> void:
	if owner == null:
		push_warning("%s: không có owner" % name)
		return
	health = owner.get_node_or_null("HealthComponent") as HealthComponent
	stats = owner.get_node_or_null("StatsComponent") as StatsComponent
	status = owner.get_node_or_null("StatusComponent") as StatusComponent
	if health == null:
		push_warning("%s: không tìm thấy HealthComponent trên %s" % [name, owner.name])

## Chủ của vùng nhận đòn đang bay (không giẫm lên vùng trên mặt đất).
func is_flying() -> bool:
	return owner != null and owner.has_method(&"is_flying") and owner.call(&"is_flying")

func receive_hit(packet: DamagePacket) -> void:
	if owner and owner.is_in_group(Constants.Groups.PLAYER) and CutsceneDirector.is_player_protected():
		return
	if health == null or health.is_dead:
		return
	var before := health.current
	var result := DamageCalculator.calculate(packet, stats, element, damage_multiplier)
	var dealt := health.take_damage(result.amount, packet.source)
	if status and dealt > 0.0 and not packet.tags.has(&"dot"):
		status.break_on_hit()                    # Ngủ: trúng đòn trực tiếp thì tỉnh (trước khi state xử lý)
	print("%s | tính ra %.1f | trừ thật %.1f | máu %.1f → %.1f" % [
	owner.name, result.amount, dealt, before, health.current])
	hit_received.emit(result, dealt)
	EventBus.damage_dealt.emit(owner, result)

	if not packet.is_reaction:
		ReactionResolver.try_trigger(packet, self, status)   # 1. kích nổ hiệu ứng ĐANG CÓ
		_apply_statuses(packet)                              # 2. rồi mới áp hiệu ứng của đòn này

func _apply_statuses(packet: DamagePacket) -> void:
	if status == null:
		return
	for s: StatusData in packet.apply_statuses:
		if status.resists(s.id):
			continue
		var mult := 1.0
		if s.is_control:
			mult = DamageCalculator.CHART.get_control_multiplier(packet.element, element)
		status.apply(s, packet.source, 1, mult)
