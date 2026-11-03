#!/usr/bin/env python3
"""Tách ArrayMesh của một số cây trong assets/meshes/object_library.tscn ra file .tres riêng
(assets/meshes/trees/<Tên>.tres) để Wood.tscn dùng với MultiMeshInstance3D (cây to, phóng scale,
đổi màu lá theo từng instance). Chỉ đọc object_library.tscn, không sửa nó.

    python tools/wood_map/extract_tree_meshes.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/meshes/object_library.tscn"
OUT = ROOT / "assets/meshes/trees"
TREES = ["CommonTree_1", "CommonTree_2", "CommonTree_4", "Pine_1", "Pine_3", "Pine_4",
         "DeadTree_1", "DeadTree_2", "DeadTree_3", "TwistedTree_1", "TwistedTree_3"]


def main():
    s = SRC.read_text(encoding="utf-8")
    starts = [m.start() for m in re.finditer(r"^\[", s, re.M)] + [len(s)]

    def block_at(i):
        j = min(x for x in starts if x > i)
        return s[i:j].rstrip() + "\n"

    ext = {}
    for m in re.finditer(r'^\[ext_resource [^\n]*id="([^"]+)"\]', s, re.M):
        ext[m.group(1)] = m.group(0)
    sub = {}
    for m in re.finditer(r'^\[sub_resource type="[^"]+" id="([^"]+)"\]', s, re.M):
        sub[m.group(1)] = block_at(m.start())

    OUT.mkdir(parents=True, exist_ok=True)
    for name in TREES:
        nm = re.search(r'^\[node name="%s" type="MeshInstance3D"[^\n]*\]\n(?:[^\[\n].*\n)*' % name, s, re.M)
        mesh_id = re.search(r'mesh = SubResource\("([^"]+)"\)', nm.group(0)).group(1)
        mesh_block = sub[mesh_id]
        need_sub, need_ext, order = [], [], []

        def visit(block):
            for sid in re.findall(r'SubResource\("([^"]+)"\)', block):
                if sid not in need_sub:
                    visit(sub[sid])
                    need_sub.append(sid)
            for eid in re.findall(r'ExtResource\("([^"]+)"\)', block):
                if eid not in need_ext:
                    need_ext.append(eid)

        visit(mesh_block)
        body = mesh_block.split("\n", 1)[1]
        text = '[gd_resource type="ArrayMesh" format=4]\n\n'
        text += "".join(ext[e] + "\n" for e in need_ext) + "\n"
        text += "".join(sub[sid] + "\n" for sid in need_sub)
        text += "[resource]\n" + body
        (OUT / ("%s.tres" % name)).write_text(text, encoding="utf-8")
        print("%-14s %6d KB  sub=%d ext=%d" % (name, len(text) // 1024, len(need_sub), len(need_ext)))


if __name__ == "__main__":
    main()
