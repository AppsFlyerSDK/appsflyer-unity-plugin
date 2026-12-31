---
id: F-009
name: Debug Logging
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Turns on verbose native SDK logs during integration so developers can verify requests, and on Android selects a log level. Without it integration problems are much harder to diagnose.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Usually before `start()`, in development builds only.

---

## Call Chain
```
AppsFlyer.enableDebug(enabled)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("isDebug", {isDebug})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.setLogLevel(logLevel)  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("setLogLevel", {logLevel: logLevel.ToUpperInvariant()})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `enableDebug(bool)` (wire `isDebug`), `setLogLevel(string)` (Android) |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `enabled`; `logLevel` one of none/error/warning/info/debug/verbose (case-insensitive). |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `EnableDebug_FiresIsDebugRPCMethod`. No test for `setLogLevel`.

---

## Known Limitations
- Public name `enableDebug(enabled)` follows the schema's canonical name, but the wire method both platforms implement is `isDebug {isDebug}` — easy to break when editing either side.
- `setLogLevel` is a no-op on iOS; there is no iOS RPC method.
- `AFLog` (plugin-side logging of RPC errors) always writes via `Debug.Log` regardless of `enableDebug`.

---

## Dependencies
```mermaid
flowchart LR
    F009["F-009 · Debug Logging"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F009 -->|"configures native logging over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
