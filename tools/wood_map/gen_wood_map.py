#!/usr/bin/env python3
"""Sinh lại môi trường levels/level1/Wood.tscn theo Flow Mộc Thành.

Đầu vào (cùng khung 1400×710 px, lấy từ trang Flow):
    tools/wood_map/wood_map_ref.jpg      bản đồ minh hoạ → vùng rừng xanh / rừng đang héo / đồng khô / khe đá
    tools/wood_map/wood_map_height.jpg   sơ đồ phân tầng độ cao → z0..z3, sông, hào, hồ, lòng hồ cạn
    tools/map_objects.json               danh sách item của map_object_library.meshlib (cây, nhà, giếng, sạp)
    levels/level1/Wood.tscn              giữ Player, CameraRig, Sun, Environment

Chỉ dựng môi trường, không có quest / enemy / trigger.

    python tools/wood_map/gen_wood_map.py [--preview out.png]

Quy ước GridMap (ô 2 m, cell_center_y = false): tầng y = h → mặt đất cao 2h + 1.
Nước = ô trống (h = -1). Vách = wall top / medium / bottom, chồng tầng khi chênh > 1,
và luôn có một ô sàn ở tầng thấp bên dưới để nửa ô hở của vách không thành hố.
Cây, nhà, giếng, sạp: GridMap "GridMap/MapObjects" dùng assets/meshes/map_object_library.meshlib
(dựng bằng tools/build_map_object_library.gd trong editor — scale, màu lá héo, va chạm nằm trong item).
Đá: GridMap "Objects" (object_library). Dốc nối tầng / cầu: StaticBody3D hình hộp nghiêng.
"""
import argparse
import json
import math
import random
import re
import zlib
from collections import deque
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
REF_ZONE = HERE / "wood_map_ref.jpg"
REF_HEIGHT = HERE / "wood_map_height.jpg"
SCENE = ROOT / "levels/level1/Wood.tscn"
OBJECT_SPEC = ROOT / "tools/map_objects.json"
if not OBJECT_SPEC.exists():
    OBJECT_SPEC = HERE / "map_objects.json"

SEED = 2611
PX, OX, OY = 6.0, 60, 0          # 1 ô = 6 px (ảnh vẽ nhìn thẳng từ trên xuống nên không giãn trục dọc)
W, H = 207, 119

# ---- drought_world.meshlib ----
F_GROUND = [0, 1, 2, 3]
F_EDGE, F_IN, F_OUT = [4, 5, 6], 7, 8
F_WALL = {"bottom": (20, 21, 22), "medium": (23, 24, 25), "top": (29, 30, 31)}
D_GROUND = [32, 33, 34, 35]
D_EDGE, D_IN, D_OUT = [36, 37, 38], 39, 40
D_WALL = {"bottom": (41, 42, 43), "medium": (44, 45, 46), "top": (50, 51, 52)}
PATH_BROWN = 53
# ---- object_library.meshlib (chỉ còn dùng cho đá) ----
ROCK = [16, 17, 18]
# ---- foliage_library.meshlib ----
BUSH, FERN, CLOVER = [0, 1], [4], [2, 3]
FLOWERS, PETALS = [5, 6, 7, 8], [26, 27, 28, 29, 30]
GRASS_C, GRASS_W = [9, 10], [11, 12]
MUSH, PEBBLE = [13, 14], list(range(15, 26))
PLANTS, ROCKPATH = [31, 32, 33, 34], list(range(35, 45))
V_TILE, V_VAR = 0, [1, 2, 5, 6]

ROTS = [0, 10, 16, 22]
DIR4 = {"S": (0, 1), "E": (1, 0), "N": (0, -1), "W": (-1, 0)}
DIAG = {"SE": (1, 1), "NE": (1, -1), "NW": (-1, -1), "SW": (-1, 1)}
ROT_DIR = {"S": 0, "E": 16, "N": 10, "W": 22}
ROT_DIAG = {"SW": 0, "SE": 16, "NE": 10, "NW": 22}
ROT_OUTER = {frozenset("SE"): 0, frozenset("EN"): 16, frozenset("NW"): 10, frozenset("WS"): 22}
ROT_INNER = {"SE": 0, "NE": 16, "NW": 10, "SW": 22}

# ---- cây (assets/meshes/trees) ----
TREE_MESH = {
    "CommonTree_1": 0.30, "CommonTree_2": 0.30, "CommonTree_4": 0.28,
    "Pine_1": 0.28, "Pine_3": 0.28, "Pine_4": 0.30,
    "DeadTree_1": 0.55, "DeadTree_2": 0.55, "DeadTree_3": 0.6,
    "TwistedTree_1": 0.6, "TwistedTree_3": 0.6,
}   # bán kính thân ở scale 1 (m), dùng cho hình trụ va chạm
COMMON = ["CommonTree_1", "CommonTree_2", "CommonTree_4"]
PINE = ["Pine_1", "Pine_3", "Pine_4"]
DEAD = ["DeadTree_1", "DeadTree_2", "DeadTree_3"]
RED = ["TwistedTree_1", "TwistedTree_3"]          # lá đỏ (Leaves_TwistedTree_C)
GREEN = (1.0, 1.0, 1.0)
WITHER = (1.75, 0.95, 1.0)                         # nhân vào lá xanh → vàng nâu, cây đang héo
HALF = (1.35, 1.0, 1.0)                            # vùng chuyển, héo một nửa


def cell(px, py):
    return ((px - OX) / PX, (py - OY) / PX)


def world(cx, cz, h=0):
    return (cx * 2 + 1.0, h * 2 + 1.0, cz * 2 + 1.0)


# ============================================================ toạ độ trên ảnh (px)
MT_C = cell(840, 380)
MT_PLAT, MT_LEDGE, MT_MOAT = 14.5, 17.5, 21.5      # bán kính (ô): cao nguyên z1 / gờ z0 / hào nước
RIVER_ANGLES = (-76, 88)                           # sông Lục Uyên đổ vào / chảy ra khỏi hào (độ)
RIVER = -3                                         # đáy sông / hồ nội địa (tầng z-3), biển = -1 (không có đáy)
RIVER_WIDEN = 2                                    # nới sông trên ảnh thêm 2 ô mỗi bên
BLEND_R = 6                                        # bán kính làm mờ vùng chuyển rừng ↔ đồng khô (ô)
LD_C, LD_R = cell(1060, 470), 8.0
LT_C, LT_R = cell(630, 478), 9.0
SUMMIT_C, SUMMIT_R = cell(440, 180), 6.5
NEST_C = cell(520, 572)
GARDEN_C = cell(592, 600)
HOCAN_C = cell(1015, 598)
SPRING_C = cell(680, 150)
KHU2_BOX = (560, 70, 1010, 290)

BRIDGES = [(735, 432), (857, 522)]
RAMPS = [(485, 192), (533, 210), (548, 265), (572, 473), (498, 466), (749, 422), (1068, 511), (983, 680)]

ROADS = [   # (điểm px, nửa bề rộng ô)
    # chặng 8: Khu 2 → chân Đồi Cổ Thụ → đường vòng lên đỉnh (z0 → z1 → z2 → z3)
    ([(712, 430), (700, 410), (700, 370), (712, 320), (722, 270), (718, 245), (690, 240), (650, 255),
      (600, 268), (548, 265), (530, 248), (545, 228), (533, 210), (485, 192), (452, 183)], 1.2),
    # Làng Tây → Cầu vào thành → dốc → Mộc Thành
    ([(630, 478), (690, 452), (735, 432), (749, 422), (790, 398)], 1.3),
    # đường chính Làng Tây ↔ lòng suối khô ↔ Làng Đông
    ([(645, 485), (700, 495), (780, 510), (857, 522), (950, 505), (1010, 485), (1055, 471)], 1.5),
    # Làng Tây → vượt gờ Khu 1 → Khe Đá Cạn → tổ Ong Chúa → vườn hoa
    ([(625, 478), (572, 473), (498, 466), (440, 468), (420, 490), (430, 520), (470, 550), (520, 572),
      (592, 600)], 1.3),
    # Làng Đông → dốc lên Cao nguyên → Hồ Cạn (bờ tây của hồ)
    ([(1060, 472), (1068, 511), (1062, 560), (1040, 588), (1015, 598)], 1.1),
    # Hồ Cạn → dốc xuống phía nam
    ([(1015, 598), (1005, 640), (983, 680), (962, 708)], 1.1),
]

