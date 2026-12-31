---
id: F-065
name: Android Bridge AAR Build and Packaging
type: buildAndPackaging
platform: android
status: active
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
Since 7.0.43 (DELIVERY-137011) the Android bridge classes (`AppsFlyerRPCBridge`, `AppsFlyerAndroidWrapper`, `PurchaseRevenueBridge`) ship inside the package as a pre-built `AppsFlyerUnityBridge.aar` instead of the Maven `com.appsflyer:unity-wrapper` artifact. This removes a separate Maven release from every plugin release and guarantees the bridge matches the C# code. Without the AAR the C# RPC client cannot load its bridge and the plugin does nothing on Android.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
At release / packaging time: `scripts/build-android-bridge.sh` (called by the `deploy/*_package.sh` scripts and by the `bridge-source` job of `rc-release.yml`). At app build time: `AppsFlyerStaleWrapperCheck` runs after Unity generates the Gradle project.

---

## Call Chain
```
scripts/build-android-bridge.sh [--skip-tests | --from <aar> | BRIDGE_AAR=<aar>]
  → (cd android-unity-wrapper && ./gradlew :unitywrapper:testReleaseUnitTest :unitywrapper:assembleRelease)
      android-unity-wrapper/unitywrapper/build.gradle — compileSdk 34, minSdk 16, af-android-sdk-bom, af-android-plugin-bridge 7.0.13,
      compileOnly purchase-connector 2.3.0, billing 8.0.0
  → cp …/unitywrapper-release.aar → Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar   (git-ignored)
  → restores the committed AppsFlyerUnityBridge.aar.meta if missing (stable GUID)

.github/workflows/rc-release.yml  bridge-source (RC-BRIDGE-SOURCE, JDK 17) → upload artifact → build-package

Unity Android build:
  AppsFlyerStaleWrapperCheck.OnPostGenerateGradleAndroidProject(unityLibraryPath)   [Assets/AppsFlyer/Editor/AppsFlyerStaleWrapperCheck.cs]
    → !HasBridgeAar(libs/AppsFlyerUnityBridge*.aar) → BuildFailedException
    → FindStaleWrapper: com.appsflyer:unity-wrapper in *.gradle (comments stripped) or unity-wrapper*.aar → BuildFailedException

Runtime: AppsFlyerRPCClient.TryLoadAndroidBridge → new AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")   (see F-003)
```

---

## Files
| File | Role |
|------|------|
| `scripts/build-android-bridge.sh` | Builds/tests the AAR and installs it into the package |
| `android-unity-wrapper/unitywrapper/build.gradle` | Bridge module: SDK levels and dependencies |
| `android-unity-wrapper/gradle.properties` | `ANDROID_SDK_VERSION` and other versions bumped by `scripts/bump-version.sh` |
| `Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar.meta` | Committed importer settings, GUID `16fc36e25185429f8acb9d0d6d5eae0f` |
| `Assets/AppsFlyer/Editor/AppsFlyerStaleWrapperCheck.cs` | Build-time guard for a missing AAR or a leftover unity-wrapper |
| `.github/workflows/rc-release.yml` | `bridge-source` job builds the AAR once per RC |
| `.gitignore` | Ignores the AAR itself |

---

## Input / Output
| | |
|--|--|
| **Input** | Kotlin/Java sources in `android-unity-wrapper/unitywrapper`. |
| **Output** | `AppsFlyerUnityBridge.aar` inside the `.unitypackage` / UPM branch; a failed build with an actionable message if it is missing or the old wrapper is still referenced. |

---

## Tests
`Assets/AppsFlyer/Tests/Editor/AppsFlyerStaleWrapperCheckTests.cs` (EditMode): `CleanProject_PassesAndDoesNotThrow`, `WrapperInUnityLibraryGradle_FailsBuildWithClearMessage`, `WrapperInLauncherGradle_IsFound`, `WrapperInRootGradle_IsFound`, `WrapperAarInLibs_IsFound`, `BridgeAar_IsNotTakenForTheOldWrapper`, `MissingBridgeAar_FailsBuildWithClearMessage`, `TrailingAndBlockComments_AreIgnored`, `WrapperAfterUrlOnSameLine_IsFound`, `CommentedOutWrapper_IsIgnored`. Bridge unit tests in `AppsFlyerRPCBridgeTest.kt` run as part of the build script.

---

## Known Limitations
- A fresh clone has no AAR: Android builds from the repo fail (by design, via `AppsFlyerStaleWrapperCheck`) until `scripts/build-android-bridge.sh` is run.
- The `.meta` GUID must never change; regenerating it breaks projects that reference the asset.
- `purchase-connector` is `compileOnly`, so the AAR does not carry it — the app build must resolve it (F-066).
- `CLAUDE.md` still lists `AppsFlyerAndroid.cs` / `AppsFlyeriOS.cs` as key files; they no longer exist on this branch.

---

## Dependencies
```mermaid
flowchart LR
    F065["F-065 · Android Bridge AAR Build and Packaging"]:::buildAndPackaging
    classDef buildAndPackaging fill:#7048E8,color:#fff
```

No declared dependencies: it is a root build input; the RPC transport (F-003), Purchase Connector (F-045) and the distribution packages (F-070) depend on it.
