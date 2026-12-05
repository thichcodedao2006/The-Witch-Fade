class_name TWFFishingUI
extends PanelContainer

## Giao diện minigame câu cá trên HUD (1920×1080 virtual canvas).
## Nhận dữ liệu thuần từ HudBinder qua EventBus, không tham chiếu gameplay.

@onready var title_label: Label = $Margin/VBox/Header/Title
@onready var rarity_label: Label = $Margin/VBox/Header/Rarity
@onready var hint_label: Label = $Margin/VBox/Hint
@onready var track: Control = $Margin/VBox/Track
@onready var bite_fill: ColorRect = $Margin/VBox/Track/BiteFill
@onready var target_zone: ColorRect = $Margin/VBox/Track/TargetZone
@onready var cursor_rect: ColorRect = $Margin/VBox/Track/Cursor
@onready var footer_label: Label = $Margin/VBox/Footer


func _ready() -> void:
	visible = false


func show_state(state: StringName, payload: Dictionary) -> void:
	match state:
		&"closed":
			visible = false
		&"casting":
			visible = true
			title_label.text = "ĐANG THẢ CÂU..."
			rarity_label.text = ""
			hint_label.text = "Chờ phao hạ xuống mặt nước"
			hint_label.modulate = Color(0.92, 0.88, 0.78, 1.0)
			track.visible = false
			footer_label.text = "Esc / Chuột phải: Hủy"
		&"waiting":
			visible = true
			title_label.text = "CHỜ CÁ CẮN CÂU"
			rarity_label.text = ""
			hint_label.text = "Giữ yên cần — khi thấy dấu ! hãy bấm E / Space / Chuột trái"
			hint_label.modulate = Color(0.92, 0.88, 0.78, 1.0)
			track.visible = false
			footer_label.text = "Esc / Chuột phải: Thu cần"
		&"biting":
			visible = true
			title_label.text = "! CÁ CẮN CÂU !"
			rarity_label.text = ""
			hint_label.text = "BẤM NGAY [E] / [SPACE] / [CHUỘT TRÁI]!"
			hint_label.modulate = Color(1.0, 0.84, 0.32, 1.0)
			track.visible = true
			bite_fill.visible = true
			target_zone.visible = false
			cursor_rect.visible = false
			var dur: float = maxf(float(payload.get("duration", 1.0)), 0.01)
			var rem: float = clampf(float(payload.get("remaining", 0.0)) / dur, 0.0, 1.0)
			bite_fill.anchor_right = rem
			footer_label.text = "Phản xạ nhanh trước khi cá tuột!"
		&"reeling":
			visible = true
			var hits: int = int(payload.get("hits_done", 0))
			var req: int = int(payload.get("hits_required", 1))
			var misses: int = int(payload.get("misses", 0))
			var max_m: int = int(payload.get("max_misses", 2))
			var r_label: String = str(payload.get("rarity_label", ""))
			var r_col: Color = payload.get("rarity_color", Color.WHITE)

			title_label.text = "KÉO CẦN  %s" % _make_pips(hits, req)
			rarity_label.text = r_label
			rarity_label.modulate = r_col
			hint_label.text = "Bấm [E / Space / Chuột trái] khi kim vào vùng sáng"
			hint_label.modulate = Color(0.92, 0.88, 0.78, 1.0)

			track.visible = true
			bite_fill.visible = false
			target_zone.visible = true
			cursor_rect.visible = true

			var zc: float = float(payload.get("zone_center", 0.5))
			var zw: float = float(payload.get("zone_width", 0.24))
			var cur: float = clampf(float(payload.get("cursor", 0.5)), 0.0, 1.0)
			target_zone.anchor_left = clampf(zc - zw * 0.5, 0.0, 1.0)
			target_zone.anchor_right = clampf(zc + zw * 0.5, 0.0, 1.0)
			cursor_rect.anchor_left = cur
			cursor_rect.anchor_right = cur

			var left_tries := maxi(0, max_m - misses)
			footer_label.text = "Độ bền dây: %d/%d   ·   Esc / Chuột phải: Hủy" % [left_tries, max_m]

			var fb: String = str(payload.get("feedback", ""))
			if fb == "hit":
				_flash_zone(Color(0.55, 1.0, 0.72, 1.0))
			elif fb == "miss":
				_flash_zone(Color(1.0, 0.36, 0.32, 1.0))
		&"result":
			visible = true
			var ok: bool = bool(payload.get("success", false))
			var msg: String = str(payload.get("message", ""))
			title_label.text = "THÀNH CÔNG!" if ok else "TUỘT MẤT RỒI"
			rarity_label.text = ""
			hint_label.text = msg
			hint_label.modulate = payload.get("rarity_color", Color(0.52, 0.98, 0.72, 1.0)) if ok else Color(1.0, 0.58, 0.48, 1.0)
			track.visible = false
			footer_label.text = ""


func _make_pips(done: int, total: int) -> String:
	var s := ""
	for i in total:
		s += "● " if i < done else "○ "
	return s.strip_edges()


func _flash_zone(col: Color) -> void:
	target_zone.color = col
	var tw := create_tween()
	tw.tween_property(target_zone, "color", Color(0.28, 0.82, 0.56, 0.92), 0.22)
