# CLAUDE.md — AppsFlyer Unity Plugin

## Claude Agents

This repository includes custom agents under `.claude/agents/`.

Current agents:
- `unity-plugin-developer` — for Unity plugin development, C#/native bridge work, SDK version bumps, and release-related plugin changes
- `unity-e2e-tester` — for end-to-end validation on Android emulators and iOS simulators, including AppsFlyer event verification from logs

## Claude Skills

This repository includes reusable skills under `.claude/skills/`.

Plugin development skills:
- `sdk-version-bump` — bump wrapped Android/iOS SDK versions, plugin version metadata, and the Billing pin
- `plugin-api-change` — add or modify Unity plugin APIs safely across C#, Android Java, and iOS Objective-C++
- `platform-channel-debug` — debug C# ↔ native bridge issues (P/Invoke, AndroidJavaClass)
- `plugin-release` — review plugin release readiness including `.unitypackage` artifacts

Quality / E2E skills:
- `appsflyer-event-validation` — verify expected AppsFlyer events and callbacks from logs and evidence
- `launch-log-analysis` — analyze app launch logs per session and compare expected vs actual AppsFlyer events
- `e2e-smoke-test` — run or review a basic emulator/simulator smoke test for plugin readiness

## Working Style

When a task matches one of the skills above, prefer using the relevant skill workflow.
When a task needs specialized reasoning, prefer the matching custom agent.
For plugin work, inspect C#, Android, and iOS layers together before changing code.
For E2E validation, rely on logs, callback payloads, and explicit evidence rather than assumptions.

---

## Architecture

C# API (`AppsFlyerSDK` namespace) → P/Invoke / AndroidJavaClass → Native Android (Java) / iOS (Objective-C++)

### Key files
- `Assets/AppsFlyer/AppsFlyer.cs` — main public C# API (source of truth)
- `Assets/AppsFlyer/AppsFlyerAndroid.cs` — Android platform delegation (`AndroidJavaClass`/`AndroidJavaObject`)
- `Assets/AppsFlyer/AppsFlyeriOS.cs` — iOS platform delegation (`[DllImport("__Internal")]`)
- `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` — in-app purchase validation
- `Assets/AppsFlyer/Plugins/iOS/AppsFlyeriOSWrapper.mm` — Objective-C++ bridge
- `Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar` — the Android bridge, pre-built. Git-ignored (only its `.meta` is committed); `scripts/build-android-bridge.sh` builds it. No `unity-wrapper` Maven artifact since 7.1.0
- `android-unity-wrapper/unitywrapper/` — bridge source (`AppsFlyerRPCBridge.kt`, `PurchaseRevenueBridge.kt`, `AppsFlyerAndroidWrapper.java`) and unit tests; builds the AAR (nothing is published)
- `Assets/AppsFlyer/Editor/` — Unity editor extensions
- `Assets/AppsFlyer/Tests/` — Unity playmode test suite
- `deploy/` — pre-built `.unitypackage` release artifacts (do not edit manually)

### Platform guards
- Use `#if UNITY_IOS` / `#if UNITY_ANDROID` in shared C# files for platform-specific code
- Namespace: `AppsFlyerSDK` — do not change
- Assembly definitions (`.asmdef`) enforce modularity — do not break boundaries

### Key version files
When bumping SDK or plugin versions, these files must stay in sync:
- Version constant in `Assets/AppsFlyer/AppsFlyer.cs`
- `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml` — Android/iOS dependency versions
- `android-unity-wrapper/gradle.properties` — versions the bridge AAR compiles against (keep equal to the XML; `scripts/bump-version.sh` updates both)
- iOS podspec or dependency declarations
- `CHANGELOG.md`
- `deploy/` `.unitypackage` files — must be regenerated on release

### SDK targets
- Android: `af-android-plugin-bridge` + `purchase-connector` + bridge AAR `AppsFlyerUnityBridge.aar` (see `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml`)
- iOS: AppsFlyerFramework (version in `Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml`)
- Unity: 2023.1+ (raised from 2019.4 for `Awaitable`/`Awaitable<T>` support, used by `generateInviteLinkAsync`), Android minSdk 23 from 7.1.0 (purchase-connector 2.4.0 sets it; af-android-sdk 7.1.0 needs 21), Java/Kotlin 17

