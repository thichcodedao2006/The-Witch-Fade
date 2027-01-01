#!/usr/bin/env python3
"""Xuất bản web hoàn chỉnh để tải lên itch.io, một lệnh làm hết:

    python tools/web_export/build_web.py <thư mục build> --mobile --godot <đường dẫn Godot ..._console.exe>

1. Cập nhật danh sách file của hai preset web  (sync_web_preset.py)
2. Xuất bằng Godot
3. Nén lại gói cho vừa 200.000.000 byte        (pck_shrinker.gd)
   Gói điện thoại: ảnh hiệu ứng lớn ghi trong mobile_half.txt còn một nửa mỗi chiều (mobile_textures.gd)
4. Gắn vào index.html phần dịch trước shader (shader_warm.js + shaders.json.gz) và phần đỡ phải hỏi GPU mỗi khung
   (gl_cache.js); gói điện thoại được vá thêm phần gửi tiếng (audio_patch.py)
   phần đọc chuỗi (string_patch.py) và nhịp khung hình (frame_patch.py)

--mobile: xuất thêm gói cho điện thoại (preset "Web Mobile": mobile.*) vào cùng thư mục, trang tự chọn gói theo máy
          (pick_build.js). Không có --mobile thì chỉ có bản máy tính, như trước.
--finish: chỉ làm bước 3 và 4, cho bản đã xuất từ cửa sổ Export của Godot.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

import audio_patch
import frame_patch
import string_patch

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ITCH_LIMIT = 200_000_000
WARN_SIZE = 190_000_000
TOTAL_LIMIT = 500_000_000  # itch.io: tổng dung lượng sau khi giải nén
MARK = "shader_warm.js"
SNIPPET = '<script src="gl_cache.js"></script>\n\t\t<script src="shader_warm.js"></script>\n\t\t<script>ShaderWarm.boot(document.getElementById("canvas"), "shaders.json.gz");</script>\n\t\t'


def size_note(size, name="index.pck"):
    """Dung lượng gói kèm lời nhắc khi gần hoặc quá giới hạn mỗi file của itch.io."""
    text = "%s %.1f MB" % (name, size / 1e6)
    if size >= ITCH_LIMIT:
        return text + " (VƯỢT giới hạn 200 MB của itch.io, phải giảm mới tải lên được)"
    if size > WARN_SIZE:
        return text + " (SÁT GIỚI HẠN 200 MB của itch.io, chỉ còn %.1f MB; nên giảm trước khi thêm nội dung)" % ((ITCH_LIMIT - size) / 1e6)
    return text + " (dưới giới hạn 200 MB của itch.io)"


def total_error(size):
    if size >= TOTAL_LIMIT:
        return "Cả bản web %.0f MB, itch.io chỉ nhận dưới 500 MB sau khi giải nén" % (size / 1e6)
    return None


def _swap(html, old, new):
    if html.count(old) != 1:
        raise SystemExit("Trang Godot xuất ra có cấu trúc lạ, không tìm thấy đúng một chỗ: %s" % old)
    return html.replace(old, new)


def _engine_config(html):
    m = re.search(r"const GODOT_CONFIG = (\{.*\});", html)
    if not m:
        raise SystemExit("Trang Godot xuất ra không có GODOT_CONFIG")
    return m[1]


def merge_pages(pc, mobile):
    """Gộp trang của hai gói: trang máy tính, thêm phần chọn gói và cấu hình engine của gói điện thoại."""
    html, config = inject(pc), _engine_config(mobile)
    if "const GODOT_THREADS_ENABLED = false;" not in mobile:
        raise SystemExit('Preset "Web Mobile" phải tắt đa luồng (variant/thread_support=false)')
    html = _swap(html, "<head>", '<head>\n\t\t<script src="pick_build.js"></script>\n\t\t<script>const PICK = PickBuild.boot(true);</script>')
    html = _swap(html, 'ShaderWarm.boot(document.getElementById("canvas"), "shaders.json.gz");',
                 'PICK.watch(document.getElementById("canvas"));\n\t\t'
                 'PICK.ready.then(() => ShaderWarm.boot(document.getElementById("canvas"), "shaders.json.gz", { drawn: PICK.kind === "mobile" }));')
    html = _swap(html, '<script src="index.js"></script>',
                 """<script>document.write('<script src="' + PICK.script + '"><\\/script>');</script>""")
    html = _swap(html, "const GODOT_CONFIG = %s;" % _engine_config(pc),
                 "const GODOT_CONFIG = PickBuild.config(PICK.kind, %s,\n\t%s);" % (_engine_config(pc), config))
    html = _swap(html, "const GODOT_THREADS_ENABLED = true;", 'const GODOT_THREADS_ENABLED = PICK.kind === "pc";')
    html = _swap(html, "engine.startGame(", "startGame(")
    return _swap(html, "const engine = new Engine(GODOT_CONFIG);",
                 """const engine = new Engine(GODOT_CONFIG);
