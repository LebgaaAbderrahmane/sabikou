#!/usr/bin/env bash
# Builds a release APK and publishes it as a GitHub release, which is also what
# the in-app update check reads.
#
#   ./tool/release.sh            bump the build number only
#   ./tool/release.sh 0.3.0      set a new version and bump the build number
#
# Requires: flutter, gh (authenticated), and ~/keys/sabikou-release.jks from
# android/key.properties.
set -euo pipefail
cd "$(dirname "$0")/.."

REPO="LegbaaAbderrahmane/sabikou"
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

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Working tree is dirty. Commit or stash first." >&2
  exit 1
fi

echo "Releasing $name+$next_code (was $name+$code)"
sed -i "s/^version: .*/version: ${name}+${next_code}/" pubspec.yaml

flutter build apk --release --split-per-abi

tag="v${name}"
json="build/update.json"
cat > "$json" <<EOF
{
  "versionCode": ${next_code},
  "versionName": "${name}",
  "apkUrl": "https://github.com/${REPO}/releases/download/${tag}/${APK_ARM64}",
  "notes": "${RELEASE_NOTES:-}"
}
EOF

gh release create "$tag" \
  "build/app/outputs/flutter-apk/${APK_ARM64}" \
  "build/app/outputs/flutter-apk/${APK_ARM32}" \
  "$json" \
  --repo "$REPO" \
  --title "سابقوا ${name}" \
  --notes "${RELEASE_NOTES:-تحديث جديد}"

git add pubspec.yaml
git commit -m "Release ${name}+${next_code}" >/dev/null
git push

echo
echo "Published ${tag}. Everyone on an older build is offered it on next launch."
