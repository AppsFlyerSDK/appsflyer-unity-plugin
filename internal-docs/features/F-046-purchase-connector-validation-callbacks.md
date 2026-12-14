---
id: F-046
name: Purchase Connector Validation Result Callbacks
type: purchaseValidation
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-045]
---

## Business Purpose
Reports to the app whether each observed purchase was validated, so it can unlock content or flag fraud.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
`AppsFlyerPurchaseConnector.setPurchaseRevenueValidationListeners(true)` before `build()`. Results are sent with `UnitySendMessage` to the GameObject passed to `AppsFlyerPurchaseConnector.init`, which must implement `IAppsFlyerPurchaseValidation`.

---

## Call Chain
```
AppsFlyerPurchaseConnector.setPurchaseRevenueValidationListeners(enable)   [Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs]
  → Android: AppsFlyerAndroidWrapper.setPurchaseRevenueValidationListeners(enable)   [android-unity-wrapper/.../AppsFlyerAndroidWrapper.java]
      → builder.setSubscriptionValidationResultListener(...) + setInAppValidationResultListener(...)
        → onResponse: per purchase token → JSON {token (in-app) | productId (subscription), success, productPurchase | subscriptionPurchase | failureData}
            → UnitySendMessage(objectName, "didReceivePurchaseRevenueValidationInfo", json)
        → onFailure → UnitySendMessage(objectName, "didReceivePurchaseRevenueError", result)
  → iOS: _setPurchaseRevenueDelegate() → [PurchaseConnector shared].purchaseRevenueDelegate = AppsFlyeriOSWarpper
      → didReceivePurchaseRevenueValidationInfo:error:   [Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm]
        → unityCallBack(objectName, validation | error callback, JSON / localizedDescription)
App GameObject : IAppsFlyerPurchaseValidation
  → didReceivePurchaseRevenueValidationInfo(string) / didReceivePurchaseRevenueError(string)   [Assets/AppsFlyer/IAppsFlyerPurchaseValidation.cs]
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` | `AppsFlyerPurchaseConnector` static API, `TryGetConnector` / `TryCallStatic` Android guard |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerAndroidWrapper.java` | Android: `PurchaseClient.Builder` configuration and lifecycle |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm` | iOS: `extern "C"` Purchase Connector exports and `AppsFlyeriOSWarpper` delegate |
| `Assets/AppsFlyer/IAppsFlyerPurchaseValidation.cs` | Callback contract implemented by the app |
| `Assets/AppsFlyer/ProductPurchase.cs` | C# models for Google Play validation results (`InAppPurchaseValidationResult`, `SubscriptionValidationResult`, …) for parsing the JSON |

---

## Input / Output
| | |
|--|--|
| **Input** | `enableCallbacks` (Android honors it; iOS ignores the value and always sets the delegate). |
| **Output** | JSON strings on the app's GameObject. Android sends one message per purchase token; iOS sends the native validation dictionary. |

---

## Tests
No unit tests and no E2E check that a validation callback arrives (phases 8/9 stop at observing).

---

## Known Limitations
- Callback delivery is by GameObject name and method name; a renamed or destroyed GameObject loses results silently.
- Android and iOS JSON shapes differ; `ProductPurchase.cs` models only the Google Play shape.
- iOS ignores `enableCallbacks == false`: the delegate is always installed.
- Android subscription results put the purchase token under the key `productId` (in-app results use `token`), which is easy to misread when parsing.

---

## Dependencies
```mermaid
flowchart LR
    F046["F-046 · Purchase Connector Validation Result Callbacks"]:::purchaseValidation
    F045["F-045 · Purchase Connector Setup and Lifecycle"]:::purchaseValidation
    F046 -->|"listeners registered on"| F045
    classDef purchaseValidation fill:#F59F00,color:#fff
```
