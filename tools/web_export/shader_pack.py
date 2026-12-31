"""Gói nguồn shader cho shader_warm.js: đọc, gộp thêm, ghi (shaders.json.gz).

Trong gói còn có kiểu hiệu ứng của từng khu ("kinds": {khu: [kiểu]}), cho scripts/utils/effect_kinds.gd."""
import gzip
import json
import os
import sys

# n: số bản game cần cùng lúc (không ghi khi 1). z: các khu dùng tới (không ghi khi chưa biết).
# u: các khu của gói điện thoại thật sự vẽ tới nó (Godot dựng nhiều bản hơn số bản nó vẽ).


def _extra(p):
    return dict({"n": p["n"]} if p.get("n", 1) > 1 else {}, **{k: p[k] for k in ("z", "u") if p.get(k)})


PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "shaders.json.gz")


def _read(path):
    if not os.path.exists(path):
        return {"lines": [], "programs": []}
    with gzip.open(path, "rb") as f:
        return json.loads(f.read())


def load_kinds(path=PATH):
    return _read(path).get("kinds", {})


def add_kinds(zone, kinds, path=PATH):
    """Ghi thêm kiểu hiệu ứng khu này dùng. Trả về số kiểu mới."""
    known = load_kinds(path)
    fresh = [k for k in dict.fromkeys(kinds) if k not in known.get(zone, [])]
    if fresh:
        known[zone] = known.get(zone, []) + fresh
        save(load(path), path, known)
    return len(fresh)


def load(path=PATH):
    data = _read(path)
    lines = data["lines"]
    return [dict({"s": [[kind, "\n".join(lines[i] for i in ids)] for kind, ids in p["s"]], "a": p["a"], "v": p["v"]},
                 **_extra(p))
            for p in data["programs"]]


def save(programs, path=PATH, kinds=None):
    """kinds: bỏ trống thì giữ các kiểu hiệu ứng đang có trong file."""
    kinds = load_kinds(path) if kinds is None else kinds
    lines, at, out = [], {}, []
    for p in programs:
        shaders = []
        for kind, text in p["s"]:
            ids = []
            for line in text.split("\n"):
                if line not in at:
                    at[line] = len(lines)
                    lines.append(line)
                ids.append(at[line])
            shaders.append([kind, ids])
        out.append(dict({"s": shaders, "a": p["a"], "v": p["v"]}, **_extra(p)))
    data = dict({"lines": lines, "programs": out}, **({"kinds": kinds} if kinds else {}))
    raw = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode("utf8")
    with open(path + ".tmp", "wb") as f:
        f.write(gzip.compress(raw, 9, mtime=0))
    os.replace(path + ".tmp", path)


def _key(p):
    return json.dumps([p["s"], p["a"], p["v"]])


def add(new, path=PATH):
    """Gộp các chương trình chưa có, giữ thứ tự gặp (menu trước, map sau). n: số bản game cần cùng lúc; trùng thì giữ n
    lớn nhất. z: khu dùng tới; trùng thì gộp. Trả về số chương trình thêm mới, cần thêm bản hoặc thêm khu."""
    programs = load(path)
    index = {_key(p): p for p in programs}
    changed = set()
    for p in new:
        key, n = _key(p), int(p.get("n", 1))
        old = index.get(key)
        if old is None:
            old = index[key] = {"s": p["s"], "a": p["a"], "v": p["v"]}
            programs.append(old)
            changed.add(key)
        if n > old.get("n", 1):
            old["n"] = n
            changed.add(key)
        for field in ("z", "u"):
            for zone in p.get(field) or []:
                if zone not in old.get(field, []):
                    old[field] = old.get(field, []) + [zone]
                    changed.add(key)
    if changed:
        save(programs, path)
    return len(changed)


def drop_undrawn(path=PATH):
    """Bỏ những shader gói điện thoại dựng mà không vẽ, ở các khu đã ghi u. Trả về số shader đã bỏ khỏi gói."""
    programs = load(path)
    recorded = {zone for p in programs for zone in p.get("u", [])}
    kept = []
    for p in programs:
        had = bool(p.get("z") or p.get("u"))
        p["z"] = [z for z in p.get("z", []) if z not in recorded]
        if p["z"] or p.get("u") or not had:
            kept.append({k: v for k, v in p.items() if k != "z" or v})
    save(kept, path)
    return len(programs) - len(kept)


def forget_mobile(path=PATH):
    """Bỏ phần đã học của gói điện thoại (khu kèm "!"): kiểu hiệu ứng, và những shader chỉ gói ấy dùng. Trả về số shader đã bỏ."""
    kept, dropped = [], 0
    for p in load(path):
        if p.pop("u", None) or p.get("z"):
            zones = [z for z in p.get("z", []) if not z.endswith("!")]
            if not zones:
                dropped += 1
                continue
            p["z"] = zones
        kept.append(p)
    save(kept, path, {})
    return dropped


if __name__ == "__main__":
    # Sau khi chơi thử hết các khu của gói điện thoại: python tools/web_export/shader_pack.py gon
    if sys.argv[1:] == ["gon"]:
        print("Đã bỏ %d shader gói điện thoại dựng mà không vẽ" % drop_undrawn())
        sys.exit()
    # Chạy sau khi đổi thiết lập đồ họa của gói điện thoại, rồi chơi thử lại gói ấy qua serve.py (thêm ?ban=mobile).
    print("Đã bỏ %d shader chỉ gói điện thoại dùng" % forget_mobile())
