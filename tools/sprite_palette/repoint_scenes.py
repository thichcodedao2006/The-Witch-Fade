#!/usr/bin/env python3
"""Trỏ scene / animation từ sheet màu gốc sang sheet 8-bit + bảng màu. Chạy lại lần hai không đổi gì thêm.

    python tools/sprite_palette/repoint_scenes.py <layout.json> --shader lit|fade|hit_flash <file .tscn/.tres>...

Chạy sau convert.ps1 và `godot --import` (cần uid trong file .import). Chỉ sửa đúng các file liệt kê.
- Mọi file: ext_resource trỏ sheet gốc → sheet 8-bit.
- hit_flash: ShaderMaterial đang dùng sheet đó đổi sang hit_flash_palette.gdshader, thêm bảng màu.
- lit: node dùng sheet đó mà chưa có material_override thì thêm ShaderMaterial sprite_palette_lit.gdshader.
- fade: như lit nhưng dùng sprite_palette_fade.gdshader (không nhận sáng, mờ dần theo modulate).
- Sheet có khóa "grid" trong layout.json (đã xếp lại lưới, có khi tách hai ảnh): đổi cả ảnh, hframes, vframes, frame.
"""
import argparse
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHADERS = {
    "lit": "res://assets/shaders/npc/sprite_palette_lit.gdshader",
    "fade": "res://assets/shaders/npc/sprite_palette_fade.gdshader",
    "hit_flash": "res://assets/shaders/enemy/hit_flash_palette.gdshader",
}
EXT = re.compile(r'^\[ext_resource type="(\w+)"[^\n]*? path="([^"]+)" id="([^"]+)"\]$', re.M)


def disk(res):
    return os.path.join(ROOT, res[6:].replace("/", os.sep))


def read(path):
    with open(path, encoding="utf8", newline="") as f:
        return f.read()


def uid_of(res):
    """uid do Godot sinh ra: trong .import (ảnh) hoặc .uid (shader)."""
    if os.path.exists(disk(res) + ".import"):
        return re.search(r'^uid="([^"]+)"', read(disk(res) + ".import"), re.M)[1]
    return read(disk(res) + ".uid").strip()


def ext_line(kind, res, rid):
    return '[ext_resource type="%s" uid="%s" path="%s" id="%s"]' % (kind, uid_of(res), res, rid)


def ensure_ext(text, kind, res, rid):
    """Trả về (text, id) của ext_resource trỏ tới res, chưa có thì thêm ngay sau ext_resource cuối."""
    for m in EXT.finditer(text):
        if m[2] == res:
            return text, m[3]
    last = list(EXT.finditer(text))[-1]
    return text[:last.end()] + "\n" + ext_line(kind, res, rid) + text[last.end():], rid


def section(text, header_at):
    """Vị trí hết phần thuộc tính của node / sub_resource bắt đầu ở header_at."""
    end = text.find("\n[", header_at + 1)
    return len(text) if end < 0 else end


def hit_flash(text, sheet_ids, palette):
    pos = 0
    while True:
        m = re.compile(r'^\[sub_resource type="ShaderMaterial" id="[^"]+"\]$', re.M).search(text, pos)
        if m is None:
            break
        pos = m.end()
        body = text[m.end():section(text, m.start())]
        used = re.search(r'^shader_parameter/sprite_texture = ExtResource\("([^"]+)"\)$', body, re.M)
        if used is None or used[1] not in sheet_ids or "shader_parameter/palette = " in body:
            continue
        at = m.start()
        text, shader_id = ensure_ext(text, "Shader", SHADERS["hit_flash"], "palette_shader")
        text, palette_id = ensure_ext(text, "Texture2D", palette, "palette")
        at = text.index(m[0], at)
        end = section(text, at)
        body = text[at:end]
        body = re.sub(r'^shader = ExtResource\("[^"]+"\)$', 'shader = ExtResource("%s")' % shader_id, body, flags=re.M)
        body = body.replace(used[0], used[0] + '\nshader_parameter/palette = ExtResource("%s")\nshader_parameter/palette_row = 0' % palette_id)
        text = text[:at] + body + text[end:]
        pos = at + len(m[0])
    return text


