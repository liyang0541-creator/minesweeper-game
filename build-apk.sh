#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ANDROID_SDK_ROOT=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}

if [ -z "${JAVA_HOME:-}" ] || [ -z "$ANDROID_SDK_ROOT" ]; then
    echo "Set JAVA_HOME and ANDROID_SDK_ROOT before building." >&2
    exit 1
fi

BUILD_TOOLS="$ANDROID_SDK_ROOT/build-tools/35.0.0"
ANDROID_JAR="$ANDROID_SDK_ROOT/platforms/android-35/android.jar"
APP_DIR="$ROOT_DIR/android-app"
BUILD_DIR="$ROOT_DIR/android-build"
OUTPUT_APK="$ROOT_DIR/扫雷行动-debug.apk"
KEYSTORE="$APP_DIR/debug.keystore"

export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

mkdir -p "$APP_DIR/assets/assets" "$BUILD_DIR/classes" "$BUILD_DIR/dex" "$BUILD_DIR/res"
cp "$ROOT_DIR/index.html" "$APP_DIR/assets/index.html"
cp "$ROOT_DIR/assets/mine-cat.png" "$APP_DIR/assets/assets/mine-cat.png"
cp "$ROOT_DIR/assets/witch-laugh.mp3" "$APP_DIR/assets/assets/witch-laugh.mp3"
cp "$ROOT_DIR/assets/mine-marker.jpg" "$APP_DIR/assets/assets/mine-marker.jpg"

"$BUILD_TOOLS/aapt2" compile --dir "$APP_DIR/res" -o "$BUILD_DIR/res/resources.zip"
"$BUILD_TOOLS/aapt2" link \
    -o "$BUILD_DIR/resources.apk" \
    -I "$ANDROID_JAR" \
    --manifest "$APP_DIR/AndroidManifest.xml" \
    --min-sdk-version 23 \
    --target-sdk-version 35 \
    --version-code 2 \
    --version-name 1.1 \
    -A "$APP_DIR/assets" \
    "$BUILD_DIR/res/resources.zip"

"$JAVA_HOME/bin/javac" \
    -source 8 \
    -target 8 \
    -classpath "$ANDROID_JAR" \
    -d "$BUILD_DIR/classes" \
    "$APP_DIR/src/com/example/minesweeper/MainActivity.java"

"$BUILD_TOOLS/d8" \
    --lib "$ANDROID_JAR" \
    --min-api 23 \
    --output "$BUILD_DIR/dex" \
    "$BUILD_DIR/classes/com/example/minesweeper/MainActivity.class"

cp "$BUILD_DIR/resources.apk" "$BUILD_DIR/unsigned.apk"
(cd "$BUILD_DIR/dex" && zip -q -u "$BUILD_DIR/unsigned.apk" classes.dex)
"$BUILD_TOOLS/zipalign" -f 4 "$BUILD_DIR/unsigned.apk" "$BUILD_DIR/aligned.apk"

if [ ! -f "$KEYSTORE" ]; then
    "$JAVA_HOME/bin/keytool" -genkeypair \
        -keystore "$KEYSTORE" \
        -storepass android \
        -keypass android \
        -alias androiddebugkey \
        -dname "CN=Android Debug,O=Android,C=US" \
        -keyalg RSA \
        -keysize 2048 \
        -validity 10000
fi

"$BUILD_TOOLS/apksigner" sign \
    --ks "$KEYSTORE" \
    --ks-pass pass:android \
    --key-pass pass:android \
    --out "$OUTPUT_APK" \
    "$BUILD_DIR/aligned.apk"

"$BUILD_TOOLS/apksigner" verify --verbose "$OUTPUT_APK"
echo "APK created: $OUTPUT_APK"
