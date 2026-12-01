#!/usr/bin/env bash
# Local mirror of the Android E2E in CI (.github/workflows/e2e-manual.yml -> rc-e2e-android.yml).
# Runs the same steps with your own Unity seat and a local emulator instead of game-ci and the
# self-hosted runner:
#
#   1. Build the regular .unitypackage from this checkout   (deploy/build_unity_package.sh)
#   2. Import it into a throwaway copy of test-app           (scripts/import-unity-package.py)
#   3. Build the APK with BuildScript.BuildAndroid           (same method game-ci calls)
#   4. Verify the APK contents                                (same dex checks as CI, plus the
#                                                              bridge classes from AppsFlyerUnityBridge.aar)
#   5. Boot the emulator, install, run the scenario runner   (scripts/af-scenario-runner.sh)
#
# test-app itself is never modified: steps 2-3 run in .af-local/test-app, which keeps its
# Library/ between runs so later builds are faster.
#
# Usage: scripts/e2e-android-local.sh [--skip-package] [--skip-build] [--clean]
#                                     [--avd NAME] [--plan PATH] [--version LABEL]
#
# Environment:
#   UNITY_PATH  Unity binary. Default: Unity Hub 6000.3.5f1, the version CI builds the APK with.
#   ENV_FILE    test-app .env (CI writes it from the ENV_FILE secret).
#               Default: test-app/Assets/StreamingAssets/.env
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

UNITY_PATH="${UNITY_PATH:-/Applications/Unity/Hub/Editor/6000.3.5f1/Unity.app/Contents/MacOS/Unity}"
ENV_FILE="${ENV_FILE:-$REPO_ROOT/test-app/Assets/StreamingAssets/.env}"
AVD="test"                       # Pixel 9 Pro, API 36, google_apis_playstore, arm64-v8a = CI
PLAN=".af-e2e/test-plan.json"
VERSION="local-e2e"
SKIP_PACKAGE=false
SKIP_BUILD=false
CLEAN=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-package) SKIP_PACKAGE=true ;;
    --skip-build)   SKIP_BUILD=true; SKIP_PACKAGE=true ;;
    --clean)        CLEAN=true ;;
    --avd)          AVD="$2"; shift ;;
    --plan)         PLAN="$2"; shift ;;
    --version)      VERSION="$2"; shift ;;
    -h|--help)      sed -n 2,24p "$0"; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

WORK="$REPO_ROOT/.af-local"
PKG_DIR="$WORK/unitypackages"
PKG="$PKG_DIR/appsflyer-unity-plugin-$VERSION.unitypackage"
PROJECT="$WORK/test-app"
APK_SRC="$PROJECT/Build/Android/com.appsflyer.engagement.apk"
APK_DEST="$REPO_ROOT/test-app/Build/Android/com.appsflyer.engagement.apk"   # config.android.apk_path
LOG_DIR="$WORK/logs"
SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
[[ -d "$SDK_ROOT/emulator" ]] || SDK_ROOT="$HOME/Library/Android/sdk"

step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
fail() { echo "ERROR: $*" >&2; exit 1; }

mkdir -p "$WORK" "$LOG_DIR"
# Keep .af-local out of git without touching the tracked .gitignore.
EXCLUDE="$(git rev-parse --git-common-dir)/info/exclude"
grep -qxF '.af-local/' "$EXCLUDE" 2>/dev/null || echo '.af-local/' >> "$EXCLUDE"

command -v jq >/dev/null || fail "jq is required (brew install jq)"
command -v adb >/dev/null || fail "adb not found in PATH"

