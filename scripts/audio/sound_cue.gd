## Một âm thanh hiệu ứng. Nhiều stream = biến thể, phát ngẫu nhiên để tiếng lặp lại không nhàm.
class_name SoundCue
extends Resource

@export var streams: Array[AudioStream] = []
@export_range(-40.0, 12.0) var volume_db := 0.0
## Lệch âm lượng ngẫu nhiên ± (dB).
@export_range(0.0, 6.0) var random_volume_db := 1.0
@export_range(0.5, 2.0) var pitch := 1.0
## Lệch cao độ ngẫu nhiên ± (tỉ lệ, 0.05 = ±5%).
@export_range(0.0, 0.3) var random_pitch := 0.05
@export_enum("SFX", "Voice", "Music") var bus := "SFX"
## Bỏ qua đoạn đầu file (giây) — dùng khi file có khoảng lặng / dồn tiếng trước phần chính.
@export_range(0.0, 5.0, 0.01) var start_time := 0.0
@export_group("Chống chồng tiếng")
## Số bản cùng phát tối đa (quạt 3 lá trúng cùng lúc chỉ kêu ≤ chừng này).
@export_range(1, 16) var max_instances := 3
## Khoảng cách tối thiểu giữa 2 lần phát (giây).
@export_range(0.0, 1.0) var min_interval := 0.04
## Đủ max_instances thì: true = cắt bản cũ nhất của cue này để phát bản mới (tiếng bắn liên tục),
## false = bỏ lần phát mới (tiếng trúng đòn hàng loạt, tránh ồn).
@export var steal_oldest := false
@export_group("3D")
## Xa Player hơn chừng này (m) thì im.
@export var max_distance := 30.0
## Càng lớn càng ít nhỏ đi theo khoảng cách (âm lượng ≈ unit_size / khoảng cách).
@export var unit_size := 6.0

var _last := -1

func pick() -> AudioStream:
	if streams.is_empty():
		return null
	if streams.size() == 1:
		return streams[0]
	var i := randi() % streams.size()
	if i == _last:                              # tránh trùng 2 lần liên tiếp
		i = (i + 1) % streams.size()
	_last = i
	return streams[i]
