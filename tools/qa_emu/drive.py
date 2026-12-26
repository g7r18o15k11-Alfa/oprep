"""flow_test.dart चलाना और हर "QA SHOT" पर दो तस्वीरें लेना: फ़ोन की स्क्रीन (adb) और ऐप के अंदर वाली।"""
import subprocess
import sys

OUT = sys.argv[1]
cmd = sys.argv[2:]
log = open(f"{OUT}/flow.log", "w", encoding="utf-8")
p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
for line in p.stdout:
    log.write(line)
    log.flush()
    if "QA " in line or "rror" in line:
        print(line.rstrip(), flush=True)
    if "QA SHOT " in line:
        name, path = line.split("QA SHOT ", 1)[1].split()[:2]
        with open(f"{OUT}/{name}.screen.png", "wb") as f:
            subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)
        if path.startswith("/"):
            subprocess.run(["adb", "pull", f"{path}/{name}.png", f"{OUT}/{name}.app.png"], capture_output=True, timeout=60)
sys.exit(p.wait())
