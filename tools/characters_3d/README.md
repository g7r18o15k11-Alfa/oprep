# 3D पात्र (Blender, अपने बनाए मॉडल)

सारे पात्र कोड से गढ़े गए हैं (कोई बाहरी मॉडल/एनिमेशन नहीं, इसलिए लाइसेंस का सवाल नहीं)।
`pip install bpy==5.2.6 numpy scipy scikit-image pillow` (Python 3.13), फिर इसी फ़ोल्डर से:

    export PY=python
    L(){ for ((i=0;i<$2;i++)); do echo $1:$i/$2; done; }
    bash go.sh runner  fr/run48   400 400 44 .95 2.35 20 $(L run 48)
    bash go.sh runner  fr/runner  400 400 44 .95 2.35 20 $(L jump 11) $(L stumble 12) $(L idle 12) $(L win 12)
    bash go.sh warrior fr/w2      800 640 38 1.13 4.0667 20 $(L idle 12) $(L attack 15) $(L hurt 10) $(L win 12)
    bash go.sh monster fr/monster 540 480 38 .93 2.65 20 $(L idle 12) $(L attack 14) $(L hurt 10) $(L defeat 14)
    python pack.py                       # -> packages/oprep_arcade/assets/sprites/*.webp + sprite_data.dart
    python gframes.py fr/guru 120 $(seq 0 119)   # गुरुजी, 10 सेकंड

- `sdf.py` गढ़ने का औज़ार, `human.py` चेहरा/हाथ/जूता/कंकाल, `hero.py` धावक + योद्धा, `monster.py` राक्षस (`SKINS` में नया रंग), `guru.py` गुरुजी
- `poses.py` + `anims.py` हरकतें (key pose), `render.py` रोशनी/कैमरा/material
- 4 CPU पर ~8–10 सेकंड प्रति फ़्रेम (चारों साथ)
- असली खेल का वीडियो: `flutter test test/record_3d_demo.dart` (packages/oprep_arcade), फिर `video.py`
