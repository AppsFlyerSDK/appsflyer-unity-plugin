---
id: F-042
name: Push Notification Measurement
type: measurement
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Attributes app opens from push notifications (retargeting) by passing the push payload to the SDK.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
iOS: automatically for every remote notification Unity posts as `kUnityDidReceiveRemoteNotification`, or manually via `handlePushNotifications()`. Android: manually via `sendPushNotificationData()`; there is no automatic Android hook in this plugin.

---

## Call Chain
```
iOS automatic: AppsFlyerDeepLinkObserver +load observes kUnityDidReceiveRemoteNotification
  → onDidReceiveRemoteNotification → [[AppsFlyerLib shared] handlePushNotification:userInfo]
    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerAppController.mm]

AppsFlyer.handlePushNotifications(pushPayload)  (iOS / macOS only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("handlePushNotification", {pushPayload})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.sendPushNotificationData(campaign, pid, isRetargeting, additionalParameters)  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("sendPushNotificationData", {campaign, pid, isRetargeting, additionalParameters})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `handlePushNotifications` (iOS, wire `handlePushNotification`), `sendPushNotificationData` (Android) |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerAppController.mm` | `AppsFlyerDeepLinkObserver` — automatic remote-notification forwarding |

---

## Input / Output
| | |
|--|--|
| **Input** | Push payload dictionary (iOS) or campaign/pid/retargeting fields (Android). |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `HandlePushNotifications_iOS_SendsPushPayload`, `HandlePushNotifications_NumericPayloadValues_AreInvariant`. No test for `sendPushNotificationData`.

---

## Known Limitations
- On iOS, calling `handlePushNotifications()` for a notification Unity already posted sends it to the SDK twice (once automatically, once manually).
- The automatic iOS observer is compiled only when `AppDelegateListener.h` is available (`__has_include`).

---

## Dependencies
```mermaid
flowchart LR
    F042["F-042 · Push Notification Measurement"]:::measurement
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F042 -->|"sends push payload over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
