#!/usr/bin/env python3
"""Nền đá phiến của Thôn Khởi Nguyên, Xóm Giao Thương, lối đi Mộc Thành và đường nối hai làng (wood.tscn).

    python tools/wood_map/village_ground.py textures    # vẽ lại ảnh đá và sỏi (cần numpy, pillow)
    python tools/wood_map/village_ground.py paint       # sơn ô trong wood.tscn, vẽ bản đồ ô và mặt nạ đường
    python tools/wood_map/village_ground.py paint --check   # chỉ báo còn gì chưa khớp, không ghi

Ảnh ra nằm ở assets/meshes/village_ground. Tile (mã 11, 12, 13 của village_floor_library) do
tools/wood_map/village_ground_items.gd tạo; shader là assets/shaders/world/village_ground.gdshader.
Thêm hay bớt ô nền làng trong Editor (lưới village_ground, mã 11) thì chạy lại "paint" để mép nền khớp.
Đổi tuyến đường: sửa ROUTE rồi chạy lại "paint". Chạy lại nhiều lần vẫn ra cùng kết quả.
"""
import argparse
import os
import struct
import sys

import numpy as np
from PIL import Image

import split_moc_linh_forest as sp

OUT = os.path.join(sp.ROOT, "assets", "meshes", "village_ground")
N, PXM = 512, 64.0                    # mảng hoa văn 512 px = 8 m
OFFSET_SCALE = 115.0                  # khớp OFFSET_SCALE trong shader

# ---- ô lưới (mỗi ô 2 m, số nguyên là chỉ số ô)
FLOOR, ROAD, CASTLE = 11, 12, 13      # mã trong village_floor_library: nền làng, đường, lối đi Mộc Thành
FLOOR_ROT = 16
OLD_FLOORS = range(0, 7)              # floor_tile_small và các biến thể
OLD_ROADS = {53, 36, 37, 38, 39, 40}  # drought_floor_path_* trong drought_world_v2
OLD_CASTLE = range(99, 146)           # San_CoGach_* trong HeMoc_DiaHinh_v2
SAND = {32, 33, 34, 35}               # drought_floor_ground_*
ROAD_AREAS = [(200, 262, 160, 190), (266, 366, 130, 176)]    # x0, x1, z0, z1 (m): đường cũ giữa hai làng
BRIDGE = {(x, z) for x in range(128, 137) for z in range(86, 89)}    # ô nằm dưới cầu đá
CELL_MAP = (72, 36, 128, 72)          # ô đầu x, z, số ô ngang, dọc; khớp CELL_ORIGIN trong shader

# ---- đường nối hai làng
AREA = (200, 128, 168, 64)            # mặt nạ phủ x, z, rộng, dài (m); khớp ROUTE trong shader
RES = 4                               # điểm ảnh mặt nạ mỗi mét
ROUTE = [(200, 181.2), (207, 181), (214, 180.9), (221, 180.6), (228, 178.6), (235, 175.9), (243, 174.6), (250, 175.2),
         (256, 175), (265, 175), (274, 175), (280, 174.6), (287, 171.6), (294, 169.9), (301, 168.6), (308, 165.6),
         (316, 163.4), (324, 163.6), (332, 164.2), (339, 162.6), (345, 158.6), (348.8, 152.6), (350.3, 146), (350, 140),
         (350, 134), (350, 128)]
HALF_WIDTH = 2.45
WEST_GATE_X, SOUTH_GATE_Z = 208, 138  # mép nền Xóm Giao Thương và Thôn Khởi Nguyên ở chỗ đường nối vào
BRIDGE_X = (256, 274)
MIN_PAVING = 0.10                     # quãng giữa đường còn lác đác đá


# ------------------------------------------------------------------ ảnh đá và sỏi

def colors(*names):
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in names], np.float32)


SOIL = colors("#7b6856", "#877462", "#94806d", "#ada08e", "#bdb09d")
STONE = [colors("#57534f", "#716d69", "#8a8681", "#a09c96", "#b5b1aa", "#c9c6be"),
         colors("#5c5247", "#776b5e", "#908375", "#a69989", "#bbae9d", "#cec2b1"),
         colors("#52535a", "#6b6d73", "#84868b", "#9b9da0", "#b0b2b3", "#c5c7c6")]
