#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

DEPLOY_PATH="$SCRIPT_DIR/outputs"
PACKAGE_NAME="appsflyer-unity-plugin-strict-mode-7.1.0-rc1.unitypackage"
UNITY_BIN="${UNITY_PATH:-/Applications/Unity/Unity.app/Contents/MacOS/Unity}"
EDM_PACKAGE="$REPO_ROOT/Assets/ExternalDependencyManager/Editor/external-dependency-manager-1.2.187.unitypackage"
OUTPUT_DIR="$DEPLOY_PATH"
PRODUCTION=false

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --version <version>       Plugin version for the package name.
  --output-dir <path>       Directory for the generated package.
  -p, --production          Preserve the legacy strict-mode output location.
  -h, --help                Show this help.

UNITY_PATH can override the Unity executable path.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      PACKAGE_NAME="appsflyer-unity-plugin-strict-mode-$2.unitypackage"
      shift 2
      ;;
    --output-dir)
      OUTPUT_DIR="$2"
      shift 2
      ;;
    -p|--production)
      PRODUCTION=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ ! -f "$EDM_PACKAGE" ]]; then
  echo "External Dependency Manager package not found: $EDM_PACKAGE" >&2
  exit 1
fi

if [[ ! -x "$UNITY_BIN" ]]; then
  echo "Unity executable not found or not executable: $UNITY_BIN" >&2
  exit 1
fi

# Android bridge AAR (DELIVERY-137011): build it from android-unity-wrapper, or install BRIDGE_AAR
# when CI already built it. Runs every time so the package never ships a stale AAR.
UNITY_PATH="$UNITY_BIN" "$REPO_ROOT/scripts/build-android-bridge.sh" --skip-tests

mkdir -p "$OUTPUT_DIR"

TEMP_DIR="$(mktemp -d)"
DEPS_XML="$REPO_ROOT/Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml"
POST_BUILD_CS="$REPO_ROOT/Assets/AppsFlyer/Editor/AppsFlyerPostBuildProcessor.cs"
TESTS_DIR="$REPO_ROOT/Assets/AppsFlyer/Tests"
TESTS_META="$REPO_ROOT/Assets/AppsFlyer/Tests.meta"
TESTS_BACKUP="$TEMP_DIR/Tests"
TESTS_META_BACKUP="$TEMP_DIR/Tests.meta"
TESTS_MOVED=false
TESTS_META_MOVED=false

