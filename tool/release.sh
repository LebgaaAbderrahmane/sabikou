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
else
  # The update check compares version *names*, so the patch must move on every
  # release; the build number alone is not enough.
  major="${name%%.*}"
  rest="${name#*.}"
  minor="${rest%%.*}"
  patch="${rest#*.}"
  name="${major}.${minor}.$((patch + 1))"
fi
next_code=$((code + 1))
tag="${name}-${next_code}"

if [[ ! -f android/key.properties ]]; then
  echo "android/key.properties is missing: refusing to publish a debug-signed build." >&2
  exit 1
fi

echo "Releasing ${name}+${next_code} (was ${name}+${code})"
sed -i "s/^version: .*/version: ${name}+${next_code}/" pubspec.yaml

# Google sign-in stays dormant until a web client id is provided in
# android/key.properties (gitignored). Once it is, every build carries it.
GOOGLE_CLIENT_ID="$(grep -E '^googleServerClientId=' android/key.properties 2>/dev/null | cut -d= -f2- || true)"
DART_DEFINES=()
if [[ -n "${GOOGLE_CLIENT_ID}" ]]; then
  DART_DEFINES=(--dart-define=GOOGLE_SERVER_CLIENT_ID="${GOOGLE_CLIENT_ID}")
fi

flutter build apk --release --split-per-abi ${DART_DEFINES[@]+"${DART_DEFINES[@]}"}
# The web build is the iOS stopgap; it must ship with the same version.
flutter build web --release --no-wasm-dry-run --pwa-strategy=none ${DART_DEFINES[@]+"${DART_DEFINES[@]}"}

# Flutter's incremental web build can skip re-copying the static files under
# web/ (the landing page, policies, branding), so copy them explicitly. The
# generated index.html is excluded: it carries the resolved base href.
for file in web/*; do
  [[ "$(basename "$file")" == "index.html" ]] && continue
  cp -R "$file" build/web/
done

# Spark forbids serving .apk from Hosting, so the same bytes are served as .dat
# with an attachment filename; the browser still saves a tappable .apk.
mkdir -p hosting
rm -f hosting/*.dat
cp "build/app/outputs/flutter-apk/${APK_ARM64}" "hosting/sabiqoo-${tag}.dat"
cp "build/app/outputs/flutter-apk/${APK_ARM32}" "hosting/sabiqoo-${tag}-32.dat"

# No service worker: it would serve a stale bundle after each deploy.
rm -f build/web/flutter_service_worker.js
cp -r build/web/. hosting/

cat > hosting/update.json <<EOF
{
  "versionCode": ${next_code},
  "versionName": "${name}",
  "apkUrl": "${SITE}/sabiqoo-${tag}.dat",
  "apkUrl32": "${SITE}/sabiqoo-${tag}-32.dat",
  "notes": "${RELEASE_NOTES:-}"
}
EOF

firebase deploy --only hosting --project sabikou-app

git add pubspec.yaml
git commit -m "Release ${name}+${next_code}" >/dev/null
git push || echo "push failed: the commit exists locally"

echo
echo "Published ${name}+${next_code} to ${SITE}"
echo "Everyone on an older build is offered it on next launch."
