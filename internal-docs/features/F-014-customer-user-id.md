---
id: F-014
name: Customer User ID
type: privacyAndIdentity
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Associates AppsFlyer data with the app's own user ID so attribution and events can be joined with the customer's backend data.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()` to attach it to the install, or later after login.

---

## Call Chain
```
AppsFlyer.setCustomerUserId(customerId)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("setCustomerUserId", {customerId})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

Windows UWP: AppsFlyerWindows.SetCustomerUserId(id)   ("test_device:" prefix handling)
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setCustomerUserId(string)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP branch |

---

## Input / Output
| | |
|--|--|
| **Input** | `customerId`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
No unit test. E2E phase_5 checks `customer_user_id` in the post-start event payload.

---

## Known Limitations
- In the Unity Editor and on macOS standalone the RPC client is a stub: `Fire` does nothing and `Execute` returns a null result, so the call has no effect there.

---

## Dependencies
```mermaid
flowchart LR
    F014["F-014 · Customer User ID"]:::privacyAndIdentity
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F014 -->|"sends CUID over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
```
