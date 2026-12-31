---
id: F-069
name: Windows UWP Support
type: buildAndPackaging
platform: windows
status: active
last_verified: 2026-12-14
depends_on: []
---

## Business Purpose
Lets Unity games built for Universal Windows Platform report installs, launches, in-app events and conversion data through the AppsFlyer Windows library, using the same C# API names.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
When building with `UNITY_WSA_10_0`; selected branches of `AppsFlyer.cs` call `AppsFlyerWindows` instead of RPC.

---

## Call Chain
```
AppsFlyer.init → AppsFlyerWindows.InitSDK(devKey, appId, gameObject)          [Assets/AppsFlyer/Windows/AppsFlyerWindows.cs]
AppsFlyer.start → AppsFlyerWindows.Start → AppsFlyerTracker.TrackAppLaunchAsync(Callback)
  → Callback → reflection: gameObject.AppsFlyerOnRequestResponse(tracker, AppsFlyerRequestEventArgs)
AppsFlyer.logEvent → AppsFlyerWindows.LogEvent
AppsFlyer.getAppsFlyerUID → AppsFlyerWindows.GetAppsFlyerId
AppsFlyer.setCustomerUserId → AppsFlyerWindows.SetCustomerUserId
AppsFlyer.registerConversionListener → AppsFlyerWindows.GetConversionData → IAppsFlyerConversionData.onConversionDataSuccess
  (all native calls require ENABLE_WINMD_SUPPORT; AppsFlyerLib.winmd)
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/Windows/AppsFlyerWindows.cs` | UWP implementation (compiled only with `UNITY_WSA_10_0`) |
| `Assets/AppsFlyer/Windows/AppsFlyerLib.winmd` | AppsFlyer Windows library metadata |
| `Assets/AppsFlyer/AppsFlyer.cs` | `#elif UNITY_WSA_10_0` branches |

---

## Input / Output
| | |
|--|--|
| **Input** | Same public API as other platforms for the six methods above. |
| **Output** | Calls into `AppsFlyerLib` for Windows; conversion data via `IAppsFlyerConversionData` on the init GameObject. |

---

## Tests
No tests.

---

## Known Limitations
- Only init, start, logEvent, getAppsFlyerUID, setCustomerUserId and conversion data are implemented; every other API is a silent no-op on UWP.
- Conversion data ignores the `Action` callbacks passed to `registerConversionListener` and needs the init GameObject to implement `IAppsFlyerConversionData`; it is invoked from a background `Task`.
- Logging requires the `AFSDK_WIN_DEBUG` define.

---

## Dependencies
```mermaid
flowchart LR
    F069["F-069 · Windows UWP Support"]:::buildAndPackaging
    classDef buildAndPackaging fill:#7048E8,color:#fff
```

No declared dependencies: Windows UWP is a separate code path (`AppsFlyerWindows`) that bypasses the RPC transport entirely; it is isolated by design.
