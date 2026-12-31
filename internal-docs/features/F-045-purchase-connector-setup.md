---
id: F-045
name: Purchase Connector Setup and Lifecycle
type: purchaseValidation
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-001, F-065, F-066, F-067, F-068]
---

## Business Purpose
Purchase Connector observes store transactions (Google Play Billing, StoreKit 1/2) and sends them to AppsFlyer for validation automatically, so apps get validated revenue without calling validation APIs per purchase. This feature covers configuring and starting it.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
After `AppsFlyer.init()`: `AppsFlyerPurchaseConnector.init(this, Store.GOOGLE)`, optional `setIsSandbox`, `setAutoLogPurchaseRevenue`, listeners and data sources, then `build()` (Android) and `startObservingTransactions()`. All calls are synchronous `void` (not RPC).

---

## Call Chain
```
AppsFlyerPurchaseConnector.init(unityObject, Store s)                [Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs]
  → Android: TryCallStatic("initPurchaseConnector", unityObject.name, mapStoreToInt(s))
      → AppsFlyerAndroidWrapper.initPurchaseConnector(objectName, store)    [android-unity-wrapper/.../AppsFlyerAndroidWrapper.java]
        → new PurchaseClient.Builder(UnityPlayer.currentActivity, Store.GOOGLE)
        → PurchaseRevenueBridge.configurePurchaseClient(builder)            [android-unity-wrapper/.../PurchaseRevenueBridge.kt]
  → iOS: _initPurchaseConnector(unityObject.name)   (stores callback object name, creates AppsFlyeriOSWarpper)
      [Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm]
AppsFlyerPurchaseConnector.setIsSandbox(bool)
  → Android: builder.setSandbox   | iOS: [PurchaseConnector shared].isSandbox
AppsFlyerPurchaseConnector.setAutoLogPurchaseRevenue(params options)
  → Android: per option → setAutoLogSubscriptions(true) / setAutoLogInApps(true) → builder.logSubscriptions / autoLogInApps
  → iOS: OR of option flags → _setAutoLogPurchaseRevenue(int) → [PurchaseConnector shared] setAutoLogPurchaseRevenue:
AppsFlyerPurchaseConnector.build()
  → Android: AppsFlyerAndroidWrapper.build() → purchaseClientInstance = builder.build()   | iOS: no-op
AppsFlyerPurchaseConnector.startObservingTransactions() / stopObservingTransactions()
  → Android: purchaseClientInstance.start/stopObservingTransactions()   (null → Log.w, no-op)
  → iOS: [[PurchaseConnector shared] start/stopObservingTransactions]

Android guard: TryGetConnector → new AndroidJavaClass("com.appsflyer.unity.AppsFlyerAndroidWrapper")
  → any exception → WarnConnectorUnavailable (one [AppsFlyer] warning) → every later call is a no-op
```

Purchase Connector does not use the RPC transport. Android goes through `AndroidJavaClass` static calls into `AppsFlyerAndroidWrapper` (in the bridge AAR), which depends on `com.appsflyer:purchase-connector` as `compileOnly`; iOS goes through `[DllImport("__Internal")]` into `AppsFlyeriOSWrapper.mm`, whose exports become empty stubs when the PurchaseConnector framework is not present (`__has_include`).

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` | `AppsFlyerPurchaseConnector` static API, `TryGetConnector` / `TryCallStatic` Android guard |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerAndroidWrapper.java` | Android: `PurchaseClient.Builder` configuration and lifecycle |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm` | iOS: `extern "C"` Purchase Connector exports and `AppsFlyeriOSWarpper` delegate |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/PurchaseRevenueBridge.kt` | Android: wires the data-source hooks into the builder |
| `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml` | Declares `purchase-connector` 2.3.0 (Android) and `PurchaseConnector` 7.0.4 (iOS) |

---

## Input / Output
| | |
|--|--|
| **Input** | `MonoBehaviour` whose GameObject receives validation callbacks, `Store.GOOGLE`, sandbox flag, auto-log options. |
| **Output** | Nothing returned. Configuration is applied to the native builder (Android) or singleton (iOS). |

---

## Tests
No unit tests. E2E phase_8 (Android: data source registration, bridge round trip, native observing, billing setup, guard not triggered) and phase_9 (iOS: native sandbox flag, purchase event cache) cover it on device.

---

## Known Limitations
- Android order matters: options must be set before `build()`; calls on `builder` after `build()` do not affect the built client, and `start/stopObservingTransactions` before `build()` only log a warning.
- Android `setAutoLogPurchaseRevenue` can only turn auto-logging on; `Disabled` is ignored rather than turning it off.
- `Store` only has `GOOGLE`; other stores log "Please choose a valid store" natively and leave the builder null.
- If `purchase-connector` or Play Billing 8 is missing from the Android build, or R8 strips `com.appsflyer.unity.*`, all calls become no-ops after one `[AppsFlyer]` warning (fixed in 7.0.42, DELIVERY-137580).
- Purchase Connector is excluded from the Editor (`!UNITY_EDITOR`) — nothing can be tested in Play Mode.

---

## Dependencies
```mermaid
flowchart LR
    F045["F-045 · Purchase Connector Setup and Lifecycle"]:::purchaseValidation
    F001["F-001 · SDK Initialization"]:::sdkCore
    F065["F-065 · Android Bridge AAR Build and Packaging"]:::buildAndPackaging
    F066["F-066 · Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
    F067["F-067 · Gradle uniquePackageNames Fix (AGP 9)"]:::buildAndPackaging
    F068["F-068 · iOS Xcode Post-Build Processing"]:::buildAndPackaging
    F045 -->|"requires initialized SDK from"| F001
    F045 -->|"Android wrapper class ships in"| F065
    F045 -->|"purchase-connector libraries resolved by"| F066
    F045 -->|"AGP 9 build enabled by"| F067
    F045 -->|"PurchaseConnector.framework embedded by"| F068
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef purchaseValidation fill:#F59F00,color:#fff
    classDef buildAndPackaging fill:#7048E8,color:#fff
```
