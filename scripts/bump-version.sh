#!/usr/bin/env bash
#
# bump-version.sh — Update all AppsFlyer Unity plugin version surfaces
#
# Usage:
#   ./scripts/bump-version.sh \
#     --plugin-version 6.18.0-rc1 \
#     [--ios-pc-version 6.18.0] \
#     [--android-pc-version 2.2.0]
#
# The Android Unity bridge ships as a pre-built AAR inside the package (DELIVERY-137011), so there
# is no unity-wrapper Maven version to bump.
# iOS Purchase Connector defaults to --ios-sdk-version; override with --ios-pc-version.
# Android Purchase Connector version is independent; omit to leave it unchanged.
# Run from the repo root.

set -euo pipefail

PLUGIN_VERSION=""
ANDROID_PLUGIN_BRIDGE_VERSION=""
IOS_RPC_VERSION=""
ANDROID_PC_VERSION=""
IOS_PC_VERSION=""
ANDROID_BILLING_VERSION=""
ANDROID_SDK_VERSION=""
IOS_SDK_VERSION=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --plugin-version) PLUGIN_VERSION="$2"; shift 2 ;;
    --android-plugin-bridge-version) ANDROID_PLUGIN_BRIDGE_VERSION="$2"; shift 2 ;;
    --ios-rpc-version) IOS_RPC_VERSION="$2"; shift 2 ;;
    --unity-wrapper-version) echo "Warning: --unity-wrapper-version is ignored; the unity-wrapper artifact was removed (DELIVERY-137011)" >&2; shift 2 ;;
    --android-pc-version) ANDROID_PC_VERSION="$2"; shift 2 ;;
    --ios-pc-version) IOS_PC_VERSION="$2"; shift 2 ;;
    --android-billing-version) ANDROID_BILLING_VERSION="$2"; shift 2 ;;
    --android-sdk-version) ANDROID_SDK_VERSION="$2"; shift 2 ;;
    --ios-sdk-version) IOS_SDK_VERSION="$2"; shift 2 ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

[[ -z "$PLUGIN_VERSION" ]]                && { echo "Error: --plugin-version is required";                exit 1; }
[[ -z "$ANDROID_PLUGIN_BRIDGE_VERSION" ]] && { echo "Error: --android-plugin-bridge-version is required"; exit 1; }
[[ -z "$IOS_RPC_VERSION" ]]               && { echo "Error: --ios-rpc-version is required";               exit 1; }

BASE_VERSION="${PLUGIN_VERSION%%-rc*}"

echo "Bumping versions:"
echo "  plugin:                  $PLUGIN_VERSION"
echo "  plugin-base:             $BASE_VERSION"
echo "  android-plugin-bridge:   $ANDROID_PLUGIN_BRIDGE_VERSION"
echo "  ios-rpc:                 $IOS_RPC_VERSION"
echo "  ios-pc:                  ${IOS_PC_VERSION:-"(unchanged)"}"
echo "  android-pc:              ${ANDROID_PC_VERSION:-"(unchanged)"}"
echo "  android-billing:         ${ANDROID_BILLING_VERSION:-"(unchanged)"}"
echo "  android-sdk (native):    ${ANDROID_SDK_VERSION:-"(unchanged)"}"
echo "  ios-sdk (native):        ${IOS_SDK_VERSION:-"(unchanged)"}"
echo ""

# ── 1. Assets/AppsFlyer/package.json ─────────────────────────────────────────
PKG_JSON="Assets/AppsFlyer/package.json"
echo "[1/11] $PKG_JSON"
sed -i.bak "s/\"version\": \"[^\"]*\"/\"version\": \"$PLUGIN_VERSION\"/" "$PKG_JSON"
rm -f "${PKG_JSON}.bak"

# ── 2. Assets/AppsFlyer/AppsFlyer.cs ─────────────────────────────────────────
AF_CS="Assets/AppsFlyer/AppsFlyer.cs"
echo "[2/11] $AF_CS"
sed -i.bak "s/kAppsFlyerPluginVersion = \"[^\"]*\"/kAppsFlyerPluginVersion = \"$PLUGIN_VERSION\"/" "$AF_CS"
rm -f "${AF_CS}.bak"

