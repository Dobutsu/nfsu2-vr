#!/bin/bash
# Compiles the app's own Java (android/app/src/main/java/org/nfsu2/quest, everything that is in the official
# APK's classes4.dex) without Gradle, and runs the importer unit tests on the Mac's JVM.
#   tools/nfsu2-wheel/build-java.sh <official APK> <output classes4.dex>
# Compile-only dependencies (versions from android/app/build.gradle) are downloaded from Maven Central into
# build/wheel/jars and checked against Maven's SHA-1. R is a stub generated from the APK's classes2.dex
# (non-final fields, so references compile to field reads and the APK's real R is used at run time).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APK="$1"; OUT="$2"
W="$ROOT/build/wheel/java"
JARS="$ROOT/build/wheel/jars"
SDK="$HOME/Library/Android/sdk"
BT="$SDK/build-tools/35.0.0"
ANDROID_JAR="$SDK/platforms/android-35/android.jar"
[ -f "$ANDROID_JAR" ] || ANDROID_JAR="$SDK/platforms/android-34/android.jar"
export JAVA_HOME=/opt/homebrew/opt/openjdk@17
export PATH="$JAVA_HOME/bin:$PATH"
SRC="$ROOT/android/app/src/main/java"
TEST="$ROOT/android/app/src/test/java"
M=https://repo1.maven.org/maven2

mkdir -p "$JARS"
deps=(
  org/apache/commons/commons-compress/1.28.0/commons-compress-1.28.0
  commons-io/commons-io/2.20.0/commons-io-2.20.0
  org/apache/commons/commons-lang3/3.18.0/commons-lang3-3.18.0
  commons-codec/commons-codec/1.19.0/commons-codec-1.19.0
  org/tukaani/xz/1.12/xz-1.12
  com/squareup/okhttp3/okhttp/4.12.0/okhttp-4.12.0
  com/squareup/okio/okio-jvm/3.6.0/okio-jvm-3.6.0
  org/jetbrains/kotlin/kotlin-stdlib/1.9.10/kotlin-stdlib-1.9.10
  junit/junit/4.13.2/junit-4.13.2
  org/hamcrest/hamcrest-core/1.3/hamcrest-core-1.3
)
CP=""
for a in "${deps[@]}"; do
  f="$JARS/$(basename "$a").jar"
  if [ ! -f "$f" ]; then
    curl -sfL -o "$f.tmp" "$M/$a.jar"
    echo "$(curl -sfL "$M/$a.jar.sha1")  $f.tmp" | shasum -c - >/dev/null
    mv "$f.tmp" "$f"
  fi
  CP="$CP:$f"
done
CP="${CP#:}"

rm -rf "$W" && mkdir -p "$W/r/org/nfsu2/quest" "$W/classes" "$W/r-classes" "$W/test-classes" "$W/dex"
unzip -q -o -d "$W" "$APK" classes2.dex
python3 -I - "$BT/dexdump" "$W/classes2.dex" "$W/r/org/nfsu2/quest/R.java" <<'EOF'
import subprocess, sys, re
dump = subprocess.run([sys.argv[1], sys.argv[2]], capture_output=True, text=True, check=True).stdout
inner, cls = {}, None
for line in dump.splitlines():
    m = re.search(r"Class descriptor\s*: 'Lorg/nfsu2/quest/R\$(\w+);'", line)
    if m: cls = m.group(1); inner[cls] = []; continue
    if re.search(r"Class descriptor", line): cls = None; continue
    m = re.search(r"name\s*: '(\w+)'", line)
    if cls and m and m.group(1) != "<init>": inner[cls].append(m.group(1))
body = "".join(f"    public static final class {c} {{\n" + "".join(f"        public static int {n};\n" for n in names) + "    }\n" for c, names in inner.items())
open(sys.argv[3], "w").write("package org.nfsu2.quest;\npublic final class R {\n" + body + "}\n")
EOF

echo "== javac"
# R stub and SDL's Java (the APK's classes3.dex) go on the classpath only; neither is part of classes4.dex
sdl=(); while IFS= read -r -d '' f; do sdl+=("$f"); done < <(find "$ROOT/build/wheel/SDL2/android-project/app/src/main/java" -name '*.java' -print0)
javac -nowarn --release 11 -d "$W/r-classes" -cp "$ANDROID_JAR" "$W/r/org/nfsu2/quest/R.java" "${sdl[@]}" 2>&1 | grep -v "^Note:" || true
sources=(); while IFS= read -r -d '' f; do sources+=("$f"); done < <(find "$SRC/org/nfsu2/quest" -name '*.java' -print0)
javac -nowarn --release 11 -d "$W/classes" -cp "$ANDROID_JAR:$CP:$W/r-classes" "${sources[@]}" 2>&1 | grep -v "^Note:" || true
[ -f "$W/classes/org/nfsu2/quest/GameDataImporter.class" ] || { echo "javac failed" >&2; exit 1; }

echo "== unit tests (JVM)"
javac -nowarn --release 11 -d "$W/test-classes" -cp "$W/classes:$CP" \
  "$TEST/org/nfsu2/quest/GameDataImporterTest.java" "$TEST/org/nfsu2/quest/RetailImportSmoke.java"
java -cp "$W/test-classes:$ROOT/android/app/src/test/resources:$W/classes:$CP" org.junit.runner.JUnitCore org.nfsu2.quest.GameDataImporterTest | tail -3

echo "== d8"
d8cp=(--classpath "$W/r-classes"); for a in "${deps[@]:0:8}"; do d8cp+=(--classpath "$JARS/$(basename "$a").jar"); done
classes=(); while IFS= read -r -d '' f; do classes+=("$f"); done < <(find "$W/classes" -name '*.class' -print0)
"$BT/d8" --release --min-api 30 --lib "$ANDROID_JAR" "${d8cp[@]}" --output "$W/dex" "${classes[@]}"
cp "$W/dex/classes.dex" "$OUT"
echo "OK -> $OUT"
