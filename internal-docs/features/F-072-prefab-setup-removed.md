---
id: F-072
name: Prefab-Based Setup (removed)
type: sdkCore
platform: both
status: removed
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
The `AppsFlyerObject.prefab` with `AppsFlyerObjectScript` / `AppsFlyerObjectEditor` let developers configure the SDK in the Inspector. Removed in 7.0.x; initialization is code-only via `AppsFlyer.init()`.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Not applicable — the prefab no longer ships.

---

## Call Chain
```
(removed) — replacement: AppsFlyer.init(devKey, appID, this) from app code (F-001)
```

---

## Files
| File | Role |
|------|------|
| `CHANGELOG.md` | v7.0.2 breaking-change entry |
| `docs/BasicIntegration.md` | Manual integration guide |

---

## Input / Output
| | |
|--|--|
| **Input** | None. |
| **Output** | None. |

---

## Tests
None.

---

## Known Limitations
- `docs/RPC-Implementation-Plan.md` still describes events arriving on `AppsFlyerObjectScript`; that document is historical.

---

## Dependencies
```mermaid
flowchart LR
    F072["F-072 · Prefab-Based Setup (removed)"]:::sdkCore
    classDef sdkCore fill:#4C6EF5,color:#fff
```

No declared dependencies: tombstone for a removed setup flow.
