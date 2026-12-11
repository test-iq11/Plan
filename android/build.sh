#!/usr/bin/env bash
set -euo pipefail

android_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(dirname -- "$android_dir")
sdk=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}
if [[ -z "$sdk" ]]; then
  printf 'Set ANDROID_SDK_ROOT to an Android SDK with platform 35 and build tools 35.0.1.\n' >&2
  exit 1
fi
tools="$sdk/build-tools/35.0.1"
platform="$sdk/platforms/android-35/android.jar"
for tool in aapt2 d8 zipalign apksigner; do
  if [[ ! -x "$tools/$tool" ]]; then
    printf 'Missing Android SDK tool %s.\n' "$tools/$tool" >&2
    exit 1
  fi
done
if [[ ! -f "$platform" ]]; then
  printf 'Missing Android platform API 35.\n' >&2
  exit 1
fi

output=${1:-"$android_dir/out"}
mkdir -p -- "$output"
output=$(cd -- "$output" && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch/assets" "$scratch/generated" "$scratch/classes" "$scratch/dex"
cp "$repo_dir/index.html" "$repo_dir/Noto-LICENSE.txt" "$scratch/assets/"

"$tools/aapt2" compile --dir "$android_dir/res" -o "$scratch/compiled.zip"
link_options=()
if [[ "${KHATTATI_DEBUG_APK:-0}" == 1 ]]; then
  link_options+=(--debug-mode)
fi
"$tools/aapt2" link "${link_options[@]}" -I "$platform" --manifest "$android_dir/AndroidManifest.xml" \
  --java "$scratch/generated" -A "$scratch/assets" -o "$scratch/base.apk" "$scratch/compiled.zip"

mapfile -d '' -t sources < <(find "$android_dir/src" "$scratch/generated" -name '*.java' -print0)
compiler=(javac --release 8)
if ! command -v javac >/dev/null 2>&1; then
  if [[ ! -f "${KHATTATI_ECJ_JAR:-}" ]]; then
    printf 'Install a JDK or point KHATTATI_ECJ_JAR at the Eclipse Java compiler.\n' >&2
    exit 1
  fi
  compiler=(java -jar "$KHATTATI_ECJ_JAR" -8 -nowarn)
fi
"${compiler[@]}" -encoding UTF-8 -classpath "$platform" -d "$scratch/classes" "${sources[@]}"
mapfile -d '' -t bytecode < <(find "$scratch/classes" -name '*.class' -print0)
"$tools/d8" --min-api 26 --lib "$platform" --output "$scratch/dex" "${bytecode[@]}"
zip -jq "$scratch/base.apk" "$scratch/dex/classes.dex"
"$tools/zipalign" -P 16 -f 4 "$scratch/base.apk" "$scratch/aligned.apk"

if [[ -z "${KHATTATI_SIGNING_STORE:-}" ]]; then
  cp "$scratch/aligned.apk" "$output/Khattati-unsigned.apk"
  printf '%s\n' "$output/Khattati-unsigned.apk"
else
  : "${KHATTATI_SIGNING_PASSWORD_FILE:?Set the path to the signing password file}"
  signed="$output/Khattati-Android.apk"
  "$tools/apksigner" sign --ks "$KHATTATI_SIGNING_STORE" \
    --ks-key-alias "${KHATTATI_SIGNING_ALIAS:-khattati}" \
    --ks-pass "file:$KHATTATI_SIGNING_PASSWORD_FILE" \
    --v4-signing-enabled false --out "$signed" "$scratch/aligned.apk"
  "$tools/apksigner" verify --verbose "$signed"
  "$tools/zipalign" -c -P 16 4 "$signed"
  printf '%s\n' "$signed"
fi