# ---- bảng màu để đọc ảnh ----
H_PAL = {
    "sea": [(37, 96, 126), (30, 80, 113), (45, 110, 140), (25, 70, 100)],
    "water": [(69, 146, 190), (78, 155, 185), (95, 170, 210)],
    0: [(120, 181, 87), (121, 171, 85), (138, 203, 99), (118, 195, 125), (100, 165, 75), (150, 210, 110)],
    1: [(205, 187, 83), (229, 205, 95), (251, 241, 113), (176, 150, 73), (215, 195, 100)],
    2: [(230, 165, 120), (227, 164, 116), (210, 150, 105), (200, 140, 100)],
    3: [(210, 125, 155), (221, 132, 162), (242, 152, 189), (190, 115, 140)],
    "cream": [(234, 223, 182), (240, 232, 200)],
}
Z_PAL = {
    "forest": [(61, 134, 53), (41, 119, 46), (80, 166, 63), (47, 125, 50), (59, 152, 76), (30, 100, 40), (100, 180, 70)],
    "wither": [(89, 131, 46), (126, 133, 56), (163, 141, 53), (88, 125, 49), (150, 160, 60), (120, 150, 50)],
    "dry": [(197, 120, 47), (213, 172, 108), (207, 164, 94), (243, 190, 94), (201, 153, 97), (185, 150, 100),
            (220, 130, 60), (170, 110, 60)],
    "canyon": [(148, 136, 119), (143, 133, 117), (160, 150, 135), (120, 112, 100)],
    "cream": [(230, 225, 200), (240, 235, 215)],
    "water": [(75, 146, 190), (37, 96, 126)],
}


# ============================================================ helpers
def seg_dist(p, a, b):
    vx, vz = b[0] - a[0], b[1] - a[1]
    L = vx * vx + vz * vz
    t = 0 if L == 0 else max(0, min(1, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vz) / L))
    return math.hypot(p[0] - a[0] - vx * t, p[1] - a[1] - vz * t), t


def polyline_dist(p, pts):
    return min(seg_dist(p, a, b)[0] for a, b in zip(pts, pts[1:]))


class Noise:
    def __init__(self, rng, step):
        self.step, self.g, self.rng = step, {}, rng

    def _v(self, i, j):
        if (i, j) not in self.g:
            self.g[(i, j)] = self.rng.random()
        return self.g[(i, j)]

    def __call__(self, x, z):
        fx, fz = x / self.step, z / self.step
        i, j = math.floor(fx), math.floor(fz)
        tx, tz = fx - i, fz - j
        tx, tz = tx * tx * (3 - 2 * tx), tz * tz * (3 - 2 * tz)
        a = self._v(i, j) * (1 - tx) + self._v(i + 1, j) * tx
        b = self._v(i, j + 1) * (1 - tx) + self._v(i + 1, j + 1) * tx
        return a * (1 - tz) + b * tz


def wpick(rng, table):
    r = rng.random() * sum(w for _, w in table)
    for v, w in table:
        r -= w
        if r <= 0:
            return v
    return table[-1][0]


