#!/usr/bin/env python3
"""Tách vùng đất xanh (Rừng Mộc Linh) khỏi levels/level1/wood.tscn thành levels/level1/moc_linh_forest.tscn.

    python tools/wood_map/split_moc_linh_forest.py            # tách; từ chối nếu scene rừng đã có
    python tools/wood_map/split_moc_linh_forest.py --force    # tách lại, GHI ĐÈ scene rừng (mất phần đã sửa thêm)
    python tools/wood_map/split_moc_linh_forest.py --verify   # so hai scene với bản trước khi tách

Hai scene giữ nguyên tọa độ thế giới. Ranh giới đọc từ MocLinhRegion.POLYGON. Quanh ranh giới mỗi scene giữ thêm
một dải đất của bên kia để camera không thấy mép cắt.
"""
import argparse
import collections
import math
import os
import re
import struct
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MAIN = "levels/level1/wood.tscn"
FOREST = "levels/level1/moc_linh_forest.tscn"
REGION = "scripts/area/moc_linh_region.gd"
## Commit cuối cùng mà wood.tscn còn nguyên, dùng cho --verify.
BASE = "817f151d"

KEEP_IN_MAIN = 32.0      # dải đất xanh map chính giữ lại sau hàng rào
KEEP_IN_FOREST = 16.0    # dải đất khô scene rừng chép thêm...
KEEP_EAST = 32.0         # ...rộng hơn ở phía đông (khe suối, không có hàng rào che)
JUNK_Y = -10.0           # ô thấp hơn mức này là rác đặt nhầm

## Node chuyển hẳn sang scene rừng (cùng mọi node con).
MOVE = [
    "Landmarks/06_*", "Landmarks/07_ChanDoi_GiaoKeo", "Landmarks/08_BeDa_MocHuu",
    "Leaves/FallingLeaves", "Leaves/FallingLeaves3", "DiscoveryZone/DiscoveryZone6",
    "FishingSpots/FishingSpot_SuoiThieng",
    "AmbientWildlife/FishZone_SuoiThieng", "AmbientWildlife/FrogZone_SuoiThieng",
    "AmbientWildlife/Fireflies_SuoiThieng", "AmbientWildlife/Fireflies_KhuRung2",
    "AmbientSounds/Frogs_SuoiThieng", "MQ_MOC_06A", "MQ_MOC_06C", "MQ_MOC_07", "MQ_MOC_08",
]
## Node có ở cả hai scene.
COPY = ["GameCamera", "Player", "Sun", "WorldEnvironment", "CloudShadowOverlay", "Sea", "HUD", "AreaAudio",
        "Waterfall", "ForestFence"]

## Tường vô hình dọc đường cắt. Mặt đất cao nhất ở đó là 24,9 m, nhảy đôi cao 7,7 m.
WALL_BOTTOM, WALL_TOP, WALL_THICKNESS = -8.0, 38.0, 1.0
## Khe hở duy nhất của hàng rào: đoạn (162,5; 94) → (153,7; 96). Tường ở khe lùi vào sau cổng.
GAP = ((162.5, 94.0), (153.7, 96.0))

## Cổng của từng scene. Mặt đất quanh khe là y = 1.
GATES = {
    "main": {
        "name": "MocLinhGate", "gate": (158.1, 2, 94), "walk": (0, -1, -3.5), "gap_wall_z": 89.0,
        "target": "res://" + FOREST, "target_spawn": "FromWood",
        "spawns": {"FromMocLinhForest": ((158.1, 1, 100), (0, 0, 3))},
        "quests": [("mq_moc_06a", False), ("mq_moc_06b", False), ("mq_moc_06c", False), ("mq_moc_07", False),
                   ("mq_moc_08", False)],
    },
    "forest": {
        "name": "WoodGate", "gate": (158.1, 2, 97), "walk": (0, -1, 3), "gap_wall_z": 101.0,
        "target": "res://" + MAIN, "target_spawn": "FromMocLinhForest",
        "spawns": {"FromWood": ((158.1, 1, 91), (7.9, 0, -1)), "Default": ((158.1, 1, 91), (7.9, 0, -1))},
        "quests": [("mq_moc_09", False), ("mq_moc_08", True)],
    },
}
## Scene rừng mở thẳng trong editor (F6) thì người chơi và camera đứng ở điểm xuất hiện mặc định.
FOREST_START = {
    "Player": (158.1, 1, 91), "CloudShadowOverlay": (158.1, 1.06, 91),
    "GameCamera/Camera3D": (158.1, 22.21, 127.74), "GameCamera/PlayerPCamera": (158.1, 22.21, 127.74),
}

