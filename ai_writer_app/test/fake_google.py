"""emulator की जाँच के लिए नक़ली Google (होस्ट पर 8793)। /set?k=v से हालत बदलती है; आई हुई आवाज़ out/aayi.aac में। असली AI या पैसा नहीं।"""
import base64, json, sys, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
S = {"heard": "मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो", "pen": "मीटिंग 5 बजे रखो।", "ear_err": 0, "ear_msg": "", "pen_err": 0, "wait": 0, "ears": 0, "pens": 0, "writes": 0, "w_err": 0, "sys": "", "key": "", "url_key": 0, "mime": "", "bytes": 0, "words": ""}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, c, j):
        b = json.dumps(j, ensure_ascii=False).encode()
        try: self.send_response(c); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
        except OSError: pass
    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        if u.path == "/set":
            for k, v in urllib.parse.parse_qsl(u.query, keep_blank_values=True): S[k] = int(v) if v.isdigit() else v
            return self.out(200, S)
        k = self.headers.get("x-goog-api-key", ""); self.out(400, {"error": {"message": "API key not valid"}}) if "GALAT" in k else self.out(200, {"name": u.path})
    def do_POST(self):
        b = json.loads(self.rfile.read(int(self.headers["Content-Length"]))); S["key"] = self.headers.get("x-goog-api-key", ""); S["url_key"] |= "AIza" in self.path
        if "transcribe" in self.path:
            S["ears"] += 1; d = b["contents"][0]["parts"][0]["inlineData"]; a = base64.b64decode(d["data"]); S.update(mime=d["mimeType"], bytes=len(a), words=",".join(b["generationConfig"]["audioTranscriptionConfig"]["customVocabulary"]))
            open(sys.argv[1] + "/aayi.aac", "wb").write(a); time.sleep(S["wait"])
            if S["ear_err"]: return self.out(S["ear_err"], {"error": {"message": S["ear_msg"]}})
            c = {"finishReason": "STOP"}
            if S["heard"]: c["content"] = {"parts": [{"text": S["heard"]}]}
            return self.out(200, {"candidates": [c], "usageMetadata": {"promptTokenCount": 1000, "candidatesTokenCount": 100, "promptTokensDetails": [{"modality": "AUDIO", "tokenCount": 1000}]}})
        if "responseMimeType" not in b["generationConfig"]:                       # Writer अपनी चाबी से
            S["writes"] += 1; S["sys"] = b["systemInstruction"]["parts"][0]["text"][-300:]; t = b["contents"][0]["parts"][0]["text"]; time.sleep(S["wait"])
            if S["w_err"]: return self.out(S["w_err"], {"error": {"message": S["ear_msg"]}})
            return self.out(200, {"candidates": [{"finishReason": "STOP", "content": {"parts": [{"text": "[apni] " + t[6:-7]}]}}], "usageMetadata": {"promptTokenCount": 400, "candidatesTokenCount": 40}})
        S["pens"] += 1
        if S["pen_err"]: return self.out(S["pen_err"], {"error": {"message": "busy"}})
        self.out(200, {"candidates": [{"finishReason": "STOP", "content": {"parts": [{"text": json.dumps({"text": S["pen"]}, ensure_ascii=False)}]}}], "usageMetadata": {"promptTokenCount": 400, "candidatesTokenCount": 40}})
ThreadingHTTPServer(("0.0.0.0", 8793), H).serve_forever()
