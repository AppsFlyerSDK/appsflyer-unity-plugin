---
id: F-001
name: SDK Initialization
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Every AppsFlyer capability needs the native SDK configured with the app's dev key (and, on iOS, the Apple app ID). `AppsFlyer.init()` is the single entry point that does this from C#, records which GameObject receives native callbacks, and reports the plugin name/version. Without it no attribution, event or deep-link request can be sent, and conversion/deep-link callbacks have nowhere to go.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called once by the app, normally from a bootstrap `MonoBehaviour.Start()`, before `start()`. Independently of the app, `[RuntimeInitializeOnLoadMethod(BeforeSceneLoad)] InitBridgeOnLoad` initializes the native RPC bridge with an empty callback name on Android, iOS and macOS standalone before the first scene loads, so setters called before `init()` are not dropped.

- Android: `init()` re-runs `InitBridge(CallBackObjectName)` (the Kotlin bridge only repoints the callback name) and fires `init {devKey}`.
- iOS / macOS: `init()` wires `_setRPCEventHandler(CallBackObjectName)` and then sends a **blocking** `initialize {devKey, appId}` so a following `registerSessionReadyListener()` / `start()` cannot race it.
- Windows UWP: delegates to `AppsFlyerWindows.InitSDK` (see F-069).

---

## Call Chain
```
AppsFlyer.InitBridgeOnLoad()   [RuntimeInitializeOnLoadMethod(BeforeSceneLoad)]
    [Assets/AppsFlyer/AppsFlyer.cs]
  → AppsFlyerRPCClient.InitBridge("")                                  [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
    → Android: AppsFlyerRPCBridge.init("") — builds AppsFlyerRpcHandler once  [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
    → iOS: _setRPCEventHandler("")                                     [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.init(devKey, appID, gameObject)                              [Assets/AppsFlyer/AppsFlyer.cs]
  → CallBackObjectName = gameObject.name   (macOS: gameObject.GetType().ToString())
  → Android:
      AppsFlyerRPCClient.InitBridge(CallBackObjectName)
        → AppsFlyerRPCBridge.init(name) — handler already built, only sCallbackObjectName changes
      FireAsync("init", {devKey})   → AppsFlyerRPCBridge.fireJson → AppsFlyerRpcHandler.execute
  → iOS / macOS:
      AppsFlyerRPCClient.InitBridge(CallBackObjectName)
        → _setRPCEventHandler(name) → AppsFlyerRPCBridge.shared.setEventHandler(UnitySendMessage → onRPCEvent)
      Query("initialize", {devKey, appId})   (synchronous Execute; errors logged, not thrown)
        → _afExecuteJson → AppsFlyerRPCBridge.shared.executeJson   (5 s semaphore)
  → Windows UWP: AppsFlyerWindows.InitSDK(devKey, appID, gameObject)   [Assets/AppsFlyer/Windows/AppsFlyerWindows.cs]
  → FireAsync("setPluginInfo", {plugin: "unity", pluginVersion: kAppsFlyerPluginVersion})   (see F-005)
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `init()`, `InitBridgeOnLoad()`, `CallBackObjectName`, `kAppsFlyerPluginVersion` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP `InitSDK` branch |

---

## Input / Output
| | |
|--|--|
| **Input** | `devKey` (required), `appID` (required on iOS, ignored on Android), optional `MonoBehaviour gameObject` whose name becomes the `UnitySendMessage` target for `onRPCEvent`. |
| **Output** | `Awaitable` that completes after `init` (Android, fire-and-forget) or after the blocking `initialize` call returns (iOS, bounded by the 5 s native semaphore) and after `setPluginInfo` is handed to native. An iOS RPC error is logged by `AFLog` and swallowed; it is not surfaced to the caller. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`:
- `Init_Android_SendsInitWithDevKeyOnly`, `Init_Android_CallsInitBridgeBeforeFiringInit`
- `Init_iOS_SendsInitializeWithDevKeyAndAppId`, `Init_iOS_CallsInitBridgeBeforeInitializeRpc`

These are C#-side contract tests against a mocked `IAppsFlyerRPCClient`; they do not prove native SDK behavior. No device test covers this feature beyond the E2E smoke plan in `.af-e2e/test-plan.json` where noted. E2E phase_1 (`sdk_started`) exercises init + start on device.

---

## Known Limitations
- If `gameObject` is null, `CallBackObjectName` stays null and the native side gets an empty name: conversion, deep-link and session-ready events are silently dropped (the Kotlin and Swift handlers skip `UnitySendMessage` when the name is empty).
- `onRPCEvent` is a public instance method of the `AppsFlyer` `MonoBehaviour`, so the GameObject named by `CallBackObjectName` must also carry an `AppsFlyer` component (the test app does `go.AddComponent<AppsFlyer>()` in `test-app/Assets/Scripts/QATestScript.cs`). `docs/BasicIntegration.md` shows `init(devKey, appID, this)` from a plain `MonoBehaviour` and never mentions this; without the component, `UnitySendMessage` finds no receiver and conversion, deep-link and session-ready callbacks never fire (documentation gap).
- iOS init is synchronous on the calling thread (usually the main thread). It is safe because `AppsFlyerRPCBridge.executeJson` replies without needing the main thread, but a native hang would block the main thread for up to 5 s.
- Unity Editor: no native call is made; the method only records `CallBackObjectName`.

---

## Dependencies
```mermaid
flowchart LR
    F001["F-001 · SDK Initialization"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F001 -->|"sends init over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
