#!/usr/bin/env bash
# Builds the AppsFlyer Unity Android bridge AAR and puts it in the package:
#   android-unity-wrapper/unitywrapper (Kotlin + Java)  ->  Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar
#
# The AAR is a build output: it is git-ignored and never published to Maven (DELIVERY-137011).
# CI builds it once (rc-release RC-BRIDGE-SOURCE), uploads it as a workflow artifact, and the
# package job installs that same file (BRIDGE_AAR=<file>).
# deploy/*_package.sh call this script before every export, so a stale local AAR never ships.
#
# Usage:
#   scripts/build-android-bridge.sh                 # unit tests + assembleRelease, then copy
#   scripts/build-android-bridge.sh --skip-tests    # assembleRelease only
#   scripts/build-android-bridge.sh --from <aar>    # install an AAR that was already built
#   BRIDGE_AAR=<aar> scripts/build-android-bridge.sh   # same as --from <aar>
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HARNESS="$REPO_ROOT/android-unity-wrapper"
BUILT_AAR="$HARNESS/unitywrapper/build/outputs/aar/unitywrapper-release.aar"
DEST="$REPO_ROOT/Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar"
# GUID in the committed AppsFlyerUnityBridge.aar.meta. It must not change between releases.
EXPECTED_GUID="16fc36e25185429f8acb9d0d6d5eae0f"

FROM="${BRIDGE_AAR:-}"
SKIP_TESTS=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --from) FROM="$2"; shift 2 ;;
    --skip-tests) SKIP_TESTS=true; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$FROM" ]]; then
  # Local convenience defaults; CI sets JAVA_HOME and ANDROID_HOME itself.
  if [[ ! -d "${ANDROID_HOME:-}" && ! -d "${ANDROID_SDK_ROOT:-}" && -d "$HOME/Library/Android/sdk" ]]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk" ANDROID_SDK_ROOT="$HOME/Library/Android/sdk"
  fi
  # UNITY_PATH is <editor>/Unity.app/Contents/MacOS/Unity; Unity's JDK is <editor>/PlaybackEngines/AndroidPlayer/OpenJDK.
  if [[ -z "${JAVA_HOME:-}" && -n "${UNITY_PATH:-}" ]]; then
    UNITY_EDITOR_DIR="$(cd "$(dirname "$UNITY_PATH")/../../.." 2>/dev/null && pwd || true)"
    UNITY_JDK="$UNITY_EDITOR_DIR/PlaybackEngines/AndroidPlayer/OpenJDK"
    if [[ -n "$UNITY_EDITOR_DIR" && -d "$UNITY_JDK" ]]; then
      export JAVA_HOME="$UNITY_JDK"
    else
      echo "Note: no Unity JDK next to UNITY_PATH ($UNITY_PATH); using the java on PATH"
    fi
  fi

  TASKS=(:unitywrapper:assembleRelease)
  $SKIP_TESTS || TASKS=(:unitywrapper:testReleaseUnitTest "${TASKS[@]}")
  echo "Building bridge AAR: ${TASKS[*]}"
  (cd "$HARNESS" && ./gradlew --no-daemon -q "${TASKS[@]}")
  FROM="$BUILT_AAR"
fi

[[ -f "$FROM" ]] || { echo "Error: bridge AAR not found: $FROM" >&2; exit 1; }
unzip -l "$FROM" classes.jar >/dev/null || { echo "Error: $FROM is not an AAR (no classes.jar)" >&2; exit 1; }

# Unity deletes the committed .meta if the project was opened while the AAR was missing (fresh clone).
# Restore it so the asset GUID and the Android-only import settings stay the same.
# Check it before copying, so a failed check never leaves an AAR without its .meta.
if [[ ! -f "$DEST.meta" ]]; then
  git -C "$REPO_ROOT" checkout -- "${DEST#"$REPO_ROOT/"}.meta" 2>/dev/null && echo "Restored $DEST.meta"
fi
grep -q "^guid: $EXPECTED_GUID\$" "$DEST.meta" 2>/dev/null || {
  echo "Error: $DEST.meta is missing or its GUID is not $EXPECTED_GUID. Restore it with: git checkout -- ${DEST#"$REPO_ROOT/"}.meta" >&2
  exit 1
}
mkdir -p "$(dirname "$DEST")"
if [[ ! "$FROM" -ef "$DEST" ]]; then
  # Copy to a temp file and rename, so an interrupted copy never leaves a truncated AAR. The temp name
  # starts with "." so Unity never imports or exports it, and the trap removes it on any exit.
  TMP_AAR="$(dirname "$DEST")/.AppsFlyerUnityBridge.aar.tmp.$$"
  trap 'rm -f "$TMP_AAR"' EXIT
  cp "$FROM" "$TMP_AAR"
  mv -f "$TMP_AAR" "$DEST"
fi
echo "Installed $DEST"
