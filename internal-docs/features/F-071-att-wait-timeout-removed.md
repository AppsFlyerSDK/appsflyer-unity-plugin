---
id: F-071
name: ATT Wait Timeout (removed)
type: privacyAndIdentity
platform: ios
status: removed
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
`waitForATTUserAuthorizationWithTimeoutInterval` delayed the first launch until the user answered the App Tracking Transparency prompt. It was removed in 7.0.2 with the RPC migration; apps must request ATT themselves and call `start()` after it resolves.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Not applicable — the API no longer exists.

---

## Call Chain
```
(removed) — replacement: request ATT in app code, then AppsFlyer.start() (see RequestATTThenStart() in test-app/Assets/Scripts/QATestScript.cs)
```

---

## Files
| File | Role |
|------|------|
| `CHANGELOG.md` | v7.0.2 breaking-change entry |
| `test-app/Assets/Scripts/QATestScript.cs` | `RequestATTThenStart()` reference implementation |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | None. |

---

## Tests
`Assets/AppsFlyer/Tests/Tests_Suite.cs`: `WaitForATT_NoLongerFiresAnyRPCCall` guards against reintroduction.

---

## Known Limitations
- Apps upgrading from 6.x that relied on it now send the launch before the ATT answer unless they delay `start()`.

---

## Dependencies
```mermaid
flowchart LR
    F071["F-071 · ATT Wait Timeout (removed)"]:::privacyAndIdentity
    classDef privacyAndIdentity fill:#12B886,color:#fff
```

No declared dependencies: tombstone for a removed API.
