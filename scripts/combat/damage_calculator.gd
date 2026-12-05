class_name DamageCalculator
extends RefCounted

const CHART: ElementChart = preload("res://resources/combat/element_chart.tres")

## Thủ giảm sát thương theo tỉ lệ: 100 Thủ thì nhận 50% sát thương.
const DEFENSE_SCALE := 100.0

static func calculate(packet: DamagePacket, target_stats: StatsComponent,
		target_element: Constants.Element, weak_point_multiplier := 1.0) -> DamageResult:
	var S := Constants.Stat
	var result := DamageResult.new()
	result.packet = packet

	# --- Phía người đánh ---
	var atk := _find_stats(packet.source)
	var spell_damage := atk.get_value(S.SPELL_DAMAGE) if atk else 100.0
	var element_bonus := atk.get_element_damage(packet.element) if atk else 1.0
	var dealt_mult := atk.get_value(S.DAMAGE_DEALT) if atk else 1.0

	var damage := packet.power * spell_damage / 100.0 * element_bonus * dealt_mult

	# --- Hệ số nguyên tố ---
	result.relation = CHART.get_relation(packet.element, target_element)
	if packet.apply_element_relation:
		result.element_multiplier = CHART.get_damage_multiplier(packet.element, target_element)
	damage *= result.element_multiplier

	# --- Phía người bị đánh ---
	if target_stats:
		if not packet.ignore_defense:
			var defense := maxf(target_stats.get_value(S.DEFENSE), 0.0)
			result.defense_multiplier = DEFENSE_SCALE / (DEFENSE_SCALE + defense)
			damage *= result.defense_multiplier
		damage *= target_stats.get_value(S.DAMAGE_TAKEN)

	if WorldState.is_set("moc.buff.queen_resist") and _is_queen_bee_attack(packet.source):
		damage *= 0.80

	damage *= weak_point_multiplier
	result.amount = maxf(damage, 0.0)
	return result

static func _is_queen_bee_attack(source: Node) -> bool:
	if source == null or not is_instance_valid(source):
		return false
	if source is QueenBee:
		return true
	var enemy := source as EnemyCharacter
	return enemy != null and enemy.data != null and enemy.data.id == &"queen_bee"

static func _find_stats(node: Node) -> StatsComponent:
	if node == null:
		return null
	return node.get_node_or_null("StatsComponent") as StatsComponent
