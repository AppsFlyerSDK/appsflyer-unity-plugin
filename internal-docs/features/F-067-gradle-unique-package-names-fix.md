---
id: F-067
name: Gradle uniquePackageNames Fix (AGP 9)
type: buildAndPackaging
platform: android
status: active
last_verified: 2026-12-14
depends_on: [F-066]
---

## Business Purpose
`purchase-connector` and `af-android-sdk` both use the manifest namespace `com.appsflyer`; AGP 9+ fails the build unless `android.uniquePackageNames=false`. The processor adds that property automatically, which is what allowed Purchase Connector to be re-enabled in 7.0.42.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Every Android build, after Unity generates the Gradle project.

---

## Call Chain
```
AppsFlyerGradlePropertiesProcessor.OnPostGenerateGradleAndroidProject(path)   [Assets/AppsFlyer/Editor/AppsFlyerGradlePropertiesProcessor.cs]
  (compiled out when APPSFLYER_DISABLE_UNIQUE_PACKAGE_NAMES_FIX is defined)
  → <path>/../gradle.properties missing → LogWarning with manual-fix instructions
  → DefinesProperty(contents, "android.uniquePackageNames") → leave as is
  → else append "android.uniquePackageNames=false" with an explanatory comment
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/Editor/AppsFlyerGradlePropertiesProcessor.cs` | `IPostGenerateGradleAndroidProject` implementation |

---

## Input / Output
| | |
|--|--|
| **Input** | Generated Gradle project. |
| **Output** | `gradle.properties` with the property appended (once). |

---

## Tests
No unit test.

---

## Known Limitations
- Respects any existing value, including `true`; a project that sets `true` will still fail on AGP 9 with Purchase Connector.

---

## Dependencies
```mermaid
flowchart LR
    F067["F-067 · Gradle uniquePackageNames Fix (AGP 9)"]:::buildAndPackaging
    F066["F-066 · Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
    F067 -->|"works around a conflict between libraries resolved by"| F066
    classDef buildAndPackaging fill:#7048E8,color:#fff
```
