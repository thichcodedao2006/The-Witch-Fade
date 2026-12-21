#!/usr/bin/env python3
"""Xuất bản web hoàn chỉnh để tải lên itch.io, một lệnh làm hết:

    python tools/web_export/build_web.py <thư mục build> --godot <đường dẫn Godot ..._console.exe>

1. Cập nhật danh sách file của preset "Web"   (sync_web_preset.py)
2. Xuất bằng Godot
3. Nén lại gói cho vừa 200.000.000 byte        (pck_shrinker.gd)
4. Gắn phần dịch trước shader vào index.html   (shader_warm.js + shaders.json.gz)

--finish: chỉ làm bước 3 và 4, cho bản đã xuất từ cửa sổ Export của Godot.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ITCH_LIMIT = 200_000_000
MARK = "shader_warm.js"
SNIPPET = '<script src="shader_warm.js"></script>\n\t\t<script>ShaderWarm.boot(document.getElementById("canvas"), "shaders.json.gz");</script>\n\t\t'


def inject(html):
    """Chèn phần dịch trước ngay trước thẻ script nạp engine, tức sau thẻ canvas."""
    if MARK in html:
        return html
    m = re.search(r'<script src="[^"]*\.js"></script>', html)
    if not m or 'id="canvas"' not in html[:m.start()]:
        raise SystemExit("index.html có cấu trúc lạ, chưa chèn được phần dịch trước shader")
    return html[:m.start()] + SNIPPET + html[m.start():]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--finish", action="store_true")
    args = ap.parse_args()
    build = os.path.abspath(args.build)
    page, pck = os.path.join(build, "index.html"), os.path.join(build, "index.pck")
    if not args.finish:
        subprocess.run([sys.executable, os.path.join(HERE, "sync_web_preset.py")], check=True)
        os.makedirs(build, exist_ok=True)
        for old in (page, pck):  # xuất hỏng thì phải thấy ngay, không dùng nhầm bản cũ
            if os.path.exists(old):
                os.remove(old)
        subprocess.run([args.godot, "--headless", "--path", ROOT, "--export-release", "Web", page])
    if not (os.path.exists(page) and os.path.exists(pck)):
        raise SystemExit("Godot chưa xuất được bản web, xem lỗi ở trên")
    # Godot có thể báo lỗi lúc thoát dù đã làm xong, nên xét kết quả chứ không xét mã thoát.
    subprocess.run([args.godot, "--headless", "--path", ROOT, "-s", "res://tools/web_export/pck_shrinker.gd", "--", build])
    with open(page, encoding="utf8") as f:
        html = f.read()
    with open(page, "w", encoding="utf8", newline="\n") as f:
        f.write(inject(html))
    for name in ("shader_warm.js", "shaders.json.gz"):
        shutil.copy2(os.path.join(HERE, name), build)
    size = os.path.getsize(pck)
    if '"index.pck":%d' % size not in html:
        raise SystemExit("Dung lượng index.pck ghi trong index.html bị sai")
    print("Xong: %s, index.pck %.1f MB (%s giới hạn 200 MB của itch.io)" % (build, size / 1e6, "dưới" if size < ITCH_LIMIT else "VƯỢT"))
    sys.exit(0 if size < ITCH_LIMIT else 1)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main()