### Billing library
The plugin does not declare Google Play Billing; the app supplies Billing 9.x (Unity IAP 5.4+) from 7.1.0; 6.18.0-7.0.x used Billing 8.x. The test app pins it in `test-app/Assets/Editor/TestAppDependencies.xml`.

### CI
RC and production release gates run through `.github/workflows/rc-release.yml`, `rc-smoke.yml`, and `release_production_workflow.yml`. Pre-publish gates include Unity playmode unit tests (`.github/workflows/unity-playmode-tests.yml`, iOS/Android/Shared) in parallel with E2E, plus the tooling scenario runner (`.af-e2e/test-plan.json`). Post-publish smoke uses `.af-smoke/rc-test-plan.json`.

## AI delivery workflow

The feature delivery workflow (Alice PM → Bob/Erin → Dave) is described in `.claude/WORKFLOW.md`.

### Starting a feature

To start the full feature delivery workflow, use the slash command:

```
/af-ship <short description>
```

Variants: `/af-ship-from-prd <notion-url-or-path>` and `/af-ship-from-tech-design <notion-url-or-path>`. `/af-quiz-me` builds a quiz from a tech design and the feature catalog.

This invokes Alice, who writes a PRD, coordinates Bob and Erin if needed, and
manages Dave through tech design, implementation, and feature documentation.
Nothing else triggers the full workflow — all other requests go directly to the
relevant skill.

### Direct invocation

For everything outside of feature delivery, invoke skills directly:

| Task | Invoke |
|------|--------|
| Code question, architecture, implementation | `dave-unity-engineer` |
| Maintenance task (see list below) | `dave-unity-engineer` |
| Platform API research, version behavior | `bob-unity-researcher` |
| Payload analysis, field mapping, schema review | `erin-unity-analyst` |

The existing task skills listed under "Claude Skills" above (`plugin-api-change`, `sdk-version-bump`, `plugin-release`, …) still apply; Dave uses them.

### Feature catalog

`internal-docs/features/` holds one `F-NNN-<slug>.md` per public capability (C# API, Android bridge, iOS plugin, Purchase Connector, build/packaging), with verified call chains. Start from `internal-docs/features/INDEX.md` and `internal-docs/features/DIAGRAM.md`; new docs follow `internal-docs/features/TEMPLATE.md`. Regenerate or extend with `.claude/prompts/generate-feature-catalog.md`. The issue-case bank (`internal-docs/issue-cases/`) has not been generated yet — `.claude/prompts/generate-issue-cases.md` builds it.

## Maintenance bypass

The following do not require a PRD or Alice review — invoke Dave directly:

- Version bumps via `scripts/bump-version.sh` (`AppsFlyer.cs` `kAppsFlyerPluginVersion`, `package.json`, `AppsFlyerDependencies.xml`, `android-unity-wrapper/gradle.properties`, README, deploy scripts, test-app dependency files)
- `CHANGELOG.md` updates
- Native SDK / `af-android-plugin-bridge` / `AppsFlyerRPC` / Purchase Connector / Play Billing dependency bumps with no public C# API change (use the `sdk-version-bump` skill)
- Rebuilding the Android bridge AAR with `scripts/build-android-bridge.sh` (never commit the AAR)
- CI workflow and release-script fixes under `.github/workflows/`, `scripts/` and `deploy/`
- `test-app/` and E2E plan (`.af-e2e/`) changes
- Doc-only edits in `docs/`, `README.md` or `internal-docs/`
- Lint/formatting fixes, renames, dead-code removal, comment cleanup with no public API change

## Output contract

Every `/af-ship` deliverable must include:

- Alice PRD (`internal-docs/prds/`)
- Bob findings (if invoked, `internal-docs/researches/`)
- Erin payload impact (if invoked, `internal-docs/payloads/`)
- Dave tech design (`internal-docs/tech-designs/`)
- Dave implementation + unit tests
- Dave feature doc (`internal-docs/features/`)
- Alice sign-off at each phase
