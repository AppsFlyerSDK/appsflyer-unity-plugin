---
id: F-050
name: Conversion Data Callback (GCD)
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-002, F-003, F-004]
---

## Business Purpose
Gives the app the install attribution payload (organic/non-organic, media source, campaign, deferred deep-link values) right after install, so the first session can be personalized. Without it apps cannot react to install-time attribution.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
The app calls `registerConversionListener(onSuccess, onFail)` (before or after `init()`, before `start()`). The launch sent by `start()` triggers the conversion request; the result arrives as an `onConversionDataSuccess` / `onConversionDataFail` event.

---

## Call Chain
```
AppsFlyer.registerConversionListener(onConversionDataSuccess, onConversionDataFail)   [Assets/AppsFlyer/AppsFlyer.cs]
  → onConversionDataSuccessCallback / onConversionDataFailCallback = ...   (single static slots)
  → FireAsync("registerConversionListener")   (no params)
    → AppsFlyerRPCClient.ExecuteFire → Android fireJson / iOS _afFireJson   (see F-003)
  → Windows UWP: AppsFlyerWindows.GetConversionData("") → IAppsFlyerConversionData.onConversionDataSuccess

native onConversionDataSuccess | onConversionDataFail event
  → UnitySendMessage(CallBackObjectName, "onRPCEvent", json)   (see F-004)
    → AppsFlyer.onRPCEvent → onConversionDataSuccessCallback(Json.Serialize(data)) | onConversionDataFailCallback(...)

AppsFlyer.unregisterConversionListener()
  → Android: FireAsync("unregisterConversionListener")
  → all platforms: both callback slots set to null
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `registerConversionListener`, `unregisterConversionListener`, callback slots, `onRPCEvent` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/IAppsFlyerConversionData.cs` | Callback interface used by the Windows UWP path (and still implemented by apps) |
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | Windows UWP `GetConversionData` |

---

## Input / Output
| | |
|--|--|
| **Input** | Two `Action<string>` callbacks. |
| **Output** | `onConversionDataSuccess` receives the conversion payload as a JSON string; `onConversionDataFail` receives the failure data as a JSON string. Registration completes immediately (fire-and-forget) and does not wait for data. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `RegisterConversionListener_FiresWithNoParams`, `RegisterConversionListener_RoutesConversionEventsToSuppliedCallbacks`, `ConversionData_RoundTripThroughOnRPCEvent_PreservesFractions`. E2E phase_1 `is_first_launch_true`, phase_3/5 `install_conversion_callback`.

---

## Known Limitations
- Registering before `init()` is supported on Android because the Kotlin bridge keeps the first `AppsFlyerRpcHandler` (re-creating it used to orphan early listeners); events still need a non-empty callback object name, which only `init()` provides.
- One callback per event; re-registering replaces the previous callbacks.
- `unregisterConversionListener()` stops native delivery only on Android; on iOS it only clears the C# callbacks.
- Windows UWP calls back through `IAppsFlyerConversionData` on the init GameObject, not through the supplied `Action`s.

---

## Dependencies
```mermaid
flowchart LR
    F050["F-050 · Conversion Data Callback (GCD)"]:::deepLinking
    F002["F-002 · SDK Start (Launch and Sessions)"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F004["F-004 · Native-to-C# Event Routing (onRPCEvent)"]:::sdkCore
    F050 -->|"result requested by launch from"| F002
    F050 -->|"registers over"| F003
    F050 -->|"delivered by"| F004
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