def add_material(text, sheet_ids, palette, mode):
    name = "ShaderMaterial_palette"
    for sheet in sheet_ids:
        # Sửa từ cuối file lên để vị trí các node phía trước không đổi.
        for m in reversed(list(re.finditer(r'^\[node [^\n]*\]$', text, re.M))):
            body = text[m.end():section(text, m.start())]
            if re.search(r'^texture = ExtResource\("%s"\)$' % re.escape(sheet), body, re.M) and "material_override = " not in body:
                text = text[:m.end()] + '\nmaterial_override = SubResource("%s")' % name + text[m.end():]
        if 'SubResource("%s")' % name not in text or 'id="%s"]' % name in text:
            continue
        text, shader_id = ensure_ext(text, "Shader", SHADERS[mode], "palette_shader")
        text, palette_id = ensure_ext(text, "Texture2D", palette, "palette")
        first = re.search(r'^\[(?:sub_resource|node) ', text, re.M).start()
        text = text[:first] + ('[sub_resource type="ShaderMaterial" id="%s"]\nrender_priority = 0\nshader = ExtResource("%s")\n'
                               'shader_parameter/sprite_texture = ExtResource("%s")\nshader_parameter/palette = ExtResource("%s")\n'
                               'shader_parameter/palette_row = 0\n\n' % (name, shader_id, sheet, palette_id)) + text[first:]
    return text


def grids(layout, layout_dir):
    """{đường dẫn ảnh: (mọi phần của sheet, lưới gốc, phần này)} cho các sheet đã xếp lại lưới."""
    out = {}
    for info in layout.values():
        for part in info.get("grid", {}).get("parts", []):
            out[layout_dir + part["file"]] = (info["grid"]["parts"], info["grid"]["src"], part)
    return out


def place(grid, h, v, frames, where):
    """Khung đang ghi theo lưới (h, v) → (phần chứa chúng, số khung trong phần đó)."""
    parts, src, part = grid
    if [h, v] == src:       # chưa đổi: số khung của sheet gốc. Đã đổi rồi thì số khung tính trong chính ảnh đang trỏ tới.
        part = max((p for p in parts if p["first"] <= min(frames)), key=lambda p: p["first"])
        frames = [f - part["first"] for f in frames]
    if min(frames) < 0 or max(frames) >= part["frames"]:
        sys.exit("%s: khung %s vắt ngang hai ảnh, đổi \"split\" trong file job" % (where, frames))
    return part, frames


def regrid_animations(text, sheets, layout_dir):
    ids = {m[3]: m[2] for m in EXT.finditer(text)}
    for m in list(re.finditer(r'^\[sub_resource type="Animation" id="([^"]+)"\]$', text, re.M)):
        at = text.index(m[0])        # tìm lại: thêm ext_resource làm mọi thứ phía sau dời chỗ
        body = text[at + len(m[0]):section(text, at)]
        keys = {}        # thuộc tính của sprite → vị trí danh sách giá trị trong body
        for path, prop in re.findall(r'^tracks/\d+/path = NodePath\("([^":]*):(texture|hframes|vframes|frame)"\)$', body, re.M):
            at = body.index('NodePath("%s:%s")' % (path, prop))
            keys.setdefault(path, {})[prop] = re.compile(r'^"values": \[([^\n]*)\]$', re.M).search(body, at)
        for track in keys.values():
            used = [ids.get(i) for i in re.findall(r'ExtResource\("([^"]+)"\)', track["texture"][1])] if "texture" in track else []
            if not used or used[0] not in sheets:
                continue
            h, v = int(track["hframes"][1]), int(track["vframes"][1])
            part, frames = place(sheets[used[0]], h, v, [int(f) for f in track["frame"][1].split(",")], m[1])
            text, part_id = ensure_ext(text, "Texture2D", layout_dir + part["file"], part["file"].rsplit(".", 1)[0])
            at = text.index(m[0]) + len(m[0])
            new = {"texture": 'ExtResource("%s")' % part_id, "hframes": str(part["hframes"]), "vframes": str(part["vframes"]),
                   "frame": ", ".join(map(str, frames))}
            for prop, key in sorted(track.items(), key=lambda k: -k[1].start()):
                text = text[:at + key.start(1)] + new[prop] + text[at + key.end(1):]
    return text