# ── 3-6. Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml ───────────────────
# NOTE: every pattern below is anchored on both sides (spec="..." / version="...")
# so it only ever matches inside an XML attribute value, never free-text comment
# prose that happens to mention the same coordinate — a bare `af-android-plugin-bridge:[^"]*`
# with no right anchor will greedily eat comment text up to the next unrelated
# quote anywhere later in the file (see commit 00bdfd2 for the corruption that caused).
DEPS_XML="Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml"
echo "[3/11] $DEPS_XML — af-android-plugin-bridge"
sed -i.bak "s|spec=\"com.appsflyer:af-android-plugin-bridge:[^\"]*\"|spec=\"com.appsflyer:af-android-plugin-bridge:$ANDROID_PLUGIN_BRIDGE_VERSION\"|" "$DEPS_XML"

# iOS is SPM-only from 7.1.0: the remoteSwiftPackage version is what EDM4U resolves. The iosPod
# version is kept in step because each swiftPackage's replacesPod names that pod.
echo "[5/11] $DEPS_XML — AppsFlyerRPC (SPM appsflyer-apple-rpc + pod)"
sed -i.bak "s|url=\"https://github.com/AppsFlyerSDK/appsflyer-apple-rpc.git\" version=\"[^\"]*\"|url=\"https://github.com/AppsFlyerSDK/appsflyer-apple-rpc.git\" version=\"$IOS_RPC_VERSION\"|" "$DEPS_XML"
sed -i.bak "s|name=\"AppsFlyerRPC\" version=\"[^\"]*\"|name=\"AppsFlyerRPC\" version=\"$IOS_RPC_VERSION\"|" "$DEPS_XML"

if [[ -n "$IOS_PC_VERSION" ]]; then
  echo "[6/11] $DEPS_XML — PurchaseConnector (iOS, SPM PurchaseConnector-Dynamic + pod) → $IOS_PC_VERSION"
  sed -i.bak "s|url=\"https://github.com/AppsFlyerSDK/PurchaseConnector-Dynamic.git\" version=\"[^\"]*\"|url=\"https://github.com/AppsFlyerSDK/PurchaseConnector-Dynamic.git\" version=\"$IOS_PC_VERSION\"|" "$DEPS_XML"
  sed -i.bak "s|name=\"PurchaseConnector\" version=\"[^\"]*\"|name=\"PurchaseConnector\" version=\"$IOS_PC_VERSION\"|" "$DEPS_XML"
fi

if [[ -n "$ANDROID_PC_VERSION" ]]; then
  echo "[6b/11] $DEPS_XML — purchase-connector (Android)"
  sed -i.bak "s|spec=\"com.appsflyer:purchase-connector:[^\"]*\"|spec=\"com.appsflyer:purchase-connector:$ANDROID_PC_VERSION\"|" "$DEPS_XML"
fi

if [[ -n "$ANDROID_SDK_VERSION" ]]; then
  # Pinned since the unity-wrapper (whose BOM used to raise it) was removed (DELIVERY-137011).
  echo "[6d/11] $DEPS_XML — native Android SDK af-android-sdk → $ANDROID_SDK_VERSION"
  sed -i.bak "s|spec=\"com.appsflyer:af-android-sdk:[^\"]*\"|spec=\"com.appsflyer:af-android-sdk:$ANDROID_SDK_VERSION\"|" "$DEPS_XML"
fi

if [[ -n "$IOS_SDK_VERSION" ]]; then
  echo "[6c/11] $DEPS_XML — native iOS AppsFlyer SDK (AppsFlyerFramework-Dynamic / AppsFlyerFramework pod) → $IOS_SDK_VERSION"
  sed -i.bak "s|url=\"https://github.com/AppsFlyerSDK/AppsFlyerFramework-Dynamic.git\" version=\"[^\"]*\"|url=\"https://github.com/AppsFlyerSDK/AppsFlyerFramework-Dynamic.git\" version=\"$IOS_SDK_VERSION\"|" "$DEPS_XML"
  sed -i.bak "s|name=\"AppsFlyerFramework\" version=\"[^\"]*\"|name=\"AppsFlyerFramework\" version=\"$IOS_SDK_VERSION\"|" "$DEPS_XML"
