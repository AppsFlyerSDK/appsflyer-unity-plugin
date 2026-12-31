---
id: F-NNN
name: Feature Name
type: [category]
platform: [platform]
status: active / planned / deprecated / removed
last_verified: YYYY-MM-DD
depends_on: []
---

Metadata rules:

- `type` is one of: `sdkCore`, `privacyAndIdentity`, `measurement`, `purchaseValidation`, `deepLinking`, `buildAndPackaging`.
- `active` means the current C# / bridge / native implementation supports the feature. Use `removed` for a tombstone that documents a deleted API and its replacement. Use `planned` or `deprecated` only when implementation or release evidence supports that state.
- `platform` is exactly `android`, `ios`, `both` or `windows`. Use `both` when the C# API reaches the Android and iOS native layers; note macOS-standalone and Editor stubs in Known Limitations.
- `depends_on` lists only feature IDs required by the implemented capability or its complete documented workflow. Do not add thematic similarity, optional configuration, helper reuse or an inverse "is used by" relationship. In dependency diagrams, `A --> B` means A depends on B.
- Update `last_verified` only after checking the current C# API (`Assets/AppsFlyer`), the Android bridge (`android-unity-wrapper/unitywrapper`), the iOS native sources (`Assets/AppsFlyer/Plugins/iOS`), the RPC schema, the tests and the dependency configuration. A prose-only edit is not implementation verification.

## Business Purpose
Why this feature exists. What the user or product loses if it is removed.

---

## Trigger
When this feature runs. State verified ordering such as before `init()`, after `init()`, before `start()`, once per foreground or once per process. If ordering differs by platform, list each platform separately.

---

## Call Chain
```
AppsFlyer.method()                         [Assets/AppsFlyer/AppsFlyer.cs]
  → AppsFlyerRPCClient.ExecuteFire / Execute  [Assets/AppsFlyer/AppsFlyerRPCClient.cs]
    → Android: AppsFlyerRPCBridge.fireJson / executeJson  [android-unity-wrapper/.../AppsFlyerRPCBridge.kt]
    → iOS: _afFireJson / _afExecuteJson        [Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift]
```

---

## Files
| File | Role |
|------|------|

---

## Input / Output
| | |
|--|--|
| **Input** | What comes in |
| **Output** | What goes out |

For an `Awaitable`, say whether completion means the request was handed to native (`FireAsync`, fire-and-forget), the native response arrived (`QueryAsync` / `Execute`), or an event was delivered through `onRPCEvent`. Name any timeout (the iOS `_afExecuteJson` 5 s semaphore) and whether native work can continue afterward. Keep `AppsFlyerRPCException`, logged-and-null results, event failure payloads and Editor / platform no-op defaults distinct.

---

## Tests
`path/to/test_file` — what the tests cover.

State missing native, lifecycle, packaging or end-to-end coverage explicitly. A C# contract test against a mocked `IAppsFlyerRPCClient` does not prove native SDK behavior.

---

## Known Limitations
- Limitation — why it exists, what the risk is

---

## Dependencies
```mermaid
flowchart LR
    FXXX["F-XXX · This Feature"]:::typeA -->|"relationship"| FYYY["F-YYY · Other Feature"]:::typeB
    [classDef blocks — one per category used]
```

If `depends_on` is empty, use a standalone node and one line of prose saying why.