_mid = np.mean([d[2:5].mean(0) for d in STONE], 0)
STONE = [_mid + (d - _mid) * 0.74 for d in STONE]      # bớt tương phản để nhân vật nổi hơn nền


def noise(rng, cells, octaves=3):
    """Nhiễu lặp được trên N điểm ảnh, 0..1."""
    total, amp, weight = np.zeros((N, N), np.float32), 1.0, 0.0
    for o in range(octaves):
        c = cells * 2 ** o
        g = rng.random((c, c)).astype(np.float32)
        t = np.arange(N) / N * c
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        j = (i + 1) % c
        fx, fy = f[None, :], f[:, None]
        total += amp * ((g[i][:, i] * (1 - fx) + g[i][:, j] * fx) * (1 - fy) + (g[j][:, i] * (1 - fx) + g[j][:, j] * fx) * fy)
        weight += amp
        amp *= 0.5
    total /= weight
    return (total - total.min()) / (total.max() - total.min())


def wrap(d):
    return (d + N / 2) % N - N / 2


def voronoi(rng, n, gap, wobble, size_var, relax, round_px):
    """Nhãn viên đá xếp tự nhiên, 0 = mạch. gap: bề rộng mạch (px), round_px: độ bo góc (px)."""
    p = rng.random((n, 2)) * N
    weight = (rng.random(n) - 0.5) * size_var
    q = 4
    y, x = np.mgrid[0:N:q, 0:N:q].astype(np.float32)
    y += q / 2
    x += q / 2
    for _ in range(relax):
        dx, dy = wrap(x[..., None] - p[:, 0]), wrap(y[..., None] - p[:, 1])
        k = np.argmin(dx * dx + dy * dy - weight, -1)
        for i in range(n):
            m = k == i
            if m.any():
                p[i, 0] = (p[i, 0] + 0.8 * dx[..., i][m].mean()) % N
                p[i, 1] = (p[i, 1] + 0.8 * dy[..., i][m].mean()) % N
    lab = np.zeros((N, N), int)
    wx, wy = (noise(rng, 24, 2) - 0.5) * 2 * wobble, (noise(rng, 24, 2) - 0.5) * 2 * wobble
    for r in range(0, N, 32):
        y, x = np.mgrid[r:r + 32, 0:N].astype(np.float32)
        x, y = x + 0.5 + wx[r:r + 32], y + 0.5 + wy[r:r + 32]
        dx, dy = wrap(x[..., None] - p[:, 0]), wrap(y[..., None] - p[:, 1])
        power = dx * dx + dy * dy - weight
        idx = np.argpartition(power, 9, -1)[..., :9]
        val = np.take_along_axis(power, idx, -1)
        order = np.argsort(val, -1)
        idx, val = np.take_along_axis(idx, order, -1), np.take_along_axis(val, order, -1)
        ddx, ddy = np.take_along_axis(dx, idx, -1), np.take_along_axis(dy, idx, -1)
        length = np.hypot(ddx[..., 1:] - ddx[..., :1], ddy[..., 1:] - ddy[..., :1]) + 1e-3
        e = (val[..., 1:] - val[..., :1]) / (2 * length)              # khoảng cách tới từng đường chia
        e = -round_px * np.log(np.exp(-e / round_px).sum(-1))         # min mềm nên góc bo tròn
        lab[r:r + 32] = np.where(e > gap / 2, idx[..., 0] + 1, 0)
    return lab


def inner_distance(lab, limit=10):
    """Khoảng cách (px) từ trong viên ra mép."""
    ins, d = lab > 0, np.zeros((N, N), int)
    for k in range(1, limit + 1):
        d[ins] = k
        n = ins.copy()
        for a, b in [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if k % 2 else []):
            n &= np.roll(np.roll(ins, a, 0), b, 1) & (np.roll(np.roll(lab, a, 0), b, 1) == lab)
        ins = n
    return d