const startGame = (options) => PICK.ready.then(() => engine.startGame({ ...options, onProgress(current, total) {
	if (total > 0 && current >= total) ShaderWarm.downloaded();
	options.onProgress(current, total);
} }));""")


def inject(html):
    """Chèn phần dịch trước ngay trước thẻ script nạp engine, tức sau thẻ canvas."""
    if MARK in html:
        return html
    m = re.search(r'<script src="[^"]*\.js"></script>', html)
    if not m or 'id="canvas"' not in html[:m.start()]:
        raise SystemExit("index.html có cấu trúc lạ, chưa chèn được phần dịch trước shader")
    return html[:m.start()] + SNIPPET + html[m.start():]


def read(path):
    with open(path, encoding="utf8") as f:
        return f.read()


def export(godot, build, preset, name):
    """Xuất một preset thành <build>/<name>.html, .pck, …"""
    page, pck = os.path.join(build, name + ".html"), os.path.join(build, name + ".pck")
    os.makedirs(build, exist_ok=True)
    for old in (page, pck):  # xuất hỏng thì phải thấy ngay, không dùng nhầm bản cũ
        if os.path.exists(old):
            os.remove(old)
    subprocess.run([godot, "--headless", "--path", ROOT, "--export-release", preset, page])


def shrink(godot, build, name):
    """Nén lại gói. Trả về dung lượng, đã khớp với số ghi trong trang."""
    page, pck = os.path.join(build, name + ".html"), os.path.join(build, name + ".pck")
    if not (os.path.exists(page) and os.path.exists(pck)):
        raise SystemExit("Godot chưa xuất được %s, xem lỗi ở trên" % page)
    # Godot có thể báo lỗi lúc thoát dù đã làm xong, nên xét kết quả chứ không xét mã thoát.
    subprocess.run([godot, "--headless", "--path", ROOT, "-s", "res://tools/web_export/pck_shrinker.gd", "--", build, name])
    size = os.path.getsize(pck)
    if '"%s.pck":%d' % (name, size) not in read(page):
        raise SystemExit("Dung lượng %s.pck ghi trong %s.html bị sai" % (name, name))
    return size


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--mobile", action="store_true")
    ap.add_argument("--finish", action="store_true")
    args = ap.parse_args()
    build = os.path.abspath(args.build)
    packs = [("Web", "index")] + ([("Web Mobile", "mobile")] if args.mobile else [])
    if not args.finish:
        subprocess.run([sys.executable, os.path.join(HERE, "sync_web_preset.py")], check=True)
        for preset, name in packs:
            export(args.godot, build, preset, name)
    sizes = {name: shrink(args.godot, build, name) for _, name in packs}
    page = os.path.join(build, "index.html")
    extra = ["gl_cache.js", "shader_warm.js", "shaders.json.gz"]
    html = read(page)
    if args.mobile:
        audio_patch.patch(build)
        string_patch.patch(build)
        frame_patch.patch(build)
        html = merge_pages(html, read(os.path.join(build, "mobile.html")))
        extra.append("pick_build.js")
        for name in ("mobile.html", "mobile.png", "mobile.icon.png", "mobile.apple-touch-icon.png"):  # dùng chung của index
            if os.path.exists(os.path.join(build, name)):
                os.remove(os.path.join(build, name))
    else:
        html = inject(html)
    with open(page, "w", encoding="utf8", newline="\n") as f:
        f.write(html)
    for name in extra:
        shutil.copy2(os.path.join(HERE, name), build)
    print("Xong: %s" % build)
    for name, size in sizes.items():
        print("  " + size_note(size, name + ".pck"))
    total = sum(os.path.getsize(os.path.join(build, n)) for n in os.listdir(build))
    print("  " + (total_error(total) or "cả thư mục %.1f MB (itch.io cho dưới 500 MB)" % (total / 1e6)))
    sys.exit(1 if total_error(total) or max(sizes.values()) >= ITCH_LIMIT else 0)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main()
