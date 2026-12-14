---
id: F-022
name: Android Device Identifier Controls
type: privacyAndIdentity
platform: android
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets Android apps supply IMEI, OAID or Android ID themselves (e.g. OAID for Chinese stores without Google Play) and opt in to Android ID collection.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Before `start()`; Android only.

---

## Call Chain
```
AppsFlyer.setImeiData(imei)  (Android only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → Android: FireAsync("setImeiData", {imei})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]

AppsFlyer.setOaidData(oaid)         → FireAsync("setOaidData", {oaid})
AppsFlyer.setAndroidIdData(id)      → FireAsync("setAndroidIdData", {androidId})
AppsFlyer.setCollectAndroidID(bool) → FireAsync("setCollectAndroidID", {isCollect})
  → same Android transport as above
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setImeiData`, `setOaidData`, `setAndroidIdData`, `setCollectAndroidID` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Identifier strings / `isCollect`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `SetImeiData_Android_SendsImeiKey`, `SetOaidData_Android_SendsOaidKey`, `SetAndroidIdData_Android_SendsAndroidIdKey`. No test for `setCollectAndroidID`.

---

## Known Limitations
- No-ops on iOS.

---

## Dependencies
```mermaid
flowchart LR
    F022["F-022 · Android Device Identifier Controls"]:::privacyAndIdentity
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F022 -->|"configures over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
```