HEADER = re.compile(r"^\[(?:gd_scene|ext_resource|sub_resource|node|connection|editable)\b", re.M)
CELLS = re.compile(r'("cells": PackedInt32Array\()([^)]*)(\))')
USES = re.compile(r'(Ext|Sub)Resource\("([^"]+)"\)')


def read(path):
    return open(os.path.join(ROOT, path), encoding="utf8", newline="").read()


# ---------------------------------------------------------------- đọc .tscn

class Block:
    def __init__(self, text):
        self.text = text
        self.kind = re.match(r"\[(\w+)", text)[1]
        head = text.split("\n", 1)[0]
        self.id = self._attr(head, "id")
        self.name = self._attr(head, "name")
        self.parent = self._attr(head, "parent")
        self.instance = re.search(r' instance=ExtResource\("([^"]+)"\)', head)
        self.editable = self._attr(head, "path") if self.kind == "editable" else None
        self.path = None
        if self.kind == "node":
            self.path = "." if self.parent is None else self.name if self.parent == "." else self.parent + "/" + self.name

    @staticmethod
    def _attr(head, key):
        m = re.search(r' %s="([^"]*)"' % key, head)
        return m[1] if m else None


def parse(text):
    at = [m.start() for m in HEADER.finditer(text)] + [len(text)]
    return [Block(text[a:b]) for a, b in zip(at, at[1:])]


def matches(path, patterns):
    """path là một node trong patterns hoặc con của nó. "X/06_*" khớp mọi node bắt đầu bằng "X/06_"."""
    for p in patterns:
        if p.endswith("*"):
            if path.startswith(p[:-1]):
                return True
        elif path == p or path.startswith(p + "/"):
            return True
    return False


# ---------------------------------------------------------------- ô lưới

def polygon():
    body = re.search(r"POLYGON: PackedVector2Array = \[(.*?)\]", read(REGION), re.S)[1]
    return [(float(x), float(z)) for x, z in re.findall(r"Vector2\(([-\d.]+), ([-\d.]+)\)", body)]


def inside(poly, x, z):
    hit = False
    for (ax, az), (bx, bz) in zip(poly, poly[-1:] + poly[:-1]):
        if (az > z) != (bz > z) and x < (bx - ax) * (z - az) / (bz - az) + ax:
            hit = not hit
    return hit


def cut_distance(poly, x, z):
    """Khoảng cách tới đường cắt: từ điểm thứ 2 tới điểm áp chót; ba cạnh còn lại nằm ngoài rìa map."""
    best = math.inf
    for (ax, az), (bx, bz) in zip(poly[1:-2], poly[2:-1]):
        dx, dz = bx - ax, bz - az
        k = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.hypot(x - ax - k * dx, z - az - k * dz))
    return best


def cell_pos(cell):
    key = (int(cell[0]) & 0xFFFFFFFF) | ((int(cell[1]) & 0xFFFFFFFF) << 32)
    return [struct.unpack("<h", struct.pack("<H", (key >> s) & 0xFFFF))[0] for s in (0, 16, 32)]


def cells_of(text):
    """Danh sách ô (3 số nguyên dạng chữ mỗi ô) của một node GridMap."""
    raw = CELLS.search(text)[2].split(", ")
    return [tuple(raw[i:i + 3]) for i in range(0, len(raw), 3)] if raw != [""] else []


def is_junk(cell):
    return cell_pos(cell)[1] * 2 < JUNK_Y


def split_cells(cells, poly):
    main, forest = [], []
    for c in cells:
        if is_junk(c):
            continue
        x, _, z = cell_pos(c)
        wx, wz = 2 * x + 1, 2 * z + 1
        green, dist = inside(poly, wx, wz), cut_distance(poly, wx, wz)
        if not green or dist <= KEEP_IN_MAIN:
            main.append(c)
        if green or dist <= (KEEP_EAST if wx > 298 and wz < 84 else KEEP_IN_FOREST):
            forest.append(c)
    return main, forest


def with_cells(text, cells):
    return CELLS.sub(lambda m: m[1] + ", ".join(", ".join(c) for c in cells) + m[3], text, count=1)


# ---------------------------------------------------------------- cổng, tường, dấu nhiệm vụ

def num(v):
    return ("%.6f" % v).rstrip("0").rstrip(".").replace("-0", "0") if abs(v) < 1e-9 else ("%.6f" % v).rstrip("0").rstrip(".")


