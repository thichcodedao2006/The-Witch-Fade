#!/usr/bin/env python3
"""Chạy thử bản web tại máy, gửi header COOP/COEP giống itch.io khi bật SharedArrayBuffer.

    python tools/web_export/serve.py <thư mục build> [cổng=8060]

Trong lúc chơi thử, shader nào chưa có trong tools/web_export/shaders.json.gz sẽ được ghi thêm vào đó
(xem shader_warm.js), cùng các kiểu hiệu ứng của từng khu (scripts/utils/effect_kinds.gd). Xuất bản lần sau thì người chơi
được dịch trước cả những shader ấy.
"""
import functools
import http.server
import json
import sys
import threading

import shader_pack

LOCK = threading.Lock()


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_POST(self):
        # Chỉ nhận từ trang do chính máy chủ này phát: trang web khác đang mở trong trình duyệt không ghi được.
        if self.path not in ("/__shaders", "/__kinds") or self.headers.get("Origin") != "http://" + self.headers.get("Host", ""):
            self.send_error(404)
            return
        body = self.rfile.read(int(self.headers["Content-Length"]))
        data = json.loads(body)
        with LOCK:
            if self.path == "/__kinds":
                print("Ghi vào shaders.json.gz: %d kiểu hiệu ứng mới của khu %s" % (
                    shader_pack.add_kinds(data["zone"], data["kinds"]), data["zone"]), flush=True)
            else:
                print("Ghi vào shaders.json.gz: %d shader mới, cần thêm bản hoặc thêm khu" % shader_pack.add(data), flush=True)
        self.send_response(204)
        self.end_headers()

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 8060
    print("http://127.0.0.1:%d/index.html  (Ctrl+C để dừng)" % port, flush=True)
    http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=sys.argv[1])).serve_forever()
