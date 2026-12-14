---
id: F-028
name: In-App Event Logging
type: measurement
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-002, F-003]
---

## Business Purpose
Records user actions (purchases, level completions, registrations) as AppsFlyer in-app events so advertisers can measure post-install quality and optimize campaigns. It is the most used API after init/start.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Whenever the app calls `logEvent()`, normally after `start()`. With `awaitResponse: true` the call waits for the event request round trip.

---

## Call Chain
```
AppsFlyer.logEvent(eventName, eventValues, awaitResponse: false)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("logEvent", {eventName, eventValues, awaitResponse})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.logEvent(..., awaitResponse: true)
  → QueryAsync("logEvent", {eventName, eventValues, awaitResponse: true})   (see F-003)

Windows UWP: AppsFlyerWindows.LogEvent(eventName, eventValues)
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `logEvent(string, Dictionary<string, string>, bool)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/AFInAppEvents.cs` | `AFInAppEvents` — predefined event name and parameter constants |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP branch |

---

## Input / Output
| | |
|--|--|
| **Input** | Event name, `Dictionary<string, string>` of values, `awaitResponse`. |
| **Output** | Fire-and-forget by default (see F-003). With `awaitResponse: true` the `Awaitable` completes after the native request finishes; errors are logged and swallowed, never thrown. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `LogEvent_FiresLogEventWithNameAndValues`, `LogEvent_AwaitResponse_UsesExecute`. E2E phase_1 (`event_af_*`) and phase_4 (custom event with revenue, currency, nested metadata, HTTP 200).

---

## Known Limitations
- Event values are `Dictionary<string, string>`: numeric values must be pre-formatted strings, so the app controls decimal formatting (the serializer is invariant, the app's `ToString()` may not be).
- There is no success/failure callback; with `awaitResponse: true` a failure is only logged.

---

## Dependencies
```mermaid
flowchart LR
    F028["F-028 · In-App Event Logging"]:::measurement
    F002["F-002 · SDK Start (Launch and Sessions)"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F028 -->|"events attributed after launch from"| F002
    F028 -->|"sends events over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
