---
id: F-006
name: Stop / Resume SDK
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets the app turn off all SDK network activity (e.g. a user opts out of tracking under GDPR/CCPA) and turn it back on. `isStopped()` lets the app read the current state on Android. Without it apps would have no compliant kill switch.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Any time after the bridge is initialized; usually from a privacy-settings screen.

---

## Call Chain
```
AppsFlyer.stop(shouldStop)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("stop", {shouldStop})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.isStopped()  → Awaitable<bool>   (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("isStopped", no params)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns false
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `stop(bool)`, `isStopped()` (Android only) |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `shouldStop` — `true` stops, `false` resumes. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). `isStopped()` returns the native flag on Android and `false` on every other platform. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `Stop_FiresStopWithShouldStop`, `IsStopped_Android_UsesExecute`, `IsStopped_Android_RpcException_ReturnsFalse`. E2E phase_6 checks that events are suppressed while stopped and resume afterwards.

---

## Known Limitations
- `isStopped()` is Android-only in C# even though the schema declares an iOS `isStopped` method — a capability reduction from the pre-7.0.2 `isSDKStopped()`. iOS callers always get `false`.

---

## Dependencies
```mermaid
flowchart LR
    F006["F-006 · Stop / Resume SDK"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F006 -->|"sends stop over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
