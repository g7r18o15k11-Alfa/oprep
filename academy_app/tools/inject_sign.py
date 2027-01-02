#!/usr/bin/env python3
"""खोल-APK में UI (www) + निजी config.js डालकर साइन करना।
उपयोग: inject_sign.py <shell-unsigned.apk> <www-dir> <config.js> <signing-dir> <out.apk>
signing-dir में: alfa-leads.jks, pass.txt, zipalign, lib/apksigner.jar, lib64/"""
import sys, os, zipfile, subprocess, tempfile
shell, www, cfg, sd, out = sys.argv[1:6]
STORE = {".woff2", ".png", ".jpg", ".webp", ".bin"}
tmp = tempfile.mktemp(suffix=".apk"); al = tempfile.mktemp(suffix=".apk")
with zipfile.ZipFile(shell) as zi, zipfile.ZipFile(tmp, "w") as zo:
    for it in zi.infolist():
        n = it.filename
        if n.startswith("assets/www/"): continue
        if n.startswith("lib/x86"): continue   # असली फ़ोन arm के हैं; अधूरे x86 हिस्से से ग़लत लाइब्रेरी चुनी जाती
        if n.startswith("META-INF/") and n.rsplit(".", 1)[-1] in ("SF", "RSA", "DSA", "EC", "MF"): continue
        zo.writestr(it, zi.read(n), compress_type=it.compress_type)
    cnt = 0
    for dp, _, fs in os.walk(www):
        for f in sorted(fs):
            if f == "config.js": continue
            p = os.path.join(dp, f); arc = "assets/www/" + os.path.relpath(p, www).replace(os.sep, "/")
            ct = zipfile.ZIP_STORED if os.path.splitext(f)[1].lower() in STORE else zipfile.ZIP_DEFLATED
            zo.write(p, arc, compress_type=ct); cnt += 1
    zo.write(cfg, "assets/www/config.js", compress_type=zipfile.ZIP_DEFLATED); cnt += 1
env = dict(os.environ, LD_LIBRARY_PATH=os.path.join(sd, "lib64"))
za = os.path.join(sd, "zipalign")   # .so हों तो 16 KB पेज पर; पुराना औज़ार -P न जाने तो 4 KB
p16 = "-P <" in (lambda r: r.stdout + r.stderr)(subprocess.run([za], capture_output=True, text=True, env=env))
subprocess.run([za, *(["-P", "16"] if p16 else ["-p"]), "-f", "4", tmp, al], check=True, env=env)
pw = open(os.path.join(sd, "pass.txt")).read().strip()
subprocess.run(["java", "-jar", os.path.join(sd, "lib", "apksigner.jar"), "sign", "--ks", os.path.join(sd, "alfa-leads.jks"),
                "--ks-key-alias", "alfa", "--ks-pass", "pass:" + pw, "--key-pass", "pass:" + pw, "--out", out, al], check=True)
r = subprocess.run(["java", "-jar", os.path.join(sd, "lib", "apksigner.jar"), "verify", "--print-certs", out], capture_output=True, text=True)
sha1 = [l for l in r.stdout.splitlines() if "SHA-1" in l]
print("files:", cnt, "| verify:", "OK" if r.returncode == 0 else r.stderr, "|", os.path.getsize(out) // 1024, "KB |", sha1[0] if sha1 else "")
os.remove(tmp); os.remove(al)