# ── 1. Package ────────────────────────────────────────────────────────────────
if ! $SKIP_PACKAGE; then
  step "1/5 Build .unitypackage ($VERSION)"
  [[ -x "$UNITY_PATH" ]] || fail "Unity not found: $UNITY_PATH (set UNITY_PATH)"
  rm -rf "$PKG_DIR"
  # build_unity_package.sh opens the repo root as a Unity project and is written for CI's
  # throwaway checkout: it re-imports EDM4U, rewrites ProjectVersion.txt and deletes Packages/.
  # Put those paths back afterwards, but only if they had no local changes beforehand.
  ROOT_PATHS=(Assets/ExternalDependencyManager Packages ProjectSettings/ProjectVersion.txt ProjectSettings/ProjectSettings.asset)
  ROOT_EXTRA=(Assets/PlayServicesResolver Assets/PlayServicesResolver.meta ProjectSettings/Packages)
  ROOT_WAS_CLEAN=false
  if [[ -z "$(git status --porcelain -- "${ROOT_PATHS[@]}" "${ROOT_EXTRA[@]}")" ]]; then ROOT_WAS_CLEAN=true; fi
  # Always rebuild the bridge AAR from source, so a stale AppsFlyerUnityBridge.aar is never packaged.
  UNITY_PATH="$UNITY_PATH" scripts/build-android-bridge.sh || fail "scripts/build-android-bridge.sh failed"
  set +e
  UNITY_PATH="$UNITY_PATH" deploy/build_unity_package.sh --version "$VERSION" --output-dir "$PKG_DIR"
  PKG_EXIT=$?
  set -e
  if $ROOT_WAS_CLEAN; then
    git checkout -- "${ROOT_PATHS[@]}"
    # Untracked files EDM4U/Unity added under the tracked paths (the paths were clean before).
    git clean -fdq -- Assets/ExternalDependencyManager Packages
    rm -rf "${ROOT_EXTRA[@]}"
  else
    echo "WARNING: repo-root Unity project had local changes before packaging; not restoring ${ROOT_PATHS[*]}"
  fi
  [[ $PKG_EXIT -eq 0 ]] || fail "deploy/build_unity_package.sh failed (exit $PKG_EXIT)"
  [[ -f "$PKG" ]] || fail "package not produced: $PKG"
  echo "--- Bridge AAR in package:"
  PKG_LIST="$(mktemp -d)"
  tar -xzf "$PKG" -C "$PKG_LIST" '*/pathname'
  # Unity writes each pathname without a trailing newline; awk 1 prints one per line.
  awk 1 "$PKG_LIST"/*/pathname | grep -xF 'Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar' \
    || { rm -rf "$PKG_LIST"; fail "AppsFlyerUnityBridge.aar missing from package"; }
  rm -rf "$PKG_LIST"
fi

# ── 2 + 3. Import into a copy of test-app, build APK ──────────────────────────
if ! $SKIP_BUILD; then
  step "2/5 Prepare test-app copy and import package"
  [[ -f "$PKG" ]] || fail "package missing: $PKG (run without --skip-package)"
  [[ -s "$ENV_FILE" ]] || fail ".env missing: $ENV_FILE (set ENV_FILE)"
  if $CLEAN; then rm -rf "$PROJECT"; fi
  mkdir -p "$PROJECT"
  # Mirror test-app, but keep the copy's Library/ (like CI's Library cache) unless --clean.
  rsync -a --delete --exclude '/Library/' --exclude '/Temp/' --exclude '/Logs/' \
        --exclude '/Build/' --exclude '/obj/' "$REPO_ROOT/test-app/" "$PROJECT/"
  python3 scripts/import-unity-package.py \
    --package "$PKG" \
    --project "$PROJECT" \
    --remove-manifest-dependency appsflyer-unity-plugin \
    --clean Assets/AppsFlyer
  mkdir -p "$PROJECT/Assets/StreamingAssets"
  cp "$ENV_FILE" "$PROJECT/Assets/StreamingAssets/.env"

  step "3/5 Build APK (BuildScript.BuildAndroid)"
  [[ -x "$UNITY_PATH" ]] || fail "Unity not found: $UNITY_PATH (set UNITY_PATH)"
  rm -rf "$PROJECT/Build"
  set +e
  "$UNITY_PATH" -batchmode -nographics -quit \
    -projectPath "$PROJECT" \
    -buildTarget Android \
    -executeMethod BuildScript.BuildAndroid \
    -logFile "$LOG_DIR/unity-build.log"
  BUILD_EXIT=$?
  set -e
  echo "Unity build log: $LOG_DIR/unity-build.log"
  [[ $BUILD_EXIT -eq 0 && -f "$APK_SRC" ]] || {
    grep -nE "error|Exception|FAILED" "$LOG_DIR/unity-build.log" | tail -40
    fail "Unity build failed (exit $BUILD_EXIT)"
  }
  mkdir -p "$(dirname "$APK_DEST")"
  cp "$APK_SRC" "$APK_DEST"
fi
[[ -f "$APK_DEST" ]] || fail "APK not found: $APK_DEST"

# ── 4. Verify APK ─────────────────────────────────────────────────────────────
step "4/5 Verify APK contents"
DEX_DIR="$(mktemp -d)"
trap 'rm -rf "$DEX_DIR"' EXIT
unzip -q -o "$APK_DEST" 'classes*.dex' -d "$DEX_DIR"
DEX_STRINGS="$DEX_DIR/strings.txt"
strings "$DEX_DIR"/classes*.dex > "$DEX_STRINGS"
need_class() {
  if grep -qF "$1" "$DEX_STRINGS"; then echo "FOUND   $1"; else fail "missing from APK: $1 ($2)"; fi
}
need_class 'Lcom/appsflyer/AppsFlyerLib;' "af-android-sdk"
need_class 'Lcom/appsflyer/pluginbridge/handler/AppsFlyerRpcHandler;' "af-android-plugin-bridge"
need_class 'Lcom/appsflyer/api/PurchaseClient;' "purchase-connector"
need_class 'Lcom/appsflyer/unity/AppsFlyerRPCBridge;' "AppsFlyerUnityBridge.aar"
need_class 'Lcom/appsflyer/unity/AppsFlyerAndroidWrapper;' "AppsFlyerUnityBridge.aar"
need_class 'Lcom/appsflyer/unity/PurchaseRevenueBridge$UnityPurchaseRevenueBridge;' "AppsFlyerUnityBridge.aar"
if [[ -f "$LOG_DIR/unity-build.log" ]] && grep -q 'com.appsflyer:unity-wrapper' "$LOG_DIR/unity-build.log"; then
  fail "unity-wrapper still referenced in the Unity/Gradle build log"
fi
if [[ -d "$PROJECT/Library/Bee/Android/Prj" ]] && \
   grep -rqs 'com.appsflyer:unity-wrapper' --include='*.gradle' "$PROJECT/Library/Bee/Android/Prj"; then
  fail "unity-wrapper still referenced in the generated Gradle project"
fi
echo "OK      no unity-wrapper in build log / generated Gradle project"

# ── 5. Emulator + scenario runner ─────────────────────────────────────────────
step "5/5 Run E2E scenarios ($PLAN) on AVD '$AVD'"
# Use the requested AVD only, never another attached device. ANDROID_SERIAL makes every adb call below
# target it. An emulator's AVD name comes from "adb -s <serial> emu avd name".
find_avd_serial() {
  local s
  for s in $(adb devices | awk 'NR>1 && $1 ~ /^emulator-/ {print $1}'); do
    [[ "$(adb -s "$s" emu avd name 2>/dev/null | head -1 | tr -d '\r')" == "$AVD" ]] && { echo "$s"; return 0; }
  done
  return 1
}
# Bounded replacement for "adb wait-for-device", which waits forever if the emulator never comes up.
wait_for_device() {
  local limit="$1" waited=0
  until [[ "$(adb get-state 2>/dev/null)" == "device" ]]; do
    sleep 3; waited=$((waited+3)); [[ $waited -lt $limit ]] || fail "device $ANDROID_SERIAL not online after ${limit}s (see $LOG_DIR/emulator.log)"
  done
}
if ! SERIAL="$(find_avd_serial)"; then
  echo "Booting emulator $AVD (same options as CI)"
  nohup "$SDK_ROOT/emulator/emulator" -avd "$AVD" \
    -dns-server 8.8.8.8,1.1.1.1 -no-snapshot -no-boot-anim -accel on \
    > "$LOG_DIR/emulator.log" 2>&1 &
  waited=0
  until SERIAL="$(find_avd_serial)"; do
    sleep 3; waited=$((waited+3)); [[ $waited -lt 180 ]] || fail "emulator $AVD did not appear in adb after 180s (see $LOG_DIR/emulator.log)"
  done
fi
export ANDROID_SERIAL="$SERIAL"
echo "Using $ANDROID_SERIAL (AVD $AVD)"
wait_for_device 300
timeout_sec=300; waited=0
until [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]; do
  sleep 3; waited=$((waited+3)); [[ $waited -lt $timeout_sec ]] || fail "emulator did not boot in ${timeout_sec}s"
done
# Same as reactivecircus/android-emulator-runner's disable-animations: true
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0

set +e
mkdir -p .af-e2e/reports .af-smoke/reports
adb root >/dev/null 2>&1 || true
wait_for_device 120
waited=0
until [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]] && adb shell pidof com.android.vending >/dev/null 2>&1; do
  sleep 3; waited=$((waited+3))
  if [[ $waited -ge 120 ]]; then echo "WARNING: Play Store did not report ready within 120s; proceeding anyway"; break; fi
done
sleep 15
adb logcat -c
adb logcat > .af-e2e/reports/device-logcat-full.txt 2>&1 &
LOGCAT_PID=$!
{ echo "=== adb install -r \"$APK_DEST\" ==="; adb install -r "$APK_DEST"; } > .af-e2e/reports/adb-install.log 2>&1
INSTALL_EXIT=$?
if [[ $INSTALL_EXIT -ne 0 ]] && grep -q INSTALL_FAILED_UPDATE_INCOMPATIBLE .af-e2e/reports/adb-install.log; then
  # The device has the app signed with another key (for example the CI build): remove it and install again.
  { echo "=== signature mismatch: adb uninstall com.appsflyer.engagement, then install again ==="
    adb uninstall com.appsflyer.engagement; adb install -r "$APK_DEST"; } >> .af-e2e/reports/adb-install.log 2>&1
  INSTALL_EXIT=$?
fi
cat .af-e2e/reports/adb-install.log
if [[ $INSTALL_EXIT -ne 0 ]]; then
  echo "ERROR: adb install failed with exit $INSTALL_EXIT"
  RUNNER_EXIT=$INSTALL_EXIT
else
  adb shell am force-stop com.appsflyer.engagement
  AF_QA_POST_MARKER_WAIT_SEC=30 scripts/af-scenario-runner.sh --platform android --plan "$PLAN" --verbose
  RUNNER_EXIT=$?
fi
kill "$LOGCAT_PID" >/dev/null 2>&1
echo
echo "Reports: $REPO_ROOT/.af-e2e/reports/  (full logcat: device-logcat-full.txt)"
exit $RUNNER_EXIT