cleanup() {
  if [[ -f "$TEMP_DIR/AppsFlyerDependencies.xml" ]]; then
    cp "$TEMP_DIR/AppsFlyerDependencies.xml" "$DEPS_XML"
  fi
  if [[ -f "$TEMP_DIR/AppsFlyerPostBuildProcessor.cs" ]]; then
    cp "$TEMP_DIR/AppsFlyerPostBuildProcessor.cs" "$POST_BUILD_CS"
  fi
  if [[ "$TESTS_MOVED" == "true" && -d "$TESTS_BACKUP" ]]; then
    rm -rf "$TESTS_DIR"
    mv "$TESTS_BACKUP" "$TESTS_DIR"
  fi
  if [[ "$TESTS_META_MOVED" == "true" && -f "$TESTS_META_BACKUP" ]]; then
    rm -f "$TESTS_META"
    mv "$TESTS_META_BACKUP" "$TESTS_META"
  fi

  rm -rf "$REPO_ROOT/Library" "$REPO_ROOT/Logs" "$REPO_ROOT/Packages"
  rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

echo "Start build for $PACKAGE_NAME"

cp "$DEPS_XML" "$TEMP_DIR/AppsFlyerDependencies.xml"
cp "$POST_BUILD_CS" "$TEMP_DIR/AppsFlyerPostBuildProcessor.cs"

echo "Switching iOS dependencies to their strict-mode variants (SPM)."
# 7.1.0 natives are SPM-only (no 7.1.0 CocoaPods), so strict mode moved back from CocoaPods-only
# (2750ef3) to SPM. Rules, learned in d25a9e4 and 2750ef3:
# - EDM4U's podsToIgnore check (IOSResolver.GenPodfile) is an exact string compare between an
#   iosPod's name and a swiftPackage's replacesPod, so each pair is renamed together.
# - SwiftPackageManager.AddPackagesToProject() adds every declared remoteSwiftPackage, so a
#   package strict mode can't use must be deleted, not just left unmatched.
# - AppsFlyerRPC's default product links the regular SDK, so it must use AppsFlyerRPCStrict.
# AppsFlyerFramework -> AppsFlyerFramework-Strict / AppsFlyerLib-Strict (a static xcframework).
sed -i.bak 's|url="https://github.com/AppsFlyerSDK/AppsFlyerFramework-Dynamic.git"|url="https://github.com/AppsFlyerSDK/AppsFlyerFramework-Strict.git"|' "$DEPS_XML"
sed -i.bak 's|<swiftPackage name="AppsFlyerLib-Dynamic" replacesPod="AppsFlyerFramework"/>|<swiftPackage name="AppsFlyerLib-Strict" replacesPod="AppsFlyerFramework/Strict"/>|' "$DEPS_XML"
sed -i.bak 's|<iosPod name="AppsFlyerFramework" |<iosPod name="AppsFlyerFramework/Strict" |' "$DEPS_XML"
# AppsFlyerRPC -> the AppsFlyerRPCStrict product of the same package.
sed -i.bak 's|<swiftPackage name="AppsFlyerRPC" replacesPod="AppsFlyerRPC"/>|<swiftPackage name="AppsFlyerRPCStrict" replacesPod="AppsFlyerRPC/Strict"/>|' "$DEPS_XML"
sed -i.bak 's|<iosPod name="AppsFlyerRPC" |<iosPod name="AppsFlyerRPC/Strict" |' "$DEPS_XML"
# PurchaseConnector -> PurchaseConnector-Strict: the static PC binary (same file as the CocoaPods
# PurchaseConnector/Strict subspec) on top of AppsFlyerFramework-Strict. PurchaseConnector-Dynamic
# can't be used: it loads @rpath/AppsFlyerLib.framework, which the static strict SDK doesn't produce.
sed -i.bak 's|url="https://github.com/AppsFlyerSDK/PurchaseConnector-Dynamic.git"|url="https://github.com/AppsFlyerSDK/PurchaseConnector-Strict.git"|' "$DEPS_XML"
sed -i.bak 's|<swiftPackage name="PurchaseConnector-Dynamic" replacesPod="PurchaseConnector"/>|<swiftPackage name="PurchaseConnector-Strict" replacesPod="PurchaseConnector/Strict"/>|' "$DEPS_XML"
sed -i.bak 's|<iosPod name="PurchaseConnector" |<iosPod name="PurchaseConnector/Strict" |' "$DEPS_XML"
rm -f "$DEPS_XML.bak"
for expected in 'AppsFlyerFramework-Strict.git' 'name="AppsFlyerLib-Strict" replacesPod="AppsFlyerFramework/Strict"' \
    'name="AppsFlyerRPCStrict" replacesPod="AppsFlyerRPC/Strict"' 'iosPod name="AppsFlyerFramework/Strict"' 'iosPod name="AppsFlyerRPC/Strict"' \
    'PurchaseConnector-Strict.git' 'name="PurchaseConnector-Strict" replacesPod="PurchaseConnector/Strict"' 'iosPod name="PurchaseConnector/Strict"'; do
  grep -qF "$expected" "$DEPS_XML" || { echo "Strict swap failed: '$expected' not found in $DEPS_XML" >&2; exit 1; }
done
if grep -qE 'PurchaseConnector-Dynamic|AppsFlyerFramework-Dynamic' "$DEPS_XML"; then
  echo "Strict swap failed: a non-strict iOS dependency is still declared in $DEPS_XML" >&2; exit 1
fi

echo "Turning off dynamic framework embedding in the post-build step."
grep -qF 'StrictModePackage = false;' "$POST_BUILD_CS" || { echo "StrictModePackage flag not found in $POST_BUILD_CS" >&2; exit 1; }
sed -i.bak 's|StrictModePackage = false;|StrictModePackage = true;|' "$POST_BUILD_CS"
rm -f "$POST_BUILD_CS.bak"

if [[ -d "$TESTS_DIR" ]]; then
  echo "Temporarily moving Tests folder to avoid NUnit compilation errors in batch mode."
  mv "$TESTS_DIR" "$TESTS_BACKUP"
  TESTS_MOVED=true
fi

if [[ -f "$TESTS_META" ]]; then
  mv "$TESTS_META" "$TESTS_META_BACKUP"
  TESTS_META_MOVED=true
fi

"$UNITY_BIN" \
  -gvh_disable \
  -batchmode \
  -importPackage "$EDM_PACKAGE" \
  -nographics \
  -logFile "$SCRIPT_DIR/create_unity_strict.log" \
  -projectPath "$REPO_ROOT" \
  -exportPackage \
  Assets/AppsFlyer \
  "$OUTPUT_DIR/$PACKAGE_NAME" \
  -quit

echo "Package exported successfully to $OUTPUT_DIR/$PACKAGE_NAME"

if [[ "$PRODUCTION" == "true" && "$OUTPUT_DIR" == "$DEPLOY_PATH" ]]; then
  mkdir -p "$REPO_ROOT/strict-mode-sdk"
  mv "$OUTPUT_DIR/$PACKAGE_NAME" "$REPO_ROOT/strict-mode-sdk/$PACKAGE_NAME"
  rmdir "$OUTPUT_DIR" 2>/dev/null || true
  echo "Moved strict package to $REPO_ROOT/strict-mode-sdk/$PACKAGE_NAME"
fi
