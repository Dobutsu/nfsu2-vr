#!/bin/bash
# Builds the official NFSU2 VR Quest APK (0.7.2-dev, dev-2026-11-10-r3) with our SDL2: lg4ff HIDAPI
# driver for the Logitech G29 / G923 (PS/PC), patches/sdl2-g923-lg4ff.diff on SDL release-2.32.10,
# the same SDL release and configuration the official build uses, and the app's Java from this repo
# (classes4.dex, built by build-java.sh: repack-tolerant importer). Only lib/arm64-v8a/libSDL2.so and
# classes4.dex change; every other APK entry stays byte-identical.
# Output: build/wheel/NFSU2VR-wheel.apk, signed with ~/.android/wheelvr-debug.keystore (not the official
# certificate: an installed official APK has to be uninstalled first, which removes its imported data).
# Run it through ~/orca/projects/mac-build-lock.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
W="$ROOT/build/wheel"
TAG=dev-2026-11-10-r3
APK_NAME="NFSU2VR-Quest3-$TAG.apk"
APK_SHA=542c146a4abf638f9103fa437d1ebf91531df225135f9392d38827a722b25e27
SRC_APK="$ROOT/build/release/$APK_NAME"
SDL2="$W/SDL2"
SDL_REV=5d249570393f7a37e037abf22cd6012a4cc56a71
SDK="$HOME/Library/Android/sdk"
NDK="$SDK/ndk/29.0.14206865"
BT="$SDK/build-tools/35.0.0"
LLVM="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin"
export JAVA_HOME=/opt/homebrew/opt/openjdk@17
export PATH="$JAVA_HOME/bin:$PATH"
KS="$HOME/.android/wheelvr-debug.keystore"
mkdir -p "$W" "$(dirname "$SRC_APK")"

echo "== official APK"
if [ ! -f "$SRC_APK" ]; then
  gh release download "$TAG" -R DR-89/nfsu2-vr -p "$APK_NAME" -D "$(dirname "$SRC_APK")"
fi
echo "$APK_SHA  $SRC_APK" | shasum -a 256 -c - >/dev/null

echo "== SDL2 $SDL_REV + patches/sdl2-g923-lg4ff.diff"
if [ ! -d "$SDL2/.git" ]; then
  git clone -q --depth 1 --branch release-2.32.10 https://github.com/libsdl-org/SDL.git "$SDL2"
fi
[ "$(git -C "$SDL2" rev-parse HEAD)" = "$SDL_REV" ] || { echo "SDL2 revision mismatch" >&2; exit 1; }
# Reset to the release, then apply the current patch, so the build always matches the file in the repo
git -C "$SDL2" checkout -q -- . && git -C "$SDL2" clean -qfd -e build-android
git -C "$SDL2" apply "$ROOT/patches/sdl2-g923-lg4ff.diff"
if [ ! -f "$SDL2/build-android/build.ninja" ]; then
  cmake -S "$SDL2" -B "$SDL2/build-android" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-30 -DANDROID_STL=c++_shared \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST=OFF >/dev/null
fi
cmake --build "$SDL2/build-android" >/dev/null

echo "== app Java (classes4.dex)"
rm -rf "$W/stage" && mkdir -p "$W/stage/lib/arm64-v8a"
"$ROOT/tools/nfsu2-wheel/build-java.sh" "$SRC_APK" "$W/stage/classes4.dex"

echo "== swap libSDL2.so and classes4.dex"
"$LLVM/llvm-strip" --strip-unneeded -o "$W/stage/lib/arm64-v8a/libSDL2.so" "$SDL2/build-android/libSDL2.so"
cp "$SRC_APK" "$W/unsigned.apk"
zip -q -d "$W/unsigned.apk" 'META-INF/*' lib/arm64-v8a/libSDL2.so classes4.dex
(cd "$W/stage" && zip -q -X "$W/unsigned.apk" classes4.dex && zip -q -X -0 "$W/unsigned.apk" lib/arm64-v8a/libSDL2.so)

echo "== align and sign"
rm -f "$W/aligned.apk"
"$BT/zipalign" -P 16 -f 4 "$W/unsigned.apk" "$W/aligned.apk"
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --out "$W/NFSU2VR-wheel.apk" "$W/aligned.apk"
rm -f "$W/NFSU2VR-wheel.apk.idsig" "$W/unsigned.apk" "$W/aligned.apk"
"$BT/apksigner" verify "$W/NFSU2VR-wheel.apk"
echo "OK -> $W/NFSU2VR-wheel.apk"
