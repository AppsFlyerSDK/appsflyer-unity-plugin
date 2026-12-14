---
id: F-051
name: Unified Deep Linking (UDL)
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-002, F-003, F-004]
---

## Business Purpose
Delivers both direct and deferred deep links through one callback with a typed result (found / not found / error, deep_link_value, af_sub1-5, campaign), so apps can route users to the right content. Without it OneLink campaigns cannot land users on specific screens.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
The app calls `registerDeepLinkListener(callback)` before `start()`. Native resolves the link on launch / re-engagement (Android via the SDK's own lifecycle hook, iOS via the URL/Universal Link forwarding of F-052) and emits `onDeepLinking`.

---

## Call Chain
```
AppsFlyer.registerDeepLinkListener(Action<DeepLinkEventsArgs> callback)   [Assets/AppsFlyer/AppsFlyer.cs]
  → onDeepLinkListenerCallback = callback
  → Android: FireAsync("subscribeForDeepLink")
  → iOS / macOS: FireAsync("registerDeeplinkListener")
    → transport (see F-003)

native "onDeepLinking" | "onDeepLinkReceived" event → AppsFlyer.onRPCEvent (F-004)
  → onDeepLinking(data) → new DeepLinkEventsArgs(json)   [Assets/AppsFlyer/AppsFlyerEventArgs.cs]
      → deepLink: nested object (iOS) or JSON string parsed again (Android)
      → status FOUND / NOT_FOUND / ERROR, error TIMEOUT / NETWORK / HTTP_STATUS_CODE / UNEXPECTED
  → onDeepLinkListenerCallback(args)

AppsFlyer.unregisterDeeplinkListener()
  → Android: FireAsync("unsubscribeForDeepLink"); all platforms: callback = null
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `registerDeepLinkListener`, `unregisterDeeplinkListener`, `onDeepLinking` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/AppsFlyerEventArgs.cs` | `DeepLinkEventsArgs` (getters `getDeepLinkValue`, `getMatchType`, `getAfSub1..5`, `isDeferred`, …), `DeepLinkStatus`, `DeepLinkError` |

---

## Input / Output
| | |
|--|--|
| **Input** | `Action<DeepLinkEventsArgs>`. |
| **Output** | The callback receives `DeepLinkEventsArgs` on the Unity main thread. Registration is fire-and-forget. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `RegisterDeepLinkListener_RoutesOnDeepLinkingToSuppliedCallback`, `RegisterDeepLinkListener_RoutesOnDeepLinkReceivedToSuppliedCallback`, `RegisterDeepLinkListener_Android_SendsSubscribeForDeepLink`, `RegisterDeepLinkListener_iOS_SendsRegisterDeeplinkListener`, `DeepLinkEventsArgs_NumericValue_FormatsInvariant`. E2E phases 1, 2, 3 and 7 (NOT_FOUND on clean launch, FOUND for background, foreground and Universal Link opens).

---

## Known Limitations
- Wire names differ per platform (`subscribeForDeepLink` vs `registerDeeplinkListener`); the unregister call exists only on Android.
- The `deepLink` payload shape differs (Android JSON string, iOS object); `DeepLinkEventsArgs` normalizes both, so app code should use its getters rather than raw JSON.
- Calling `performDeepLinking` (F-054) alongside the automatic path caused a dropped-callback race in the past (commit 2de97096).

---

## Dependencies
```mermaid
flowchart LR
    F051["F-051 · Unified Deep Linking (UDL)"]:::deepLinking
    F002["F-002 · SDK Start (Launch and Sessions)"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F004["F-004 · Native-to-C# Event Routing (onRPCEvent)"]:::sdkCore
    F051 -->|"resolved on launch from"| F002
    F051 -->|"subscribes over"| F003
    F051 -->|"delivered by"| F004
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
