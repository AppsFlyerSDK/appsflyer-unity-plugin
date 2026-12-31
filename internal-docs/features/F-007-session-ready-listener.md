---
id: F-007
name: Session-Ready Listener
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003, F-004]
---

## Business Purpose
Lets the app wait until the native SDK reports that a session is ready before relying on SDK state (e.g. delaying `start()` or work that needs the AppsFlyer ID). Added in 7.0.2 together with the RPC migration.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
The app subscribes to the static `AppsFlyer.OnSessionReady` event, then calls `registerSessionReadyListener()` (after `init()` — on iOS the native SDK requires the dev key and app ID first). Native emits `sessionReady` / `onSessionReady`; `isSessionReady()` can be polled.

---

## Call Chain
```
AppsFlyer.registerSessionReadyListener()
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("registerSessionReadyListener", no params)
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.unregisterSessionReadyListener()
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("unregisterSessionReadyListener", no params)
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

native "sessionReady" | "onSessionReady" event → AppsFlyer.onRPCEvent (F-004)
  → onSessionReadyReceived(data) → OnSessionReady?.Invoke(null, new AppsFlyerRequestEventArgs(0, data))

AppsFlyer.isSessionReady()  → Awaitable<bool>
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("isSessionReady", no params)
    → iOS: await Awaitable.BackgroundThreadAsync()   (avoid semaphore deadlock)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
        → iOS: _afExecuteJson → semaphore.wait(5 s) → strdup(response) → _afFreeCString
             [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns false
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `OnSessionReady`, `registerSessionReadyListener`, `unregisterSessionReadyListener`, `isSessionReady` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/AppsFlyerEventArgs.cs` | `AppsFlyerRequestEventArgs` passed to handlers |

---

## Input / Output
| | |
|--|--|
| **Input** | Event handlers added to `AppsFlyer.OnSessionReady`. |
| **Output** | Handlers receive `AppsFlyerRequestEventArgs` with `statusCode` always 0 and the event data JSON in `errorDescription`. `isSessionReady()` returns the native flag, or `false` on any RPC error. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `OnRPCEvent_SessionReadyEvent_FiresOnSessionReady`, `OnRPCEvent_OnSessionReadyEvent_FiresOnSessionReady`, `IsSessionReady_UsesExecute`, `IsSessionReady_RpcException_ReturnsFalse`. No test for register/unregister requests.

---

## Known Limitations
- Calling `registerSessionReadyListener()` before `init()` on iOS was the cause of the race fixed by making iOS `initialize` blocking; keep the order init → register → start.
- The `AppsFlyerRequestEventArgs` field naming is legacy: the session data arrives in `errorDescription`.

---

## Dependencies
```mermaid
flowchart LR
    F007["F-007 · Session-Ready Listener"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F004["F-004 · Native-to-C# Event Routing (onRPCEvent)"]:::sdkCore
    F007 -->|"registers over"| F003
    F007 -->|"delivered by"| F004
    classDef sdkCore fill:#4C6EF5,color:#fff
```