fi
rm -f "${DEPS_XML}.bak"

# ── 7. android-unity-wrapper/gradle.properties (bridge AAR build) ─────────
# The bridge AAR (android-unity-wrapper/unitywrapper) compiles against
# these versions. Keep them equal to AppsFlyerDependencies.xml.
HARNESS_PROPS="android-unity-wrapper/gradle.properties"
set_prop() {
  local key="$1" value="$2"
  if grep -q "^$key=" "$HARNESS_PROPS"; then
    sed -i.bak "s|^$key=.*|$key=$value|" "$HARNESS_PROPS"
  else
    echo "$key=$value" >> "$HARNESS_PROPS"
  fi
  echo "  $key=$value"
}
if [[ -f "$HARNESS_PROPS" ]]; then
  echo "[7/11] $HARNESS_PROPS"
  set_prop ANDROID_PLUGIN_BRIDGE_VERSION "$ANDROID_PLUGIN_BRIDGE_VERSION"
  [[ -n "$ANDROID_PC_VERSION" ]]  && set_prop ANDROID_PC_VERSION "$ANDROID_PC_VERSION"
  [[ -n "$ANDROID_SDK_VERSION" ]] && set_prop ANDROID_SDK_VERSION "$ANDROID_SDK_VERSION"
  rm -f "${HARNESS_PROPS}.bak"
fi

# ── 8. android-unity-wrapper/unitywrapper/build.gradle ──────────────────────
UNITYWRAPPER_BUILD="android-unity-wrapper/unitywrapper/build.gradle"
if [[ -f "$UNITYWRAPPER_BUILD" ]]; then
  echo "[8/11] $UNITYWRAPPER_BUILD — af-android-plugin-bridge"
  sed -i.bak "s|af-android-plugin-bridge:[^'\"]*|af-android-plugin-bridge:$ANDROID_PLUGIN_BRIDGE_VERSION|" "$UNITYWRAPPER_BUILD"
  if [[ -n "$ANDROID_BILLING_VERSION" ]]; then
    echo "  billingclient:billing → $ANDROID_BILLING_VERSION"
    sed -i.bak "s|billingclient:billing:[^'\"]*|billingclient:billing:$ANDROID_BILLING_VERSION|" "$UNITYWRAPPER_BUILD"
  fi
  rm -f "${UNITYWRAPPER_BUILD}.bak"
fi

# ── 8b. test-app/Assets/Editor/TestAppDependencies.xml — Billing (test app only) ──
# The plugin does not declare Billing; the app supplies it. The test app pins it here.
TEST_DEPS_XML="test-app/Assets/Editor/TestAppDependencies.xml"
if [[ -n "$ANDROID_BILLING_VERSION" && -f "$TEST_DEPS_XML" ]]; then
  echo "[8b/11] $TEST_DEPS_XML — billingclient:billing → $ANDROID_BILLING_VERSION"
  sed -i.bak "s|spec=\"com.android.billingclient:billing:[^\"]*\"|spec=\"com.android.billingclient:billing:$ANDROID_BILLING_VERSION\"|" "$TEST_DEPS_XML"
  rm -f "${TEST_DEPS_XML}.bak"
fi

# ── 9. deploy/build_unity_package.sh ────────────────────────────────────────
# Only touch the top-of-file fallback default. The --version case branch builds
# PACKAGE_NAME from $2 at runtime and must never be overwritten with a literal —
# that's exactly the bug (--version silently ignored) fixed in that script; a
# blind s|| here would clobber the fix back in on every future version bump.
BUILD_SH="deploy/build_unity_package.sh"
echo "[9/11] $BUILD_SH"
sed -i.bak "/PACKAGE_NAME=\"appsflyer-unity-plugin-\$2/!s|PACKAGE_NAME=\"appsflyer-unity-plugin-[^\"]*\.unitypackage\"|PACKAGE_NAME=\"appsflyer-unity-plugin-${PLUGIN_VERSION}.unitypackage\"|" "$BUILD_SH"
rm -f "${BUILD_SH}.bak"

