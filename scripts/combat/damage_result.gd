class_name DamageResult
extends RefCounted

var packet: DamagePacket
var amount: float = 0.0                  # sát thương cuối, trước khi trừ vào máu
var relation: ElementChart.Relation = ElementChart.Relation.NEUTRAL
var element_multiplier: float = 1.0
var defense_multiplier: float = 1.0

func is_reaction() -> bool:
	return packet != null and packet.is_reaction
