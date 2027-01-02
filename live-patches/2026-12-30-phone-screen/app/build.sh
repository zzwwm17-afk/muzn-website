#!/bin/bash
# بناء التطبيق بأدوات أندرويد الرسمية وحدها، دون أي مكتبة خارجية. ANDROID_HOME و KEYSTORE و KEYPASS مطلوبة
set -euo pipefail; cd "$(dirname "$0")"; BT=$ANDROID_HOME/build-tools/35.0.0; J=$ANDROID_HOME/platforms/android-35/android.jar; rm -rf out; mkdir -p out/gen out/cls out/dex
$BT/aapt2 compile --dir res -o out/res.zip; $BT/aapt2 link -o out/a.apk -I $J --manifest AndroidManifest.xml --java out/gen out/res.zip
javac -encoding UTF-8 -source 8 -target 8 -bootclasspath $J -cp $J:$BT/core-lambda-stubs.jar -Xlint:-options -d out/cls $(find src out/gen -name '*.java')
$BT/d8 --release --min-api 26 --lib $J --output out/dex $(find out/cls -name '*.class'); (cd out/dex && zip -q ../a.apk classes.dex)
$BT/zipalign -f 4 out/a.apk out/b.apk; $BT/apksigner sign --ks "$KEYSTORE" --ks-pass env:KEYPASS --out out/maeen-screen.apk out/b.apk; $BT/apksigner verify --print-certs out/maeen-screen.apk | head -2; ls -l out/maeen-screen.apk
