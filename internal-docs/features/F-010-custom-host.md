---
id: F-010
name: Custom Host Configuration
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets apps route SDK traffic to a custom host / host prefix (e.g. for regional data residency or proxying), and read the configured values back on Android.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()`; must be set before the first request to take effect for it.

---

## Call Chain
```
AppsFlyer.setHost(hostPrefixName, hostName)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("setHost", {hostPrefixName, hostName})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.getHostName() / getHostPrefix()  → Awaitable<string>   (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("getHostName | getHostPrefix", no params)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns string.Empty
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setHost`, `getHostName`, `getHostPrefix` (getters Android only) |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | `hostPrefixName`, `hostName`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). Getters return the native value on Android and `string.Empty` elsewhere. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `SetHost_UsesHostPrefixNameParam`, `GetHostName_Android_UsesExecute`, `GetHostName_Android_RpcException_ReturnsEmptyString`, `GetHostPrefix_Android_UsesExecute`, `GetHostPrefix_Android_RpcException_ReturnsEmptyString`.

---

## Known Limitations
- The schema declares iOS `getHostName` / `getHostPrefix`, but the C# getters are compiled for Android only; iOS returns `string.Empty`.

---

## Dependencies
```mermaid
flowchart LR
    F010["F-010 · Custom Host Configuration"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F010 -->|"configures host over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
