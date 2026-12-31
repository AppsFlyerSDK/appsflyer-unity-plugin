---
id: F-008
name: Native SDK Version Retrieval
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets apps and support tooling read which native AppsFlyer SDK version is actually linked, independent of the plugin version.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Any time after the bridge is initialized.

---

## Call Chain
```
AppsFlyer.getSdkVersion()  → Awaitable<string>
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("getSdkVersion", no params)
    → iOS: await Awaitable.BackgroundThreadAsync()   (avoid semaphore deadlock)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
        → iOS: _afExecuteJson → semaphore.wait(5 s) → strdup(response) → _afFreeCString
             [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns string.Empty
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `getSdkVersion()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | Native SDK version string, or `string.Empty` on error / in the Editor. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `GetSdkVersion_UsesExecute`, `GetSdkVersion_RpcException_ReturnsEmptyString`. E2E phase_1 `get_sdk_version`.

---

## Known Limitations
- Returns the native SDK version, not `kAppsFlyerPluginVersion`.

---

## Dependencies
```mermaid
flowchart LR
    F008["F-008 · Native SDK Version Retrieval"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F008 -->|"queries over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
