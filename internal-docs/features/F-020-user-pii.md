---
id: F-020
name: User PII Collection and Clearing
type: privacyAndIdentity
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-003]
---

## Business Purpose
Lets apps attach user email, first/last name, phone and Facebook login ID for advanced matching (the native SDK hashes them), and clear them again on logout.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
After login (set) / logout (clear).

---

## Call Chain
```
AppsFlyer.setUserEmail(email)
    [Assets/AppsFlyer/AppsFlyer.cs]
  → FireAsync("setUserEmail", {email})
    → AppsFlyerRPCClient.ExecuteFire → BuildRequest → Fire            [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
      → Android: AndroidJavaClass("com.appsflyer.unity.AppsFlyerRPCBridge")
           .CallStatic("fireJson") → AppsFlyerRpcHandler.execute   [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
      → iOS: _afFireJson → rpcQueue.async →
           AppsFlyerRPCBridge.shared.executeJson                    [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]

AppsFlyer.setUserFirstName / setUserLastName / setUserFbLoginId / setUserPhone / clearUserPii
  → FireAsync("setUserFirstName", {firstName}) | ("setUserLastName", {lastName})
    | ("setUserFbLoginId", {fbLoginId}) | ("setUserPhone", {countryCode, phoneNumber}) | ("clearUserPii")
    → same transport as above
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `setUserEmail`, `setUserFirstName`, `setUserLastName`, `setUserFbLoginId`, `setUserPhone`, `clearUserPii` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Plain-text values; `fbLoginId` is a `long`. |
| **Output** | `Awaitable` that completes once the request has been handed to native (fire-and-forget). It does not wait for the native SDK to apply the value, and a native failure is not reported back. If the Android bridge failed to load the request is dropped with a `Debug.LogError` and the `Awaitable` still completes (see `isRPCBridgeAvailable()`). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `SetUserEmail_SendsSingularMethodWithEmailKey`, `SetUserPhone_SendsCountryCodeAndPhoneNumber`, `ClearUserPii_Android_Fires`, `ClearUserPii_iOS_NowFires`, `SetUserFirstName_iOS_NowFires`, `SetUserLastName_iOS_NowFires`, `SetUserFbLoginId_iOS_NowFires`, `SetUserPhone_iOS_NowFires`.

---

## Known Limitations
- Only one email is supported; the pre-7.0.2 `setUserEmails(cryptType, emails...)` was removed.
- Hashing happens natively; the plain values cross the C#-to-native boundary and appear in debug logs of the request JSON.

---

## Dependencies
```mermaid
flowchart LR
    F020["F-020 · User PII Collection and Clearing"]:::privacyAndIdentity
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F020 -->|"sends PII over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
```
