#!/usr/bin/env python3
"""Dựng 3 AnimationLibrary v3 của Mộc Hươu từ bản v2: đổi sang sheet 8-bit, bỏ animation không dùng.

    python tools/sprite_palette/build_stag_v3_animations.py

Chạy sau convert.ps1 (cần spritesheets_v3/layout.json). Animation nào không có sheet trong layout thì bỏ.
Mỗi animation có thêm track Sprite3D:offset: mỗi sheet cắt viền khác nhau nên offset phải đổi cùng lúc với
texture, nếu không chân boss nhảy vị trí. Sheet đã xếp lại lưới (khóa "grid" trong layout.json) thì đổi luôn lưới và số khung.
"""
import json
import os
import re
import sys

import repoint_scenes as rs

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BASE = "res://assets/monsters/moc/wood_stag/"
## Offset để chân chạm đất khi khung chưa cắt (GĐ1, GĐ2: khung 384, chân y 354; GĐ3: khung 448, chân y 418).
FEET_OFFSET = {1: (0, 162), 2: (0, 162), 3: (0, 194)}
OFFSET_TRACK = """tracks/{i}/type = "value"
tracks/{i}/imported = false
tracks/{i}/enabled = true
tracks/{i}/path = NodePath("Sprite3D:offset")
tracks/{i}/interp = 0
tracks/{i}/loop_wrap = true
tracks/{i}/keys = {{
"times": PackedFloat32Array(0),
"transitions": PackedFloat32Array(1),
"update": 1,
"values": [Vector2({x}, {y})]
}}
"""


def disk(res):
    return os.path.join(ROOT, res[6:].replace("/", os.sep))


def build(phase, layout):
    text = open(disk(BASE + "animations/wood_stag_v2_phase%d_animations.tres" % phase), encoding="utf8").read()
    sheets = {m[2]: m[1] for m in re.finditer(r'\[ext_resource [^\n]*/wood_stag_v2_phase\d_(\w+)\.png" id="([^"]+)"\]', text)}
    blocks = re.findall(r'\[sub_resource type="Animation" id="([^"]+)"\]\n(.*?)(?=\n\[|\Z)', text, re.S)
    ids, body, names = {}, [], []
    for res_id, block in blocks:
        block = block.strip("\n") + "\n"
        base = sheets[re.search(r'ExtResource\("([^"]+)"\)', block)[1]]
        info = layout.get("wood_stag_v3_phase%d_%s.png" % (phase, base))
        if info is None:
            continue
        new_id = ids.setdefault(base, "%d_%s" % (len(ids) + 1, base))
        block = re.sub(r'ExtResource\("[^"]+"\)', 'ExtResource("%s")' % new_id, block)
        n = 1 + max(int(i) for i in re.findall(r"^tracks/(\d+)/type", block, re.M))
        dx, dy = info["offset_delta"]
        x, y = FEET_OFFSET[phase]
        body.append('[sub_resource type="Animation" id="%s"]\n%s%s' % (res_id, block, OFFSET_TRACK.format(i=n, x=x + dx, y=y + dy)))
        names.append((re.search(r'^resource_name = "([^"]+)"', block, re.M)[1], res_id))
    out = disk(BASE + "animations/wood_stag_v3_phase%d_animations.tres" % phase)
    # Giữ uid của file đang có: scene boss trỏ tới thư viện bằng uid.
    uid = re.search(r'^\[gd_resource [^\n]*( uid="[^"]+")', rs.read(out)) if os.path.exists(out) else None
    head = ['[gd_resource type="AnimationLibrary" format=3%s]\n' % (uid[1] if uid else "")]
    sheet_dir = BASE + "spritesheets_v3/"
    head.append("\n".join(rs.ext_line("Texture2D", "%swood_stag_v3_phase%d_%s.png" % (sheet_dir, phase, b), i)
                          for b, i in ids.items()) + "\n")
    tail = "[resource]\n_data = {\n" + ",\n".join('&"%s": SubResource("%s")' % n for n in names) + "\n}\n"
    text = rs.regrid_animations("\n".join(head + body + [tail]), rs.grids(layout, sheet_dir), sheet_dir)
    with open(out, "w", encoding="utf8", newline="\n") as f:
        f.write(text)
    print("GĐ%d: %d sheet, %d animation" % (phase, len(ids), len(names)))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    data = json.load(open(disk(BASE + "spritesheets_v3/layout.json"), encoding="utf8"))
    for p in (1, 2, 3):
        build(p, data)
