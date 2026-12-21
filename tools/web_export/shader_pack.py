"""Gói nguồn shader cho shader_warm.js: đọc, gộp thêm, ghi (shaders.json.gz)."""
import gzip
import json
import os

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "shaders.json.gz")


def load(path=PATH):
    if not os.path.exists(path):
        return []
    data = json.loads(gzip.open(path, "rb").read())
    lines = data["lines"]
    return [dict({"s": [[kind, "\n".join(lines[i] for i in ids)] for kind, ids in p["s"]], "a": p["a"], "v": p["v"]},
                 **({"n": p["n"]} if p.get("n", 1) > 1 else {}))
            for p in data["programs"]]


def save(programs, path=PATH):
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
        out.append(dict({"s": shaders, "a": p["a"], "v": p["v"]}, **({"n": p["n"]} if p.get("n", 1) > 1 else {})))
    raw = json.dumps({"lines": lines, "programs": out}, ensure_ascii=False, separators=(",", ":")).encode("utf8")
    with open(path + ".tmp", "wb") as f:
        f.write(gzip.compress(raw, 9, mtime=0))
    os.replace(path + ".tmp", path)


def _key(p):
    return json.dumps([p["s"], p["a"], p["v"]])


def add(new, path=PATH):
    """Gộp các chương trình chưa có, giữ thứ tự gặp (menu trước, map sau). n: số bản game cần cùng lúc; trùng thì giữ n
    lớn nhất. Trả về số chương trình thêm mới hoặc cần thêm bản."""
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
    if changed:
        save(programs, path)
    return len(changed)