# ── 10. deploy/strict_mode_build_package.sh ──────────────────────────────────
# Same reasoning as step 9 — skip the --version case branch's $2-derived line.
STRICT_SH="deploy/strict_mode_build_package.sh"
echo "[10/11] $STRICT_SH"
sed -i.bak "/PACKAGE_NAME=\"appsflyer-unity-plugin-strict-mode-\$2/!s|PACKAGE_NAME=\"appsflyer-unity-plugin-strict-mode-[^\"]*\.unitypackage\"|PACKAGE_NAME=\"appsflyer-unity-plugin-strict-mode-${PLUGIN_VERSION}.unitypackage\"|" "$STRICT_SH"
rm -f "${STRICT_SH}.bak"

# ── 11. test-app/Assets/Plugins/Android/mainTemplate.gradle ──────────────────
# This file is only regenerated by the Android Resolver when it runs inside the
# Editor UI - CI's batch-mode builds never trigger it, so if this script doesn't
# also patch the already-resolved coordinates here, a version bump silently
# leaves CI building against the old af-android-plugin-bridge AAR (see commit
# 45df2922).
MAIN_GRADLE="test-app/Assets/Plugins/Android/mainTemplate.gradle"
if [[ -f "$MAIN_GRADLE" ]]; then
  echo "[11/11] $MAIN_GRADLE — af-android-plugin-bridge, af-android-sdk, purchase-connector, billing"
  sed -i.bak "s|com.appsflyer:af-android-plugin-bridge:[^']*|com.appsflyer:af-android-plugin-bridge:$ANDROID_PLUGIN_BRIDGE_VERSION|" "$MAIN_GRADLE"
  [[ -n "$ANDROID_SDK_VERSION" ]] && sed -i.bak "s|com.appsflyer:af-android-sdk:[^']*|com.appsflyer:af-android-sdk:$ANDROID_SDK_VERSION|" "$MAIN_GRADLE"
  [[ -n "$ANDROID_PC_VERSION" ]] && sed -i.bak "s|com.appsflyer:purchase-connector:[^']*|com.appsflyer:purchase-connector:$ANDROID_PC_VERSION|" "$MAIN_GRADLE"
  [[ -n "$ANDROID_BILLING_VERSION" ]] && sed -i.bak "s|com.android.billingclient:billing:[^']*|com.android.billingclient:billing:$ANDROID_BILLING_VERSION|" "$MAIN_GRADLE"
  rm -f "${MAIN_GRADLE}.bak"
fi

