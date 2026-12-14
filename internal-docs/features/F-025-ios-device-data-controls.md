---
id: F-025
name: iOS Device Data Controls (IDFV, Device Name)
type: privacyAndIdentity
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets iOS apps stop IDFV collection and control whether the device name is collected.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()`; iOS only.

---

## Call Chain
```
AppsFlyer.setDisableIDFVCollection(disable)  (iOS / macOS only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("setDisableIDFVCollection", {disable})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.setShouldCollectDeviceName(collect) → FireAsync("setShouldCollectDeviceName", {collect})
  → same iOS transport as above
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setDisableIDFVCollection(bool)`, `setShouldCollectDeviceName(bool)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `disable` / `collect`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `SetDisableIDFVCollection_iOS_Fires`. No test for `setShouldCollectDeviceName`.

---

## Known Limitations
- No-ops on Android.

---

## Dependencies
```mermaid
flowchart LR
    F025["F-025 · iOS Device Data Controls (IDFV, Device Name)"]:::privacyAndIdentity
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F025 -->|"configures over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
```
