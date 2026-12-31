---
id: F-066
name: Native Dependency Resolution (EDM4U)
type: buildAndPackaging
platform: both
status: active
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
Declares every native library the plugin needs so External Dependency Manager for Unity resolves them into the Gradle project (Android) and the Podfile or Swift packages (iOS). Without it the RPC layers, the native SDKs and Purchase Connector are missing at build time.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
When EDM4U resolves (automatically on import / build, or Force Resolve).

---

## Call Chain
```
Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml
  → androidPackages (EDM4U Android Resolver → Gradle):
      com.appsflyer:af-android-plugin-bridge:7.0.13, com.appsflyer:af-android-sdk:7.0.4 (pin),
      com.android.installreferrer:installreferrer:2.1, com.google.android.gms:play-services-ads-identifier:18.3.0,
      com.appsflyer:purchase-connector:2.3.0
  → remoteSwiftPackage (EDM4U 1.2.187+, when "Use Swift Package Manager" is on):
      AppsFlyerLib-Dynamic 7.0.4, AppsFlyerRPC 7.0.41, PurchaseConnector-Dynamic 7.0.4 — each replacesPod=…
  → iosPods (fallback when SPM is off): AppsFlyerFramework 7.0.4, AppsFlyerRPC 7.0.41, PurchaseConnector 7.0.4 (minTargetSdk 13.0)
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml` | Dependency declarations |
| `scripts/bump-version.sh` | Updates the versions in this file during releases |
| `Assets/ExternalDependencyManager/` | Bundled EDM4U package used by the package-build scripts |

---

## Input / Output
| | |
|--|--|
| **Input** | EDM4U resolution. |
| **Output** | Gradle dependencies / Podfile or Swift package references in the generated native projects. |

---

## Tests
No automated test of resolution itself; RC E2E jobs build real apps with it.

---

## Known Limitations
- `af-android-sdk` must be pinned explicitly: `af-android-plugin-bridge` 7.0.13 only declares `af-android-sdk` 7.0.1, which the removed unity-wrapper BOM used to raise.
- Apps that disable EDM4U or resolve dependencies manually must replicate this list, otherwise Purchase Connector degrades to no-ops and the RPC bridge fails to load.
- Play Billing 8 is not declared; the app (e.g. Unity IAP 5.x) must supply it for Purchase Connector.

---

## Dependencies
```mermaid
flowchart LR
    F066["F-066 · Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
    classDef buildAndPackaging fill:#7048E8,color:#fff
```

No declared dependencies: it is a root build input; F-003, F-045, F-067 and F-070 depend on it.
