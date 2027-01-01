#!/usr/bin/env python3
"""Đồng bộ danh sách file của hai preset "Web" và "Web Mobile" với những gì game thật sự dùng.

    python tools/web_export/sync_web_preset.py           ghi lại export_files trong export_presets.cfg
    python tools/web_export/sync_web_preset.py --check    chỉ kiểm tra; thiếu file thì in ra và thoát mã 1

Chạy trước mỗi lần xuất web. Danh sách chọn tay cũ bị lỗi thời khi có file mới, làm bản web
thiếu script và không khởi động được.

File cần = mọi thứ với tới được từ autoload, main scene, các khu trong levels/level1 và các thư mục
được nạp theo tên lúc chạy (ROOT_DIRS), đi theo ext_resource, preload/load, class_name và chuỗi "res://…".
"""
import fnmatch
import json
import os
import re
import struct
import sys
import urllib.parse

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")).replace("\\", "/") + "/"
PRESET_FILE = ROOT + "export_presets.cfg"
PRESET_NAMES = ("Web", "Web Mobile")
SKIP_DIRS = {".git", ".godot", ".superpowers", ".codegraph", "Claude outputs", "AI"}
## Thư mục nạp động (quét thư mục, ghép tên file): lấy hết.
ROOT_DIRS = ("resources/", "dialog/", "ui/scenes/", "addons/dialogic/", "addons/phantom_camera/",
             "scenes/effects/", "scenes/skills/player/")
ROOT_GLOBS = ("levels/level1/*.tscn",)
TEXT = (".tscn", ".tres", ".gd", ".gdshader", ".gdshaderinc", ".dtl", ".dch", ".cfg", ".json")
BINARY = (".meshlib", ".res", ".scn")
NEVER = (".import", ".uid", ".md", ".py", ".blend", ".blend1", ".glb1", ".gdignore", ".gitignore", ".ps1", ".cs")

## VFX boss được nạp theo mã ghép lúc chạy ("MH-%s_frames.tres"), nên cả thư mục bị tính là cần.
## Nhiều mã đời cũ đã được bản "ART-…" thay thế: chỉ lấy mã còn được gọi tên trong code, scene hoặc dữ liệu kỹ năng.
STAG_FX_DIR = "res://assets/monsters/moc/wood_stag/vfx_mh/"

## Cố ý không đưa lên web: ảnh chi tiết 2048×2048 của nhà làng (độ nhám, pháp tuyến), mỗi ảnh ~5,3 MB trong gói.
## Thêm cả 5 thì gói vượt 200 MB mỗi file của itch, mà từ camera trên cao gần như không thấy khác.
## Thiếu chúng, Godot vẫn vẽ nhà bằng ảnh màu; chỉ mất độ gồ ghề của gạch và ngói.
## Vật liệu nằm trong scene thường (lâu đài gộp) thì Godot tự xuất kèm ảnh, nên chúng còn được ghi vào exclude_filter.
VILLAGE_KIT = "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/"
LEFT_OUT = tuple(VILLAGE_KIT + n + ".png" for n in (
    "T_Brick_Roughness", "T_Brick_Normal", "T_RoundTiles_Roughness", "T_UnevenBrick_Roughness", "T_UnevenBrick_Normal"))


def to_fs(res):
    return ROOT + res[6:]


