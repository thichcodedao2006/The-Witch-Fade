#!/usr/bin/env python3
"""Trỏ scene / animation từ sheet màu gốc sang sheet 8-bit + bảng màu. Chạy lại lần hai không đổi gì thêm.

    python tools/sprite_palette/repoint_scenes.py <layout.json> --shader lit|hit_flash <file .tscn/.tres>...

Chạy sau convert.ps1 và `godot --import` (cần uid trong file .import). Chỉ sửa đúng các file liệt kê.
- Mọi file: ext_resource trỏ sheet gốc → sheet 8-bit.
- hit_flash: ShaderMaterial đang dùng sheet đó đổi sang hit_flash_palette.gdshader, thêm bảng màu.
- lit: node dùng sheet đó mà chưa có material_override thì thêm ShaderMaterial sprite_palette_lit.gdshader.
"""
import argparse
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHADERS = {
    "lit": "res://assets/shaders/npc/sprite_palette_lit.gdshader",
    "hit_flash": "res://assets/shaders/enemy/hit_flash_palette.gdshader",
}
EXT = re.compile(r'^\[ext_resource type="(\w+)"[^\n]*? path="([^"]+)" id="([^"]+)"\]$', re.M)


def disk(res):
    return os.path.join(ROOT, res[6:].replace("/", os.sep))


def uid_of(res):
    """uid do Godot sinh ra: trong .import (ảnh) hoặc .uid (shader)."""
    if os.path.exists(disk(res) + ".import"):
        return re.search(r'^uid="([^"]+)"', open(disk(res) + ".import", encoding="utf8").read(), re.M)[1]
    return open(disk(res) + ".uid", encoding="utf8").read().strip()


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


def lit(text, sheet_ids, palette):
    name = "ShaderMaterial_palette"
    for sheet in sheet_ids:
        # Sửa từ cuối file lên để vị trí các node phía trước không đổi.
        for m in reversed(list(re.finditer(r'^\[node [^\n]*\]$', text, re.M))):
            body = text[m.end():section(text, m.start())]
            if re.search(r'^texture = ExtResource\("%s"\)$' % re.escape(sheet), body, re.M) and "material_override = " not in body:
                text = text[:m.end()] + '\nmaterial_override = SubResource("%s")' % name + text[m.end():]
        if 'SubResource("%s")' % name not in text or 'id="%s"]' % name in text:
            continue
        text, shader_id = ensure_ext(text, "Shader", SHADERS["lit"], "palette_shader")
        text, palette_id = ensure_ext(text, "Texture2D", palette, "palette")
        first = re.search(r'^\[(?:sub_resource|node) ', text, re.M).start()
        text = text[:first] + ('[sub_resource type="ShaderMaterial" id="%s"]\nrender_priority = 0\nshader = ExtResource("%s")\n'
                               'shader_parameter/sprite_texture = ExtResource("%s")\nshader_parameter/palette = ExtResource("%s")\n'
                               'shader_parameter/palette_row = 0\n\n' % (name, shader_id, sheet, palette_id)) + text[first:]
    return text


def drop_unused(text, res):
    """Bỏ ext_resource trỏ tới res nếu không còn chỗ nào dùng."""
    for m in EXT.finditer(text):
        if m[2] == res and 'ExtResource("%s")' % m[3] not in text:
            return text[:m.start()] + text[m.end() + 1:]
    return text


def repoint(path, layout, layout_dir, mode):
    raw = open(path, encoding="utf8", newline="").read()
    crlf = "\r\n" in raw
    text = raw.replace("\r\n", "\n")
    new_paths = {v["src"]: layout_dir + k for k, v in layout.items() if not k.startswith("_")}
    for m in reversed(list(EXT.finditer(text))):
        if m[2] in new_paths:
            text = text[:m.start()] + ext_line(m[1], new_paths[m[2]], m[3]) + text[m.end():]
    if path.endswith(".tscn"):
        sheet_ids = [m[3] for m in EXT.finditer(text) if m[2] in new_paths.values()]
        text = {"hit_flash": hit_flash, "lit": lit}[mode](text, sheet_ids, layout["_palette"]["path"])
        text = drop_unused(text, "res://assets/shaders/enemy/hit_flash.gdshader")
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
    data = json.load(open(layout_path, encoding="utf8"))
    res_dir = "res://" + os.path.relpath(os.path.dirname(layout_path), ROOT).replace(os.sep, "/") + "/"
    changed = [f for f in a.files if repoint(f, data, res_dir, a.shader)]
    print("%s: đổi %d / %d file" % (res_dir, len(changed), len(a.files)), *("  " + c for c in changed), sep="\n")
