---
id: F-070
name: Distribution Packages (.unitypackage, UPM, Strict Mode)
type: buildAndPackaging
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-065, F-066]
---

## Business Purpose
Ships the plugin in the forms customers consume: a regular `.unitypackage`, a Strict Mode `.unitypackage` (no IDFA/ad-support code via `/Strict` pods), and UPM git branches `upm` / `Strict-upm`.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Release pipeline (`rc-release.yml` build-package, `release_production_workflow.yml`, `check_packages.yml`) or local `deploy/*.sh`.

---

## Call Chain
```
deploy/build_unity_package.sh       → scripts/build-android-bridge.sh → Unity -exportPackage Assets/AppsFlyer (+ EDM4U)
deploy/strict_mode_build_package.sh → copy AppsFlyerDependencies.xml → delete <remoteSwiftPackage> blocks
                                       → AppsFlyerFramework/Strict, AppsFlyerRPC/Strict, PurchaseConnector/Strict → export → restore XML
.github/workflows/check_packages.yml
  release-upm:  git subtree split -P Assets/AppsFlyer -b upm → remove Tests → add AppsFlyerUnityBridge.aar from the production package → push -f
  strict-upm:   same for Strict-upm + PurchaseConnector/Strict and SPM PurchaseConnector removal
.github/workflows/release_to_production.yml → upload both .unitypackage files to the GitHub release
```

---

## Files
| File | Role |
|------|------|
| `deploy/build_unity_package.sh` | Regular package export |
| `deploy/strict_mode_build_package.sh` | Strict Mode package export |
| `.github/workflows/check_packages.yml` | Package checks and UPM branch publishing |
| `.github/workflows/rc-release.yml` | RC package build |
| `.github/workflows/release_production_workflow.yml` | Production release orchestration |
| `.github/workflows/release_to_production.yml` | GitHub release upload |
| `Assets/AppsFlyer/package.json` | UPM manifest (`appsflyer-unity-plugin`, Unity 2023.1) |

---

## Input / Output
| | |
|--|--|
| **Input** | `Assets/AppsFlyer` tree plus the built AAR. |
| **Output** | `.unitypackage` files and `upm` / `Strict-upm` branches. |

---

## Tests
RC `run-unit-tests` and E2E jobs run against the built package; `rc-smoke.yml` re-tests the published RC.

---

## Known Limitations
- Everything under `Assets/AppsFlyer` ships in UPM (except `Tests`, removed on the branch): no repo-only files may be added there.
- UPM branches are force-pushed on every release.
- Strict Mode iOS resolves only through CocoaPods (no Strict SPM products for all libraries).

---

## Dependencies
```mermaid
flowchart LR
    F070["F-070 · Distribution Packages (.unitypackage, UPM, Strict Mode)"]:::buildAndPackaging
    F065["F-065 · Android Bridge AAR Build and Packaging"]:::buildAndPackaging
    F066["F-066 · Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
    F070 -->|"includes the AAR built by"| F065
    F070 -->|"rewrites dependencies of"| F066
    classDef buildAndPackaging fill:#7048E8,color:#fff
```
