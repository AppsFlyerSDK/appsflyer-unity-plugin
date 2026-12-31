---
id: F-052
name: iOS Automatic Deep-Link Capture
type: deepLinking
platform: ios
status: active
last_verified: 2026-12-14
depends_on: [F-002]
---

## Business Purpose
Forwards custom-URL-scheme opens and Universal Links from Unity's app/scene delegates to the AppsFlyer SDK without any app code, including cold starts and scene-based apps, and holds them until the SDK is started. Without it iOS deep links never reach UDL.

> TODO: enrich from product specs — provide a Notion database URL and re-run Phase 4 to fill this automatically.

---

## Trigger
Automatically at runtime: `+load` installs swizzles and observers when the classes load. A link that arrives before `start()` is queued in `AppsFlyerAttribution` and replayed when the `start` RPC posts `AF_BRIDGE_SET`.

---

## Call Chain
```
URL scheme (app delegate or scene): Unity posts kUnityOnOpenURL
  → AppsFlyerDeepLinkObserver.onOpenURL   [Assets/AppsFlyer/Plugins/iOS/AppsFlyerAppController.mm]
    → AppsFlyerAttribution.handleOpenUrl:sourceApplication:annotation:   [Assets/AppsFlyer/Plugins/iOS/AppsFlyerAttribution.m]
Universal Link, app-delegate lifecycle:
  → __swizzled_continueUserActivity (UnityAppController)   [Assets/AppsFlyer/Plugins/iOS/AppsFlyer+AppController.m]
    → AppsFlyerAttribution.continueUserActivity:restorationHandler:
Cold-start URL, app-delegate lifecycle (Unity posts no notification):
  → __swizzled_didFinishLaunchingWithOptions → launch-option keys translated to open-URL options
    → AppsFlyerAttribution.handleOpenUrl:options:
Universal Link, scene lifecycle (UnityScene):
  → __swizzled_scene_continueUserActivity / __swizzled_scene_willConnectToSession (cold)   [Assets/AppsFlyer/Plugins/iOS/AppsFlyer+UnityScene.m]
    → __af_suppressNextApplyURLDispatch = YES → AppsFlyerAttribution.continueUserActivity:
    → __swizzled_applyURL: skips the duplicate kUnityOnOpenURL post, still calls UnitySetAbsoluteURL

AppsFlyerAttribution (gate):
  isBridgeReady ? → [AppsFlyerLib shared] handleOpenUrl / handleOpenURL / continueUserActivity
                : store url/options/userActivity
  start RPC → notifyBridgeReadyIfStart → _afMarkBridgeReady → AF_BRIDGE_SET → receiveBridgeReadyNotification → replay
```

---

## Files
| File | Role |
|------|------|
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerAppController.mm` | `AppsFlyerDeepLinkObserver` (kUnityOnOpenURL, remote notifications); needs `AppDelegateListener.h` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyer+AppController.m` | Swizzles `UnityAppController` `continueUserActivity` and `didFinishLaunchingWithOptions`; needs `UnityAppController.h` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyer+UnityScene.m` | Swizzles `UnityScene` scene-delegate methods and `applyURL:`; needs `UnityScene.h` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerAttribution.m` | Singleton gate; `_afMarkBridgeReady` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerAttribution.h` | Gate interface, `AF_BRIDGE_SET` |
| `Assets/AppsFlyer/Plugins/iOS/AppsFlyerRPCWrapper.swift` | `notifyBridgeReadyIfStart` opens the gate on the `start` request |
| `docs/adr/0001-ios-deep-link-delivery-architecture.md` | Design decision and known gaps |

---

## Input / Output
| | |
|--|--|
| **Input** | URLs / `NSUserActivity` from iOS. |
| **Output** | Calls into `AppsFlyerLib`; the result reaches C# through UDL (F-051). |

---

## Tests
No unit tests (native only). E2E phase_7 verifies scene-delegate Universal Link forwarding and duplicate suppression; phases 2/3 cover URL-scheme links.

---

## Known Limitations
- Only one queued link is kept: a second link before `start()` overwrites the first.
- Unity's Swift Xcode project type has no `UnityAppController` / `UnityScene` headers, so the swizzles compile out and Universal Links / cold-start URLs are not delivered (documented gap in ADR 0001).
- The gate opens on a substring match for `"method":"start"` in the RPC JSON (see F-002).
- Swizzling can conflict with other plugins that swizzle the same `UnityAppController` / `UnityScene` selectors.

---

## Dependencies
```mermaid
flowchart LR
    F052["F-052 · iOS Automatic Deep-Link Capture"]:::deepLinking
    F002["F-002 · SDK Start (Launch and Sessions)"]:::sdkCore
    F052 -->|"gate opened by start in"| F002
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
```
