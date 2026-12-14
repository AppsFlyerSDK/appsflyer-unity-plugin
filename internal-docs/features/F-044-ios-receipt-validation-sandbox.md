---
id: F-044
name: iOS Receipt Validation Sandbox
type: purchaseValidation
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Points iOS receipt validation at Apple's sandbox environment for development and TestFlight builds.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before validating purchases in non-production builds; iOS only.

---

## Call Chain
```
AppsFlyer.setUseReceiptValidationSandbox(sandbox)  (iOS / macOS only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("setUseReceiptValidationSandbox", {sandbox})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setUseReceiptValidationSandbox(bool)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `sandbox`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
No unit test.

---

## Known Limitations
- Whether this flag affects the V2 `validateAndLogInAppPurchase` flow (F-043) is decided by the native SDK and not verifiable from this repo.
- No-op on Android.

---

## Dependencies
```mermaid
flowchart LR
    F044["F-044 · iOS Receipt Validation Sandbox"]:::purchaseValidation
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F044 -->|"configures over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef purchaseValidation fill:#F59F00,color:#fff
```