def regrid_nodes(text, sheets, layout_dir):
    for m in list(re.finditer(r"^\[node [^\n]*\]$", text, re.M)):
        ids = {e[3]: e[2] for e in EXT.finditer(text)}
        at = text.index(m[0])
        body = text[at:section(text, at)]
        value = lambda key, default: int((re.search(r"^%s = (\d+)$" % key, body, re.M) or [0, default])[1])
        used = re.search(r'^texture = ExtResource\("([^"]+)"\)$', body, re.M)
        if used is None or ids.get(used[1]) not in sheets:
            continue
        grid = sheets[ids[used[1]]]
        part, (frame,) = place(grid, value("hframes", 1), value("vframes", 1), [value("frame", 0)], m[0])
        text, part_id = ensure_ext(text, "Texture2D", layout_dir + part["file"], part["file"].rsplit(".", 1)[0])
        new = body.replace(used[0], 'texture = ExtResource("%s")' % part_id)
        for key, n in (("hframes", part["hframes"]), ("vframes", part["vframes"]), ("frame", frame)):
            new = re.sub(r"^%s = \d+$" % key, "%s = %d" % (key, n), new, flags=re.M)
        at = text.index(m[0])
        text = text[:at] + new + text[at + len(body):]
        material = re.search(r'^material_override = SubResource\("([^"]+)"\)$', new, re.M)
        if material is None:
            continue
        head = '[sub_resource type="ShaderMaterial" id="%s"]\n' % material[1]
        at = text.index(head)
        block = text[at:section(text, at)]
        new = re.sub(r'^shader_parameter/sprite_texture = .*$', 'shader_parameter/sprite_texture = ExtResource("%s")' % part_id, block, flags=re.M)
        # Sheet hai ảnh: ảnh đổi theo animation nên mỗi nhân vật phải có vật liệu riêng.
        if len(grid[0]) > 1 and "resource_local_to_scene" not in new:
            new = new.replace(head, head + "resource_local_to_scene = true\n")
        text = text[:at] + new + text[at + len(block):]
    return text


def drop_unused(text, res):
    """Bỏ ext_resource trỏ tới res nếu không còn chỗ nào dùng."""
    for m in EXT.finditer(text):
        if m[2] == res and 'ExtResource("%s")' % m[3] not in text:
            return text[:m.start()] + text[m.end() + 1:]
    return text


def repoint(path, layout, layout_dir, mode):
    raw = read(path)
    crlf = "\r\n" in raw
    text = raw.replace("\r\n", "\n")
    new_paths = {v["src"]: layout_dir + k for k, v in layout.items() if not k.startswith("_")}
    for m in reversed(list(EXT.finditer(text))):
        if m[2] in new_paths:
            text = text[:m.start()] + ext_line(m[1], new_paths[m[2]], m[3]) + text[m.end():]
    sheets = grids(layout, layout_dir)
    if path.endswith(".tscn"):
        sheet_ids = [m[3] for m in EXT.finditer(text) if m[2] in new_paths.values() or m[2] in sheets]
        palette = layout["_palette"]["path"]
        text = hit_flash(text, sheet_ids, palette) if mode == "hit_flash" else add_material(text, sheet_ids, palette, mode)
        text = drop_unused(text, "res://assets/shaders/enemy/hit_flash.gdshader")
        text = regrid_nodes(text, sheets, layout_dir)
    else:
        text = regrid_animations(text, sheets, layout_dir)
    for sheet in sheets:
        text = drop_unused(text, sheet)
    out = text.replace("\n", "\r\n") if crlf else text
    if out == raw:
        return False
    with open(path, "w", encoding="utf8", newline="") as f:
        f.write(out)
    return True


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    ap = argparse.ArgumentParser()
    ap.add_argument("layout")
    ap.add_argument("--shader", choices=sorted(SHADERS), required=True)
    ap.add_argument("files", nargs="+")
    a = ap.parse_args()
    layout_path = os.path.abspath(a.layout)
    data = json.loads(read(layout_path))
    res_dir = "res://" + os.path.relpath(os.path.dirname(layout_path), ROOT).replace(os.sep, "/") + "/"
    changed = [f for f in a.files if repoint(f, data, res_dir, a.shader)]
    print("%s: đổi %d / %d file" % (res_dir, len(changed), len(a.files)), *("  " + c for c in changed), sep="\n")
