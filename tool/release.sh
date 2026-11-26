#!/usr/bin/env bash
# Builds a release APK and publishes it to Firebase Hosting, which is what the
# in-app update check reads.
#
#   ./tool/release.sh            bump the build number only
#   ./tool/release.sh 0.3.0      set a new version and bump the build number
#
# Requires: flutter, firebase (authenticated), and ~/keys/sabikou-release.jks
# referenced by android/key.properties.
set -euo pipefail
cd "$(dirname "$0")/.."

SITE="https://sabikou-app.web.app"
APK_ARM64="app-arm64-v8a-release.apk"
APK_ARM32="app-armeabi-v7a-release.apk"

current=$(awk '/^version:/ {print $2}' pubspec.yaml)
name="${current%%+*}"
code="${current##*+}"

if [[ $# -ge 1 ]]; then
  name="$1"
fi
next_code=$((code + 1))

if [[ ! -f android/key.properties ]]; then
  echo "android/key.properties is missing: refusing to publish a debug-signed build." >&2
  exit 1
fi

echo "Releasing ${name}+${next_code} (was ${name}+${code})"
sed -i "s/^version: .*/version: ${name}+${next_code}/" pubspec.yaml

flutter build apk --release --split-per-abi

mkdir -p hosting
cp "build/app/outputs/flutter-apk/${APK_ARM64}" "hosting/${APK_ARM64}"
cp "build/app/outputs/flutter-apk/${APK_ARM32}" "hosting/${APK_ARM32}"

cat > hosting/update.json <<EOF
{
  "versionCode": ${next_code},
  "versionName": "${name}",
  "apkUrl": "${SITE}/${APK_ARM64}",
  "apkUrl32": "${SITE}/${APK_ARM32}",
  "notes": "${RELEASE_NOTES:-}"
}
EOF

firebase deploy --only hosting --project sabikou-app

git add pubspec.yaml
git commit -m "Release ${name}+${next_code}" >/dev/null
git push || echo "push failed: the code is committed locally"

echo
echo "Published ${name}+${next_code} to ${SITE}"
echo "Everyone on an older build is offered it on next launch."
