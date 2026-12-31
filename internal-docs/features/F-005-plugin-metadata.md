---
id: F-005
name: Plugin Metadata Reporting (setPluginInfo)
type: sdkCore
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-001]
---

## Business Purpose
Tells the native SDK that requests come from the Unity plugin and which plugin version, so AppsFlyer can segment traffic, debug plugin-specific issues and enforce plugin-level support policies. Without it requests look like a plain native integration.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Automatically at the end of every `AppsFlyer.init()` call; not public API.

---

## Call Chain
```
AppsFlyer.init(...)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("setPluginInfo", {plugin: "unity", pluginVersion: kAppsFlyerPluginVersion})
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
| `Assets/AppsFlyer/AppsFlyer.cs` | `init()` sends `setPluginInfo`; `kAppsFlyerPluginVersion` constant |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |
| `scripts/bump-version.sh` | Keeps `kAppsFlyerPluginVersion` in step with `package.json` |

---

## Input / Output
| | |
|--|--|
| **Input** | None from the app. |
| **Output** | Fire-and-forget request; nothing returned. |

---

## Tests
No test asserts the `setPluginInfo` request directly; `Init_*` tests use mocks that accept any extra fire.

---

## Known Limitations
- On `development` `kAppsFlyerPluginVersion` is `7.0.42` while `CHANGELOG.md` already has a `v7.0.43` entry; the constant is only bumped by the release pipeline (`scripts/bump-version.sh`), so builds from `development` report the previous version.
- Windows UWP also fires `setPluginInfo` after `InitSDK`, but the RPC client is a stub there, so nothing is sent.

---

## Dependencies
```mermaid
flowchart LR
    F005["F-005 · Plugin Metadata Reporting (setPluginInfo)"]:::sdkCore
    F001["F-001 · SDK Initialization"]:::sdkCore
    F005 -->|"sent at the end of"| F001
    classDef sdkCore fill:#4C6EF5,color:#fff
```
