---
id: F-064
name: Cross-Promotion
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Measures impressions and clicks of in-app promotions for the advertiser's other apps, and opens the promoted app's store page.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
When a cross-promotion banner is shown (impression) or tapped (open store).

---

## Call Chain
```
AppsFlyer.logCrossPromoteImpression(appId, campaign, userParams)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("logCrossPromoteImpression", {appId, campaign, userParams})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.logAndOpenStore(promotedAppId, campaign, userParams) → FireAsync("logAndOpenStore", {promotedAppId, campaign, userParams})
  → native logs the click and opens the store page
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `logCrossPromoteImpression`, `logAndOpenStore` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Promoted app ID, campaign, user parameters. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `LogCrossPromoteImpression_SendsAppId`, `LogAndOpenStore_SendsPromotedAppIdNotAppId`.

---

## Known Limitations
- The two calls use different key names for the same concept (`appId` vs `promotedAppId`), per the schema.

---

## Dependencies
```mermaid
flowchart LR
    F064["F-064 · Cross-Promotion"]:::deepLinking
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F064 -->|"sends events over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