def nearest(pal, c):
    best, bd = None, 1e9
    for k, cols in pal.items():
        for q in cols:
            d = (c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2 + (c[2] - q[2]) ** 2
            if d < bd:
                best, bd = k, d
    return best, bd


def label_mask(img):
    """Khung nhãn (nền tối / đỏ sẫm, ≥ 300 px) → hình chữ nhật bị bỏ qua khi đọc màu."""
    small = img.resize((img.size[0] // 2, img.size[1] // 2))
    sp = small.load()
    sw, sh = small.size
    dark = [[False] * sw for _ in range(sh)]
    for y in range(sh):
        for x in range(sw):
            r, g, b = sp[x, y]
            dark[y][x] = max(r, g, b) < 75 or (r > 75 and g < 50 and b < 45)
    seen = [[False] * sw for _ in range(sh)]
    boxes = []
    for y in range(sh):
        for x in range(sw):
            if dark[y][x] and not seen[y][x]:
                q, comp = deque([(x, y)]), []
                seen[y][x] = True
                while q:
                    a, b = q.popleft()
                    comp.append((a, b))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        u, v = a + dx, b + dy
                        if 0 <= u < sw and 0 <= v < sh and dark[v][u] and not seen[v][u]:
                            seen[v][u] = True
                            q.append((u, v))
                if len(comp) >= 75:
                    xs = [c[0] for c in comp]
                    ys = [c[1] for c in comp]
                    boxes.append((min(xs) * 2 - 5, min(ys) * 2 - 5, max(xs) * 2 + 7, max(ys) * 2 + 7))
    for (x, y) in RAMPS + BRIDGES:          # biểu tượng dốc / cầu
        boxes.append((x - 11, y - 11, x + 11, y + 11))
    return boxes


def vote_grid(img, pal, max_d=60, legend_sea=False):
    pix = img.load()
    iw, ih = img.size
    boxes = label_mask(img)
    out = [[None] * W for _ in range(H)]
    for z in range(H):
        for x in range(W):
            x0, y0 = OX + x * PX, OY + z * PX
            if x0 < 0 or x0 + PX > iw or y0 + PX > ih:
                out[z][x] = "sea" if legend_sea else None
                continue
            if legend_sea and x0 < 345 and y0 > 485:
                out[z][x] = "sea"
                continue
            cnt = {}
            for py in range(int(y0), int(y0 + PX)):
                for px in range(int(x0), int(x0 + PX)):
                    c = pix[px, py]
                    if max(c) < 80 or min(c) > 236 or any(b[0] <= px <= b[2] and b[1] <= py <= b[3] for b in boxes):
                        continue
                    k, d = nearest(pal, c)
                    if d <= max_d * max_d:
                        cnt[k] = cnt.get(k, 0) + 1
            if sum(cnt.values()) >= 4:
                out[z][x] = max(cnt, key=cnt.get)
    return out


def fill_none(g, passes=30):
    for _ in range(passes):
        changed = False
        new = [row[:] for row in g]
        for z in range(H):
            for x in range(W):
                if g[z][x] is not None:
                    continue
                cnt = {}
                for dz in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        xx, zz = x + dx, z + dz
                        if 0 <= xx < W and 0 <= zz < H and g[zz][xx] is not None:
                            cnt[g[zz][xx]] = cnt.get(g[zz][xx], 0) + 1
                if cnt:
                    new[z][x] = max(cnt, key=cnt.get)
                    changed = True
        g = new
        if not changed:
            break
    return g


def majority(g, r, keep=()):
    new = [row[:] for row in g]
    for z in range(H):
        for x in range(W):
            if g[z][x] in keep:
                continue
            cnt = {}
            for dz in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    xx, zz = x + dx, z + dz
                    if 0 <= xx < W and 0 <= zz < H:
                        cnt[g[zz][xx]] = cnt.get(g[zz][xx], 0) + 1
            best = max(cnt, key=cnt.get)
            if cnt[best] > cnt.get(g[z][x], 0):
                new[z][x] = best
    return new


# ============================================================ map
class Map:
    def __init__(self, rng):
        self.rng = rng
        self.h = [[-1] * W for _ in range(H)]
        self.zone = [["dry"] * W for _ in range(H)]
        self.protect = [[False] * W for _ in range(H)]
        self.no_tree = set()
        self.path = set()
        self.path_pts = []
        self.village = {}
        self.world, self.objects, self.foliage = {}, {}, {}
        self.wall_cells = set()
        self.trees = []          # (mesh, x, y, z, yaw, scale, color)
        self.ramps, self.bridges = [], []

    def inb(self, x, z):
        return 0 <= x < W and 0 <= z < H

    def H(self, x, z):
        return self.h[z][x] if self.inb(x, z) else -1


def read_maps(m):
    hgt = vote_grid(Image.open(REF_HEIGHT).convert("RGB"), H_PAL, legend_sea=True)
    bed = [[hgt[z][x] == "cream" for x in range(W)] for z in range(H)]
    # bỏ các mảnh "kem" nhỏ (viền chống răng cưa của nét đường trắng), chỉ giữ lòng hồ thật
    seen = set()
    for z in range(H):
        for x in range(W):
            if bed[z][x] and (x, z) not in seen:
                comp, q = [], deque([(x, z)])
                seen.add((x, z))
                while q:
                    a, c = q.popleft()
                    comp.append((a, c))
                    for dx, dz in DIR4.values():
                        u, v = a + dx, c + dz
                        if 0 <= u < W and 0 <= v < H and bed[v][u] and (u, v) not in seen:
                            seen.add((u, v))
                            q.append((u, v))
                if len(comp) < 25:
                    for (a, c) in comp:
                        bed[c][a] = False
    for z in range(H):
        for x in range(W):
            if hgt[z][x] == "cream":
                hgt[z][x] = None
    hgt = fill_none(hgt)
    hgt = majority(hgt, 1, keep=("water",))
    zone = vote_grid(Image.open(REF_ZONE).convert("RGB"), Z_PAL, max_d=70)
    zone = fill_none(zone)
    zone = majority(zone, 2)

    # sông mảnh trên ảnh (~1 ô) → nới thêm RIVER_WIDEN ô vào đất z0
    for _ in range(RIVER_WIDEN):
        water = {(x, z) for z in range(H) for x in range(W) if hgt[z][x] == "water"}
        for (x, z) in water:
            for dx, dz in DIR4.values():
                xx, zz = x + dx, z + dz
                if m.inb(xx, zz) and hgt[zz][xx] == 0 and math.hypot(xx - MT_C[0], zz - MT_C[1]) > MT_MOAT + 0.5:
                    hgt[zz][xx] = "water"
    for z in range(H):
        for x in range(W):
            v = hgt[z][x]
            m.h[z][x] = v if isinstance(v, int) else (RIVER if v == "water" else -1)
            zn = zone[z][x]
            if bed[z][x]:
                zn = "bed"
            elif zn in ("cream", "water", None):
                zn = "dry"
            m.zone[z][x] = zn
    # sông không được chạm biển (biển không có đáy): gộp chỗ chạm vào biển
    for _ in range(3):
        for z in range(H):
            for x in range(W):
                if m.h[z][x] == RIVER and any(m.H(x + dx, z + dz) == -1 for dx in (-1, 0, 1) for dz in (-1, 0, 1)):
                    m.h[z][x] = -1


def shape_world(m):
    rng = m.rng
    burn = Noise(rng, 7.0)
    # Khu 2: phần rừng đang héo phía bắc là rừng cháy (bãi tro)
    x0, z0 = cell(KHU2_BOX[0], KHU2_BOX[1])
    x1, z1 = cell(KHU2_BOX[2], KHU2_BOX[3])
    for z in range(int(z0), int(z1)):
        for x in range(int(x0), int(x1)):
            if m.h[z][x] == 0 and m.zone[z][x] in ("wither", "dry") and burn(x, z) > 0.45 \
                    and math.hypot(x - SPRING_C[0], z - SPRING_C[1]) > 7:
                m.zone[z][x] = "ash"
    # canyon chỉ ở z0
    for z in range(H):
        for x in range(W):
            if m.zone[z][x] == "canyon" and m.h[z][x] != 0:
                m.zone[z][x] = "dry"

    def disc(c, r):
        for z in range(int(c[1] - r - 1), int(c[1] + r + 2)):
            for x in range(int(c[0] - r - 1), int(c[0] + r + 2)):
                if m.inb(x, z):
                    yield x, z, math.hypot(x - c[0], z - c[1])

    # Mộc Thành: cao nguyên z1, gờ z0, hào nước — dựng tròn đều thay vì đọc ảnh
    for x, z, d in disc(MT_C, MT_MOAT + 3.0):
        if d <= MT_PLAT:
            m.h[z][x], m.zone[z][x] = 1, "town"
        elif d <= MT_LEDGE:
            m.h[z][x], m.zone[z][x] = 0, "dry"
        elif d <= MT_MOAT:
            m.h[z][x] = RIVER
        else:
            # cửa sông: dải rộng 4–5 ô dọc hướng sông vào/ra hào; nước lặt vặt khác quanh hào lấp thành đất
            a = math.atan2(z - MT_C[1], x - MT_C[0])
            lateral = min(abs(math.sin(a - math.radians(r))) * d if math.cos(a - math.radians(r)) > 0 else 99 for r in RIVER_ANGLES)
            if lateral <= 2.2:
                m.h[z][x] = RIVER
            elif m.h[z][x] < 0 and d <= MT_MOAT + 2.5:
                m.h[z][x] = 0
    # đỉnh đồi boss: bãi trống
    for x, z, d in disc(SUMMIT_C, SUMMIT_R):
        if d <= SUMMIT_R:
            m.h[z][x], m.zone[z][x] = 3, "summit"
            m.protect[z][x] = True
    # làng
    for c, r in ((LD_C, LD_R), (LT_C, LT_R)):
        for x, z, d in disc(c, r + 1):
            if d <= r + 1.5 * (burn(x * 3, z * 3) - 0.5):
                m.h[z][x] = 0
                m.protect[z][x] = True
                m.village[(x, z)] = V_TILE if rng.random() > 0.1 else rng.choice(V_VAR)
    # phố Mộc Thành: vòng đường + 4 nhánh + quảng trường Thần Mộc
    ramp_ang = math.atan2(cell(749, 422)[1] - MT_C[1], cell(749, 422)[0] - MT_C[0])
    for x, z, d in disc(MT_C, MT_PLAT):
        if d > MT_PLAT - 0.6:
            continue
        a = math.atan2(z - MT_C[1], x - MT_C[0])
        spoke = any(abs(math.sin(a - s)) * d <= 1.3 and math.cos(a - s) > 0 for s in (0, math.pi / 2, math.pi, -math.pi / 2, ramp_ang))
        if d <= 4.5 or 8.5 <= d <= 10.2 or (spoke and d < MT_PLAT - 1.5):
            m.village[(x, z)] = V_TILE if rng.random() > 0.1 else rng.choice(V_VAR)
            m.protect[z][x] = True
    # tổ ong + vườn hoa
    for x, z, d in disc(NEST_C, 5):
        if d <= 5 and m.h[z][x] >= 0:
            m.h[z][x], m.zone[z][x] = 0, "canyon"
            m.no_tree.add((x, z))
    for x, z, d in disc(GARDEN_C, 4):
        if d <= 4 and m.h[z][x] >= 0:
            m.h[z][x], m.zone[z][x] = 0, "garden"


def lay_roads(m):
    near_bridge = [cell(*b) for b in BRIDGES]
    for pts, half in ROADS:
        pts = [cell(*p) for p in pts]
        m.path_pts.append(pts)
        for z in range(H):
            for x in range(W):
                if polyline_dist((x, z), pts) > half:
                    continue
                if (x, z) in m.village:
                    continue
                if m.h[z][x] < 0:
                    if any(math.hypot(x - b[0], z - b[1]) < 7 for b in near_bridge):
                        continue      # giữ nước dưới cầu
                    m.h[z][x] = 0
                m.path.add((x, z))
                m.protect[z][x] = True
                if m.zone[z][x] == "bed":
                    m.zone[z][x] = "dry"


# ============================================================ vách
def lower_set(m, x, z, level):
    o = {k for k, (dx, dz) in DIR4.items() if m.H(x + dx, z + dz) < level}
    d = {k for k, (dx, dz) in DIAG.items() if m.H(x + dx, z + dz) < level}
    return o, d


def wall_shape(o, d, strict):
    if len(o) == 1:
        s = next(iter(o))
        if strict and not d <= {k for k in DIAG if s in k}:
            return None
        return ("edge", ROT_DIR[s])
    if len(o) == 2:
        key = frozenset(o)
        if key not in ROT_OUTER:
            return None
        if strict and not d <= {k for k in DIAG if k[0] in o or k[1] in o}:
            return None
        return ("outer", ROT_OUTER[key])
    if not o and d:
        if len(d) == 1:
            return ("inner", ROT_INNER[next(iter(d))])
        for side in "NSEW":
            if all(side in k for k in d):
                return None if strict else ("edge", ROT_DIR[side])
        return None if strict else ("inner", ROT_INNER[sorted(d)[0]])
    return None


def fix_heights(m):
    for _ in range(80):
        changed = 0
        for z in range(H):
            for x in range(W):
                h = m.h[z][x]
                if h < 0:
                    continue
                o, d = lower_set(m, x, z, h)
                if (not o and not d) or wall_shape(o, d, True) is not None:
                    continue
                if m.protect[z][x]:
                    for dx, dz in list(DIR4.values()) + list(DIAG.values()):
                        xx, zz = x + dx, z + dz
                        if m.inb(xx, zz) and m.h[zz][xx] < h and not m.protect[zz][xx]:
                            m.h[zz][xx] = h
                else:
                    nh = h - 1
                    if nh < 0:
                        nh = RIVER if any(m.H(x + dx, z + dz) == RIVER for dx, dz in list(DIR4.values()) + list(DIAG.values())) else -1
                    m.h[z][x] = nh
                changed += 1
        if not changed:
            return
    print("cảnh báo: fix_heights chưa hội tụ")


# ============================================================ dốc + cầu
def path_heights(m, pts, step=0.25):
    out = []
    for a, b in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / step))
        for i in range(n):
            t = i / n
            x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            out.append((x, z, m.H(int(round(x)), int(round(z)))))
    return out


def plan_ramps(m):
    """Mỗi điểm dốc: tìm chỗ đường đổi tầng, ép mặt bằng rộng 3 ô × dài 3 ô ở tầng thấp
    (item "Ramp" của map_object_library rộng 6 m, dài 6 m, cao 2 m)."""
    for rp in RAMPS:
        rc = cell(*rp)
        best = None
        for pts in m.path_pts:
            samples = path_heights(m, pts)
            for (x0, z0, h0), (x1, z1, h1) in zip(samples, samples[1:]):
                if h0 >= 0 and h1 >= 0 and abs(h1 - h0) == 1:
                    d = math.hypot(x0 - rc[0], z0 - rc[1])
                    if d < 6 and (best is None or d < best[0]):
                        best = (d, (x0, z0, h0), (x1, z1, h1))
        if best is None:
            print("cảnh báo: không tìm thấy chỗ đổi tầng cho dốc", rp)
            continue
        _, p0, p1 = best
        lo, hi = (p0, p1) if p0[2] < p1[2] else (p1, p0)
        fx, fz = hi[0] - lo[0], hi[1] - lo[1]           # hướng lên dốc
        if abs(fx) >= abs(fz):
            up = (1 if fx > 0 else -1, 0)
        else:
            up = (0, 1 if fz > 0 else -1)
        drop = (-up[0], -up[1])
        perp = (abs(up[1]), abs(up[0]))
        ex, ez = int(round(hi[0])), int(round(hi[1]))
        # lùi về ô cao đầu tiên theo hướng drop
        while m.H(ex + drop[0], ez + drop[1]) == hi[2]:
            ex, ez = ex + drop[0], ez + drop[1]
        hh = hi[2]
        # chân dốc: 3 ô thấp, rộng 5 ô (3 ô dốc + 1 ô mỗi bên)
        for k in range(1, 4):
            for s in (-2, -1, 0, 1, 2):
                x, z = ex + drop[0] * k + perp[0] * s, ez + drop[1] * k + perp[1] * s
                if m.inb(x, z):
                    m.h[z][x] = hh - 1
                    m.protect[z][x] = True
                    m.no_tree.add((x, z))
        # mép trên: 3 ô cao + 2 hàng sau lưng
        for k in (0, -1, -2):
            for s in (-1, 0, 1):
                x, z = ex + drop[0] * k + perp[0] * s, ez + drop[1] * k + perp[1] * s
                if m.inb(x, z):
                    m.h[z][x] = hh
                    m.protect[z][x] = True
                    m.no_tree.add((x, z))
        m.ramps.append(((ex, ez), drop, perp, hh))


DROP_LETTER = {v: k for k, v in DIR4.items()}


def build_structures(m):
    """Dốc + cầu → ô GridMap MapObjects: [(ô, tên item, rot)].
    Ramp: gốc ở ô thấp giữa dốc (cách mép vách 2 ô), trục +Z của item = hướng xuống dốc.
    BridgeDeck: mỗi ô 2 m, xếp thẳng theo trục gần với hướng đường nhất, từ bờ này sang bờ kia."""
    out = []
    for (ex, ez), drop, perp, hh in m.ramps:
        out.append(((ex + drop[0] * 2, hh - 1, ez + drop[1] * 2), "Ramp", ROT_DIR[DROP_LETTER[drop]]))
    for bp in BRIDGES:
        b = cell(*bp)
        best = None
        for pts in m.path_pts:
            for a, c in zip(pts, pts[1:]):
                d, _ = seg_dist(b, a, c)
                if best is None or d < best[0]:
                    best = (d, a, c)
        _, a, c = best
        dx, dz = c[0] - a[0], c[1] - a[1]
        axis = (1, 0) if abs(dx) >= abs(dz) else (0, 1)
        bx, bz = int(round(b[0])), int(round(b[1]))
        # tìm một ô nước gần điểm cầu làm gốc
        if m.H(bx, bz) >= 0:
            for k in range(1, 5):
                for sgn in (-1, 1):
                    if m.H(bx + axis[0] * k * sgn, bz + axis[1] * k * sgn) < 0:
                        bx, bz = bx + axis[0] * k * sgn, bz + axis[1] * k * sgn
                        break
                else:
                    continue
                break
        cells = [(bx, bz)]
        for sgn in (-1, 1):
            x, z = bx, bz
            while True:
                x, z = x + axis[0] * sgn, z + axis[1] * sgn
                cells.append((x, z))
                if m.H(x, z) >= 0 or len(cells) > 20:
                    break
        rot = 16 if axis == (1, 0) else 0
        for (x, z) in cells:
            out.append(((x, 0, z), "BridgeDeck", rot))
        for (x, z) in cells:
            for ddx in range(-4, 5):
                for ddz in range(-4, 5):
                    m.no_tree.add((x + ddx, z + ddz))
        m.bridge_ends = getattr(m, "bridge_ends", []) + [(min(cells), max(cells))]
    m.structures = out
    return out


# ============================================================ vùng chuyển rừng ↔ đồng khô
BLENDABLE = ("forest", "wither", "dry")


def compute_blend(m):
    """t = 0 rừng xanh … 1 đồng khô, làm mờ 2 lần bằng hộp bán kính BLEND_R → chuyển dần.
    Mỗi ô được chọn cỏ xanh / đất khô bằng t + nhiễu cụm, nên ranh giới loang lổ tự nhiên."""
    base = [[None] * W for _ in range(H)]
    for z in range(H):
        for x in range(W):
            if m.h[z][x] < 0:
                continue
            zn = m.zone[z][x]
            base[z][x] = 0.0 if zn in ("forest", "summit", "garden") else (0.5 if zn == "wither" else 1.0)
    t = base
    for _ in range(2):
        # tích luỹ theo hàng rồi theo cột (box blur tách được), bỏ qua ô nước
        tmp = [[None] * W for _ in range(H)]
        for z in range(H):
            for x in range(W):
                if t[z][x] is None:
                    continue
                vals = [t[z][xx] for xx in range(max(0, x - BLEND_R), min(W, x + BLEND_R + 1)) if t[z][xx] is not None]
                tmp[z][x] = sum(vals) / len(vals)
        out = [[None] * W for _ in range(H)]
        for z in range(H):
            for x in range(W):
                if tmp[z][x] is None:
                    continue
                vals = [tmp[zz][x] for zz in range(max(0, z - BLEND_R), min(H, z + BLEND_R + 1)) if tmp[zz][x] is not None]
                out[z][x] = sum(vals) / len(vals)
        t = out
    clump = Noise(m.rng, 3.0)
    m.t = [[(t[z][x] if t[z][x] is not None else 1.0) for x in range(W)] for z in range(H)]
    m.green = [[False] * W for _ in range(H)]
    for z in range(H):
        for x in range(W):
            zn = m.zone[z][x]
            if zn in BLENDABLE:
                v = m.t[z][x] + 0.7 * (clump(x, z) - 0.5) + 0.15 * (m.rng.random() - 0.5)
                m.green[z][x] = v < 0.5
            else:
                m.green[z][x] = zn in ("forest", "summit", "garden")


# ============================================================ lát ô
def is_green(zone):
    return zone in ("forest", "summit", "garden")


def ground_item(m, x, z):
    rng, zone = m.rng, m.zone[z][x]
    if m.h[z][x] == RIVER:
        return wpick(rng, [(PATH_BROWN, 50), (34, 25), (35, 25)])       # đáy sông bùn đá
    if zone in BLENDABLE:
        t = m.t[z][x]
        edge = 1.0 - abs(t - 0.5) * 2          # 1 ở giữa vùng chuyển, 0 ở hai đầu
        if m.green[z][x]:
            return wpick(rng, [(0, 85 - 45 * edge), (1, 8 + 20 * edge), (2, 2 + 10 * edge), (3, 5 + 15 * edge)])
        return wpick(rng, [(32, 88 - 50 * edge), (33, 6 + 22 * edge), (34, 2 + 10 * edge), (35, 4 + 18 * edge)])
    if is_green(zone):
        return wpick(rng, [(0, 85), (1, 8), (2, 2), (3, 5)])
    if zone == "bed":
        return wpick(rng, [(32, 15), (33, 30), (34, 25), (35, 30)])
    if zone == "canyon":
        return wpick(rng, [(PATH_BROWN, 80), (34, 10), (35, 10)])
    if zone == "ash":
        return wpick(rng, [(PATH_BROWN, 35), (34, 30), (32, 20), (35, 15)])
    return wpick(rng, [(32, 88), (33, 6), (34, 2), (35, 4)])


def tiles_for(zone):
    return (F_GROUND, F_EDGE, F_IN, F_OUT, F_WALL) if is_green(zone) or zone == "wither" else \
        (D_GROUND, D_EDGE, D_IN, D_OUT, D_WALL)


def tiles_at(m, x, z):
    if m.zone[z][x] in BLENDABLE:
        return (F_GROUND, F_EDGE, F_IN, F_OUT, F_WALL) if m.green[z][x] else (D_GROUND, D_EDGE, D_IN, D_OUT, D_WALL)
    return tiles_for(m.zone[z][x])


def lay_world(m):
    rng = m.rng
    for z in range(H):
        for x in range(W):
            h = m.h[z][x]
            if h == RIVER:      # đáy sông / hồ
                m.world[(x, h, z)] = (ground_item(m, x, z), rng.choice(ROTS))
                continue
            if h < 0:
                continue
            o, d = lower_set(m, x, z, h)
            walls = tiles_at(m, x, z)[4]
            if not o and not d:
                if (x, z) in m.village or (x, z) in m.path:
                    continue
                m.world[(x, h, z)] = (ground_item(m, x, z), rng.choice(ROTS))
                continue
            m.wall_cells.add((x, z))
            lowest = min(m.H(x + dx, z + dz) for dx, dz in list(DIR4.values()) + list(DIAG.values()))
            for level in range(h, lowest, -1):
                lo, ld = lower_set(m, x, z, level)
                shape = wall_shape(lo, ld, False)
                if shape is None:
                    continue
                kind, rot = shape
                tier = "top" if level == h else ("bottom" if level == lowest + 1 else "medium")
                edge, outer, inner = walls[tier]
                m.world[(x, level, z)] = ({"edge": edge, "outer": outer, "inner": inner}[kind], rot)
            if lowest >= 0 or lowest == RIVER:      # sàn tầng thấp dưới nửa ô hở của vách (kể cả đáy sông)
                m.world[(x, lowest, z)] = (ground_item(m, x, z) if lowest >= 0 else wpick(rng, [(PATH_BROWN, 50), (34, 25), (35, 25)]), rng.choice(ROTS))


def lay_paths(m):
    P = set(p for p in m.path if p not in m.wall_cells and m.H(*p) >= 0)

    def ok(x, z, h):
        return m.inb(x, z) and m.h[z][x] == h and (x, z) not in m.village and (x, z) not in m.wall_cells

    for _ in range(10):
        add = set()
        for (x, z) in list(P):
            for dx, dz in DIR4.values():
                xx, zz = x + dx, z + dz
                if (xx, zz) in P or not ok(xx, zz, m.h[z][x]):
                    continue
                o = {k for k, (ax, az) in DIR4.items() if (xx + ax, zz + az) in P}
                if len(o) >= 3 or o in ({"N", "S"}, {"E", "W"}):
                    add.add((xx, zz))
        if not add:
            break
        P |= add
    m.path = P
    for (x, z) in P:
        m.world[(x, m.h[z][x], z)] = (PATH_BROWN, m.rng.choice(ROTS))
    border = set()
    for (x, z) in P:
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                border.add((x + dx, z + dz))
    for (x, z) in border:
        if (x, z) in P or not m.inb(x, z) or m.h[z][x] < 0:
            continue
        h = m.h[z][x]
        if not ok(x, z, h):
            continue
        o = {k for k, (dx, dz) in DIR4.items() if (x + dx, z + dz) in P and m.H(x + dx, z + dz) == h}
        d = {k for k, (dx, dz) in DIAG.items() if (x + dx, z + dz) in P and m.H(x + dx, z + dz) == h}
        if not o and not d:
            continue
        _, edge, cin, cout, _ = tiles_at(m, x, z)
        if len(o) == 1:
            item, rot = m.rng.choice(edge), ROT_DIR[next(iter(o))]
        elif len(o) == 2 and frozenset(o) in ROT_OUTER:
            pc = {frozenset("NE"): "NE", frozenset("ES"): "SE", frozenset("SW"): "SW", frozenset("WN"): "NW"}[frozenset("".join(o))]
            item, rot = cin, ROT_DIAG[{"NE": "SW", "SE": "NW", "SW": "NE", "NW": "SE"}[pc]]
        elif len(o) >= 2:
            item, rot = PATH_BROWN, 0
        else:
            shared = [s for s in "NSEW" if all(s in k for k in d)] if len(d) > 1 else []
            if shared:
                item, rot = m.rng.choice(edge), ROT_DIR[shared[0]]
            else:
                item, rot = cout, ROT_DIAG[sorted(d)[0]]
        m.world[(x, h, z)] = (item, rot)


# ============================================================ cây, đá, cỏ
def plant_trees(m):
    rng = m.rng
    cfg = {   # vùng: (khoảng cách tối thiểu ô, xác suất nhận, bảng loài)
        "forest": (2.7, 1.0, [("green_common", 55), ("green_pine", 45)]),
        "wither": (3.4, 0.95, [("half_common", 55), ("wither_common", 20), ("dead", 15), ("green_pine", 10)]),
        "dry": (4.0, 0.7, [("dead", 52), ("wither_common", 43), ("red", 5)]),
        "ash": (4.4, 0.8, [("dead", 75), ("wither_common", 25)]),
        "bed": (7.0, 0.35, [("dead", 100)]),
    }
    path_d = {}
    for (x, z) in m.path:
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                k = (x + dx, z + dz)
                path_d[k] = min(path_d.get(k, 9), math.hypot(dx, dz))
    grid = {}

    def free(x, z, r):
        cx, cz = int(x // 4), int(z // 4)
        for i in range(cx - 2, cx + 3):
            for j in range(cz - 2, cz + 3):
                for (tx, tz, tr) in grid.get((i, j), ()):
                    if math.hypot(tx - x, tz - z) < max(r, tr) * 0.95:
                        return False
        return True

    cells = [(x, z) for z in range(H) for x in range(W)]
    for _ in range(3):
        rng.shuffle(cells)
        for (x, z) in cells:
            if m.h[z][x] < 0:
                continue
            zone = m.zone[z][x]
            if zone not in cfg or (x, z) in m.village or (x, z) in m.wall_cells or (x, z) in m.no_tree:
                continue
            if path_d.get((x, z), 9) < 2.0:
                continue
            if math.hypot(x - MT_C[0], z - MT_C[1]) < MT_MOAT + 2:
                continue
            if any((x + dx, z + dz) in m.wall_cells for dx, dz in DIR4.values()):
                continue
            dmin, acc, table = cfg[zone]
            col_override = None
            if zone in BLENDABLE:
                # chuyển dần theo t: rừng xanh to & dày → cây héo nhỏ dần → đồng khô thưa
                t = m.t[z][x]
                dmin, acc = 2.7 + 1.3 * t, 1.0 - 0.3 * t
                u = t + 0.15 * (rng.random() - 0.5)
                if u < 0.3:
                    table = [("green_common", 55), ("green_pine", 45)]
                elif u < 0.75:
                    k = (u - 0.3) / 0.45
                    table = [("blend_common", 75), ("green_pine", 15 * (1 - k)), ("dead", 18 * k)]
                    k = k * k * (3 - 2 * k)
                    col_override = (GREEN[0] + (WITHER[0] - GREEN[0]) * k, GREEN[1] + (WITHER[1] - GREEN[1]) * k, 1.0)
                    blend_scale = 2.1 - 0.7 * k
                else:
                    table = cfg["dry"][2]
            px, pz = x + rng.uniform(-0.4, 0.4), z + rng.uniform(-0.4, 0.4)
            if not free(px, pz, dmin) or rng.random() > acc:
                continue
            kind = wpick(rng, table)
            if kind == "blend_common":
                mesh, s, col = rng.choice(COMMON), blend_scale * rng.uniform(0.9, 1.1), col_override
            elif kind == "green_common":
                mesh, s, col = rng.choice(COMMON), rng.uniform(2.0, 2.6), GREEN
            elif kind == "green_pine":
                mesh, s, col = rng.choice(PINE), rng.uniform(1.9, 2.5), GREEN
            elif kind == "half_common":
                mesh, s, col = rng.choice(COMMON), rng.uniform(1.7, 2.2), HALF
            elif kind == "wither_common":
                mesh, s, col = rng.choice(COMMON), rng.uniform(1.1, 1.5), WITHER
            elif kind == "dead":
                mesh, s, col = rng.choice(DEAD), rng.uniform(0.45, 0.7), GREEN
            else:
                mesh, s, col = rng.choice(RED), rng.uniform(0.35, 0.45), GREEN
            jitter = rng.uniform(0.92, 1.08)
            col = (col[0] * jitter, col[1] * jitter, col[2])
            h = m.h[z][x]
            m.trees.append((mesh, px * 2 + 1, h * 2 + 1.0, pz * 2 + 1, rng.uniform(0, math.tau), s, col))
            grid.setdefault((int(px // 4), int(pz // 4)), []).append((px, pz, dmin))
            m.no_tree.add((x, z))
    # Thần Mộc đang héo giữa Mộc Thành
    cx, cy, cz = world(MT_C[0], MT_C[1], 1)
    m.trees.append(("CommonTree_1", cx, cy, cz, 0.6, 4.2, (1.55, 1.0, 1.0)))


def scatter_small(m):
    rng = m.rng
    tree_cells = {(int(t[1] // 2), int(t[3] // 2)) for t in m.trees}
    for z in range(H):
        for x in range(W):
            h = m.h[z][x]
            if h < 0 or (x, z) in m.village or (x, z) in m.wall_cells or (x, z) in m.path or (x, z) in tree_cells:
                continue
            zone = m.zone[z][x]
            if math.hypot(x - MT_C[0], z - MT_C[1]) < MT_PLAT:
                continue
            rock = {"canyon": 0.06, "dry": 0.006, "bed": 0.012, "ash": 0.01}.get(zone, 0)
            if (x, z) not in m.no_tree and rng.random() < rock and \
                    not any((x + dx, z + dz) in m.path for dx in (-1, 0, 1) for dz in (-1, 0, 1)):
                m.objects[(x, h, z)] = (rng.choice(ROCK), rng.choice(ROTS))
                continue
            table = {
                "forest": [(None, 70), (BUSH, 6), (FERN, 6), (GRASS_C, 7), (CLOVER, 4), (FLOWERS, 2), (MUSH, 2), (PLANTS, 3)],
                "wither": [(None, 80), (GRASS_W, 8), (BUSH, 4), (MUSH, 3), (FERN, 3), (PEBBLE, 2)],
                "summit": [(None, 85), (GRASS_C, 8), (CLOVER, 5), (FLOWERS, 2)],
                "garden": [(None, 35), (FLOWERS, 45), (PETALS, 15), (BUSH[1:], 5)],
                "ash": [(None, 92), (PEBBLE, 4), (MUSH, 2), (GRASS_W, 2)],
                "bed": [(None, 92), (PEBBLE, 7), (GRASS_W, 1)],
                "canyon": [(None, 90), (PEBBLE, 6), (ROCKPATH, 4)],
            }.get(zone, [(None, 91), (GRASS_W, 5), (GRASS_C[:1], 1.5), (PEBBLE, 1.5), (PLANTS[2:3], 1)])
            if zone in BLENDABLE:
                u = m.t[z][x] + 0.2 * (rng.random() - 0.5)
                key = "forest" if u < 0.35 else ("wither" if u < 0.7 else None)
                if key:
                    table = {
                        "forest": [(None, 70), (BUSH, 6), (FERN, 6), (GRASS_C, 7), (CLOVER, 4), (FLOWERS, 2), (MUSH, 2), (PLANTS, 3)],
                        "wither": [(None, 80), (GRASS_W, 8), (BUSH, 4), (MUSH, 3), (FERN, 3), (PEBBLE, 2)],
                    }[key]
                else:
                    table = [(None, 91), (GRASS_W, 5), (GRASS_C[:1], 1.5), (PEBBLE, 1.5), (PLANTS[2:3], 1)]
            f = wpick(rng, table)
            if f is not None:
                m.foliage[(x, h, z)] = (rng.choice(f), rng.choice(ROTS))
    # vòng 8 cột đá + bệ trên đỉnh đồi
    cx, cz = SUMMIT_C
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        x, z = round(cx + math.cos(a) * 4.5), round(cz + math.sin(a) * 4.5)
        m.objects[(x, 3, z)] = (ROCK[k % 3], ROTS[k % 4])
        m.foliage.pop((x, 3, z), None)
    m.objects[(round(cx), 3, round(cz))] = (ROCK[2], 0)


# ============================================================ ghi .tscn
def pack_cells(cells):
    out = []
    for (x, y, z), (item, rot) in sorted(cells.items(), key=lambda kv: (kv[0][1], kv[0][2], kv[0][0])):
        a = (x & 0xFFFF) | ((y & 0xFFFF) << 16)
        if a >= 1 << 31:
            a -= 1 << 32
        out += [a, z & 0xFFFF, item | (rot << 16)]
    return ", ".join(map(str, out))


def fnum(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if abs(v) > 1e-6 else "0"


def tf(x, y, z, yaw=0.0, s=1.0):
    c, sn = math.cos(yaw) * s, math.sin(yaw) * s
    return "Transform3D(%s, 0, %s, 0, %s, 0, %s, 0, %s, %s, %s, %s)" % (
        fnum(c), fnum(sn), fnum(s), fnum(-sn), fnum(c), fnum(x), fnum(y), fnum(z))


def tf_basis(cols, origin):
    xv, yv, zv = cols
    # .tscn ghi basis theo hàng: (X.x, Y.x, Z.x, X.y, Y.y, Z.y, X.z, Y.z, Z.z) rồi origin
    vals = [xv[0], yv[0], zv[0], xv[1], yv[1], zv[1], xv[2], yv[2], zv[2]]
    return "Transform3D(%s, %s, %s, %s)" % (", ".join(fnum(v) for v in vals), fnum(origin[0]), fnum(origin[1]), fnum(origin[2]))


def load_object_spec():
    """tools/map_objects.json: danh sách item của map_object_library.meshlib (chỉ số = vị trí)."""
    spec = json.loads(OBJECT_SPEC.read_text(encoding="utf-8"))
    return spec["items"]


def yaw_rot(yaw):
    return [0, 16, 10, 22][int(round(yaw / (math.pi / 2))) % 4]


def plan_buildings(m):
    """Nhà, giếng, sạp → danh sách (tên item, x, z thế giới, tầng, yaw). Chừa chỗ không trồng cây."""
    b = []
    for c, layout in ((LD_C, EAST_COTTAGES), (LT_C, WEST_COTTAGES)):
        cx, _, cz = world(*c)
        for (dx, dz, deg) in layout:
            b.append(("Cottage", cx + dx, cz + dz, 0, math.radians(deg)))
        b.append(("Well", cx, cz, 0, 0.0))
    cx, _, cz = world(*LT_C)
    for a in (0.3, 2.4, 4.4):
        b.append(("Stall", cx + math.cos(a) * 7, cz + math.sin(a) * 7, 0, -a + math.pi / 2))
    cx, _, cz = world(*MT_C)
    ramp_ang = math.atan2(cell(749, 422)[1] - MT_C[1], cell(749, 422)[0] - MT_C[0])
    spots = [(12.0, a) for a in (45, 135, 225, 315)]
    for a in range(15, 360, 30):
        if abs((math.radians(a) - ramp_ang + math.pi) % math.tau - math.pi) > 0.35:
            spots.append((24.5, a))
    for r, a in spots:
        ar = math.radians(a)
        b.append(("Cottage", cx + math.cos(ar) * r, cz + math.sin(ar) * r, 1, -ar - math.pi / 2))
    b.append(("Well", cx + 6.5, cz + 6.5, 1, 0.0))
    m.buildings = b
    for (_, x, z, h, _) in b:
        gx, gz = int(x // 2), int(z // 2)
        for dx in range(-3, 4):
            for dz in range(-3, 4):
                m.no_tree.add((gx + dx, gz + dz))


def object_cells(m, items):
    """Cây + nhà → ô GridMap MapObjects. Cây chọn item theo loài, nhóm màu lá và scale gần nhất."""
    by_name = {it["name"]: i for i, it in enumerate(items)}
    trees = {}
    for i, it in enumerate(items):
        if it["kind"] == "tree":
            trees.setdefault((it["base"], it["group"]), []).append((it["scale"], i))
    cells = {}
    for (key, name, rot) in m.structures:
        cells[key] = (by_name[name], rot)
    for (name, x, z, h, yaw) in m.buildings:
        cells[(int(x // 2), h, int(z // 2))] = (by_name[name], yaw_rot(yaw))
    for (mesh, x, y, z, yaw, s, col) in m.trees:
        if mesh in DEAD:
            group = "dead"
        elif mesh in RED:
            group = "red"
        elif s > 3.5:
            group = "thanmoc"
        elif mesh in PINE or col[0] < 1.15:
            group = "green"
        elif col[0] < 1.5:
            group = "half"
        else:
            group = "wither"
        opts = trees.get((mesh, group)) or trees.get((mesh, "green"))
        idx = min(opts, key=lambda o: abs(o[0] - s))[1]
        key = (int(x // 2), int(round((y - 1) / 2)), int(z // 2))
        if key not in cells:
            cells[key] = (idx, yaw_rot(yaw))
    return cells


def write_scene(m, src_text, out_path):
    urng = random.Random(SEED + 99)

    def uid():
        return urng.randrange(1, 2 ** 31 - 1)

    items = load_object_spec()
    head = src_text[:src_text.index('[node name="Stage"')]
    # bỏ ext/sub resource do các bản script trước thêm, giữ phần của dev
    # ext_resource: luôn ghi lại bằng id cố định theo đường dẫn. Godot hay đổi id khi lưu scene,
    # nên id cũ trong file nguồn chỉ dùng để dịch các node chép lại (CameraRig, Blocks…).
    blocks = [b.strip() for b in re.split(r"\n(?=\[)", head.strip())]
    head_line = blocks[0]
    src_ext = {}       # id cũ -> path
    src_uid = {}       # path -> uid
    for b in blocks:
        mm = re.match(r'\[ext_resource type="[^"]+"(?: uid="([^"]+)")? path="([^"]+)" id="([^"]+)"\]', b)
        if mm:
            src_ext[mm.group(3)] = mm.group(2)
            if mm.group(1):
                src_uid[mm.group(2)] = mm.group(1)
    id_of_path = {}
    ext_lines = []
    for t, path, eid in EXT_RES:
        id_of_path[path] = eid
        u = src_uid.get(path) or KNOWN_UID.get(path)
        ext_lines.append('[ext_resource type="%s"%s path="%s" id="%s"]' % (t, ' uid="%s"' % u if u else "", path, eid))
    sub_lines = [b for b in blocks if b.startswith("[sub_resource")
                 and not re.search(r'id="(ramp_[^"]+|wood_[^"]+|mm_[^"]+|cyl_[^"]+|shape_[^"]+)"', b)]

    def remap(text):
        def fix(mm):
            path = src_ext.get(mm.group(1))
            return 'ExtResource("%s")' % id_of_path[path] if path in id_of_path else mm.group(0)
        return re.sub(r'ExtResource\("([^"]+)"\)', fix, text)

    subs = []

    def node_block(name):
        mm = re.search(r'^\[node name="%s"[^\n]*\]\n(?:[^\[\n].*\n)*' % re.escape(name), src_text, re.M)
        return remap(mm.group(0)) if mm else ""

    def uid_of(rx):
        mm = re.search(rx + r'[^\]]*unique_id=(\d+)', src_text)
        return mm.group(1) if mm else str(zlib.crc32(rx.encode()) % (2 ** 31 - 2) + 1)

    out = [head_line, "\n".join(ext_lines), "\n\n".join(sub_lines + subs)]
    out.append('[node name="Stage" type="Node3D" unique_id=%s]' % uid_of(r'\[node name="Stage"'))
    sx, sy, sz = world(*cell(1105, 470))
    out.append('[node name="Player" parent="." unique_id=%s instance=ExtResource("player")]\ntransform = %s'
               % (uid_of(r'\[node name="Player"'), tf(sx, sy, sz)))
    for n in ("CameraRig", "Sun", "WorldEnvironment"):
        out.append(node_block(n))
    out.append('[node name="Sea" type="Node3D" parent="." unique_id=%s]' % uid_of(r'\[node name="Sea"'))
    k = 0
    for iz in range(2):
        for ix in range(3):
            out.append('[node name="SeaWater%d" parent="Sea" unique_id=%d instance=ExtResource("sea_water")]\ntransform = %s'
                       % (k, uid(), tf(10 + ix * 200, 5.16, 30 + iz * 200)))
            k += 1
    out.append('[node name="Foliage" type="GridMap" parent="." unique_id=%s]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)\n'
               'mesh_library = ExtResource("foliage_lib")\ncell_center_y = false\ndata = {\n"cells": PackedInt32Array(%s)\n}'
               % (uid_of(r'\[node name="Foliage"'), pack_cells(m.foliage)))
    out.append('[node name="GridMap" type="Node3D" parent="." unique_id=%s]' % uid_of(r'\[node name="GridMap" type="Node3D"'))
    out.append(node_block("Blocks"))
    out.append('[node name="Objects" type="GridMap" parent="GridMap" unique_id=%s]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.3, 0)\n'
               'mesh_library = ExtResource("object_lib")\ndata = {\n"cells": PackedInt32Array(%s)\n}\nmetadata/_editor_floor_ = Vector3(0, 0, 0)'
               % (uid_of(r'\[node name="Objects"'), pack_cells(m.objects)))
    # cây + nhà + giếng + sạp: một GridMap, gốc item đặt đúng mặt sàn (2h + 1)
    out.append('[node name="MapObjects" type="GridMap" parent="GridMap" unique_id=%s]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)\n'
               'mesh_library = ExtResource("map_objects_lib")\ncell_center_y = false\ndata = {\n"cells": PackedInt32Array(%s)\n}\n'
               'metadata/_editor_floor_ = Vector3(0, 0, 0)'
               % (uid_of(r'\[node name="MapObjects"'), pack_cells(object_cells(m, items))))
    out.append('[node name="World" type="GridMap" parent="GridMap" unique_id=%s]\nmesh_library = ExtResource("world_lib")\ncell_center_y = false\n'
               'data = {\n"cells": PackedInt32Array(%s)\n}\nmetadata/_editor_floor_ = Vector3(0, 0, 0)'
               % (uid_of(r'\[node name="World"'), pack_cells(m.world)))
    vcells = {}
    for (x, z), it in m.village.items():
        vcells[(x, max(0, m.h[z][x]), z)] = (it, m.rng.choice(ROTS))
    out.append('[node name="village_ground" type="GridMap" parent="GridMap" unique_id=%s]\nmesh_library = ExtResource("village_lib")\n'
               'data = {\n"cells": PackedInt32Array(%s)\n}' % (uid_of(r'\[node name="village_ground"'), pack_cells(vcells)))

    # mốc vị trí
    out.append('[node name="Landmarks" type="Node3D" parent="." unique_id=%s]' % uid_of(r'\[node name="Landmarks"'))
    for name, (cx, cz) in LANDMARKS:
        hx = max(0, m.H(int(round(cx)), int(round(cz))))
        px, py, pz = world(cx, cz, hx)
        out.append('[node name="%s" type="Marker3D" parent="Landmarks" unique_id=%d]\ntransform = %s' % (name, uid(), tf(px, py, pz)))
    text = "\n\n".join(s.strip("\n") for s in out if s.strip()) + "\n"
    used = set(re.findall(r'(?:Ext|Sub)Resource\("([^"]+)"\)', text))
    defined = set(re.findall(r'id="([^"]+)"\]', text))
    assert used <= defined, "tham chiếu resource thiếu: %s" % (used - defined)
    out_path.write_text(text, encoding="utf-8")


EXT_RES = [   # (type, path, id) — mọi ext_resource của Wood.tscn
    ("PackedScene", "res://scenes/player/player.tscn", "player"),
    ("PackedScene", "res://scenes/camera/camera_rig.tscn", "camera_rig"),
    ("PackedScene", "res://scenes/objects/sea_water.tscn", "sea_water"),
    ("MeshLibrary", "res://assets/meshes/drought_world.meshlib", "world_lib"),
    ("MeshLibrary", "res://assets/meshes/block_library.meshlib", "block_lib"),
    ("MeshLibrary", "res://assets/meshes/object_library.meshlib", "object_lib"),
    ("MeshLibrary", "res://assets/meshes/foliage_library.meshlib", "foliage_lib"),
    ("MeshLibrary", "res://assets/meshes/village_floor_library.meshlib", "village_lib"),
    ("MeshLibrary", "res://assets/meshes/map_object_library.meshlib", "map_objects_lib"),
]
KNOWN_UID = {
    "res://scenes/player/player.tscn": "uid://bdxjduova28d8",
    "res://scenes/camera/camera_rig.tscn": "uid://b4lo0kcb1anae",
    "res://scenes/objects/sea_water.tscn": "uid://bp16ordsno5cg",
    "res://assets/meshes/drought_world.meshlib": "uid://tlm5aeoib5r0",
    "res://assets/meshes/block_library.meshlib": "uid://b5fe0kjosmo7d",
    "res://assets/meshes/object_library.meshlib": "uid://bq7djra5o7euk",
    "res://assets/meshes/foliage_library.meshlib": "uid://bhl0vcm11v4oo",
    "res://assets/meshes/village_floor_library.meshlib": "uid://7k15rlvgmuvx",
}

# bố cục nhà 2 làng (lấy từ bản dựng tay cũ): (dx, dz m, hướng °)
EAST_COTTAGES = [(-10.2, 2.7, 113), (-2.1, 12.6, 152), (11.2, 9.1, -153), (14.4, -2.9, -90), (-3.2, -12.6, 2)]
WEST_COTTAGES = [(-16.9, 6.7, 89), (-6.5, 17.8, 152), (8.8, 17.6, -178), (20.3, 4.8, -90), (19.2, -10.7, -84),
                 (7.0, -21.2, 4), (-13.3, -21.4, 5)]


LANDMARKS = [
    ("01_LangDong_XuatPhat", cell(1105, 470)),
    ("01_LangDong_DiemNghi", cell(1048, 480)),
    ("02_SuoiKho", cell(900, 522)),
    ("02_C1_DayLeoKho", cell(985, 548)),
    ("03_LangTay", cell(672, 492)),
    ("04_Khu1_RungKhaiThac", cell(425, 505)),
    ("04_HangRe_NhanhBiMat", cell(370, 455)),
    ("04_QuanDoc", cell(455, 430)),
    ("M_OngChua_ToOng", NEST_C),
    ("SC_VuonHoa", GARDEN_C),
    ("05_MocThanh", MT_C),
    ("05_CauVaoThanh", cell(735, 432)),
    ("05_PhucKich_ThoSan", cell(700, 372)),
    ("06_Khu2", cell(735, 248)),
    ("06_DauVet_BaiTro", cell(800, 215)),
    ("06_DauVet_ThanCay", cell(900, 150)),
    ("06_DauVet_TinhThe", cell(620, 205)),
    ("06_NuocSuoiThieng", (SPRING_C[0], SPRING_C[1] + 4)),
    ("07_ChanDoi_GiaoKeo", cell(605, 268)),
    ("08_BeDa_MocHuu", SUMMIT_C),
    ("H_HoCan", HOCAN_C),
    ("H_TinhTheLon", cell(1095, 588)),
]


# ============================================================ preview
def preview(m, path, scale=5):
    from PIL import ImageDraw
    img = Image.new("RGB", (W * scale, H * scale), (36, 84, 120))
    px = img.load()
    for z in range(H):
        for x in range(W):
            h = m.h[z][x]
            if h == RIVER:
                col = (40, 110, 175)
            elif h < 0:
                col = (60, 140, 190) if any(m.H(x + dx, z + dz) >= 0 for dx, dz in DIR4.values()) else (36, 84, 120)
            else:

                col = {"forest": (70, 150, 60), "summit": (120, 190, 90), "garden": (200, 120, 170), "bed": (225, 210, 165),
                       "canyon": (130, 125, 120), "ash": (95, 85, 75), "wither": (150, 160, 70), "town": (200, 175, 120)}.get(m.zone[z][x], (205, 170, 105))
                if m.zone[z][x] in BLENDABLE:
                    col = (70, 150, 60) if m.green[z][x] else (205, 170, 105)
                if (x, z) in m.village:
                    col = (175, 175, 170)
                elif (x, z) in m.path:
                    col = (150, 95, 70)
                col = tuple(max(0, min(255, c + 28 * h - 20)) for c in col)
                if (x, z) in m.wall_cells:
                    col = (110, 60, 40)
            for dz in range(scale):
                for dx in range(scale):
                    px[x * scale + dx, z * scale + dz] = col
    d = ImageDraw.Draw(img)
    for (mesh, x, y, z, yaw, s, col) in m.trees:
        r = TREE_MESH[mesh] * s * 2.2 * scale / 2
        if mesh in DEAD:
            c, r = (70, 45, 25), scale * 0.8
        elif mesh in RED:
            c, r = (190, 40, 30), scale * 1.2
        elif col[0] > 1.5:
            c = (170, 130, 40)
        elif col[0] > 1.2:
            c = (120, 140, 40)
        else:
            c = (25, 90, 30)
        cx, cz = x / 2 * scale, z / 2 * scale
        if mesh in COMMON + PINE:
            r = s * 1.3 / 2 * scale
        d.ellipse([cx - r, cz - r, cx + r, cz + r], fill=c)
    for (x, y, z), _ in m.objects.items():
        d.ellipse([x * scale + 1, z * scale + 1, x * scale + scale - 1, z * scale + scale - 1], fill=(90, 90, 90))
    for (x, y, z), name, rot in m.structures:
        cx, cz = (x + 0.5) * scale, (z + 0.5) * scale
        if name == "Ramp":
            d.rectangle([cx - 7, cz - 7, cx + 7, cz + 7], outline=(255, 255, 0), width=2)
        else:
            d.rectangle([x * scale, z * scale, x * scale + scale - 1, z * scale + scale - 1], fill=(140, 95, 55))
    for name, (cx, cz) in LANDMARKS:
        d.ellipse([cx * scale - 4, cz * scale - 4, cx * scale + 4, cz * scale + 4], outline=(255, 0, 0), width=2)
        d.text((cx * scale + 6, cz * scale - 6), name, fill=(255, 255, 255))
    img.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--scene", default=str(SCENE))
    ap.add_argument("--out", default=None)
    ap.add_argument("--preview", default=None)
    args = ap.parse_args()
    rng = random.Random(SEED)
    m = Map(rng)
    read_maps(m)
    shape_world(m)
    lay_roads(m)
    fix_heights(m)
    plan_ramps(m)
    fix_heights(m)
    compute_blend(m)
    lay_world(m)
    lay_paths(m)
    build_structures(m)
    plan_buildings(m)
    plant_trees(m)
    scatter_small(m)
    src = Path(args.scene).read_text(encoding="utf-8").rstrip("\n") + "\n"
    write_scene(m, src, Path(args.out or args.scene))
    if args.preview:
        preview(m, args.preview)
    print("World %d · Objects %d · Foliage %d · Village %d · Cây %d · Dốc %d · Cầu %d"
          % (len(m.world), len(m.objects), len(m.foliage), len(m.village), len(m.trees),
             len(m.ramps), len(BRIDGES)))


if __name__ == "__main__":
    main()
