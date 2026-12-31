---
id: F-068
name: iOS Xcode Post-Build Processing
type: buildAndPackaging
platform: ios
status: active
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
Fixes the exported Xcode project so the Swift-based AppsFlyerRPC and the dynamic frameworks work: raises the deployment target, embeds the Swift runtime and embeds the dynamic SPM frameworks EDM4U links but does not embed. Without it the app fails to launch with "Library not loaded".

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
After every iOS build (`[PostProcessBuild(101)]`, after Unity's own steps).

---

## Call Chain
```
AppsFlyerPostBuildProcessor.OnPostProcessBuild(BuildTarget.iOS, buildPath)   [Assets/AppsFlyer/Editor/AppsFlyerPostBuildProcessor.cs]
  → EnsureMinimumDeploymentTarget: IPHONEOS_DEPLOYMENT_TARGET >= 13.0
  → EnsureSwiftStandardLibraries: ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = YES
  → EmbedDynamicFrameworkDependencies: AppsFlyerLib.framework, PurchaseConnector.framework
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/Editor/AppsFlyerPostBuildProcessor.cs` | Post-build Xcode project edits (compiled only with `UNITY_IOS`) |

---

## Input / Output
| | |
|--|--|
| **Input** | Exported Xcode project. |
| **Output** | Modified `project.pbxproj`. |

---

## Tests
No unit test; covered only by RC iOS E2E builds.

---

## Known Limitations
- AppsFlyerRPC is a static xcframework and is deliberately not embedded; changing it to dynamic would require adding it here.

---

## Dependencies
```mermaid
flowchart LR
    F068["F-068 · iOS Xcode Post-Build Processing"]:::buildAndPackaging
    classDef buildAndPackaging fill:#7048E8,color:#fff
```

No declared dependencies: it is a root build input for iOS; F-003 and F-045 depend on it.
