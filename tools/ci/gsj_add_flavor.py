#!/usr/bin/env python3
"""google-services.json में माँगे गए flavor का package न हो तो उसे जोड़ना (केवल CI में, फ़ाइल repo में नहीं जाती)।

क्यों: GOOGLE_SERVICES_JSON_BASE64 Secret में कभी-कभी केवल in.oprep.app वाली फ़ाइल रहती है। तीनों ऐप एक ही
Firebase project (oprep-c9bea) में हैं और एक ही API key इस्तेमाल करते हैं, इसलिए key Secret वाली फ़ाइल से ली
जाती है; यहाँ केवल सार्वजनिक पहचानें हैं (app-id, OAuth client-id, upload key का SHA-1), जो हर APK में वैसे भी
दिखती हैं। स्थायी इलाज: Firebase कंसोल से तीनों ऐप वाली पूरी फ़ाइल उतारकर Secret में रखना।

चलाना: python3 tools/ci/gsj_add_flavor.py <google-services.json> <package>
"""
import hashlib
import json
import sys

PROJECT_NUMBER = "260367280002"
WEB_CLIENT = "260367280002-afcovcu9q1ire4sksp5466lblck45f0f.apps.googleusercontent.com"
UPLOAD_SHA1 = "09ce84e0008b83cd44cb3658ddff542bba928659"
KEY_SHA256_19DEC = "b7bb46248644cd7fb016790fd9af3671fad30dccc0192eb3c17ac6a719f3ef20"
KNOWN = {
    "in.alfaacademy.oprep.direct": (
        "1:260367280002:android:d6320c1b72e864398f119b",
        "260367280002-4760achl939ds5d5eo7mel7om5kiqi0q.apps.googleusercontent.com",
    ),
}


def main() -> int:
    path, pkg = sys.argv[1], sys.argv[2]
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
    have = [c["client_info"]["android_client_info"]["package_name"] for c in d["client"]]
    if pkg in have:
        print(f"google-services.json में {pkg} पहले से है")
        return 0
    if pkg not in KNOWN:
        print(f"::error::google-services.json में {pkg} नहीं है और इसकी app-id यहाँ दर्ज नहीं (Secret पूरा कीजिए)")
        return 1
    if d["project_info"].get("project_number") != PROJECT_NUMBER:
        print("::error::google-services.json किसी और Firebase project की है; package नहीं जोड़ा")
        return 1
    keys = {k["current_key"] for c in d["client"] for k in c.get("api_key", [])}
    if len(keys) != 1:
        print("::error::google-services.json में API key एक नहीं है; package नहीं जोड़ा")
        return 1
    # 19 दिसं की पूरी फ़ाइल वाली key का sha256 (key नहीं): वही key हो तो जोड़ी गई पंक्ति मूल जैसी ही बनती है।
    same = hashlib.sha256(next(iter(keys)).encode()).hexdigest() == KEY_SHA256_19DEC
    print("GSJ-key 19 दिसं की फ़ाइल जैसी:", same)
    app_id, android_client = KNOWN[pkg]
    web = {"client_id": WEB_CLIENT, "client_type": 3}
    d["client"].append({
        "client_info": {"mobilesdk_app_id": app_id, "android_client_info": {"package_name": pkg}},
        "oauth_client": [
            {"client_id": android_client, "client_type": 1,
             "android_info": {"package_name": pkg, "certificate_hash": UPLOAD_SHA1}},
            web,
        ],
        "api_key": [{"current_key": keys.pop()}],
        "services": {"appinvite_service": {"other_platform_oauth_client": [web]}},
    })
    with open(path, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2)
    print(f"::warning::Secret वाली google-services.json में {pkg} नहीं था; CI ने उसकी दर्ज app-id से जोड़ा। "
          "Firebase कंसोल से तीनों ऐप वाली पूरी फ़ाइल Secret में रखिए।")
    return 0


if __name__ == "__main__":
    sys.exit(main())
