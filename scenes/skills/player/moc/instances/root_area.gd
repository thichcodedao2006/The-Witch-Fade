# res://scenes/skills/player/moc/instances/root_area.gd
extends SkillEntity

## Điềm báo của Rễ Trói: đất nứt, vòng dây, chồi nhú ở chỗ gai sắp mọc.
## Anim telegraph (6 khung · 10 fps) dài đúng delay 0,6 s rồi giữ khung cuối.
## Tự xóa lúc vùng rễ xuất hiện; nền rễ (bed) của root_rise thế chỗ.
## Không dùng scale_with_level: ảnh được co giãn theo bán kính cấp (area_size.x).

@export var ring: AnimatedSprite3D
@export var anim_appear: StringName = &"telegraph"
## Bán kính (mét) mà ảnh được vẽ cho: 64 px ở pixel_size 0.03125 = 2 m.
@export var design_radius := 2.0
@export var base_pixel_size := 0.03125
## Độ cao decal (thấp hơn nền rễ một chút để không nhấp nháy khi chồng nhau).
@export var height := 0.015
## Bào tử bay lên quanh vòng (tùy chọn). Bán kính vùng phát tự khớp bán kính cấp.
@export var spores: GPUParticles3D

func _ready() -> void:
	var d := data as AreaSkillData
	var r := maxf(area_size().x, 0.5)
	lay_flat(ring, height)
	ring.pixel_size = base_pixel_size * r / design_radius
	ring.play(anim_appear)

	if spores and spores.process_material is ParticleProcessMaterial:
		var m := spores.process_material.duplicate() as ParticleProcessMaterial
		m.emission_ring_radius = r * 0.95
		m.emission_ring_inner_radius = r * 0.3
		spores.process_material = m
		spores.restart()

	var delay: float = d.get_delay(level) if d else 0.6
	await wait(delay)
	if not still_valid():
		return
	queue_free()
