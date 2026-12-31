---
id: F-013
name: Android Launcher Activity Data Collection
type: sdkCore
platform: android
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets the Android SDK read attribution data (e.g. the launch Intent) from the launcher Activity in integrations where the SDK starts after that Activity was created.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app on Android when an Activity is available.

---

## Call Chain
```
AppsFlyer.collectDataFromLauncherActivity()  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("collectDataFromLauncherActivity", no params)
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]

AppsFlyerRpcHandler contextProvider() → UnityPlayer.currentActivity (must be an Activity)   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `collectDataFromLauncherActivity()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `CollectDataFromLauncherActivity_Android_SendsCollectDataFromLauncherActivity`.

---

## Known Limitations
- The Kotlin bridge's context provider must return the `Activity`, not the application context: the native handler casts it with `as? Activity` and otherwise fails with 422 "requires an Activity context". This is why `AppsFlyerRPCBridge.init` returns `UnityPlayer.currentActivity`.

---

## Dependencies
```mermaid
flowchart LR
    F013["F-013 · Android Launcher Activity Data Collection"]:::sdkCore
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F013 -->|"sends request over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
```
