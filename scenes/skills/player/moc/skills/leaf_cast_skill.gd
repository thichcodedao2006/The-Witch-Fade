class_name LeafCastSkill
extends ProjectileSkill

## MOC-00 Lá Phi Đao — đòn nền hệ Mộc.
## Toàn bộ hành vi lấy từ ProjectileSkill và số liệu trong MOC-00.tres
## (3 lá, tỏa 15°, tầm 7 m, 20% mỗi loạt một lá mang Gai).
##
## Thêm hành vi riêng bằng cách ghi đè hook, ví dụ:
##   func _configure_projectile(p: Projectile3D, index: int) -> void:
##       if index == 1:
##           p.speed *= 1.2      # lá giữa bay nhanh hơn
