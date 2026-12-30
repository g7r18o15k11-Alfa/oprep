#!/usr/bin/env python3
"""संस्करण की एक ही जगह: apps/<id>.json
  stamp.py <id> --www <www>                      about.js + about-data.js को www में रखता है
  stamp.py <id> --config <config.js>             वही दोनों निजी config.js के अंत में (ALFA फ़ोन: www सार्वजनिक repo से बनता है)
  stamp.py <id> --shell <in.apk> --out <out.apk> खोल के असली manifest में वही versionName/versionCode लिखता है (हस्ताक्षर से पहले)
  stamp.py <id> --check <apk>                    APK का manifest और अंदर का पन्ना, दोनों का मेल; अंतर हो तो रुकता है
खोल gradle से नए संस्करण का बना हो तो --shell की ज़रूरत नहीं।"""
import sys, os, json, re, struct, zipfile, argparse, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
VC, VN = 0x0101021b, 0x0101021c

def load(i):
    p = i if i.endswith(".json") else os.path.join(HERE, "apps", i + ".json")
    d = json.load(open(p, encoding="utf-8")); g = d["log"][0]
    assert re.fullmatch(r"\d+\.\d+(\.\d+)?", g["v"]) and isinstance(g["code"], int), "log[0] में v और code चाहिए"
    pairs = [d["name"]] + [f["h"] for f in d["feat"]] + [x for f in d["feat"] for x in f["l"]] + [x for l in d["log"] for x in l["new"]]
    assert all(isinstance(x, list) and x[2:] in ([], [1]) and len(x) >= 2 and all(isinstance(s, str) and s.strip() for s in x[:2]) for x in pairs), "हर पंक्ति [हिंदी, English] या [हिंदी, English, 1] (1 = केवल मालिक को) हो"
    for l in d["log"]: assert re.fullmatch(r"\d{4}-\d\d-\d\d", l["d"]) and l["new"], l
    k = [l["d"] for l in d["log"]]; assert k == sorted(k, reverse=True), "log में नया ऊपर"
    return d

