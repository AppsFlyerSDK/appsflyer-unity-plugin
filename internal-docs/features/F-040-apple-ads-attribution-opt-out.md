---
id: F-040
name: Apple Ads Attribution Opt-Out
type: measurement
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets iOS apps stop the SDK from collecting Apple Search Ads / AdServices attribution.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()`; iOS only.

---

## Call Chain
```
AppsFlyer.setDisableAppleAdsAttribution(disable)  (iOS / macOS only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("setDisableAppleAdsAttribution", {disable})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.setDisableCollectASA(disable) → FireAsync("setDisableCollectASA", {disable})
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setDisableAppleAdsAttribution(bool)`, `setDisableCollectASA(bool)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `disable`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `SetDisableAppleAdsAttribution_iOS_Fires`, `SetDisableCollectASA_iOS_Fires`.

---

## Known Limitations
- Two overlapping switches map to two native properties; which one the current iOS SDK honors is defined natively, not here.
- No-ops on Android.

---

## Dependencies
```mermaid
flowchart LR
    F040["F-040 · Apple Ads Attribution Opt-Out"]:::measurement
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F040 -->|"configures over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
