#!/bin/bash
# Build Flycut natively for Apple silicon (arm64), outside the App Sandbox and without iCloud,
# as the Developer ID build: those need General Arcade's team and provisioning profile.
# Signed with the certificate "Local Code Signing" when the keychain has it, else ad hoc.
# Output: ._build/Release/Flycut.app (._build is in .gitignore).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$ROOT/._build
MIN=26.0   # the bezel, the Settings window and the app icon use Liquid Glass, new in macOS 26

mkdir -p "$OUT"
echo "== xcodebuild (log: $OUT/build.log)"
# Unsigned, as in .github/workflows/release.yml: a CODE_SIGN_ENTITLEMENTS given here would apply
# to the embedded framework too. The scheme builds that framework (MJCloudKitUserDefaultsSync).
if ! xcodebuild -project "$ROOT/Flycut.xcodeproj" -scheme Flycut -configuration Release \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO MACOSX_DEPLOYMENT_TARGET=$MIN CODE_SIGNING_ALLOWED=NO \
  SYMROOT="$OUT" OBJROOT="$OUT/obj" build > "$OUT/build.log" 2>&1; then
  grep -E '(error|fatal):' "$OUT/build.log" | grep -v -e DVT -e CoreSimulator | sort -u
  exit 1
fi

APP=$OUT/Release/Flycut.app
# The Accessibility permission belongs to the signature: builds signed with the same
# certificate keep it, while an ad-hoc signature changes with every build.
IDENTITY=${SIGN_IDENTITY:-Local Code Signing}
CERT=$(security find-certificate -c "$IDENTITY" -Z 2>/dev/null | awk '/SHA-1/ {print $NF; exit}' || true)
if [ -n "$CERT" ]; then
  echo "== signing with \"$IDENTITY\""
else
  echo "== no certificate \"$IDENTITY\" in the keychain: signing ad hoc"
  CERT=-
fi
# inside out: the embedded framework, then the app with the Developer ID (non-sandbox) entitlements
for framework in "$APP"/Contents/Frameworks/*.framework; do
  [ -e "$framework" ] && codesign --force --timestamp=none --sign "$CERT" "$framework"
done
codesign --force --timestamp=none --entitlements "$ROOT/FlycutDeveloperID.entitlements" --sign "$CERT" "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP"
find "$APP" -type f -perm -u+x | while read -r f; do a=$(lipo -archs "$f" 2>/dev/null) && echo "  $a  ${f#"$APP"/}"; done