class Project:
    def __init__(self):
        self.files, self.uid, self.classes = set(), {}, {}
        for base, dirs, names in os.walk(ROOT):
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
            if ".gdignore" in names:
                dirs[:] = []
                continue
            for name in names:
                path = os.path.join(base, name).replace("\\", "/")
                self._index("res://" + path[len(ROOT):], path, name)
        self._deps = {}

    def _index(self, res, path, name):
        if name.endswith(".uid"):
            self.uid[open(path, encoding="utf8").read().strip()] = res[:-4]
            return
        if name.endswith(".import"):
            m = re.search(r'uid="(uid://\w+)"', open(path, encoding="utf8").read())
            if m:
                self.uid[m[1]] = res[:-7]
            return
        self.files.add(res)
        if name.endswith((".tscn", ".tres")):
            m = re.search(r'uid="(uid://\w+)"', open(path, encoding="utf8", errors="ignore").readline())
            if m:
                self.uid[m[1]] = res
        elif name.endswith(".gd"):
            m = re.search(r"^class_name\s+(\w+)", open(path, encoding="utf8", errors="ignore").read(), re.M)
            if m:
                self.classes[m[1]] = res

    def resolve(self, ref):
        return self.uid.get(ref, ref)

    def deps(self, res):
        if res not in self._deps:
            self._deps[res] = {d for d in self._find(res) if d in self.files and d != res}
        return self._deps[res]

    def _find(self, res):
        out = set()
        if res.endswith((".glb", ".gltf")):
            return self._model(res)
        if res.endswith(BINARY):
            data = open(to_fs(res), "rb").read()
            return {self.resolve(r.decode()) for r in re.findall(rb"(?:res|uid)://[\x20-\x7e]+", data)}
        if not res.endswith(TEXT):
            return out
        text = open(to_fs(res), encoding="utf8", errors="ignore").read()
        if res.endswith(".gd"):
            text = re.sub(r"(?m)^\s*#.*$", "", text)
            out |= {self.classes[w] for w in set(re.findall(r"\b[A-Z]\w+", text)) if w in self.classes}
        elif res.endswith((".tscn", ".tres")):
            for line in re.findall(r"^\[ext_resource[^\n]*", text, re.M):
                path, uid = re.search(r'path="([^"]+)"', line), re.search(r'uid="([^"]+)"', line)
                if path and path[1] in self.files:
                    out.add(path[1])
                elif uid:
                    out.add(self.resolve(uid[1]))
        for ref in re.findall(r'(?:res|uid)://[^"\'\]\n]+', text):
            ref = self.resolve(ref.strip())
            if ref in self.files:
                out.add(ref)
            elif ref.endswith("/") and res.endswith(".gd"):
                out |= {f for f in self.files if f.startswith(ref)}
            elif "%" in ref and res.endswith(".gd"):          # "…/Elem_Dot_%s.png" % tên
                out |= set(fnmatch.filter(self.files, re.sub(r"%\w+", "*", ref)))
        for ref in re.findall(r'#include\s+"([^"]+)"', text):
            out.add(ref)
        return out

    def _model(self, res):
        with open(to_fs(res), "rb") as f:
            data = f.read()
        out = model_images(res, data)
        imp = to_fs(res) + ".import"
        if os.path.exists(imp):
            out |= set(re.findall(r'"(res://[^"]+)"', open(imp, encoding="utf8").read()))
        return out

    def roots(self):
        cfg = open(ROOT + "project.godot", encoding="utf8").read()
        auto = re.search(r"\[autoload\](.*?)(?:\n\[|\Z)", cfg, re.S)[1]
        out = {self.resolve(v) for v in re.findall(r'^\w+="\*?([^"]+)"', auto, re.M)}
        out |= {self.resolve(v) for v in re.findall(r'"?((?:res|uid)://[^"\s]+)"?', cfg)}
        out |= {f for f in self.files if f[6:].startswith(ROOT_DIRS) or any(fnmatch.fnmatch(f[6:], g) for g in ROOT_GLOBS)}
        return out & self.files


def model_images(res, data):
    """Ảnh Godot cần khi nhập mô hình glTF (res là đường dẫn .glb/.gltf, data là nội dung file).

    Ảnh có "uri" là file nằm cạnh mô hình. Ảnh nhúng được Godot tách ra thành
    <tên mô hình>_<tên ảnh>, ảnh không tên thì lấy số thứ tự: TWF_Castle_Wall_Double_0.png.
    """
    if data[:4] == b"glTF":
        doc = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
    else:
        doc = json.loads(data.decode("utf8"))
    folder, base, out = os.path.dirname(res[6:]), os.path.splitext(res)[0], set()
    for index, image in enumerate(doc.get("images", [])):
        uri = image.get("uri", "")
        if uri and not uri.startswith("data:"):
            out.add("res://" + os.path.normpath(os.path.join(folder, urllib.parse.unquote(uri))).replace("\\", "/"))
        else:
            out |= {"%s_%s%s" % (base, image.get("name") or index, ext) for ext in (".png", ".jpg")}
    return out


def with_left_out(exclude_filter):
    """exclude_filter của preset, thêm những ảnh LEFT_OUT còn thiếu (giữ nguyên thứ tự cũ)."""
    items = [p for p in exclude_filter.split(", ") if p]
    return ", ".join(items + [r[6:] for r in LEFT_OUT if r[6:] not in items])


def excluded(res, patterns):
    return res.endswith(NEVER) or res in LEFT_OUT or any(fnmatch.fnmatch(res[6:], p) for p in patterns)


