class_name GrillFishData
extends Resource

## Một loài cá nướng được: cá sống nào, nướng ra món nào, chín nhanh chậm ra sao.
## Tạo .tres trong res://resources/grilling/ rồi gán vào danh sách của GrillSpot.

@export var raw_id: StringName = &""
@export var cooked_id: StringName = &""
## Mô hình cá nằm dọc trục X (đầu về +X), màu tươi ghi ở màu đỉnh.
@export var mesh: Mesh
## Câu ngắn dưới tên cá ở ô chọn cá, vd. "Lưng dày, bụng chín trước".
@export var hint := ""

@export_group("Độ khó")
## Chín nhanh hơn bao nhiêu lần so với Cá Rô Suối.
@export_range(0.5, 2.0, 0.01) var speed := 1.0
## Lưng dày hơn bụng bao nhiêu: lưng chín chậm đi, bụng chín nhanh lên từng ấy phần.
@export_range(0.0, 0.6, 0.01) var back_thickness := 0.0
## Lửa có bất chợt bùng lên với loài này không.
@export var flares := false
