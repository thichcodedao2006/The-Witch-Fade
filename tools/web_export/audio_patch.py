"""Vá phần âm thanh của gói điện thoại (Godot 4.7.2, bản không đa luồng). build_web.py gọi sau khi xuất.

Gói này trộn tiếng trên luồng chính. Trình duyệt cứ phát xong 128 khung tiếng (375 lần mỗi giây) là báo một lần, và mỗi lần Godot
gửi tiếng mới bằng một lát của bộ đệm 300 ms: postMessage chép cả bộ đệm 115 KB chứ không chỉ lát 1 KB. Trên Samsung A51 việc đó
chiếm 20-22% thời gian ở mọi khu. Vá: gom 8 lần báo thành 1 (21 ms, bộ đệm 300 ms vẫn thừa sức), và chỉ gửi đúng lát cần dùng.
"""
import os

BATCH = 2048  # mẫu (2 kênh): khoảng 21 ms

READ = """				if (!this.threads) {
					this.port.postMessage({ 'cmd': 'read', 'data': chunk });
				}
			} else {
"""
# Cạn bộ đệm (khung hình quá dài) thì báo nốt phần chưa đủ một mẻ: không báo thì hai bên chờ nhau, mất tiếng luôn.
READ_BATCHED = """				if (!this.threads) {
					this.unsent = (this.unsent || 0) + chunk;
					if (this.unsent >= %d) {
						this.port.postMessage({ 'cmd': 'read', 'data': this.unsent });
						this.unsent = 0;
					}
				}
			} else if (this.unsent) {
				this.port.postMessage({ 'cmd': 'read', 'data': this.unsent });
				this.unsent = 0;
			} else {
""" % BATCH
CHUNK = 'port.postMessage({cmd:"chunk",data:wbuf.subarray(0,tot_sent)});'
CHUNK_SLICED = 'const lat=wbuf.slice(0,tot_sent);port.postMessage({cmd:"chunk",data:lat},[lat.buffer]);'


def _swap(js, old, new, what):
    if new in js:           # đã vá rồi (build_web.py --finish)
        return js
    if js.count(old) != 1:
        raise SystemExit("Code âm thanh của Godot (%s) khác bản 4.7.2, xem lại audio_patch.py" % what)
    return js.replace(old, new)


def engine(js):
    """mobile.js"""
    return _swap(js, CHUNK, CHUNK_SLICED, "mobile.js")


def worklet(js):
    """mobile.audio.worklet.js"""
    return _swap(js, READ, READ_BATCHED, "mobile.audio.worklet.js")


def patch(build):
    """Vá hai file của gói điện thoại trong thư mục build. Gói máy tính trộn tiếng ở luồng riêng, không đụng tới."""
    for name, fix in (("mobile.js", engine), ("mobile.audio.worklet.js", worklet)):
        path = os.path.join(build, name)
        with open(path, encoding="utf8", newline="") as f:
            text = f.read()
        with open(path, "w", encoding="utf8", newline="") as f:
            f.write(fix(text))
