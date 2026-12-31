---
id: F-062
name: User Invite Link Generation
type: deepLinking
platform: both
status: active
last_verified: 2026-12-14
depends_on: [F-061, F-003]
---

## Business Purpose
Generates a OneLink for user-to-user invites (referrals) and returns it to the app to share.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Called by the app when the user wants to invite someone.

---

## Call Chain
```
AppsFlyer.generateInviteLink(Dictionary<string, string> parameters)  → Awaitable<string>   [Assets/AppsFlyer/AppsFlyer.cs]
  → BuildInviteLinkPayload(parameters) — keys spread top-level; Android remaps referrerCustomerId → customerId
  → iOS: Awaitable.BackgroundThreadAsync()
  → AppsFlyerRPCClient.Execute("generateInviteLink", payload)   [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
    → Android: AppsFlyerRPCBridge.executeJson (calling thread)   | iOS: _afExecuteJson (5 s)
  → result as string
  → AppsFlyerRPCException / exception → AFLog(...) → null
  → iOS finally: Awaitable.MainThreadAsync()
```

The chain ends at the native RPC entry points: `AppsFlyerRpcHandler.execute` (`com.appsflyer:af-android-plugin-bridge`, a Maven dependency) on Android and `AppsFlyerRPCBridge.shared.executeJson` (`AppsFlyerRPC` xcframework) on iOS. Neither is in this repository, so the mapping from the wire method to the native `AppsFlyerLib` call is taken from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`, not from source.

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/AppsFlyer.cs` | `generateInviteLink`, `BuildInviteLinkPayload` |
| `Assets/AppsFlyer/AppsFlyerRPCClient.cs` | Builds the JSON-RPC request and dispatches it to native |
| `android-unity-wrapper/unitywrapper/src/main/java/com/appsflyer/unity/AppsFlyerRPCBridge.kt` | Android: forwards the request to `AppsFlyerRpcHandler` (af-android-plugin-bridge) |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | iOS: forwards the request to `AppsFlyerRPCBridge` (AppsFlyerRPC) |
| `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json` | Canonical wire method and parameter names per platform |

---

## Input / Output
| | |
|--|--|
| **Input** | Map with keys such as `channel`, `campaign`, `referrerName`, `referrerImageUrl`, `referrerCustomerId`, `baseDeepLink`, `brandDomain`. |
| **Output** | `Awaitable<string>` with the generated link after the native round trip, or `null` on any error (logged). |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `GenerateInviteLink_SpreadsKeysTopLevel_NotNestedUnderParameters`, `GenerateInviteLinkAsync_RpcException_ReturnsNull`, `GenerateInviteLink_Android_RemapsReferrerCustomerIdToCustomerId`, `GenerateInviteLink_NonAndroid_PassesReferrerCustomerIdThrough`.

---

## Known Limitations
- Android runs the blocking `executeJson` on the calling thread (no `AppsFlyerJniWorker` hop), so a slow link generation blocks the Unity main thread.
- On iOS link generation slower than 5 s returns `null` even if native later succeeds.
- Errors collapse to `null`; the app cannot tell a network error from a configuration error.
- `CLAUDE.md` refers to this API as `generateInviteLinkAsync`; the real name is `generateInviteLink`.

---

## Dependencies
```mermaid
flowchart LR
    F062["F-062 · User Invite Link Generation"]:::deepLinking
    F061["F-061 · App Invite OneLink ID"]:::deepLinking
    F003["F-003 · C# to Native JSON-RPC Transport"]:::sdkCore
    F062 -->|"uses OneLink template from"| F061
    F062 -->|"generates over"| F003
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