def at(pos, axis=(1.0, 0.0)):
    """Transform3D tại pos, trục X quay theo hướng axis (x, z)."""
    x, z = axis
    return "Transform3D(%s)" % ", ".join(num(v) for v in (x, 0, -z, 0, 1, 0, z, 0, x) + tuple(pos))


def wall_segments(poly, gap_wall_z):
    """Các đoạn tường: mọi cạnh của đường cắt, riêng khe cổng đi vòng ra sau cổng thành hình chữ U."""
    out = []
    for a, b in zip(poly[1:-1], poly[2:]):
        if (a, b) == GAP:
            back_a, back_b = (a[0], gap_wall_z), (b[0], gap_wall_z)
            out += [(a, back_a), (back_a, back_b), (back_b, b)]
        else:
            out.append((a, b))
    return out


def script_ext(path, rid):
    uid = open(os.path.join(ROOT, path + ".uid"), encoding="utf8").read().strip()
    return Block('[ext_resource type="Script" uid="%s" path="res://%s" id="%s"]\n' % (uid, path, rid))


def gate_parts(which, poly):
    """(ext_resource, sub_resource, node) thêm vào một scene."""
    g = GATES[which]
    quest_id = "92_quest_target"
    ext = [script_ext("scripts/area/area_transition_zone.gd", "moc_linh_gate_script")]
    sub = ['[sub_resource type="BoxShape3D" id="BoxShape3D_moc_linh_gate"]\nsize = Vector3(9, 4, 2)\n\n']
    gate = g["name"]
    node = ['[node name="%s" type="Node3D" parent="."]\n' % gate,
            '[node name="Transition" type="Area3D" parent="%s" node_paths=PackedStringArray("walk_target")]\n' % gate
            + "transform = %s\ncollision_layer = 0\ncollision_mask = 2\nmonitorable = false\n" % at(g["gate"])
            + 'script = ExtResource("moc_linh_gate_script")\ntarget_scene_path = "%s"\ntarget_spawn_id = "%s"\n' % (g["target"], g["target_spawn"])
            + 'play_transition_cutscene = true\nwalk_target = NodePath("WalkTarget")\n',
            '[node name="CollisionShape3D" type="CollisionShape3D" parent="%s/Transition"]\nshape = SubResource("BoxShape3D_moc_linh_gate")\n' % gate,
            '[node name="WalkTarget" type="Marker3D" parent="%s/Transition"]\ntransform = %s\n' % (gate, at(g["walk"]))]
    for quest, turn_in in g["quests"]:
        node.append('[node name="Target_%s" type="Marker3D" parent="%s"]\ntransform = %s\nscript = ExtResource("%s")\nquest_id = &"%s"\n%s'
                    % (quest, gate, at(g["gate"]), quest_id, quest, "show_on_turn_in = true\n" if turn_in else ""))
    node.append('[node name="SpawnPoints" type="Node3D" parent="."]\n')
    for name, (pos, walk) in g["spawns"].items():
        node.append('[node name="%s" type="Marker3D" parent="SpawnPoints"]\ntransform = %s\n' % (name, at(pos)))
        node.append('[node name="WalkTarget" type="Marker3D" parent="SpawnPoints/%s"]\ntransform = %s\n' % (name, at(walk)))
    node.append('[node name="ForestBoundary" type="StaticBody3D" parent="."]\ncollision_mask = 0\n')
    for i, (a, b) in enumerate(wall_segments(poly, g["gap_wall_z"]), 1):
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        mid = ((a[0] + b[0]) / 2, (WALL_BOTTOM + WALL_TOP) / 2, (a[1] + b[1]) / 2)
        sub.append('[sub_resource type="BoxShape3D" id="BoxShape3D_boundary_%d"]\nsize = Vector3(%s, %s, %s)\n\n'
                   % (i, num(length + WALL_THICKNESS), num(WALL_TOP - WALL_BOTTOM), num(WALL_THICKNESS)))
        node.append('[node name="Wall%d" type="CollisionShape3D" parent="ForestBoundary"]\ntransform = %s\nshape = SubResource("BoxShape3D_boundary_%d")\n'
                    % (i, at(mid, ((b[0] - a[0]) / length, (b[1] - a[1]) / length)), i))
    return ext, [Block(t) for t in sub], [Block(t + "\n") for t in node]


