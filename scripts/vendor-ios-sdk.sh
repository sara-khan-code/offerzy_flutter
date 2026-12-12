#!/usr/bin/env bash
# Copies the Offerzy iOS SDK's sources (github.com/sara-khan-code/offerzy-ios) at a tag into
# ios/offerzy/Sources/offerzy/OfferzySDK, where both Swift Package Manager and CocoaPods compile them
# into this plugin. Its privacy manifest becomes the plugin's.
#
#   scripts/vendor-ios-sdk.sh 0.1.0
set -euo pipefail
TAG=${1:?usage: scripts/vendor-ios-sdk.sh <tag>}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$ROOT/ios/offerzy/Sources/offerzy"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git -c advice.detachedHead=false clone -q --depth 1 --branch "$TAG" https://github.com/sara-khan-code/offerzy-ios "$WORK/sdk"
rm -rf "$DEST/OfferzySDK"
mkdir -p "$DEST/OfferzySDK"
cp -R "$WORK/sdk/Sources/Offerzy/." "$DEST/OfferzySDK/"
mv "$DEST/OfferzySDK/PrivacyInfo.xcprivacy" "$DEST/PrivacyInfo.xcprivacy"
cp "$WORK/sdk/LICENSE" "$DEST/OfferzySDK/LICENSE"
echo "$TAG" > "$DEST/OfferzySDK/VERSION"
echo "ios/offerzy/Sources/offerzy/OfferzySDK now holds offerzy-ios $TAG ($(git -C "$WORK/sdk" rev-parse --short HEAD))"
