---
id: F-036
name: Android Preinstall Attribution
type: measurement
platform: android
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Attributes installs of apps preloaded by OEMs/carriers to the preinstall campaign.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()`; Android only.

---

## Call Chain
```
AppsFlyer.setPreinstallAttribution(mediaSource, campaign, siteId)  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("setPreinstallAttribution", {mediaSource, campaign, siteId})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]

AppsFlyer.isPreInstalledApp()  → Awaitable<bool>
    [Assets/AppsFlyer/AppsFlyer.cs]
  → QueryAsync("isPreInstalledApp", no params)
    → Android: AppsFlyerJniWorker.EnqueueExecute(...)   (JNI-attached worker)  [Assets/AppsFlyer/AppsFlyerJniWorker.cs]
      → AppsFlyerRPCClient.Execute → BuildRequest → Dispatch → ParseResponse   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
        → Android: AppsFlyerRPCBridge.executeJson → AppsFlyerRpcHandler.execute
             → serializeResponse(response, requestId)          [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
    → finally: await Awaitable.MainThreadAsync()
  → on AppsFlyerRPCException / exception: logged via AFLog, returns false
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setPreinstallAttribution`, `isPreInstalledApp()` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Media source, campaign, site ID. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). `isPreInstalledApp()` returns the native flag (false off Android). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `IsPreInstalledApp_Android_UsesExecute`, `IsPreInstalledApp_Android_RpcException_ReturnsFalse`.

---

## Known Limitations
- No-op / false on iOS.

---

## Dependencies
```mermaid
flowchart LR
    F036["F-036 · Android Preinstall Attribution"]:::measurement
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F036 -->|"configures over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
