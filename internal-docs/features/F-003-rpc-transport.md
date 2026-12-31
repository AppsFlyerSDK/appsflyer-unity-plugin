---
id: F-003
name: C# to Native JSON-RPC Transport
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-065, F-066, F-068]
---

## Business Purpose
Since 7.0.2 every core API call (everything except Purchase Connector and Windows) crosses from C# to native as one JSON-RPC request instead of per-method `AndroidJavaClass` / `DllImport` calls. The transport gives one schema-driven contract (`appsflyer-plugins-rpc-schema.json`), request-id echo checks, uniform error codes, and the threading rules that keep Unity's main thread responsive. Removing it removes the whole public API.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
On every public `AppsFlyer` call. `FireAsync` dispatches in place on the calling thread (ordering of non-awaited calls is preserved). `QueryAsync` is used when a result is needed: iOS hops to a background thread first (the native semaphore would deadlock the main thread); Android runs the JNI call on `AppsFlyerJniWorker`, a single permanently JNI-attached thread; both return to the main thread afterwards.

---

## Call Chain
```
FireAsync(method, params)                                            [Assets/AppsFlyer/AppsFlyer.cs]
  → AppsFlyerRPCClient.instance.ExecuteFire(method, params)            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
    → BuildRequest: {"id": "<method>-N", "method", "params", "schemaVersion": "1.0.6"}  (AFMiniJSON)
    → Fire(json)
      → Android: _rpcBridge.CallStatic("fireJson", json)   (_rpcBridge null → Debug.LogError, dropped)
          → AppsFlyerRPCBridge.fireJson → sHandler.execute(json)   (null handler → Log.w, dropped)
            [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson(json) → rpcQueue.async → AppsFlyerRPCBridge.shared.executeJson
            [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
      → Editor / macOS standalone / other: no-op

QueryAsync(method, params)                                           [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS: Awaitable.BackgroundThreadAsync()
  → Android: AppsFlyerJniWorker.EnqueueExecute(() => Execute(...))   [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
  → AppsFlyerRPCClient.Execute(method, params)
    → BuildRequest(..., out id) → Dispatch(json, id)
      → Android: _rpcBridge.CallStatic<string>("executeJson", json)
          → AppsFlyerRPCBridge.executeJson → serializeResponse / serializeError(503 not initialized, 500 threw)
      → iOS: _afExecuteJson → semaphore.wait(5 s) → strdup(response) → Marshal.PtrToStringUTF8 → _afFreeCString
      → Editor / macOS: StubResponse(id, {"result": {"data": null}})
    → ParseResponse(json, id): id echo check → AppsFlyerRPCException(code, message, details) | result.data
  → catch: AFLog(...) and return null
  → finally: Awaitable.MainThreadAsync()
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `FireAsync`, `Query`, `QueryAsync`, `isRPCBridgeAvailable()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | `AppsFlyerRPCClient` (`IAppsFlyerRPCClient`), `AppsFlyerRPCException`, request/response envelope |
| `Assets/AppsFlyer/AppsFlyerJniWorker.cs` | `AppsFlyerJniWorker` — dedicated JNI-attached thread for Android `QueryAsync` |
| `Assets/AppsFlyer/AFMiniJSON.cs` | Culture-invariant JSON serializer/parser for the envelope |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android `object AppsFlyerRPCBridge`: `init`, `fireJson`, `executeJson`, response serialization |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS `@_cdecl` exports `_setRPCEventHandler`, `_afFireJson`, `_afExecuteJson`, `_afFreeCString` |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical method/parameter contract, schema version 1.0.6 |
| `Assets/AppsFlyer/AssemblyInfo.cs` | `InternalsVisibleTo` so tests can swap `AppsFlyerRPCClient.instance` |

---

## Input / Output
| | |
|--|--|
| **Input** | A wire method name and a `Dictionary<string, object>` of params from a public API method. |
| **Output** | Fire: nothing. Execute: `result.data` deserialized by AFMiniJSON (`string`, `bool`, `long`, `double`, `Dictionary<string, object>`, `List<object>` or null), or an `AppsFlyerRPCException` (`Code`, `Message`, `Details`) — native codes 400/404/422/500/503, -1 for empty/malformed/mismatched-id or iOS timeout, -2 when AppsFlyerRPC is not linked. `isRPCBridgeAvailable()` returns false only when the Android `AppsFlyerRPCBridge` class could not be loaded. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs` — `AppsFlyerRPCClientTests`: `BuildRequest_*` (method, unique id, params, null params), `ParseResponse_*` (success, error, empty/null/malformed, long-safe codes, 400/404/503, id match/mismatch/missing), `Execute_EndToEnd_RealDefaultInstance_RoundTripsRequestIdThroughStubResponse`, `ExecuteFire_EndToEnd_RealDefaultInstance_DoesNotThrow`; `AFMiniJSONCultureTests` (invariant numbers); `IsRPCBridgeAvailable_DelegatesToRPCClient`.
`android-unity-wrapper/unitywrapper/src/test/java/com/appsflyer/unity/AppsFlyerRPCBridgeTest.kt` — `serializeResponse_*` id echo, `serializeError_echoesRequestId`, `extractRequestId_*`, `executeJson_notInitialized_returns503Error`, `fireJson_notInitialized_doesNotThrow`.
No automated test covers the Swift wrapper, the 5 s timeout, or `AppsFlyerJniWorker`; they are only exercised by the device E2E plan.

---

## Known Limitations
- Fire-and-forget calls never report native failures; a dropped call is only visible in logcat/Xcode logs. `isRPCBridgeAvailable()` is the only signal that the Android bridge class is missing.
- iOS `_afExecuteJson` waits at most 5 s; after a timeout the native work can still complete, but the result is lost and C# gets code -1.
- macOS standalone compiles the iOS/macOS branches but has no native transport: requests are stubbed. `Assets/AppsFlyer/Mac/AppsFlyerBundle.bundle` is shipped but no C# code references it.
- Android requires `UnityPlayer.currentActivity` at the first real RPC execution; a call before any Activity exists fails natively with an `IllegalStateException` (500 for Execute, warning for Fire).

---

## Dependencies
```mermaid
flowchart LR
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F065["F-065 · Android Bridge AAR Build and Packaging"]:::buildAndPackaging
    F066["F-066 · Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
    F068["F-068 · iOS Xcode Post-Build Processing"]:::buildAndPackaging
    F003 -->|"Android bridge classes ship in"| F065
    F003 -->|"native RPC libraries resolved by"| F066
    F003 -->|"iOS Swift runtime embedded by"| F068
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef buildAndPackaging fill:#7048E8,color:#fff
```
