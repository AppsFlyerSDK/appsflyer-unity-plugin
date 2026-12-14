---
id: F-012
name: Android Manual Session Logging
type: sdkCore
platform: android
status: active
last_verified: 2026-12-14
depends_on: [F-001]
---

## Business Purpose
Lets Android apps that do not rely on automatic foreground detection report a session explicitly.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app after `init()`; Android only.

---

## Call Chain
```
AppsFlyer.logSession()  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("logSession", no params)
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `logSession()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
No unit test.

---

## Known Limitations
- No-op on iOS (no iOS RPC method).

---

## Dependencies
```mermaid
flowchart LR
    F012["F-012 · Android Manual Session Logging"]:::sdkCore
    F001["F-001 · SDK Initialization"]:::sdkCore
    F012 -->|"requires initialized SDK from"| F001
    classDef sdkCore fill:#4C6EF5,color:#fff
```
