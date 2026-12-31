## Gói điện thoại chạy một luồng: game tự trộn âm thanh giữa hai khung hình, nên khung nào dài hơn bộ đệm là tiếng bị rè.
## Tiếng ngắn thì giao cho trình duyệt phát: không phụ thuộc khung hình, không trễ, đỡ việc cho CPU. Nhạc, tiếng nền và tiếng
## lặp vẫn trộn trong game với bộ đệm 300 ms (audio/driver/output_latency.web_mobile); trễ chừng đó với nhạc thì không ai nhận ra.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name MobileAudio
extends RefCounted

## Dài hơn thì để game trộn: trình duyệt phải giải nén cả bài ra bộ nhớ (khoảng 0,4 MB mỗi giây).
const SHORT := 4.0


static func playback_type(stream: AudioStream) -> AudioServer.PlaybackType:
	if stream == null or not MobileWeb.active():
		return AudioServer.PLAYBACK_TYPE_DEFAULT
	var loops := true      # loại không rõ: coi như không giao được cho trình duyệt
	if stream is AudioStreamWAV:
		loops = stream.loop_mode != AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		loops = stream.loop
	var length := 0.0 if loops else stream.get_length()
	return AudioServer.PLAYBACK_TYPE_SAMPLE if length > 0.0 and length <= SHORT else AudioServer.PLAYBACK_TYPE_STREAM


## Tiếng đặt sẵn trong scene: chọn cách phát ngay khi node vào cây.
static func watch(tree: SceneTree) -> void:
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


static func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		node.playback_type = playback_type(node.stream)
