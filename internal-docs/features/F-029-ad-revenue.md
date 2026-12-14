---
id: F-029
name: Ad Revenue Logging
type: measurement
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Reports impression-level ad revenue from mediation platforms so ROAS includes ad monetization.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
From the app's ad-revenue callback of its mediation SDK, after `start()`.

---

## Call Chain
```
AppsFlyer.logAdRevenue(AFAdRevenueData, additionalParameters)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → MediationNetworkWireNames[adRevenueData.mediationNetwork] (e.g. GoogleAdMob → "google_admob"; unknown → "none")
  → FireAsync("logAdRevenue", {monetizationNetwork, mediationNetwork: <wire name>, currencyIso4217Code, revenue, additionalParameters})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `logAdRevenue`, `MediationNetworkWireNames` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `Assets/AppsFlyer/AFAdRevenueData.cs` | `AFAdRevenueData`, `MediationNetwork` enum, `AdRevenueScheme` key constants |

---

## Input / Output
| | |
|--|--|
| **Input** | `AFAdRevenueData(monetization, mediation, currency, revenue)` and optional string map (keys from `AdRevenueScheme`). |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `LogAdRevenue_SendsMediationNetworkAsString_NotInt`, `LogAdRevenue_MapsEachMediationNetworkToItsCanonicalWireName`, `LogAdRevenue_RequestIsValidJsonWithDotDecimal`, `LogAdRevenue_NonFiniteRevenue_IsSentAsZero`.

---

## Known Limitations
- A new `MediationNetwork` enum value without a `MediationNetworkWireNames` entry is sent as `"none"`.
- NaN / Infinity revenue is serialized as 0 by AFMiniJSON rather than rejected.

---

## Dependencies
```mermaid
flowchart LR
    F029["F-029 · Ad Revenue Logging"]:::measurement
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F029 -->|"sends ad revenue over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef measurement fill:#E8590C,color:#fff
```
