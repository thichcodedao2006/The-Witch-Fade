class_name ShopComponent
extends Node

## Thành phần cửa hàng gắn lên NPC chủ tiệm (hoặc quầy hàng).
## Khi hội thoại Dialogic phát signal "shop:open", DialogManager gọi open_shop()
## để phát EventBus.shop_opened kèm ShopData và PhantomCamera3D quay phía trước shop.

@export var shop_data: ShopData
## Góc máy PhantomCamera3D đặt trước mặt gian hàng (khung 3D nằm nửa trái màn hình).
@export var shop_camera: PhantomCamera3D


func open_shop() -> void:
	if shop_data == null:
		push_warning("ShopComponent (%s): chưa gán 'shop_data'" % get_path())
		return
	EventBus.shop_opened.emit(shop_data, shop_camera)
