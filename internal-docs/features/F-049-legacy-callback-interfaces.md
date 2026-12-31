---
id: F-049
name: Legacy Callback Interfaces
type: purchaseValidation
platform: both
status: deprecated
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
`IAppsFlyerValidateReceipt`, `IAppsFlyerValidateAndLog` and `IAppsFlyerUserInvite` were the callback contracts of the pre-7.0.2 bridge (`validateAndSendInAppPurchase`, invite link generation via `UnitySendMessage`). They are still public so existing apps compile, but nothing in the plugin calls them.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Never invoked by the current plugin.

---

## Call Chain
```
(no caller)
IAppsFlyerValidateReceipt.didFinishValidateReceipt / didFinishValidateReceiptWithError   [Assets/AppsFlyer/IAppsFlyerValidateReceipt.cs]
IAppsFlyerValidateAndLog.onValidateAndLogComplete / onValidateAndLogFailure               [Assets/AppsFlyer/IAppsFlyerValidateAndLog.cs]
IAppsFlyerUserInvite.onInviteLinkGenerated / onInviteLinkGeneratedFailure / onOpenStoreLinkGenerated   [Assets/AppsFlyer/IAppsFlyerUserInvite.cs]
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/IAppsFlyerValidateReceipt.cs` | Legacy receipt validation callbacks |
| `Assets/AppsFlyer/IAppsFlyerValidateAndLog.cs` | Legacy validate-and-log callbacks |
| `Assets/AppsFlyer/IAppsFlyerUserInvite.cs` | Legacy invite-link callbacks |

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
- Apps that still implement these interfaces get no callbacks; replacements are `validateAndLogInAppPurchase` (F-043) and `generateInviteLink` (F-062), which return results directly.
- Not marked `[Obsolete]`, so the compiler does not warn. `docs/API.md` still documents the old methods.

---

## Dependencies
```mermaid
flowchart LR
    F049["F-049 · Legacy Callback Interfaces"]:::purchaseValidation
    classDef purchaseValidation fill:#F59F00,color:#fff
```

No declared dependencies: the legacy interfaces are type declarations kept for source compatibility; nothing in the current runtime calls them.
