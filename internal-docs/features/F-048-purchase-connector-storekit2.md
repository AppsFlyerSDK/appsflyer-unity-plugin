---
id: F-048
name: Purchase Connector StoreKit 2 Support
type: purchaseValidation
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-045]
---

## Business Purpose
Lets iOS apps that use StoreKit 2 have Purchase Connector observe SK2 transactions, add SK2-specific custom parameters, and log consumable transactions that StoreKit 2 does not surface to observers.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
`setStoreKitVersion(StoreKitVersion.SK2)` before starting observation; `logConsumableTransaction(id)` after each consumable purchase (iOS 15+).

---

## Call Chain
```
AppsFlyerPurchaseConnector.setStoreKitVersion(SK1 = 0 | SK2 = 1)   [Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs]
  → iOS: _setStoreKitVersion(int) → [[PurchaseConnector shared] setStoreKitVersion:]   [Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm]
AppsFlyerPurchaseConnector.setPurchaseRevenueDataSourceStoreKit2(dataSourceSK2)
  → AppsFlyerPurchaseRevenueBridge.RegisterDataSourceStoreKit2 → RegisterUnityPurchaseRevenueParamsCallbackSK2(GetAdditionalParametersSK2)
  → _setPurchaseRevenueDataSource("AppsFlyerObjectScript_StoreKit2")
      → name contains "StoreKit2" → class_addProtocol(AppsFlyeriOSWarpper, AppsFlyerPurchaseRevenueDataSourceStoreKit2)
  → SK2 event: purchaseRevenueAdditionalParametersStoreKit2ForProducts:transactions:
      → AFUnityStoreKit2Bridge.extractSK2ProductInfo / extractSK2TransactionInfo   [Assets/AppsFlyer/Plugins/iOS/AFUnityStoreKit2Bridge.swift]
      → UnityPurchasesGetAdditionalParamsCallbackSK2(json) → GetAdditionalParametersSK2 → dataSourceSK2
AppsFlyerPurchaseConnector.logConsumableTransaction(transactionId)
  → _logConsumableTransaction → (iOS 15+) AFUnityStoreKit2Bridge.fetchAFSDKTransactionSK2(withTransactionId:)
    → StoreKit.Transaction.all lookup → [[PurchaseConnector shared] logConsumableTransaction:]
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` | `AppsFlyerPurchaseConnector` static API, `TryGetConnector` / `TryCallStatic` Android guard |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerAndroidWrapper.java` | Android: `PurchaseClient.Builder` configuration and lifecycle |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm` | iOS: `extern "C"` Purchase Connector exports and `AppsFlyeriOSWarpper` delegate |
| `Assets/AppsFlyer/Plugins/iOS/AFUnityStoreKit2Bridge.swift` | StoreKit 2 transaction lookup and product/transaction extraction |

---

## Input / Output
| | |
|--|--|
| **Input** | `StoreKitVersion`, SK2 data source, transaction ID string. |
| **Output** | Nothing returned; missing transactions are logged natively. |

---

## Tests
No unit tests and no E2E check for SK2.

---

## Known Limitations
- `logConsumableTransaction` takes a parameter named `transactionJson`, but native treats the value as a transaction ID.
- SK2 conformance is added at runtime with `class_addProtocol`, keyed on the magic data-source name `AppsFlyerObjectScript_StoreKit2`.
- Before iOS 15 `logConsumableTransaction` silently does nothing. All three APIs are no-ops on Android.
- Product/transaction info is read with Swift `Mirror` reflection, which can break if PurchaseConnector renames internal fields.

---

## Dependencies
```mermaid
flowchart LR
    F048["F-048 · Purchase Connector StoreKit 2 Support"]:::purchaseValidation
    F045["F-045 · Purchase Connector Setup and Lifecycle"]:::purchaseValidation
    F048 -->|"configures"| F045
    classDef purchaseValidation fill:#F59F00,color:#fff
```
