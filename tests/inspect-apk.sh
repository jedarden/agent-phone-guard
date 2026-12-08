#!/usr/bin/env bash
# Static checks on a built APK: manifest shape and the platform calls present in the code.
# Usage: inspect-apk.sh APK BUILD_TOOLS_DIR SCREENING(true|false) TARGET_SDK
set -euo pipefail
apk=$1 build_tools=$2 screening=$3 target_sdk=$4

fail() { echo "inspect-apk: $*" >&2; exit 1; }

permissions=$("$build_tools/aapt2" dump permissions "$apk" |
  sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" | sort | tr '\n' ' ')
expected="android.permission.RECEIVE_BOOT_COMPLETED "
if [ "$screening" = true ]; then
  expected="android.permission.READ_CONTACTS $expected"
fi
[ "$permissions" = "$expected" ] || fail "unexpected permissions: $permissions"

manifest=$("$build_tools/aapt2" dump xmltree --file AndroidManifest.xml "$apk")
has() { grep -qF -- "$1" <<<"$manifest"; }
has testOnly && fail "manifest sets testOnly"
has 'E: activity' && fail "manifest declares an activity"
has 'E: provider' && fail "manifest declares a provider"
has "targetSdkVersion(0x01010270)=$target_sdk" || fail "unexpected target SDK"
has android.permission.BIND_DEVICE_ADMIN || fail "admin receiver is unprotected"
has android.intent.action.LOCKED_BOOT_COMPLETED || fail "locked boot is not handled"
# Check the compiled receiver block, rather than finding an action somewhere in
# the manifest while accidentally exporting its receiver or attaching it elsewhere.
boot_manifest=$(awk '
  function finish() {
    if (block ~ /android:name.*[.]BootReceiver"/) printf "%s", block
  }
  /^[[:space:]]*E:/ {
    depth = match($0, /E:/)
    if (inside && depth <= receiver_depth) { finish(); inside = 0 }
    if ($2 == "receiver") { inside = 1; receiver_depth = depth; block = "" }
  }
  inside { block = block $0 "\n" }
  END { if (inside) finish() }
' <<<"$manifest")
grep -q 'android:exported.*=false' <<<"$boot_manifest" || fail "boot/update receiver must not be exported"
for action in LOCKED_BOOT_COMPLETED BOOT_COMPLETED MY_PACKAGE_REPLACED; do
  grep -qF "android.intent.action.$action\"" <<<"$boot_manifest" || fail "boot/update action missing: $action"
done
[ "$(grep -c 'E: action' <<<"$boot_manifest")" = 3 ] || fail "unexpected boot/update receiver action"
# Android does not inherit the application flag for each component. Inspect the
# compiled manifest so pre-unlock operation cannot silently regress.
expected_aware=3 # application, admin receiver, boot receiver
if [ "$screening" = true ]; then expected_aware=4; fi
aware_count=$(grep -c 'directBootAware.*true' <<<"$manifest" || true)
[ "$aware_count" = "$expected_aware" ] || fail "components must explicitly be direct-boot aware"
if [ "$screening" = true ]; then
  has android.permission.BIND_SCREENING_SERVICE || fail "screening service missing"
else
  has CallScreeningService && fail "screening service present although disabled"
fi

strings=$(unzip -p "$apk" classes.dex | tr -c '[:print:]' '\n')
for forbidden in clearDeviceOwnerApp clearProfileOwner wipeData wipeDevice removeActiveAdmin \
  clearUserRestriction setPermissionGrantState setUninstallBlocked transferOwnership \
  'Landroid/provider/' 'Landroid/util/Log;' 'Ljava/net/' ContentResolver; do
  grep -qF -- "$forbidden" <<<"$strings" && fail "forbidden reference in code: $forbidden"
done
grep -qF isDeviceOwnerApp <<<"$strings" || fail "dex inspection found no policy code"
echo "inspect-apk: ok (screening=$screening)"