def data_js(d):
    g = d["log"][0]
    o = dict(name=d["name"], v=g["v"], code=g["code"], feat=d["feat"], log=[{k: l[k] for k in ("v", "d", "new")} for l in d["log"]])
    return "window.ALFA_ABOUT=" + json.dumps(o, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/") + ";\n"

# ---- Android का binary manifest ----
def pool(b, o):
    t, hs, sz, n, ns, fl, ss, st = struct.unpack_from("<HHIIIIII", b, o); assert t == 1 and hs == 28, "string pool नहीं"
    off = struct.unpack_from("<%dI" % n, b, o + hs); u8 = bool(fl & 0x100); out = []
    for x in off:
        p = o + ss + x
        if u8:
            p += 2 if b[p] & 0x80 else 1
            l = b[p]; p += 1
            if l & 0x80: l = (l & 0x7f) << 8 | b[p]; p += 1
            out.append(b[p:p + l].decode("utf-8", "surrogatepass"))
        else:
            l, = struct.unpack_from("<H", b, p); p += 2
            if l & 0x8000: l = (l & 0x7fff) << 16 | struct.unpack_from("<H", b, p)[0]; p += 2
            out.append(b[p:p + 2 * l].decode("utf-16-le"))
    return out, u8

def attrs(b):
    """पहले <manifest> टैग के versionCode, versionName की जगहें"""
    assert struct.unpack_from("<HHI", b, 0) == (3, 8, len(b)), "binary XML नहीं"
    o, S, R, f = 8, None, [], {}
    while o < len(b):
        t, hs, sz = struct.unpack_from("<HHI", b, o)
        if t == 1: S = pool(b, o) + (o, sz)
        elif t == 0x180: R = struct.unpack_from("<%dI" % ((sz - hs) // 4), b, o + hs)
        elif t == 0x102:
            e = o + hs; _, nm, a0, asz, an = struct.unpack_from("<IIHHH", b, e); assert S[0][nm] == "manifest"
            for i in range(an):
                a = e + a0 + i * asz; ni = struct.unpack_from("<I", b, a + 4)[0]
                if ni < len(R) and R[ni] in (VC, VN): f[R[ni]] = a
            return S, f
        o += sz
    raise SystemExit("<manifest> नहीं मिला")

def read(b):
    S, f = attrs(b)
    return S[0][struct.unpack_from("<I", b, f[VN] + 16)[0]], struct.unpack_from("<I", b, f[VC] + 16)[0]

def write(b, name, code):
    (strs, u8, po, psz), f = attrs(b); b = bytearray(b)
    assert b[f[VC] + 15] in (0x10, 0x11) and b[f[VN] + 15] == 3, "versionCode/Name किसी resource से आते हैं"
    struct.pack_into("<I", b, f[VC] + 16, code)
    n = len(strs); struct.pack_into("<I", b, f[VN] + 8, n); struct.pack_into("<I", b, f[VN] + 16, n)   # नया पाठ pool के अंत में
    _, hs, _, _, ns, fl, ss, st = struct.unpack_from("<HHIIIIII", b, po); assert ns == 0 and st == 0
    e = name.encode()
    body = bytes(b[po + ss:po + psz]); at = len(body)
    body += (bytes([len(name), len(e)]) + e + b"\0") if u8 else struct.pack("<H", len(name)) + name.encode("utf-16-le") + b"\0\0"
    body += b"\0" * (-len(body) % 4)
    offs = bytes(b[po + hs:po + hs + 4 * n]) + struct.pack("<I", at); gap = bytes(b[po + hs + 4 * n:po + ss])
    new = struct.pack("<HHIIIIII", 1, hs, hs + len(offs) + len(gap) + len(body), n + 1, 0, fl & ~1, hs + len(offs) + len(gap), 0) + offs + gap + body   # sorted का निशान हटा
    r = bytes(b[:po]) + new + bytes(b[po + psz:]); r = r[:4] + struct.pack("<I", len(r)) + r[8:]
    S2, _ = attrs(r); assert S2[0] == strs + [name] and read(r) == (name, code)
    return r

MARK = "/*ALFA-ABOUT*/"
def ABOUT(): return open(os.path.join(HERE, "about.js"), encoding="utf-8").read()
def block(js): return MARK + "\n" + js + ABOUT()

def main():
    p = argparse.ArgumentParser(); p.add_argument("id"); p.add_argument("--www"); p.add_argument("--shell"); p.add_argument("--out"); p.add_argument("--check"); p.add_argument("--config"); a = p.parse_args()
    d = load(a.id); g = d["log"][0]; js = data_js(d)
    if a.www:
        shutil.copyfile(os.path.join(HERE, "about.js"), os.path.join(a.www, "about.js"))
        open(os.path.join(a.www, "about-data.js"), "w", encoding="utf-8").write(js); print("www में रखा:", g["v"], g["code"])
    if a.config:                                            # जिस ऐप का पन्ना सार्वजनिक repo से बनता है: सब निजी config.js के अंत में
        c = open(a.config, encoding="utf-8").read().split(MARK)[0].rstrip("\n") + "\n"
        open(a.config, "w", encoding="utf-8").write(c + block(js)); print("config में रखा:", g["v"], g["code"])
    if a.shell:
        assert a.out and not os.path.exists(a.out), "--out नई फ़ाइल दें"
        with zipfile.ZipFile(a.shell) as zi, zipfile.ZipFile(a.out, "w") as zo:
            for it in zi.infolist():
                x = zi.read(it.filename)
                if it.filename == "AndroidManifest.xml":
                    o = read(x); assert g["code"] >= o[1], "versionCode घट नहीं सकता"; x = write(x, g["v"], g["code"]); print("manifest:", o, "->", read(x))
                zo.writestr(it, x, compress_type=it.compress_type)
    if a.check:
        with zipfile.ZipFile(a.check) as z:
            m = read(z.read("AndroidManifest.xml")); assert m == (g["v"], g["code"]), "manifest %s, पर JSON %s" % (m, (g["v"], g["code"]))
            if "assets/www/about.js" in z.namelist():
                assert z.read("assets/www/about-data.js").decode() == js, "about-data.js पुराना है"
                assert z.read("assets/www/about.js").decode() == ABOUT(), "about.js पुराना है"
            else: assert z.read("assets/www/config.js").decode().endswith(block(js)), "config.js वाला पन्ना पुराना है"
        print("✅ मेल:", d["name"][0], m)
if __name__ == "__main__": main()
