---
id: F-053
name: iOS Manual Deep-Link API
type: deepLinking
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Escape hatch for custom iOS integrations that handle URLs, Universal Links or launch options in their own app delegate and need to pass them to the SDK from C#.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app; iOS / macOS only. Not needed with the automatic capture of F-052.

---

## Call Chain
```
AppsFlyer.handleOpenUrl(url, options)  (iOS / macOS only)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → iOS / macOS: FireAsync("handleOpenUrl", {url, options})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.continueUserActivity(url, activityType) → FireAsync("continueUserActivity", {url, activityType})
AppsFlyer.handleLaunchOptions(launchOptions)       → FireAsync("handleLaunchOptions", {launchOptions})
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `handleOpenUrl`, `continueUserActivity`, `handleLaunchOptions` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | URL string with free-form options, Universal Link URL with activity type, launch-options dictionary. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `HandleOpenUrl_iOS_SendsUrlAndOptions`, `ContinueUserActivity_iOS_Fires`. No test for `handleLaunchOptions`.

---

## Known Limitations
- Calling these while the automatic capture (F-052) is active sends the same link to the SDK twice.
- `handleLaunchOptions` has no native caller in this repo; its value is unverified (source comment says so).
- These calls go through RPC and bypass the `AppsFlyerAttribution` gate, so a link passed before `start()` is not queued by the plugin.
- The schema's iOS `handleOpenURL` (sourceApplication variant) is not exposed in C#.

---

## Dependencies
```mermaid
flowchart LR
    F053["F-053 · iOS Manual Deep-Link API"]:::deepLinking
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F053 -->|"forwards links over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
