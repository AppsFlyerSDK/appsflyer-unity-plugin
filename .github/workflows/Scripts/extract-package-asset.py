#!/usr/bin/env python3
"""Copy one asset out of a .unitypackage.

Usage: extract-package-asset.py <package.unitypackage> <asset path> <output file>
Example: extract-package-asset.py appsflyer-unity-plugin-7.0.43.unitypackage \
           Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar Plugins/Android/AppsFlyerUnityBridge.aar

The UPM branches are split from git (git subtree split -P Assets/AppsFlyer), and the bridge AAR is
not in git (DELIVERY-137011). The UPM jobs use this script to take the AAR from the released package.
"""
import os
import sys
import tarfile


def main() -> int:
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    package, asset_path, output = sys.argv[1:]
    with tarfile.open(package, "r:gz") as tar:
        members = {m.name.lstrip("./"): m for m in tar.getmembers()}
        for name, member in members.items():
            if not name.endswith("/pathname"):
                continue
            lines = tar.extractfile(member).read().decode("utf-8").splitlines()
            if not lines or lines[0].strip() != asset_path:
                continue
            asset = members.get(name[: -len("pathname")] + "asset")
            if asset is None:
                break
            os.makedirs(os.path.dirname(output) or ".", exist_ok=True)
            with open(output, "wb") as out:
                out.write(tar.extractfile(asset).read())
            print(f"Extracted {asset_path} -> {output}")
            return 0
    print(f"Error: {asset_path} not found in {package}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
