import argparse
import json
import re
import sys
import tempfile
import zipfile
from pathlib import Path

from unitypackage_extractor.extractor import extractPackage


def read_text(path):
    return path.read_text(encoding="utf-8", errors="replace")


def require_file(root, relative_path):
    path = root / relative_path
    if not path.is_file():
        raise AssertionError(f"Missing expected file: {relative_path}")
    return path


def assert_contains(path, expected):
    content = read_text(path)
    if expected not in content:
        raise AssertionError(f"{path} does not contain expected text: {expected}")


def assert_json_version(path, version):
    content = json.loads(read_text(path))
    actual = content.get("version")
    if actual != version:
        raise AssertionError(f"{path} version is {actual!r}, expected {version!r}")


def assert_no_rc_metadata(root, base_version):
    rc_pattern = re.compile(rf"{re.escape(base_version)}-rc[0-9]+")
    for path in root.rglob("*"):
        if not path.is_file():
            continue
        content = path.read_bytes().decode("utf-8", errors="ignore")
        match = rc_pattern.search(content)
        if match:
            rel = path.relative_to(root)
            raise AssertionError(f"RC metadata {match.group(0)!r} found in {rel}")


def validate_common_surfaces(root, version):
    appsflyer_root = root / "Assets" / "AppsFlyer"
    assert_json_version(appsflyer_root / "package.json", version)
    assert_contains(
        require_file(appsflyer_root, "AppsFlyer.cs"),
        f'kAppsFlyerPluginVersion = "{version}"',
    )
    assert_no_rc_metadata(appsflyer_root, version)


BRIDGE_AAR = "Plugins/Android/AppsFlyerUnityBridge.aar"
BRIDGE_CLASSES = (
    "com/appsflyer/unity/AppsFlyerRPCBridge.class",
    "com/appsflyer/unity/AppsFlyerAndroidWrapper.class",
    "com/appsflyer/unity/PurchaseRevenueBridge$UnityPurchaseRevenueBridge.class",
)


def validate_android_bridge(root):
    # DELIVERY-137011: the Android bridge ships only as this AAR (no unity-wrapper Maven artifact),
    # so a package without it builds but every Android call fails with ClassNotFoundException.
    aar = require_file(root / "Assets" / "AppsFlyer", BRIDGE_AAR)
    with zipfile.ZipFile(aar) as outer:
        with outer.open("classes.jar") as classes_file:
            with zipfile.ZipFile(classes_file) as classes:
                names = set(classes.namelist())
    missing = [c for c in BRIDGE_CLASSES if c not in names]
    if missing:
        raise AssertionError(f"{BRIDGE_AAR} is missing classes: {missing}")


def validate_strict_surfaces(root):
    # disableAdvertisingIdentifier and waitForATTUserAuthorizationWithTimeoutInterval used to be
    # strict mode's differentiator (commented out of AppsFlyeriOSWrapper.mm), but the RPC bridge
    # rewrite (1507c8c1) removed both APIs entirely, from the public surface and the native
    # wrapper, for regular and strict alike (see Tests_Suite.cs's WaitForATT_NoLongerFiresAnyRPCCall).
    # Strict mode's differentiator is the iOS dependency swap in deploy/strict_mode_build_package.sh:
    # strict SPM products (incl. PurchaseConnector-Strict), /Strict pod names, and no framework embedding.
    appsflyer_root = root / "Assets" / "AppsFlyer"
    deps = require_file(appsflyer_root, "Editor/AppsFlyerDependencies.xml")
    assert_contains(deps, 'url="https://github.com/AppsFlyerSDK/AppsFlyerFramework-Strict.git"')
    assert_contains(deps, '<swiftPackage name="AppsFlyerLib-Strict" replacesPod="AppsFlyerFramework/Strict"/>')
    assert_contains(deps, '<swiftPackage name="AppsFlyerRPCStrict" replacesPod="AppsFlyerRPC/Strict"/>')
    assert_contains(deps, 'name="AppsFlyerFramework/Strict"')
    assert_contains(deps, 'name="AppsFlyerRPC/Strict"')
    assert_contains(deps, 'url="https://github.com/AppsFlyerSDK/PurchaseConnector-Strict.git"')
    assert_contains(deps, '<swiftPackage name="PurchaseConnector-Strict" replacesPod="PurchaseConnector/Strict"/>')
    assert_contains(deps, 'name="PurchaseConnector/Strict"')
    for forbidden in ("PurchaseConnector-Dynamic", "AppsFlyerFramework-Dynamic"):
        if forbidden in read_text(deps):
            raise AssertionError(f"strict AppsFlyerDependencies.xml still declares {forbidden}")
    post_build = require_file(appsflyer_root, "Editor/AppsFlyerPostBuildProcessor.cs")
    assert_contains(post_build, "StrictModePackage = true;")


def main():
    parser = argparse.ArgumentParser(
        description="Validate production Unity packages contain base-version metadata."
    )
    parser.add_argument("--version", required=True)
    parser.add_argument("--regular", required=True)
    parser.add_argument("--strict", required=True)
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as temp_dir:
        temp = Path(temp_dir)
        regular_root = temp / "regular"
        strict_root = temp / "strict"
        extractPackage(args.regular, outputPath=str(regular_root))
        extractPackage(args.strict, outputPath=str(strict_root))

        validate_common_surfaces(regular_root, args.version)
        validate_common_surfaces(strict_root, args.version)
        validate_android_bridge(regular_root)
        validate_android_bridge(strict_root)
        validate_strict_surfaces(strict_root)

    print(f"Production package validation passed for {args.version}.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Production package validation failed: {exc}", file=sys.stderr)
        sys.exit(1)
