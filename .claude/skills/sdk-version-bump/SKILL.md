---
name: sdk-version-bump
description: Safely bump the wrapped Android SDK or iOS SDK version in the AppsFlyer Unity plugin, update the plugin version if needed, and validate all related files, including the versions the bridge AAR compiles against.
---

# SDK Version Bump

Use this skill when updating the native Android or iOS SDK version wrapped by the AppsFlyer Unity plugin.

## Goal

Perform a safe, consistent version bump across C#, Android, and iOS plugin layers, keeping the bridge AAR's compile versions equal to AppsFlyerDependencies.xml.

## Workflow

1. Identify which SDK is being bumped: Android SDK | iOS SDK | both
2. Locate current versions:
   - Version constant in `Assets/AppsFlyer/AppsFlyer.cs`
   - `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml` and `android-unity-wrapper/gradle.properties`
   - iOS podspec or dependency declarations
   - `CHANGELOG.md`
3. Update the native SDK version in all required places.
4. Run `scripts/bump-version.sh`; it updates the XML, `android-unity-wrapper` (properties and `unitywrapper/build.gradle`), the test-app mainTemplate and Billing pin together.
5. Decide whether the Unity plugin version must also be bumped.
6. Check whether changelog must be updated.
7. Note that `deploy/` `.unitypackage` files must be regenerated on release.
8. Summarize: old version, new version, files changed, billing library impact, compatibility risk, validation steps.

## What to Check

### Android
- `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml` — `af-android-plugin-bridge` and `purchase-connector` versions
- `android-unity-wrapper/gradle.properties` — `ANDROID_PLUGIN_BRIDGE_VERSION`, `ANDROID_SDK_VERSION`, `ANDROID_PC_VERSION` (bridge AAR build; keep equal to the XML)
- `android-unity-wrapper/unitywrapper/build.gradle` — `af-android-plugin-bridge` and compile-only Billing versions
- `test-app/Assets/Editor/TestAppDependencies.xml` — Billing pin for the test app
- There is no `unity-wrapper` version: the bridge ships as a pre-built AAR inside the package, built from `android-unity-wrapper/unitywrapper` (its versions in `android-unity-wrapper/gradle.properties` are bumped with the XML)

### iOS
- iOS podspec or pod dependency declarations
- `AppsFlyerDependencies.xml` — `PurchaseConnector` iosPod version (defaults to `--ios-sdk-version`, override with `--ios-pc-version`)
- `README.md` and `docs/Introduction.md` — `iOS Purchase Connector` line must match iOS SDK version
- `AppsFlyeriOSWrapper.mm` — version constants if any

### Unity plugin
- `Assets/AppsFlyer/AppsFlyer.cs` — version constant
- `CHANGELOG.md`
- `deploy/` `.unitypackage` files (must regenerate after bump)

## Output Format

Return:
- Summary
- SDK bumped: Android | iOS | Both
- Previous version → New version
- Billing version change: Yes | No (the app supplies Billing 8.x)
- Files updated
- Plugin version impact
- Changelog impact
- `.unitypackage` regeneration required: Yes | No
- Validation steps
- Compatibility risk

## Rules

- **iOS Purchase Connector defaults to iOS SDK version** but can be overridden independently with `--ios-pc-version`.
- **Android Purchase Connector version is independent** — pass `--android-pc-version` to `bump-version.sh` to update it; omit to leave it unchanged.
- Billing has one version (8.x), set with `--android-billing-version`; there are no v7/v8 variants.
- Do not update only one place if multiple version declarations exist.
- `.unitypackage` files are release artifacts — flag them as needing regeneration.
- Prefer a minimal and consistent change set.
