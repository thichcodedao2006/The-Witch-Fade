# res://combat/damage_packet.gd
class_name DamagePacket
extends RefCounted

var source: Node                             # người gây đòn
var skill_id: StringName = &""               # đòn đến từ skill hoặc phản ứng nào
var power: float = 0.0                       # Power, chưa nhân SPELL_DAMAGE
var element: Constants.Element = Constants.Element.NONE
var tags: Array[StringName] = []
var can_trigger_reaction := true             # đòn nền, nhịp sau của Phóng Hỏa đặt false
var is_reaction := false                     # true nếu chính đòn này là phản ứng (Bùng Cháy)
var apply_element_relation := true           # phản ứng đặt false: không nhân hệ số khắc chế
var ignore_defense := false                  # bỏ qua DEFENSE của mục tiêu
var apply_statuses: Array[StatusData] = []   # hiệu ứng áp lên mục tiêu khi trúng
var hit_position := Vector3.ZERO
var knockback := Vector3.ZERO

func has_tag(tag: StringName) -> bool:
	return tag in tags
