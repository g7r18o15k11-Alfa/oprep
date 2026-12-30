#!/bin/bash
# पुराना खोल लगाओ, उसी के ऊपर नए संस्करण वाला; संस्करण बदले, ऐप खुले और बंद न हो
set -e
for n in leads studio unlocker; do p=in.alfaacademy.$n
  adb install apk/$n.u.apk; adb shell dumpsys package $p | grep -m2 'versionCode\|versionName'
  adb install -r apk/$n.s.apk; adb shell dumpsys package $p | grep 'versionName=9.8.7'; adb shell dumpsys package $p | grep 'versionCode=987'
  adb logcat -c; adb shell monkey -p $p -c android.intent.category.LAUNCHER 1; sleep 8
  adb shell pidof $p || { adb logcat -d | tail -80; exit 1; }
  if adb logcat -d | grep "FATAL EXCEPTION"; then exit 1; fi
  echo "ठीक: $n"
done
