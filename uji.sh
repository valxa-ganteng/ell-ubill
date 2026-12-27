adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell settings put global hide_error_dialogs 1
mkdir -p hasil
adb logcat -c
adb shell monkey -p com.example.ell_ubill -c android.intent.category.LAUNCHER 1
sleep 50; adb exec-out screencap -p > hasil/a_beranda.png
adb shell input tap 540 648; sleep 6
adb shell input text "lofi%smusic"; sleep 2
adb shell input keyevent 66; sleep 25
adb exec-out screencap -p > hasil/b_cari.png
adb shell input tap 540 700; sleep 45
adb exec-out screencap -p > hasil/c_pilih.png
sleep 60; adb exec-out screencap -p > hasil/d_lama.png
adb logcat -d | grep -E "E/flutter|I/flutter|chromium.*CONSOLE|AndroidRuntime" | tail -n 80 > hasil/log.txt
true