def move_to(block, pos):
    return Block(re.sub(r"(?m)^(transform = Transform3D\((?:[^,]+, ){9})[^)]*\)", lambda m: m[1] + ", ".join(num(v) for v in pos) + ")", block.text, count=1))


# ---------------------------------------------------------------- tách

def assemble(blocks, nodes, head):
    """Ghép scene: chỉ giữ ext_resource / sub_resource mà các node dùng tới (kể cả gián tiếp)."""
    subs = {b.id: b for b in blocks if b.kind == "sub_resource"}
    ext, sub, todo = set(), set(), [n.text for n in nodes]
    while todo:
        for kind, rid in USES.findall(todo.pop()):
            if kind == "Ext":
                ext.add(rid)
            elif rid not in sub:
                sub.add(rid)
                todo.append(subs[rid].text)
    paths = {n.path for n in nodes}
    out = [head]
    exts = [b.text.rstrip("\n") for b in blocks if b.kind == "ext_resource" and b.id in ext]
    out.append("\n".join(exts) + "\n\n")
    out += [b.text for b in blocks if b.kind == "sub_resource" and b.id in sub]
    out += [n.text if n.text.endswith("\n\n") else n.text.rstrip("\n") + "\n\n" for n in nodes]
    out += [b.text.rstrip("\n") + "\n" for b in blocks if b.kind == "editable" and b.editable in paths]
    return "".join(out).rstrip("\n") + "\n"


def split(force):
    if os.path.exists(os.path.join(ROOT, FOREST)) and not force:
        sys.exit("%s đã có. Tách lại sẽ ghi đè phần đã dựng thêm; chắc chắn thì thêm --force." % FOREST)
    raw = read(MAIN)
    blocks = parse(raw.replace("\r\n", "\n"))
    poly = polygon()
    if any(b.kind == "connection" for b in blocks):
        sys.exit("wood.tscn có [connection]: công cụ chưa xử lý, hãy bổ sung.")
    if not any(b.kind == "node" and matches(b.path, MOVE) for b in blocks):
        sys.exit("wood.tscn đã tách rồi. Muốn tách lại: lấy bản gốc về bằng git trước.")
    main, forest = [], []
    containers = {p.rsplit("/", 1)[0] for p in MOVE if "/" in p} | {"GridMap"}
    for b in blocks:
        if b.kind != "node":
            continue
        if 'type="GridMap"' in b.text.split("\n", 1)[0]:
            here, there = split_cells(cells_of(b.text), poly)
            if here:
                main.append(Block(with_cells(b.text, here)))
            if there:
                forest.append(Block(with_cells(b.text, there)))
            print("  %-15s %6d → map chính %6d, rừng %6d" % (b.name, len(cells_of(b.text)), len(here), len(there)))
        elif b.path == ".":
            # Giữ nguyên tên node gốc ở cả hai scene: DiscoveryZone, HerbBush, ItemPickup… tính cờ lưu từ đường dẫn
            # node (/root/Stage/...), đổi tên thì save cũ mất dấu đã nhặt / đã khám phá.
            main.append(b)
            forest.append(b)
        elif matches(b.path, MOVE):
            forest.append(b)
        else:
            main.append(b)
            if matches(b.path, COPY) or b.path in containers:
                forest.append(b)
    forest = [move_to(b, FOREST_START[b.path]) if b.path in FOREST_START else b for b in forest]
    for which, path, nodes, head in (("forest", FOREST, forest, "[gd_scene format=3]\n\n"), ("main", MAIN, main, blocks[0].text)):
        ext, sub, extra = gate_parts(which, poly)
        write(path, assemble(blocks + ext + sub, nodes + extra, head), "\r\n" in raw)
    print("Đã tách: %d node ở map chính, %d node ở rừng" % (len(main), len(forest)))


def write(path, text, crlf):
    with open(os.path.join(ROOT, path), "w", encoding="utf8", newline="") as f:
        f.write(text.replace("\n", "\r\n") if crlf else text)


# ---------------------------------------------------------------- kiểm tra

_scene_nodes = {}
_uids = {}


def actual_path(res, uid):
    """Đường dẫn trong ext_resource có thể đã cũ (file bị dời); Godot khi đó tìm theo uid, ở đây cũng vậy."""
    if os.path.exists(os.path.join(ROOT, res[6:])):
        return res
    if not _uids:
        for top in ("scenes", "scripts", "levels", "ui", "assets", "resources"):
            for folder, _, files in os.walk(os.path.join(ROOT, top)):
                for f in files:
                    if f.endswith(".tscn"):
                        rel = os.path.relpath(os.path.join(folder, f), ROOT).replace(os.sep, "/")
                        with open(os.path.join(ROOT, rel), encoding="utf8") as fh:
                            m = re.search(r' uid="([^"]+)"', fh.readline())
                        if m:
                            _uids[m[1]] = "res://" + rel
    return _uids[uid]