# ── CHANGELOG.md — update base version section (never RC-specific headers) ───
CHANGELOG="CHANGELOG.md"
CHANGELOG_HEADER="## v${BASE_VERSION}"
if [[ -f "$CHANGELOG" ]]; then
  CHANGELOG_BULLETS=(
    "* Update af-android-plugin-bridge version - $ANDROID_PLUGIN_BRIDGE_VERSION"
    "* Update AppsFlyerRPC version - $IOS_RPC_VERSION"
  )
  if [[ -n "$IOS_PC_VERSION" ]]; then
    CHANGELOG_BULLETS+=("* Update iOS Purchase Connector version - $IOS_PC_VERSION")
  fi
  if [[ -n "$ANDROID_PC_VERSION" ]]; then
    CHANGELOG_BULLETS+=("* Update Android Purchase Connector version - $ANDROID_PC_VERSION")
  fi
  if [[ "$PLUGIN_VERSION" != "$BASE_VERSION" ]]; then
    CHANGELOG_BULLETS+=("* Unity plugin version - $PLUGIN_VERSION")
  fi

  BULLETS_FILE=$(mktemp)
  TMP=$(mktemp)
  printf '%s\n' "${CHANGELOG_BULLETS[@]}" > "$BULLETS_FILE"

  if grep -qF "$CHANGELOG_HEADER" "$CHANGELOG"; then
    awk -v header="$CHANGELOG_HEADER" -v bullets_file="$BULLETS_FILE" '
      BEGIN {
        while ((getline line < bullets_file) > 0) {
          bullets[++bullet_count] = line
        }
        close(bullets_file)
      }
      function section_has_bullet(section_text, bullet) {
        return index(section_text, bullet) > 0
      }
      function flush_section() {
        if (!in_section) {
          return
        }
        print header
        printf "%s", section_body
        for (i = 1; i <= bullet_count; i++) {
          if (!section_has_bullet(section_body, bullets[i])) {
            print bullets[i]
          }
        }
        in_section = 0
        section_body = ""
      }
      {
        if ($0 == header) {
          flush_section()
          in_section = 1
          next
        }
        if (in_section && /^## /) {
          flush_section()
          print $0
          next
        }
        if (in_section) {
          section_body = section_body $0 "\n"
          next
        }
        print $0
      }
      END {
        if (in_section) {
          flush_section()
        }
      }
    ' "$CHANGELOG" > "$TMP"
    mv "$TMP" "$CHANGELOG"
    echo "[+] CHANGELOG.md — appended version bumps to $CHANGELOG_HEADER"
  else
    awk -v header="$CHANGELOG_HEADER" -v bullets_file="$BULLETS_FILE" '
      BEGIN {
        while ((getline line < bullets_file) > 0) {
          bullets[++bullet_count] = line
        }
        close(bullets_file)
      }
      /^# Versions/ {
        print
        print ""
        print header
        for (i = 1; i <= bullet_count; i++) {
          print bullets[i]
        }
        print ""
        inserted = 1
        next
      }
      { print }
      END {
        if (!inserted) {
          print ""
          print header
          for (i = 1; i <= bullet_count; i++) {
            print bullets[i]
          }
          print ""
        }
      }
    ' "$CHANGELOG" > "$TMP"
    mv "$TMP" "$CHANGELOG"
    echo "[+] CHANGELOG.md — created $CHANGELOG_HEADER with version bumps"
  fi

  rm -f "$BULLETS_FILE"
fi

# ── README.md / docs — "This plugin is built for" native SDK / PC version block ──
# These lines report the *native* Android/iOS AppsFlyer SDK versions (the values the
# production release Slack notification also reads straight from this file — see
# release_production_workflow.yml's "Read native SDK and Purchase Connector versions
# from README" step), not the af-android-plugin-bridge/AppsFlyerRPC bridge versions.
# Only update what we were actually given; leave the rest unchanged so this never
# clobbers a version that wasn't part of this bump.
update_doc_rpc_versions() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  [[ -n "$ANDROID_SDK_VERSION" ]] && sed -i.bak "s|- Android AppsFlyer SDK v[0-9][0-9.]*|- Android AppsFlyer SDK v$ANDROID_SDK_VERSION|" "$file"
  [[ -n "$IOS_SDK_VERSION" ]] && sed -i.bak "s|- iOS AppsFlyer SDK v[0-9][0-9.]*|- iOS AppsFlyer SDK v$IOS_SDK_VERSION|" "$file"
  [[ -n "$ANDROID_PC_VERSION" ]] && sed -i.bak "s|- Android Purchase Connector [0-9][0-9.]*|- Android Purchase Connector $ANDROID_PC_VERSION|" "$file"
  [[ -n "$IOS_PC_VERSION" ]] && sed -i.bak "s|- iOS Purchase Connector [0-9][0-9.]*|- iOS Purchase Connector $IOS_PC_VERSION|" "$file"
  rm -f "${file}.bak"
}

README="README.md"
if [[ -f "$README" ]]; then
  update_doc_rpc_versions "$README"
  sed -i.bak "s|af-android-plugin-bridge:[0-9][0-9.]*|af-android-plugin-bridge:$ANDROID_PLUGIN_BRIDGE_VERSION|g" "$README"
  sed -i.bak "s|AppsFlyerRPC', '[0-9][0-9.]*|AppsFlyerRPC', '$IOS_RPC_VERSION|g" "$README"
  rm -f "${README}.bak"
  echo "[+] README.md — updated RPC bridge and native SDK version references"
fi

INTRO="docs/Introduction.md"
if [[ -f "$INTRO" ]]; then
  update_doc_rpc_versions "$INTRO"
  echo "[+] docs/Introduction.md — updated RPC bridge version references"
fi

echo ""
echo "Done. Verify with: git diff"
