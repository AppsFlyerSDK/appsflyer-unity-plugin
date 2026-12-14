---
id: F-043
name: In-App Purchase Validation and Logging (V2)
type: purchaseValidation
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Validates a store purchase with AppsFlyer's servers and logs it as a revenue event in one call, so only real purchases count toward revenue. Without it apps must validate receipts themselves or risk fraudulent revenue.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
After a purchase completes in the app's billing flow.

---

## Call Chain
```
AppsFlyer.validateAndLogInAppPurchase(IAFPurchaseDetails details, additionalParameters)   [Assets/AppsFlyer/AppsFlyer.cs]
  → details.ToRpcPayload()
      Android: AFPurchaseDetailsAndroid → {purchaseType: "subscription" | "one_time_purchase", purchaseToken, productId}
        [Assets/AppsFlyer/AFPurchaseDetailsAndroid.cs]
      iOS:     AFSDKPurchaseDetailsIOS → {product: {productId}, transaction: {transactionId, purchaseType: "subscription" | "oneTimePurchase"}}
        [Assets/AppsFlyer/AFSDKPurchaseDetailsIOS.cs]
  → payload["additionalParameters"] = additionalParameters
  → QueryValidateAndLogAsync(payload)
    → iOS: Awaitable.BackgroundThreadAsync()
    → AppsFlyerRPCClient.Execute("validateAndLogInAppPurchase", payload)   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AppsFlyerRPCBridge.executeJson   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]   (runs on the calling thread — no JniWorker hop)
      → iOS: _afExecuteJson (5 s semaphore)   [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
    → success: AFSDKValidateAndLogResult.Init(Success, result, null, null)
    → AppsFlyerRPCException: Init(Error, null, e.Details, e.Message)
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `validateAndLogInAppPurchase`, `QueryValidateAndLogAsync` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/IAFPurchaseDetails.cs` | `IAFPurchaseDetails.ToRpcPayload()` contract |
| `Assets/AppsFlyer/AFPurchaseDetailsAndroid.cs` | Android purchase details + `AFPurchaseType` |
| `Assets/AppsFlyer/AFSDKPurchaseDetailsIOS.cs` | iOS purchase details + `AFSDKPurchaseType` |
| `Assets/AppsFlyer/AFSDKValidateAndLogResult.cs` | `AFSDKValidateAndLogResult`, `AFSDKValidateAndLogStatus` |
| `Assets/AppsFlyer/IAFValidateAndLogResult.cs` | Result interface |

---

## Input / Output
| | |
|--|--|
| **Input** | Platform-specific `IAFPurchaseDetails` and optional string map. |
| **Output** | `Awaitable<IAFValidateAndLogResult>` that completes after the native validation round trip: status Success with the result dictionary, or Error with `errorData` (RPC `details`) and `error` message. Never throws. Returns `null` on platforms other than Android/iOS/macOS. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `ValidateAndLogInAppPurchase_Android_FiresWithStringPurchaseType`, `ValidateAndLogInAppPurchase_Android_RpcException_ReturnsErrorResult`, `ValidateAndLogInAppPurchase_iOS_SendsNestedProductAndTransaction`, `ValidateAndLogInAppPurchase_iOS_RpcException_ReturnsErrorResult`. No device test.

---

## Known Limitations
- Android `Execute` runs on the calling (usually main) thread: unlike `QueryAsync`, `QueryValidateAndLogAsync` does not use `AppsFlyerJniWorker`, so a slow validation round trip can stall the Unity main thread.
- On iOS the round trip is capped by the 5 s semaphore; a slower server response is reported as Error (-1) while native may still log the purchase.
- `AFSDKValidateAndLogStatus.Failure` exists but this code path never produces it — only Success or Error.

---

## Dependencies
```mermaid
flowchart LR
    F043["F-043 · In-App Purchase Validation and Logging (V2)"]:::purchaseValidation
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F043 -->|"validates over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef purchaseValidation fill:#F59F00,color:#fff
```
