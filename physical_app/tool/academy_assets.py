#!/usr/bin/env python3
"""अकादमी पन्ने की APK वाली प्रति: alfa.json और उसकी फ़ोटो assets/alfa/ में (वेबसाइट से, build से पहले)।
ये फ़ाइलें repo में नहीं रखी जातीं: छात्रों की फ़ोटो केवल वेबसाइट और APK में।"""
import json, os, urllib.request
URL = 'https://www.alfaacademy.in/app-data/alfa.json'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'alfa')


def name(url):  # lib/academy.dart का photoName
    h = 0x811C9DC5
    for b in url.encode():
        h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
    return f'p{h:08x}.jpg'


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=40).read()


raw = get(URL)
d = json.loads(raw.decode('utf-8'))
assert d['v'] == 1 and d['contact'] and d['mentor'], 'ढाँचा बदला'
urls = [d['mentor'].get('photo')] + [x.get('photo') for x in d['achievements']] + [x.get('icon') for x in d['apps']]
os.makedirs(OUT, exist_ok=True)
for u in filter(None, urls):
    b = get(u)
    assert 500 < len(b) < 400 * 1024, (u, len(b))
    open(os.path.join(OUT, name(u)), 'wb').write(b)
open(os.path.join(OUT, 'alfa.json'), 'wb').write(raw)
print('ठीक:', len([u for u in urls if u]), 'फ़ोटो')
