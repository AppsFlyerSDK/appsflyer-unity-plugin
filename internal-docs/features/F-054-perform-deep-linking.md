---
id: F-054
name: Manual Deep-Link Resolution (performDeepLinking)
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-051]
---

## Business Purpose
Lets advanced integrations ask the SDK to resolve a specific URL as a deep link (e.g. a link received in-app).

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app; not needed for normal link opens.

---

## Call Chain
```
AppsFlyer.performDeepLinking(url, shouldTriggerSession)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("performDeepLinking", {url, shouldTriggerSession})
  → iOS / macOS: FireAsync("performDeepLinking", {url})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `performDeepLinking(string, bool)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | URL; `shouldTriggerSession` (Android only). |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). The resolution result arrives through UDL (F-051). |

---

## Tests
No unit test.

---

## Known Limitations
- Calling this alongside the automatic path caused a real dropped-callback race (commit 2de97096); the source comment says not to combine them.
- `shouldTriggerSession` is ignored on iOS.

---

## Dependencies
```mermaid
flowchart LR
    F054["F-054 · Manual Deep-Link Resolution (performDeepLinking)"]:::deepLinking
    F051["F-051 · Unified Deep Linking (UDL)"]:::deepLinking
    F054 -->|"result delivered through"| F051
    classDef deepLinking fill:#E64980,color:#fff
```
