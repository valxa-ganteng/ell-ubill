adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb logcat -c
adb shell monkey -p com.example.ell_ubill -c android.intent.category.LAUNCHER 1
mkdir -p hasil
for t in 20 40 60; do sleep 20; adb exec-out screencap -p > hasil/layar_$t.png; done
adb shell dumpsys webviewupdate | grep -i "current webview" > hasil/webview.txt
adb logcat -d | grep -iE "chromium|console|flutter|cr_" | tail -n 200 > hasil/log.txt
