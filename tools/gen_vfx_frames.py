"""Sinh SpriteFrames (.tres) cho sprite sheet VFX từ file meta của tool art.

Dùng:
  1. Chạy tool art để có meta:  python lp_detail.py <thư mục tạm>   (tạo moc_sheets_v3.json)
  2. python tools/gen_vfx_frames.py <moc_sheets_v3.json> assets/vfx/moc

Sheet: frame cách 4 px, mỗi hàng một animation, mỗi hàng một cỡ frame.
Tên animation đặt theo bảng NAMES (khớp code skill trong scenes/skills/). Thêm skill → thêm vào bảng.
"""
import json, sys, os

NAMES = {
    "MOC-00": ["cast", "fly", "hit", "thorn"],
    "MOC-01": ["lash", "lash_hit", "retract", "hit_leaves", "wrap", "pull"],
    "MOC-02": ["telegraph", "rise", "hold", "wither", "leech"],
    "MOC-04": ["throw", "place", "idle", "trigger", "stuck"],
    "MOC-09": ["crack", "rise", "hit", "hold", "sink", "pillar"],
}
LOOP = {"fly", "thorn", "wrap", "telegraph", "hold", "leech", "idle", "stuck"}
GAP = 4

def build(code, rows, out_dir):
    d = os.path.join(out_dir, code)
    res_dir = "res://" + d.replace("\\", "/").lstrip("./")
    subs, anims, n = [], [], 0
    for name, row in zip(NAMES[code], rows):
        w, h, y, fps = row["w"], row["h"], row["y"], row["fps"]
        frames = []
        for i in range(row["frames"]):
            n += 1
            x = GAP + i * (w + GAP)
            subs.append(f'[sub_resource type="AtlasTexture" id="At_{n}"]\natlas = ExtResource("1_sheet")\n'
                        f'region = Rect2({x}, {y}, {w}, {h})\n')
            frames.append(f'{{\n"duration": 1.0,\n"texture": SubResource("At_{n}")\n}}')
        anims.append(f'{{\n"frames": [{", ".join(frames)}],\n"loop": {"true" if name in LOOP else "false"},\n'
                     f'"name": &"{name}",\n"speed": {float(fps)}\n}}')
    txt = (f'[gd_resource type="SpriteFrames" format=3]\n\n'
           f'[ext_resource type="Texture2D" path="{res_dir}/{code}_sheet.png" id="1_sheet"]\n\n'
           + "\n".join(subs) + "\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
    with open(os.path.join(d, f"{code}_frames.tres"), "w", encoding="utf-8") as f:
        f.write(txt)
    print(code, "->", os.path.join(d, f"{code}_frames.tres"))

if __name__ == "__main__":
    meta_path, out_dir = sys.argv[1], sys.argv[2]
    for m in json.load(open(meta_path, encoding="utf-8")):
        if m["code"] in NAMES:
            build(m["code"], m["rows"], out_dir)
