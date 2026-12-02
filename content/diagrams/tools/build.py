"""Build all OPrep explanation diagrams: SVG -> PNG (rsvg-convert, Mukta) -> WebP.

usage: python3 build.py [id-prefix ...]   (no args = all)
"""
import sys, os, json, subprocess, io
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import lib
import d_bio, d_phy, d_chem, d_geo, d_pol, d_his, d_math, d_rea, d_misc  # noqa: F401  (register)
from checks import CHECKS
from keywords_fix import fix as kwfix, fix_subjects

SRC = os.path.join(ROOT, "src")
IMG = os.path.join(ROOT, "img")


def render(meta):
    d = meta["fn"]()
    svg = d.svg()
    sp = os.path.join(SRC, meta["id"] + ".svg")
    with open(sp, "w", encoding="utf-8") as f:
        f.write(svg)
    png = subprocess.run(["rsvg-convert", "-w", "1080", sp], capture_output=True, check=True).stdout
    im = Image.open(io.BytesIO(png)).convert("RGB")
    out = os.path.join(IMG, meta["id"] + ".webp")
    q = 82
    while True:
        im.save(out, "WEBP", quality=q, method=6)
        if os.path.getsize(out) <= 60_000 or q <= 58:
            break
        q -= 6
    return out, im.size, os.path.getsize(out), q


def main():
    pref = sys.argv[1:]
    ids = [m["id"] for m in lib.REG]
    dup = {i for i in ids if ids.count(i) > 1}
    assert not dup, dup
    for m in lib.REG:
        if pref and not any(m["id"].startswith(p) for p in pref):
            continue
        out, size, nbytes, q = render(m)
        print(f"{m['id']:28s} {size[0]}x{size[1]}  {nbytes/1024:5.1f} KB  q={q}")
    # manifest (always full)
    entries = []
    for m in lib.REG:
        chk = CHECKS.get(m["id"])
        e = {
            "id": m["id"],
            "file": f"img/{m['id']}.webp",
            "src": f"src/{m['id']}.svg",
            "title_hi": m["title_hi"],
            "title_en": m["title_en"],
            "caption_hi": m["caption_hi"],
            "caption_en": m["caption_en"],
            "topics": m.get("topics", []),
            "topics_by_exam": {"sipahi": m.get("topics", []), "daroga": m.get("topics_daroga", [])},
            "keywords_hi": kwfix(m["id"], m["keywords_hi"]),
            "subjects": fix_subjects(m["id"], m["subjects"]),
            "source": "original",
            "licence": "Original work by ALFA Academy / OPrep (no third-party image used)",
            "checked": bool(chk),
            "check_note": chk or None,
        }
        p = os.path.join(ROOT, e["file"])
        if os.path.exists(p):
            with Image.open(p) as im:
                e["width"], e["height"] = im.size
            e["bytes"] = os.path.getsize(p)
        entries.append(e)
    with open(os.path.join(ROOT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"version": 1, "updated": "2026-11-29", "count": len(entries),
                   "match_rule": "attach if question.topic in topics_by_exam[question.exam], or if question.subject is in subjects "
                                 "AND >=2 distinct keywords_hi occur in q_hi+options_hi+exp_hi (longest first, blank each hit; see README)",
                   "diagrams": entries}, f, ensure_ascii=False, indent=1)
    print("manifest:", len(entries))


if __name__ == "__main__":
    main()
