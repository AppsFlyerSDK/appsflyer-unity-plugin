#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

DEPS_XML="$REPO_ROOT/Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml"
INSTALLATION_MD="$REPO_ROOT/docs/Installation.md"

read_android_package_version() {
  local artifact="$1"
  # || true: a missing entry returns "" so require_version can report it (pipefail would exit silently).
  { grep -Eo "spec=\"com\.appsflyer:${artifact}:[^\"]+\"" "$DEPS_XML" || true; } |
    sed -E "s/.*:${artifact}:([^\"]+)\"/\1/" |
    head -1
}

read_ios_pod_version() {
  local pod="$1"
  { grep -Eo "name=\"${pod}\" version=\"[^\"]+\"" "$DEPS_XML" || true; } |
    sed -E 's/.* version="([^"]+)"/\1/' |
    head -1
}

require_version() {
  local name="$1"
  local value="$2"

  if [[ -z "$value" ]]; then
    echo "Error: could not resolve $name from $DEPS_XML" >&2
    exit 1
  fi
}

# Both are declared in AppsFlyerDependencies.xml (af-android-sdk is pinned there since the
# unity-wrapper, whose BOM used to raise it, was removed), so both manual-install links in
# docs/Installation.md ("Installation without unity-jar-resolver") are derived from it.
ANDROID_PLUGIN_BRIDGE_VERSION="$(read_android_package_version "af-android-plugin-bridge")"
ANDROID_SDK_VERSION="$(read_android_package_version "af-android-sdk")"
ANDROID_PC_VERSION="$(read_android_package_version "purchase-connector")"
IOS_SDK_VERSION="$(read_ios_pod_version "AppsFlyerFramework")"

require_version "Android plugin bridge version" "$ANDROID_PLUGIN_BRIDGE_VERSION"
require_version "Android SDK version" "$ANDROID_SDK_VERSION"
require_version "Android Purchase Connector version" "$ANDROID_PC_VERSION"
require_version "iOS SDK version" "$IOS_SDK_VERSION"

IOS_MAJOR_VERSION="${IOS_SDK_VERSION%%.*}"
IOS_MINOR_VERSION="${IOS_SDK_VERSION%.*}"

export ANDROID_PLUGIN_BRIDGE_VERSION
export ANDROID_SDK_VERSION
export ANDROID_PC_VERSION
export IOS_SDK_VERSION
export IOS_MAJOR_VERSION
export IOS_MINOR_VERSION

# AppsFlyer Android artifacts are published to art.af-sdk.io from 7.1.0 (not Maven Central).
perl -0pi -e '
  my $version = $ENV{"ANDROID_SDK_VERSION"};
  s#https://(?:repo1\.maven\.org/maven2|art\.af-sdk\.io/android/maven)/com/appsflyer/af-android-sdk/[0-9.]+/af-android-sdk-[0-9.]+\.aar#https://art.af-sdk.io/android/maven/com/appsflyer/af-android-sdk/$version/af-android-sdk-$version.aar#g;
' "$INSTALLATION_MD"

perl -0pi -e '
  my $version = $ENV{"ANDROID_PLUGIN_BRIDGE_VERSION"};
  s#^      2\. \[AppsFlyer Android Plugin Bridge\]\([^\n]+\).*$#      2. [AppsFlyer Android Plugin Bridge](https://art.af-sdk.io/android/maven/com/appsflyer/af-android-plugin-bridge/$version/af-android-plugin-bridge-$version.aar) (the Unity bridge itself ships in the package as AppsFlyerUnityBridge.aar)#mg;
' "$INSTALLATION_MD"

perl -0pi -e '
  my $version = $ENV{"ANDROID_PC_VERSION"};
  s#https://(?:repo1\.maven\.org/maven2|art\.af-sdk\.io/android/maven)/com/appsflyer/purchase-connector/[0-9.]+/purchase-connector-[0-9.]+\.aar#https://art.af-sdk.io/android/maven/com/appsflyer/purchase-connector/$version/purchase-connector-$version.aar#g;
' "$INSTALLATION_MD"

perl -0pi -e '
  my $version = $ENV{"IOS_SDK_VERSION"};
  my $major = $ENV{"IOS_MAJOR_VERSION"};
  my $minor = $ENV{"IOS_MINOR_VERSION"};
  s#https://github\.com/AppsFlyerSDK/AppsFlyerFramework/releases/tag/[0-9]+(?:\.[0-9]+)+#https://github.com/AppsFlyerSDK/AppsFlyerFramework/releases/tag/$version#g;
  s#appsflyer\.com/ios/[0-9]+\.x\.x/[0-9]+\.[0-9]+\.x/[0-9]+(?:\.[0-9]+)+/AF-iOS-SDK-v[0-9]+(?:\.[0-9]+)+#appsflyer.com/ios/$major.x.x/$minor.x/$version/AF-iOS-SDK-v$version#g;
' "$INSTALLATION_MD"

echo "Updated installation links:"
echo "  Android plugin bridge: $ANDROID_PLUGIN_BRIDGE_VERSION"
echo "  Android SDK: $ANDROID_SDK_VERSION"
echo "  Android Purchase Connector: $ANDROID_PC_VERSION"
echo "  iOS SDK: $IOS_SDK_VERSION"
