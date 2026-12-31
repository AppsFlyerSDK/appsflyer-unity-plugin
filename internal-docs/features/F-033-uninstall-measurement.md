---
id: F-033
name: Uninstall Measurement
type: measurement
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Registers the push token (FCM on Android, APNs on iOS) so AppsFlyer can detect uninstalls via silent push.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
When the app receives or refreshes its push token.

---

## Call Chain
```
AppsFlyer.updateServerUninstallToken(string token)  (Android overload)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("updateServerUninstallToken", {token})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]

AppsFlyer.updateServerUninstallToken(byte[] deviceToken)  (iOS / macOS overload)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("registerUninstall", {deviceToken: BitConverter hex, no dashes})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.setUseUninstallSandbox(sandbox)  (iOS) → FireAsync("setUseUninstallSandbox", {sandbox})
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | Two `updateServerUninstallToken` overloads, `setUseUninstallSandbox` (iOS) |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Android: FCM token string. iOS: raw APNs token bytes (hex-encoded on the wire, schema pattern `^(?:[0-9A-Fa-f]{2})+$`); sandbox flag for development APNs. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `UpdateServerUninstallToken_Android_SendsTokenKey`, `UpdateServerUninstallToken_iOS_SendsDeviceTokenKey_NotToken`, `UpdateServerUninstallToken_iOS_EncodesBytesAsHexString`, `UpdateServerUninstallToken_iOS_NullToken_SendsNullDeviceToken`, `UpdateServerUninstallToken_iOS_EmptyToken_SendsEmptyDeviceTokenString`.

---

## Known Limitations
- Each overload is a no-op on the other platform: calling the `string` overload on iOS does nothing.
- An empty iOS token is sent as an empty string, which does not match the schema pattern; native rejection is not reported back.

---

## Dependencies
```mermaid
flowchart LR
    F033["F-033 · Uninstall Measurement"]:::measurement
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F033 -->|"sends token over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
