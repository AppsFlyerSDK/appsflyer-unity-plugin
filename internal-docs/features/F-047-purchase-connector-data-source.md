---
id: F-047
name: Purchase Connector Additional Parameters Data Source
type: purchaseValidation
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-045]
---

## Business Purpose
Lets the app add custom parameters to each purchase event the connector sends (e.g. user tier, offer ID).

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
`AppsFlyerPurchaseConnector.setPurchaseRevenueDataSource(IAppsFlyerPurchaseRevenueDataSource)` before `build()`. Native calls back into C# synchronously whenever it builds a purchase event.

---

## Call Chain
```
AppsFlyerPurchaseConnector.setPurchaseRevenueDataSource(dataSource)   [Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs]
  → iOS: _setPurchaseRevenueDataSource(dataSource.GetType().Name) → [PurchaseConnector shared].purchaseRevenueDataSource = AppsFlyeriOSWarpper
         AppsFlyerPurchaseRevenueBridge.RegisterDataSource → RegisterUnityPurchaseRevenueParamsCallback(GetAdditionalParameters)
  → Android: AppsFlyerPurchaseRevenueBridge.RegisterDataSource
      → PurchaseRevenueBridge.setUnityBridge(new UnityPurchaseRevenueBridgeProxy())   (AndroidJavaProxy)   [android-unity-wrapper/.../PurchaseRevenueBridge.kt]

Android event: PurchaseRevenueBridge InAppPurchaseEventDataSource / SubscriptionPurchaseEventDataSource
  → unityBridge.getAdditionalParameters(productsJson, transactionsJson)
    → UnityPurchaseRevenueBridgeProxy.getAdditionalParameters → GetAdditionalParametersForAndroid
      → dataSource.PurchaseRevenueAdditionalParametersForProducts(products, transactions) → AFMiniJSON → Map
iOS event (StoreKit 1): AppsFlyeriOSWarpper purchaseRevenueAdditionalParametersForProducts:transactions:   [Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm]
  → serialize SKProduct / SKPaymentTransaction → UnityPurchasesGetAdditionalParamsCallback(json, "")
    → [MonoPInvokeCallback] AppsFlyerPurchaseRevenueBridge.GetAdditionalParameters → dataSource → JSON → NSDictionary
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` | `AppsFlyerPurchaseConnector` static API, `TryGetConnector` / `TryCallStatic` Android guard |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerAndroidWrapper.java` | Android: `PurchaseClient.Builder` configuration and lifecycle |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm` | iOS: `extern "C"` Purchase Connector exports and `AppsFlyeriOSWarpper` delegate |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/PurchaseRevenueBridge.kt` | Android `UnityPurchaseRevenueBridge` fun interface and builder data sources |

---

## Input / Output
| | |
|--|--|
| **Input** | `IAppsFlyerPurchaseRevenueDataSource.PurchaseRevenueAdditionalParametersForProducts(HashSet<object> products, HashSet<object> transactions)`. |
| **Output** | The returned `Dictionary<string, object>` is merged into the purchase event. Errors return `{}`. |

---

## Tests
No unit tests. E2E phase_8 checks `pc_data_source_registered` and `pc_bridge_round_trip` on Android.

---

## Known Limitations
- Android passes the in-app events JSON as `productsJson` and subscription events as `transactionsJson`; the C# proxy unwraps an `events` array if present, so `products`/`transactions` do not mean the same thing on both platforms.
- The callback runs on a native billing thread (Android) or the StoreKit queue (iOS), not the Unity main thread: the data source must not call Unity APIs.
- Only one data source is held (`static _dataSource`).

---

## Dependencies
```mermaid
flowchart LR
    F047["F-047 · Purchase Connector Additional Parameters Data Source"]:::purchaseValidation
    F045["F-045 · Purchase Connector Setup and Lifecycle"]:::purchaseValidation
    F047 -->|"data source attached to"| F045
    classDef purchaseValidation fill:#F59F00,color:#fff
```
