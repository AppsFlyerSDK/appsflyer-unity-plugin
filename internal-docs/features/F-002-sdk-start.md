---
id: F-002
name: SDK Start (Launch and Sessions)
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-001, F-003]
---

## Business Purpose
`start()` sends the first launch (install/open) and makes the native SDK report a session on every foreground transition. Attribution, conversion data, deferred deep linking and every in-app event depend on it; without it the app is never attributed.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app after `init()` and after any pre-start configuration (consent, customer user ID, ATT prompt on iOS). On iOS the `start` RPC also opens the deep-link gate in `AppsFlyerAttribution` (see F-052).

---

## Call Chain
```
AppsFlyer.start(awaitResponse: false)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("start", {awaitResponse})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.start(awaitResponse: true)
  → QueryAsync("start", {awaitResponse: true})   (background hop, waits for the launch request round trip)
    → AppsFlyerRPCClient.Execute → Android executeJson / iOS _afExecuteJson

iOS only, both paths: notifyBridgeReadyIfStart(json) — substring match on "method":"start"
  → _afMarkBridgeReady() → AppsFlyerAttribution.isBridgeReady = YES + AF_BRIDGE_SET notification
    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift → AppsFlyerAttribution.m]

Windows UWP: AppsFlyerWindows.Start() → AppsFlyerTracker.TrackAppLaunchAsync(Callback)
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `start(bool awaitResponse)` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerAttribution.m` | `_afMarkBridgeReady` — releases deep links queued before start |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP `Start` branch |

---

## Input / Output
| | |
|--|--|
| **Input** | `awaitResponse` (default `false`). |
| **Output** | With `awaitResponse: false` the `Awaitable` completes once the request is handed to native. With `true` it completes after the native launch request returns (iOS bounded by the 5 s semaphore; on timeout the native request continues and the caller gets a logged error). RPC errors are logged and swallowed. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `Start_FiresStartWithNoParams`, `Start_AwaitResponse_UsesExecute`. E2E phase_1 `sdk_started`, phase_3 `sdk_started`. These are C#-side contract tests against a mocked `IAppsFlyerRPCClient`; they do not prove native SDK behavior. No device test covers this feature beyond the E2E smoke plan in `.af-e2e/test-plan.json` where noted.

---

## Known Limitations
- On iOS the deep-link gate opens on a string match for `"method":"start"` in the serialized request. Any change to `AFMiniJSON` spacing or key order would silently stop queued deep links from being released.
- `awaitResponse: true` on iOS can hit the 5 s `_afExecuteJson` timeout on slow networks; the caller then sees a logged "No response from AppsFlyerRPC" while the launch request still completes natively.

---

## Dependencies
```mermaid
flowchart LR
    F002["F-002 · SDK Start (Launch and Sessions)"]:::sdkCore
    F001["F-001 · SDK Initialization"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F002 -->|"requires dev key from"| F001
    F002 -->|"sends start over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