def needed(project, patterns):
    seen, stack = set(), [r for r in project.roots()]
    while stack:
        res = stack.pop()
        if res in seen or excluded(res, patterns):
            continue
        seen.add(res)
        stack += project.deps(res)
    return seen


def unused_stag_fx(files, sources):
    """Những file VFX trong files mà không nguồn nào nhắc tới mã của nó."""
    names, prefixes = set(), set()
    for text in sources:
        text = re.sub(r"(?m)^\s*#.*$", "", text)
        names |= set(re.findall(r'"([A-Z][A-Z0-9-]*[A-Z0-9])"', text))
        names |= set(re.findall(r"MH-([A-Z0-9-]*[A-Z0-9])", text))
        prefixes |= set(re.findall(r'"([A-Z][A-Z0-9-]*-)" *\+', text))
    out = set()
    for res in files:
        m = re.match(re.escape(STAG_FX_DIR) + r"MH-([A-Z0-9-]+)(?:_|\.)", res)
        if m and m[1] not in names and not m[1].startswith(tuple(prefixes)):
            out.add(res)
    return out


def sources(files):
    for res in files:
        if res.endswith((".gd", ".tscn", ".tres")) and not res.startswith(STAG_FX_DIR):
            yield open(to_fs(res), encoding="utf8", errors="ignore").read()


def block_of(text, name):
    """Phần chung (không kể mục .options) của một preset trong export_presets.cfg, kèm vị trí đầu và cuối."""
    for m in re.finditer(r"(?ms)^\[preset\.(\d+)\]\r?\n.*?(?=^\[preset\.\d+\.options\])", text):
        if re.search(r'^name="%s"\r?$' % name, m[0], re.M):
            return m[0], m.start(), m.end()
    raise SystemExit('Không thấy preset "%s" trong export_presets.cfg' % name)


def exclude_of(block):
    return re.search(r'^exclude_filter="([^"]*)"', block, re.M)[1]


def files_of(block):
    return set(re.findall(r'"(res://[^"]+)"', re.search(r"^export_files=PackedStringArray\((.*?)\)\r?$", block, re.M | re.S)[1]))


def rewrite(text, want):
    """export_presets.cfg với cùng danh sách file want cho cả hai preset web."""
    listing = "export_files=PackedStringArray(" + ", ".join('"%s"' % r for r in sorted(want)) + ")"
    for name in PRESET_NAMES:
        block, start, end = block_of(text, name)
        exclude = with_left_out(exclude_of(block))
        block = re.sub(r"(?ms)^export_files=PackedStringArray\(.*?\)(?=\r?$)", lambda _: listing, block, count=1)
        block = re.sub(r'(?m)^exclude_filter="[^"]*"', lambda _: 'exclude_filter="%s"' % exclude, block, count=1)
        text = text[:start] + block + text[end:]
    return text


def main():
    text = open(PRESET_FILE, encoding="utf8", newline="").read()
    blocks = [block_of(text, name)[0] for name in PRESET_NAMES]
    exclude = exclude_of(blocks[0])
    patterns = exclude.split(", ")
    current = files_of(blocks[0])
    project = Project()
    want = needed(project, patterns)
    want -= unused_stag_fx(want, sources(want))
    missing, stale = sorted(want - current), sorted(current - project.files)
    if "--check" in sys.argv:
        for res in missing:
            print("THIẾU ", res)
        for res in stale:
            print("KHÔNG CÒN TRÊN ĐĨA ", res)
        unblocked = any(with_left_out(exclude_of(b)) != exclude_of(b) for b in blocks)
        apart = [n for n, b in zip(PRESET_NAMES, blocks) if files_of(b) != current or exclude_of(b) != exclude]
        if apart:
            print("Danh sách file hoặc bộ lọc khác preset Web: %s" % ", ".join(apart))
        if unblocked:
            print("exclude_filter chưa chặn ảnh cố ý bỏ ngoài (LEFT_OUT)")
        print("Cần %d file, preset có %d, thiếu %d, thừa do đã xóa %d" % (len(want), len(current), len(missing), len(stale)))
        sys.exit(1 if missing or stale or unblocked or apart else 0)
    with open(PRESET_FILE, "w", encoding="utf8", newline="") as f:
        f.write(rewrite(text, want))
    print("Đã ghi %d file (thêm %d, bỏ %d)" % (len(want), len(missing), len(current - want)))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main()