def nodes_in(res):
    """Mọi đường dẫn node của một scene, kể cả node nằm trong scene con."""
    if res not in _scene_nodes:
        _scene_nodes[res] = expand(read(res[6:]).replace("\r\n", "\n")) if res.endswith(".tscn") else {"."}
    return _scene_nodes[res]


def expand(text):
    blocks = parse(text)
    exts = {b.id: b.text.split("\n", 1)[0] for b in blocks if b.kind == "ext_resource"}
    out = set()
    for b in blocks:
        if b.kind == "node":
            out.add(b.path)
            if b.instance:
                head = exts[b.instance[1]]
                for p in nodes_in(actual_path(Block._attr(head, "path"), Block._attr(head, "uid"))):
                    out.add(b.path if p == "." else p if b.path == "." else b.path + "/" + p)
    return out


def broken_paths(text):
    """(node, NodePath) trỏ tới node không có trong scene."""
    known = expand(text)
    names = {p.rsplit("/", 1)[-1] for p in known}
    bad = set()
    for b in parse(text):
        if b.kind != "node":
            continue
        for target in re.findall(r'NodePath\("([^"]*)"\)', b.text):
            t = target.split(":")[0]
            if not t or t.startswith("/root"):
                continue
            if t.startswith("%"):
                ok = t[1:].split("/")[0] in names
            else:
                parts = [] if b.path == "." else b.path.split("/")
                ok = True
                for step in t.split("/"):
                    if step == "..":
                        ok = ok and bool(parts)
                        parts = parts[:-1]
                    elif step != ".":
                        parts = parts + [step]
                ok = ok and ("/".join(parts) or ".") in known
            if not ok:
                bad.add((b.path, target))
    return bad


def verify():
    base = subprocess.run(["git", "show", "%s:%s" % (BASE, MAIN)], cwd=ROOT, capture_output=True, check=True).stdout
    texts = {"gốc": base.decode("utf8").replace("\r\n", "\n"), "map chính": read(MAIN).replace("\r\n", "\n"),
             "rừng": read(FOREST).replace("\r\n", "\n")}
    nodes = {k: {b.path: b for b in parse(t) if b.kind == "node"} for k, t in texts.items()}
    fails = []
    poly, total = polygon(), collections.Counter()
    for path, b in nodes["gốc"].items():
        if 'type="GridMap"' not in b.text.split("\n", 1)[0]:
            continue
        want_main, want_forest = split_cells(cells_of(b.text), poly)
        for name, want in (("map chính", want_main), ("rừng", want_forest)):
            have = cells_of(nodes[name][path].text) if path in nodes[name] else []
            total[name] += len(have)
            lost, extra = set(want) - set(have), set(have) - set(want)
            print("  %-10s %-15s %6d ô%s" % (name, b.name, len(have), ", thêm %d so với lúc tách" % len(extra) if extra else ""))
            if lost or len(have) != len(set(c[:2] for c in have)):
                fails.append("%s/%s: mất %d ô" % (name, path, len(lost)))
    print("  Tổng: map chính %d, rừng %d" % (total["map chính"], total["rừng"]))
    for path in nodes["gốc"]:
        where = [k for k in ("map chính", "rừng") if path in nodes[k]]
        want = ["rừng"] if matches(path, MOVE) else ["map chính"]
        if path != "." and not set(want) <= set(where):
            fails.append("thiếu node %s ở %s" % (path, want[0]))
        if matches(path, MOVE) and "map chính" in where:
            fails.append("node %s còn ở map chính" % path)
        if matches(path, COPY) and len(where) != 2:
            fails.append("node %s phải có ở cả hai scene" % path)
    old = broken_paths(texts["gốc"])
    for name in ("map chính", "rừng"):
        for node, target in sorted(broken_paths(texts[name]) - old):
            fails.append("%s: %s trỏ tới node không có: %s" % (name, node, target))
    print("  NodePath hỏng có từ trước: %d" % len(old), *sorted(old)[:5])
    for f in fails:
        print("FAIL", f)
    print("RESULT fails=%d" % len(fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    verify() if a.verify else split(a.force)
