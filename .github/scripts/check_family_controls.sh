#!/bin/bash
# Fails unless the app and its three extensions are signed with com.apple.developer.family-controls
# and each embedded App Store profile grants it. Prints both entitlement sets for every bundle.
# Usage: bash .github/scripts/check_family_controls.sh <path to Unreel.app>
set -u
APP="$1"
KEY=com.apple.developer.family-controls
WORK=$(mktemp -d)
FAIL=0

for BUNDLE in "$APP" "$APP/PlugIns/UnreelMonitor.appex" "$APP/PlugIns/UnreelShieldConfig.appex" "$APP/PlugIns/UnreelShieldAction.appex"; do
  NAME=$(basename "$BUNDLE")
  if [ ! -d "$BUNDLE" ]; then
    echo "::error::$NAME is missing from $APP"; FAIL=1; continue
  fi
  ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUNDLE/Info.plist")
  echo "---- $NAME ($ID)"

  codesign -d --entitlements - --xml "$BUNDLE" > "$WORK/signed.plist" 2>/dev/null
  echo "Signed entitlements:"; plutil -p "$WORK/signed.plist"
  SIGNED=$(/usr/libexec/PlistBuddy -c "Print :$KEY" "$WORK/signed.plist" 2>/dev/null)

  security cms -D -i "$BUNDLE/embedded.mobileprovision" > "$WORK/profile.plist" 2>/dev/null
  PROFILE_NAME=$(/usr/libexec/PlistBuddy -c "Print :Name" "$WORK/profile.plist" 2>/dev/null)
  PROFILE_UUID=$(/usr/libexec/PlistBuddy -c "Print :UUID" "$WORK/profile.plist" 2>/dev/null)
  plutil -extract Entitlements xml1 -o "$WORK/profile-entitlements.plist" "$WORK/profile.plist"
  echo "Profile \"$PROFILE_NAME\" ($PROFILE_UUID) entitlements:"; plutil -p "$WORK/profile-entitlements.plist"
  GRANTED=$(/usr/libexec/PlistBuddy -c "Print :$KEY" "$WORK/profile-entitlements.plist" 2>/dev/null)

  if [ "$SIGNED" = "true" ]; then echo "OK   signed $KEY = true"; else
    echo "::error::$ID is signed without $KEY (got '${SIGNED}')"; FAIL=1; fi
  if [ "$GRANTED" = "true" ]; then echo "OK   profile grants $KEY = true"; else
    echo "::error::The profile embedded in $ID lacks $KEY (got '${GRANTED}')"; FAIL=1; fi
done

rm -rf "$WORK"
exit $FAIL