def soil(rng, pebbles):
    n = noise(rng, 6, 4)
    c = np.full((N, N), 1)
    c[n > 0.60] = 2
    c[n < 0.36] = 0
    img = SOIL[c]
    for _ in range(int(pebbles * 900)):
        x, y = rng.integers(0, N, 2)
        w, h = rng.integers(2, 5), rng.integers(2, 4)
        tone = int(rng.integers(0, 2))
        for v in range(h):
            for u in range(w):
                if u in (0, w - 1) and v in (0, h - 1) and w > 2 and h > 2:
                    continue
                img[(y + v) % N, (x + u) % N] = SOIL[3 + tone] if v < h - 1 else SOIL[0] * 0.85
    return img, n


def paint_stones(rng, lab, base, background, bevel, mottle, crack, tone, shadow, pick):
    """Tô từng viên: tông riêng, vát sáng trên-trái, tối dưới-phải, loang mảng to, vết nứt."""
    n, d = lab.max() + 1, inner_distance(lab)
    family, shift = rng.choice(len(STONE), n, p=pick), rng.choice([-1, 0, 1], n, p=tone)
    level = np.full((N, N), base) + shift[lab]
    m = noise(rng, 14, 3)
    level = level + (m > 1 - mottle * 0.42) * 1 - (m < mottle * 0.42) * 1
    edge = {k: np.zeros((N, N), bool) for k in "udlr"}
    for k in range(1, bevel + 1):
        for side, dy, dx in (("u", k, 0), ("d", -k, 0), ("l", 0, k), ("r", 0, -k)):
            edge[side] |= np.roll(np.roll(lab, dy, 0), dx, 1) != lab
    light, dark = edge["u"] | edge["l"], edge["d"] | edge["r"]
    level = np.where(light & ~dark, level + 1, level)
    level = np.where(dark & ~light, level - 1, level)
    level = np.where((d == 1) & dark, level - 1, level)
    for _ in range(int(crack * n)):
        i = int(rng.integers(1, n))
        ys, xs = np.nonzero((lab == i) & (d > 2))
        if len(ys) < 60:
            continue
        t = rng.integers(len(ys))
        y, x, a = int(ys[t]), int(xs[t]), rng.random() * 6.28
        for _ in range(int(rng.integers(7, 18))):
            if lab[y % N, x % N] != i:
                break
            level[y % N, x % N] -= 2
            if lab[(y + 1) % N, x % N] == i:
                level[(y + 1) % N, x % N] += 1
            a += rng.normal() * 0.5
            y += int(round(np.sin(a)))
            x += int(round(np.cos(a)))
    level = np.clip(level, 0, STONE[0].shape[0] - 1).astype(int)
    col = np.stack(STONE)[family[lab], level]
    out = background.copy()
    fallen = np.zeros((N, N), bool)                    # bóng viên đá đổ xuống mạch
    for k in range(1, shadow + 1):
        fallen |= np.roll(np.roll(lab, k, 0), k // 2, 1) > 0
    fallen &= lab == 0
    out[fallen] = out[fallen] * 0.62
    out[lab > 0] = col[lab > 0]
    return out


def grass(rng, lab, img, amount):
    """Vài búi cỏ khô mọc trong mạch."""
    ys, xs = np.nonzero(lab == 0)
    g = colors("#6b6428", "#8d8438", "#aaa04c")
    for t in rng.choice(len(ys), amount, replace=False):
        for u, h, c in ((-2, 2, 0), (-1, 4, 1), (0, 5, 2), (1, 3, 1), (2, 2, 0)):
            for v in range(h):
                img[(ys[t] - v) % N, (xs[t] + u) % N] = g[c]
    return img


def stone_data(rng, lab, nz, jitter):
    """Mỗi điểm ảnh: lệch tới tâm viên (tâm nằm đúng điểm ảnh), bán kính + ngẫu nhiên, nhiễu loang."""
    n = lab.max() + 1
    y, x = np.mgrid[0:N, 0:N]
    ang, f = 2 * np.pi / N, lab.ravel()
    count = np.maximum(np.bincount(f, minlength=n), 1)

    def mean(v):
        a = np.arctan2(np.bincount(f, np.sin(v.ravel() * ang), n) / count, np.bincount(f, np.cos(v.ravel() * ang), n) / count)
        return np.round((a / ang) % N) % N

    cx, cy = mean(x), mean(y)
    radius = np.zeros(n)
    np.maximum.at(radius, f, np.hypot(wrap(cx[lab] - x), wrap(cy[lab] - y)).ravel())
    radius[0] = 0
    if radius.max() / PXM * OFFSET_SCALE > 127:
        sys.exit("Có viên đá to quá, lệch tới tâm không ghi vừa 8 bit.")
    radius = radius / PXM + rng.random(n) ** 1.5 * jitter
    near = lab.copy()                                  # mạch lấy theo viên cạnh nó
    for _ in range(4):
        for ax, st in ((0, 1), (1, 1), (0, -1), (1, -1)):
            near = np.where(near == 0, np.roll(near, st, ax), near)
    dx, dy = wrap(cx[near] - x), wrap(cy[near] - y)
    dx[near == 0] = 0
    dy[near == 0] = 0
    out = np.zeros((N, N, 4), np.uint8)
    for i, v in enumerate((dx, dy)):
        out[..., i] = np.clip(np.round(v / PXM * OFFSET_SCALE + 128), 0, 255)
    out[..., 2] = np.clip(radius[near] * 255, 0, 255)
    out[..., 3] = nz * 255
    return out


def with_alpha(img, mask):
    return np.dstack([np.clip(img, 0, 255).astype(np.uint8), (mask * 255).astype(np.uint8)])


def save(name, data):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(data).save(os.path.join(OUT, name), optimize=True)
    print("  %s %d × %d" % (name, data.shape[1], data.shape[0]))


def make_textures():
    rng = np.random.default_rng(11)
    ground, nz = soil(rng, 0.3)
    lab = voronoi(rng, 112, 5, 2.0, 1300, 4, 2.2)
    img = paint_stones(rng, lab, 2.8, ground, 2, 0.5, 0.35, (.18, .64, .18), 2, [.5, .25, .25])
    img = grass(rng, lab, img, 26)
    save("stone_color.png", with_alpha(img, lab > 0))
    save("stone_data.png", stone_data(rng, lab, nz, 0.45))

    rng = np.random.default_rng(41)
    lab = voronoi(rng, 1500, 3, 1.0, 60, 1, 1.6)
    n = lab.max() + 1
    keep = rng.random(n) < 0.42
    keep[0] = False
    lab = np.where(keep[lab], lab, 0)
    lab = np.where(inner_distance(lab) > rng.integers(0, 3, n)[lab], lab, 0)
    img = paint_stones(rng, lab, 2.6, np.full((N, N, 3), 128, np.float32), 1, 0.2, 0.0, (.25, .5, .25), 0, [.4, .4, .2])
    ids = (rng.random(n) * 254 + 1).astype(np.uint8)
    ids[0] = 0
    near = lab.copy()
    for ax, st in ((0, 1), (1, 1), (0, -1), (1, -1)):
        near = np.where(near == 0, np.roll(near, st, ax), near)
        img = np.where((lab == 0)[..., None] & (np.roll(lab, st, ax) > 0)[..., None], np.roll(img, st, ax), img)
    save("pebble_color.png", np.clip(img, 0, 255).astype(np.uint8))
    save("pebble_id.png", ids[near])


# ------------------------------------------------------------------ tuyến đường

def spline(points, steps=24):
    p = np.array(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for t in np.arange(steps) / steps:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def wander(s, step, seed):
    g = np.random.default_rng(seed).random(400) * 2 - 1
    u = s / step
    i = u.astype(int)
    f = u - i
    f = f * f * (3 - 2 * f)
    return g[i] * (1 - f) + g[i + 1] * f


def route_map(blocked):
    """Độ sâu vào lòng đường (m) của từng điểm mặt nạ và ảnh mặt nạ. blocked: ô đường không được lấn vào."""
    c = spline(ROUTE)
    d = np.gradient(c, axis=0)
    d /= np.hypot(*d.T)[:, None]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    x, z = c.T
    east = x > 340
    gate = np.minimum(np.where(x < WEST_GATE_X, 0, x - WEST_GATE_X), np.where(east, np.maximum(z - SOUTH_GATE_Z, 0), 99))
    bridge = np.where((x > BRIDGE_X[0]) & (x < BRIDGE_X[1]), 0, np.minimum(abs(x - BRIDGE_X[0]), abs(x - BRIDGE_X[1])))
    half = HALF_WIDTH + wander(s, 5.5, 3) * .30 + wander(s, 2.3, 4) * .14
    half += 1.5 * (1 - smooth(gate, 1, 9)) + .45 * (1 - smooth(bridge, 0, 4))       # loe ra ở cổng làng và đầu cầu
    paving = np.maximum(1 - (1 - MIN_PAVING) * smooth(gate, 5, 21), .95 - (.95 - MIN_PAVING) * smooth(bridge, .5, 9))

    x0, z0, w, h = AREA
    y, x = np.mgrid[0:h * RES, 0:w * RES]
    q = np.stack([(x.ravel() + .5) / RES + x0, (y.ravel() + .5) / RES + z0], 1)
    near, side = np.empty(len(q), int), np.empty(len(q))
    for i in range(0, len(q), 20000):
        r = q[i:i + 20000, None] - c[None]
        k = (r ** 2).sum(-1).argmin(1)
        v = r[np.arange(len(k)), k]
        near[i:i + 20000] = k
        side[i:i + 20000] = np.sign(v[:, 0] * d[k, 1] - v[:, 1] * d[k, 0]) * np.hypot(*v.T)
    depth = half[near] - abs(side)
    for cx, cz in blocked:
        away = np.hypot(np.maximum(0, abs(q[:, 0] - 2 * cx - 1) - 1), np.maximum(0, abs(q[:, 1] - 2 * cz - 1) - 1))
        depth = np.minimum(depth, away - .35)

    def channel(v):
        return np.clip(np.round(v * 255), 0, 255).astype(np.uint8).reshape(h * RES, w * RES)

    return depth.reshape(h * RES, w * RES), np.dstack([channel(depth / 4 + .5), channel(paving[near]), channel(side / 8 + .5)])


# ------------------------------------------------------------------ sơn ô

def pack(x, y, z, item, rot):
    a, b = struct.unpack("<ii", struct.pack("<hhhh", x, y, z, 0))
    return str(a), str(b), str(item | rot << 16)


def order(cell):
    return cell[0][2], cell[0][0], cell[0][1]


def read_grids(blocks):
    out = {}
    for b in blocks:
        if b.kind == "node" and 'type="GridMap"' in b.text.split("\n", 1)[0]:
            out[b.name] = {tuple(sp.cell_pos(c)): (int(c[2]) & 0xFFFF, int(c[2]) >> 16) for c in sp.cells_of(b.text)}
    return out


def in_road_area(x, z):
    return any(x0 <= 2 * x <= x1 and z0 <= 2 * z <= z1 for x0, x1, z0, z1 in ROAD_AREAS)


def road_cells(world, floor, paved):
    """Ô có đường chạy qua, và ảnh mặt nạ."""
    def flat(x, z):
        return (x, z) in paved or (x, z) in BRIDGE or floor.get((x, 0, z), (0, 0))[0] == ROAD \
            or world.get((x, 0, z), (-1, 0))[0] in SAND | OLD_ROADS

    x0, z0, w, h = AREA[0] // 2, AREA[1] // 2, AREA[2] // 2, AREA[3] // 2
    cells = [(x, z) for z in range(z0, z0 + h) for x in range(x0, x0 + w)]
    depth, image = route_map([c for c in cells if not flat(*c)])
    n = 2 * RES
    deepest = {(x, z): depth[(z - z0) * n:(z - z0 + 1) * n, (x - x0) * n:(x - x0 + 1) * n].max() for x, z in cells}
    middle = {(x, z): depth[(z - z0) * n + RES, (x - x0) * n + RES] for x, z in cells}
    road = {c for c in cells if c not in paved and flat(*c) and deepest[c] > -.95}
    return {c for c in road if c not in BRIDGE or world.get((c[0], 0, c[1]), (-1, 0))[0] in SAND | OLD_ROADS or (c[0], 0, c[1]) in floor}, middle, image


def roadside(world, foliage, paved, middle):
    """Cỏ khô và đá cuội (foliage_library, không va chạm) bám hai lề, chừa cổng làng và đầu cầu."""
    rng = np.random.default_rng(17)
    taken = {(x, z) for x, y, z in foliage if y == 0}
    out = {}
    for (x, z), depth in middle.items():
        near_gate = np.hypot(2 * x + 1 - 350, 2 * z + 1 - 138) < 7 or 2 * x < 216 or 254 <= 2 * x <= 276
        flat = world.get((x, 0, z), (-1, 0))[0] in SAND | OLD_ROADS
        if not flat or (x, z) in paved or (x, z) in taken or near_gate or not -1.15 < depth < -.05 or rng.random() > .40:
            continue
        item = int(rng.choice([11, 11, 12, 9])) if rng.random() < .55 else int(rng.integers(15, 26))
        out[x, 0, z] = item, int(rng.choice([0, 10, 16, 22]))
    return out


def paint(check):
    raw = sp.read(sp.MAIN)
    blocks = sp.parse(raw.replace("\r\n", "\n"))
    grids = read_grids(blocks)
    world, castle, floor, foliage = (grids[n] for n in ("World", "World_exp", "village_ground", "Foliage"))
    before = {n: dict(g) for n, g in grids.items()}

    paved = {(x, z) for (x, y, z), (item, _) in floor.items() if y == 0 and (item in OLD_FLOORS or item == FLOOR)}
    road, middle, route = road_cells(world, floor, paved)
    first_time = not any(item == ROAD for item, _ in floor.values())
    if first_time:                                     # chạy lại thì giữ cỏ đá đã có, kể cả chỗ sửa tay
        foliage.update(roadside(world, foliage, paved, middle))
    for x, z in paved:
        floor[x, 0, z] = FLOOR, FLOOR_ROT
    for (x, y, z), (item, _) in list(floor.items()):    # đường dời đi thì trả lại cát
        if item == ROAD and (x, z) not in road:
            del floor[x, y, z]
            world[x, y, z] = 32, 0
    for (x, y, z), (item, _) in list(world.items()):
        if y == 0 and (x, z) in road:
            del world[x, y, z]
        elif y == 0 and item in OLD_ROADS and in_road_area(x, z):
            world[x, y, z] = 32, 0
    for x, z in road:
        floor[x, 0, z] = ROAD, 0
    for (x, y, z), (item, _) in list(castle.items()):
        if item in OLD_CASTLE:
            del castle[x, y, z]
            floor[x, y, z] = CASTLE, 0
    paved |= {(x, z) for (x, y, z), (item, _) in floor.items() if item == CASTLE}

    cx, cz, w, h = CELL_MAP
    cells = np.zeros((h, w), np.uint8)
    for x, z in paved:
        if not (1 <= x - cx < w - 1 and 1 <= z - cz < h - 1):
            sys.exit("Ô nền (%d, %d) nằm ngoài bản đồ ô, cần nới CELL_MAP." % (x, z))
        cells[z - cz, x - cx] = 255

    changed = {n: sum(before[n].get(k) != grids[n].get(k) for k in before[n].keys() | grids[n].keys()) for n in grids}
    stale = [n for n, img in (("route_map.png", route), ("cell_map.png", cells)) if not same_image(n, img)]
    print("  ô đổi:", {n: c for n, c in changed.items() if c} or "không", "| ảnh đổi:", stale or "không")
    print("  nền %d ô, đường %d ô, lối đi Mộc Thành %d ô" % tuple(sum(i == k for i, _ in floor.values()) for k in (FLOOR, ROAD, CASTLE)))
    if check:
        return 1 if stale or any(changed.values()) else 0
    save("route_map.png", route)
    save("cell_map.png", cells)
    out = []
    for b in blocks:
        if b.kind == "node" and changed.get(b.name) and 'type="GridMap"' in b.text.split("\n", 1)[0]:
            b = sp.Block(sp.with_cells(b.text, [pack(*k, *v) for k, v in sorted(grids[b.name].items(), key=order)]))
        out.append(b)
    if any(changed.values()):
        sp.write(sp.MAIN, "".join(b.text for b in out), "\r\n" in raw)
    return 0


def same_image(name, data):
    path = os.path.join(OUT, name)
    return os.path.exists(path) and np.array_equal(np.array(Image.open(path)), data)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("what", choices=["textures", "paint"])
    p.add_argument("--check", action="store_true", help="chỉ kiểm tra, không ghi (dùng với paint)")
    args = p.parse_args()
    if args.what == "textures":
        make_textures()
        return 0
    return paint(args.check)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    sys.exit(main())
