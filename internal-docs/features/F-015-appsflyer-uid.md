---
id: F-015
name: AppsFlyer UID
type: privacyAndIdentity
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Returns AppsFlyer's device ID so apps can pass it to their backend for server-to-server events and data joins.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Any time after the bridge is initialized; most useful after `start()`.

---

## Call Chain
```
AppsFlyer.getAppsFlyerUID()  → Awaitable<string>
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("getAppsFlyerUID", no params)
    → iOS: await Awaitable.BackgroundThreadAsync()   (avoid semaphore deadlock)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
        → iOS: _afExecuteJson → semaphore.wait(5 s) → strdup(response) → _afFreeCString
             [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns string.Empty

Windows UWP: AppsFlyerWindows.GetAppsFlyerId()
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `getAppsFlyerUID()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP branch |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | The AppsFlyer ID, or `string.Empty` on error / in the Editor. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `GetAppsFlyerUID_UsesExecute`, `GetAppsFlyerUID_RpcException_ReturnsEmptyString`. E2E phase_1 `get_appsflyer_uid`.

---

## Known Limitations
- Renamed from `getAppsFlyerId` in 7.0.2 with no alias.

---

## Dependencies
```mermaid
flowchart LR
    F015["F-015 · AppsFlyer UID"]:::privacyAndIdentity
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F015 -->|"queries over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
```
