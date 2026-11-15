class_name ItemData
extends Resource

## Thông tin một loại vật phẩm

enum Category {
	MATERIAL,     # nguyên liệu: Nhánh Thanh Diệp, Mảnh Rễ Tha Hóa
	CONSUMABLE,   # dùng được: bình máu, bình mana
	QUEST,        # vật phẩm nhiệm vụ: Thư giới thiệu, Lễ Vật Mộc
	EQUIPMENT,    # trang bị
	KEY,          # Mảnh chìa khóa Mộc
}

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export var category: Category = Category.MATERIAL

@export_group("Quy tắc")
## Số lượng tối đa trong một ô. 1 = không xếp chồng.
@export var max_stack := 99
## Giá bán cơ bản (tiền). 0 = không bán được.
@export var value := 0
## Vật phẩm nhiệm vụ: người chơi không được vứt, không bán.
@export var can_discard := true

func is_quest_item() -> bool:
	return category == Category.QUEST or category == Category.KEY
