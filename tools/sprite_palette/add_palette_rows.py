#!/usr/bin/env python3
"""Thêm hàng màu biến thể vào palette.png (vd. bọ cạp nổi điên): cùng sheet, chỉ khác bảng màu.

    python tools/sprite_palette/add_palette_rows.py tools/sprite_palette/jobs/scorpion.json

Chạy SAU convert.ps1 (convert.ps1 ghi lại palette.png chỉ với các hàng gốc). Chạy lại lần hai không đổi gì thêm.
Job: "recolors" là danh sách biến thể, mỗi cái ghi "màu gốc": "màu mới" (hex) theo hàng 0, nối sau "rows" hàng gốc.
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def rgb(h):
    return tuple(bytes.fromhex(h))


def main(job_path):
    job = json.load(open(job_path, encoding="utf8"))
    path = os.path.join(ROOT, *job["palette"][6:].split("/"))
    old = Image.open(path).convert("RGBA")
    rows, variants = job["rows"], job["recolors"]
    out = Image.new("RGBA", (256, rows + len(variants)))
    out.paste(old.crop((0, 0, 256, rows)), (0, 0))
    for i, colors in enumerate(variants):
        for x in range(256):
            r, g, b, a = old.getpixel((x, 0))
            if a == 0:
                continue
            key = "%02x%02x%02x" % (r, g, b)
            if key not in colors:
                sys.exit("%s: biến thể %d thiếu màu %s" % (job_path, i, key))
            out.putpixel((x, rows + i), rgb(colors[key]) + (255,))
    out.save(path)
    print("%s: %d hàng" % (job["palette"], out.height))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main(sys.argv[1])
