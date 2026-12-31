---
id: F-004
name: Native-to-C# Event Routing (onRPCEvent)
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-001, F-003]
---

## Business Purpose
Asynchronous results — conversion data, unified deep links, session readiness — are pushed by native as one generic event envelope and routed in C# to the callbacks the app registered. This single channel replaced per-callback `UnitySendMessage` names in 7.0.2; without it none of the listener features deliver anything.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Whenever the native RPC layer emits an event. Android: the `eventNotifier` lambda given to `AppsFlyerRpcHandler` in `AppsFlyerRPCBridge.init`. iOS: the handler set by `_setRPCEventHandler`. Both call `UnitySendMessage(CallBackObjectName, "onRPCEvent", json)`, which Unity delivers on the main thread on a later frame.

---

## Call Chain
```
Android: AppsFlyerRpcHandler eventNotifier(eventJson)
  → UnityPlayer.UnitySendMessage(sCallbackObjectName, "onRPCEvent", eventJson)   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
iOS: AppsFlyerRPCBridge.shared event handler(jsonEvent)
  → UnitySendMessageC(callbackObject, "onRPCEvent", jsonEvent)                   [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.onRPCEvent(jsonEvent)   (instance method on the callback GameObject)   [Assets/AppsFlyer/AppsFlyer.cs]
  → CallbackStringToDictionary(json) → envelope["event"], envelope["data"] → Json.Serialize(data)
  → "onDeepLinking" | "onDeepLinkReceived" → onDeepLinking(data) → DeepLinkEventsArgs → registered callback
  → "onConversionDataSuccess" → onConversionDataSuccessCallback(data)
  → "onConversionDataFail"    → onConversionDataFailCallback(data)
  → "sessionReady" | "onSessionReady" → onSessionReadyReceived(data) → OnSessionReady(null, AppsFlyerRequestEventArgs(0, data))
  → other → AFLog("Unhandled event type")
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `onRPCEvent`, `onDeepLinking`, `onSessionReadyReceived`, `CallbackStringToDictionary`, static callback slots |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android event notifier → `UnitySendMessage` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS `_setRPCEventHandler` → `UnitySendMessage` |
| `Assets/AppsFlyer/AppsFlyerEventArgs.cs` | `AppsFlyerRequestEventArgs`, `DeepLinkEventsArgs` payload types |

---

## Input / Output
| | |
|--|--|
| **Input** | Event envelope `{"event": "<name>", "data": {...}}` (Android-RPC-Mapping.md also lists `timestamp`, `origin`, which are ignored). |
| **Output** | Invocation of the single registered C# callback for that event, on the Unity main thread. Exceptions in parsing or in the app's callback are caught and logged. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `OnRPCEvent_SessionReadyEvent_FiresOnSessionReady`, `OnRPCEvent_OnSessionReadyEvent_FiresOnSessionReady`, `OnRPCEvent_UnknownEvent_DoesNotThrow`, `OnRPCEvent_EmptyString_DoesNotThrow`, `RegisterConversionListener_RoutesConversionEventsToSuppliedCallbacks`, `RegisterDeepLinkListener_RoutesOnDeepLinkingToSuppliedCallback`, `RegisterDeepLinkListener_RoutesOnDeepLinkReceivedToSuppliedCallback`, `ConversionData_RoundTripThroughOnRPCEvent_PreservesFractions`. Native emission is not unit-tested.

---

## Known Limitations
- Events go to whichever GameObject name was last passed to `init()`/`InitBridge`. Events emitted while the name is empty (before `init()` with a GameObject) are dropped natively, not buffered by this plugin.
- Callback slots are static and single-valued: a second registration replaces the first.
- Exceptions thrown by the app's callback are swallowed by the `catch` in `onRPCEvent` and only logged.
- Event data is re-serialized to a JSON string before reaching conversion callbacks (`Action<string>`); apps must parse it again (e.g. `AppsFlyer.CallbackStringToDictionary`).

---

## Dependencies
```mermaid
flowchart LR
    F004["F-004 · Native-to-C# Event Routing (onRPCEvent)"]:::sdkCore
    F001["F-001 · SDK Initialization"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F004 -->|"callback object named by"| F001
    F004 -->|"handler installed by"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
