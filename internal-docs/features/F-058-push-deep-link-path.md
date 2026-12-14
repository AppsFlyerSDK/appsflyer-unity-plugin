---
id: F-058
name: Push Notification Deep-Link Path
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-042]
---

## Business Purpose
Tells the SDK where the OneLink sits inside a custom push payload, so retargeting deep links from push are attributed.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before push notifications are handled.

---

## Call Chain
```
AppsFlyer.addPushNotificationDeepLinkPath(params paths)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("addPushNotificationDeepLinkPath", {deepLinkPath})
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
| `Assets/AppsFlyer/AppsFlyer.cs` | `addPushNotificationDeepLinkPath(params string[])` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Ordered key path into the push payload. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
No unit test.

---

## Known Limitations
- The schema requires at least one path element; an empty call is sent anyway and rejected natively without feedback.

---

## Dependencies
```mermaid
flowchart LR
    F058["F-058 · Push Notification Deep-Link Path"]:::deepLinking
    F042["F-042 · Push Notification Measurement"]:::measurement
    F058 -->|"applies to push payloads of"| F042
    classDef measurement fill:#E8590C,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
