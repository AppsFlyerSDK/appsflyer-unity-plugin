# Tech Design: Remove the unity-wrapper Maven artifact

Status: Draft. Ticket: [DELIVERY-137011](https://appsflyer.atlassian.net/browse/DELIVERY-137011). Target release: 7.1.0.
Companion: [diagrams.md](diagrams.md) has the before/after UML (dependencies, classes, build, runtime, release pipeline).

## Project Overview

The Unity plugin calls Android through a small Java bridge. Today that bridge is a separate Maven artifact, `com.appsflyer:unity-wrapper`. CI publishes it to Maven Central through Sonatype on every RC. The customer's Gradle build then downloads it through EDM4U.

The bridge exists as a separate artifact for one reason: it imports `com.unity3d.player.UnityPlayer`. That class exists only inside a Unity-generated Gradle project. So the bridge cannot live in `af-android-plugin-bridge`.

This design moves the bridge source into the Unity package. Unity compiles it inside the customer's Gradle project, where `UnityPlayer` is already on the classpath. The `unity-wrapper` artifact, its Sonatype publish, and its signing secrets go away.

### Scope

| In scope | Out of scope |
|---|---|
| Port `AppsFlyerRPCBridge`, `PurchaseRevenueBridge`, `AppsFlyerAndroidWrapper` to Java source under `Assets/AppsFlyer/Plugins/Android/` | iOS bridge (`Plugins/iOS`). It is already source in the package. |
| Remove `com.appsflyer:unity-wrapper` from `AppsFlyerDependencies.xml` | `af-android-plugin-bridge` and `af-android-sdk`. They stay on Maven Central. |
| Make Purchase Connector source optional so it never breaks a build | Fixing the Purchase Connector AGP namespace collision upstream |
| Editor build check for a stale `unity-wrapper` reference | Changing any C# public API or any RPC method |
| CI-only Gradle harness that compiles the source and runs JVM unit tests | Deleting already-published `unity-wrapper` versions from Maven Central |
| Remove wrapper publish, validate, and version-sync steps from CI and scripts | Other plugins (Flutter, React Native, Cordova, Capacitor) |
| Update docs, agent skills, and `CLAUDE.md` that reference the wrapper | |

### Goals

1. Zero AppsFlyer-owned Unity-specific artifacts on Maven Central for new releases.
2. Zero Sonatype or Maven signing secrets used by this repo's workflows.
3. No behavior change at runtime. Every C# → Java call and every Java → C# callback keeps its name and payload.
4. A customer upgrade from 7.0.x builds without manual steps when EDM4U regenerates `mainTemplate.gradle`, and fails with a clear message when it does not.

### Constraints

| Constraint | Source |
|---|---|
| Minimum Unity 2023.1. Test app runs Unity 6000.3.5f1. | `Assets/AppsFlyer/package.json`, `test-app/ProjectSettings/ProjectVersion.txt` |
| Namespace `AppsFlyerSDK` and `.asmdef` boundaries do not change | `CLAUDE.md` |
| Java class names `com.appsflyer.unity.*` do not change. C# loads them by string name. | `AppsFlyerRPCClient.cs:172`, `AppsFlyerPurchaseConnector.cs:38,130,266` |
| Billing library v7 and v8 variants stay buildable | `CLAUDE.md` |
| `purchase-connector` is currently disabled in `AppsFlyerDependencies.xml` (AGP namespace collision) | `AppsFlyerDependencies.xml` |
| Both `.unitypackage` builds export all of `Assets/AppsFlyer` | `deploy/build_unity_package.sh:115`, `deploy/strict_mode_build_package.sh:141` |

## Architecture Decision

> **Decision:** Ship the Unity-facing Java bridge as source inside the Unity package. Unity compiles it in the customer's Gradle project. No AppsFlyer Unity-specific binary artifact is published anywhere.

Alternatives that this decision beat (detail in [Appendix: Alternative Considered](#appendix-alternative-considered)):

| Alternative | Why rejected |
|---|---|
| Keep Maven Central (status quo) | It keeps the Sonatype publish, secrets, wait-for-sync polling, and version sync that the ticket removes. |
| GitHub Packages (Maven) | GitHub's Maven registry needs an access token to download, even for public packages. Every customer would need a GitHub personal access token in Gradle. |
| Static Maven repo on GitHub Pages | It removes Sonatype, but it still publishes an artifact. Versions are mutable. Customers behind Artifactory or Nexus must allow a new URL. |
| Prebuilt `.aar` inside the package | It removes the registry, but it adds a binary to git and a build step per release. It also keeps the Purchase Connector compile coupling inside a binary. Kept as the fallback if source compilation fails in the proof of concept. |
| Pure C# with `AndroidJavaProxy` on `AppsFlyerRpcHandler` | C# would implement Kotlin `Function0`/`Function1` types, own the activity lookup, and dispatch events to the main thread itself. More moving parts than the 150 lines it removes. |
| Kotlin source instead of Java | Unity compiling `.kt` needs the Kotlin Gradle plugin in the customer's generated project. Java needs nothing. |

## System Architecture

Components:

| Component | Owner | Location (after) | Distribution (after) |
|---|---|---|---|
| C# RPC client (`AppsFlyerRPCClient`, `AppsFlyer`) | Unity plugin | `Assets/AppsFlyer/*.cs` | Unity package |
| C# Purchase Connector (`AppsFlyerPurchaseConnector`) | Unity plugin | `Assets/AppsFlyer/AppsFlyerPurchaseConnector.cs` | Unity package |
| Core Java bridge (`AppsFlyerRPCBridge`) | Unity plugin | `Assets/AppsFlyer/Plugins/Android/` | Unity package, as source |
| Purchase Connector Java bridge (`AppsFlyerAndroidWrapper`, `PurchaseRevenueBridge`) | Unity plugin | `Assets/AppsFlyer/Plugins/Android/PurchaseConnector/` | Unity package, as source, disabled by default |
| Dependency manifest (`AppsFlyerDependencies.xml`) | Unity plugin | `Assets/AppsFlyer/Editor/` | Unity package |
| Stale-wrapper build check | Unity plugin | `Assets/AppsFlyer/Editor/` | Unity package |
| Purchase Connector toggle | Unity plugin | `Assets/AppsFlyer/Editor/` | Unity package |
| CI source harness | Unity plugin CI | `android-unity-wrapper/` (repurposed) | Not distributed |
| `af-android-plugin-bridge` | Android SDK team | external | Maven Central (unchanged) |
| `af-android-sdk` | Android SDK team | external | Maven Central (unchanged) |
| EDM4U (Android Resolver) | Google, third party | customer project | unchanged |
| Unity Gradle project (`unityLibrary`, `UnityPlayer`) | Unity | generated at build time | unchanged |

```mermaid
flowchart LR
    subgraph PKG["Unity package (Assets/AppsFlyer)"]
        CS["C# RPC client"]
        CSPC["C# Purchase Connector"]
        DEPS["AppsFlyerDependencies.xml"]
        CHECK["Stale-wrapper build check"]
        TOGGLE["Purchase Connector toggle"]
        subgraph SRC["Plugins/Android (Java source)"]
            CORE["Core Java bridge<br/>AppsFlyerRPCBridge"]
            PCSRC["Purchase Connector Java bridge<br/>(disabled by default)"]
        end
    end

    subgraph CUST["Customer build (Unity-generated Gradle)"]
        EDM["EDM4U Android Resolver"]
        UL["unityLibrary + UnityPlayer"]
    end

    subgraph MC["Maven Central"]
        BRIDGE["af-android-plugin-bridge"]
        SDK["af-android-sdk"]
        OLD["unity-wrapper<br/>(REMOVED: no new versions)"]
    end

    HARNESS["CI source harness<br/>(android-unity-wrapper/)"]

    CS -- "AndroidJavaClass by name" --> CORE
    CSPC -- "AndroidJavaClass / AndroidJavaProxy" --> PCSRC
    DEPS --> EDM
    EDM -- "implementation" --> BRIDGE
    BRIDGE -- "compile scope" --> SDK
    CORE -- "compiled into" --> UL
    PCSRC -. "compiled only when enabled" .-> UL
    TOGGLE -. "enables / disables" .-> PCSRC
    CHECK -. "fails build if referenced" .-> OLD
    CORE --> BRIDGE
    HARNESS -. "compiles + unit-tests same source" .-> SRC
```

Before/after views of the same system: [diagrams.md](diagrams.md).

## Data Model

Not applicable: no persisted data, schema, or wire format changes. The JSON-RPC request, response, and event payloads stay byte-for-byte the same. The serialization rules are listed under [Algorithms and Business Logic](#algorithms-and-business-logic) because they move from Kotlin to Java.

## User Interface

No end-user UI. The developer-facing surface changes as follows.

| Surface | Before | After |
|---|---|---|
| Files a customer imports | `Assets/AppsFlyer/**` | `Assets/AppsFlyer/**`, including new `Plugins/Android/**/*.java` |
| `mainTemplate.gradle` after EDM4U resolve | contains `com.appsflyer:unity-wrapper:<v>` | does not contain `unity-wrapper` |
| Manual install without EDM4U (`docs/Installation.md` line 71 section) | add bridge AAR and wrapper AAR | add bridge AAR only |
| Purchase Connector on Android | runtime `ClassNotFoundException`, caught and logged by `TryGetConnector` | off by default. Enabled through an editor setting that also adds the `purchase-connector` dependency. |
| Stale `unity-wrapper` in a custom Gradle template | duplicate-class build error from Gradle (D8) | build fails early with a message that names the line to remove |

> **Decision:** The Purchase Connector toggle is a checkable menu item: `Assets > AppsFlyer > Enable Purchase Connector (Android)`. One action enables or disables the Java source and its dependency file. This beat a settings-asset checkbox (a new asset type to maintain) and a scripting define symbol (easy to set per build target by mistake, and not obvious to customers).

The toggle state is the import state of the files under `Plugins/Android/PurchaseConnector/`. It is stored in their `.meta` files, so it is versioned in the customer's project with no extra settings file.

## APIs and Web Services

No web service changes. The C# ↔ Java contract is the API. It must not change. An implementing agent must treat this table as frozen.

| Direction | Java class (fully qualified) | Member | Signature (Java) | C# caller / receiver |
|---|---|---|---|---|
| C# → Java | `com.appsflyer.unity.AppsFlyerRPCBridge` | `init` | `public static void init(String callbackObjectName)` | `AppsFlyerRPCClient.InitBridge` |
| C# → Java | `com.appsflyer.unity.AppsFlyerRPCBridge` | `fireJson` | `public static void fireJson(String jsonRequest)` | `AppsFlyerRPCClient` line 72 |
| C# → Java | `com.appsflyer.unity.AppsFlyerRPCBridge` | `executeJson` | `public static String executeJson(String jsonRequest)` | `AppsFlyerRPCClient` line 91 |
| Java → C# | via `UnityPlayer.UnitySendMessage` | method `onRPCEvent` | `(objectName, "onRPCEvent", eventJson)` | GameObject named in `init` |
| C# → Java | `com.appsflyer.unity.PurchaseRevenueBridge` | `setUnityBridge` | `public static void setUnityBridge(UnityPurchaseRevenueBridge)` | `AppsFlyerPurchaseConnector.RegisterDataSource` |
| Java → C# | `com.appsflyer.unity.PurchaseRevenueBridge$UnityPurchaseRevenueBridge` | `getAdditionalParameters` | `String getAdditionalParameters(String productsJson, String transactionsJson)` | `UnityPurchaseRevenueBridgeProxy` (`AndroidJavaProxy`) |
| C# → Java | `com.appsflyer.unity.AppsFlyerAndroidWrapper` | all current `public static` methods | unchanged names, parameter types, and return types | `AppsFlyerPurchaseConnector.TryCallStatic` |
| Java → C# | via `UnityPlayer.UnitySendMessage` | `didReceivePurchaseRevenueValidationInfo`, `didReceivePurchaseRevenueError` | unchanged | Purchase Connector GameObject |

Rules for the port:

- `UnityPurchaseRevenueBridge` stays a nested interface of `PurchaseRevenueBridge`. The JVM binary name must stay `PurchaseRevenueBridge$UnityPurchaseRevenueBridge`.
- Kotlin `object` + `@JvmStatic` becomes a `final` Java class with a private constructor and `static` members.
- Kotlin `internal` helpers (`serializeError`, `extractRequestId`, `extractMethod`, `serializeResponse`) become package-private `static` methods. The unit tests call them.

Upstream APIs used (read from `af-android-plugin-bridge-7.0.13` with `javap`):

| API | Java-visible signature |
|---|---|
| `AppsFlyerRpcHandler` constructor | `(Function0<? extends Context>, Function1<? super String, Unit>, AppsFlyerLib, JsonRpcRequestParser)` |
| `AppsFlyerRpcHandler.execute` | `RpcResponse execute(String)` |

## Algorithms and Business Logic

The port keeps behavior. These rules come from the current Kotlin and must hold after the port.

### `AppsFlyerRPCBridge.init(callbackObjectName)`

```
set callbackObjectName (volatile) := argument
if handler already exists: return            # idempotent; C# calls init twice (bootstrap "", then real name)
handler := new AppsFlyerRpcHandler(
    contextProvider = () -> UnityPlayer.currentActivity
                           or throw IllegalStateException("No active Activity available for RPC context"),
                           # must return the Activity, not applicationContext
                           # (collectDataFromLauncherActivity casts to Activity)
                           # re-read on every call, never cached here
    eventSink       = (eventJson) -> if callbackObjectName not empty:
                                         UnityPlayer.UnitySendMessage(callbackObjectName, "onRPCEvent", eventJson)
                                     return kotlin.Unit.INSTANCE,
    AppsFlyerLib.getInstance(),
    new JsonRpcRequestParser())
```

### `fireJson(json)`

```
if handler is null: log warn with method name only; return
try handler.execute(json) catch Exception: log warn
```

### `executeJson(json) -> String`

```
id := extractRequestId(json)
if handler is null: return serializeError(id, 503, "RPC bridge not initialized — call init() first")
try return serializeResponse(handler.execute(json), id)
catch Exception e: return serializeError(id, 500, e.message or "native RPC handler threw")
```

### Serialization (wire format, unchanged)

| Case | Output JSON |
|---|---|
| `RpcResponse.VoidSuccess` | `{"id": <id>, "result": {"data": null}}` |
| `RpcResponse.Success` | `{"id": <id>, "result": {"data": <result or null>}}` |
| `RpcResponse.Error` | `{"id": <id>, "error": {"code": <code>, "message": <message>}}` |
| Unknown subtype | `serializeError(id, 500, "Unhandled RPC response type: <class>")` |
| `JSONException` | `serializeError(id, 500, "Response serialization failed")` |

`"id"` is present only when the request had one. `AppsFlyerRPCClient.ParseResponse` rejects a response whose `id` does not match.

Logging rule: never log the full request. It can carry PII and revenue data. Log the method name only.

### Purchase Connector source gating

```
menu Assets > AppsFlyer > Enable Purchase Connector (Android)   # checkable; default unchecked
validate (checkmark): enabled := all .java under Plugins/Android/PurchaseConnector are Android-compatible
on click:
    enabled := not enabled
    for each .java under Plugins/Android/PurchaseConnector:
        PluginImporter.SetCompatibleWithPlatform(Android, enabled); SaveAndReimport
    PurchaseConnector/Editor/AppsFlyerPurchaseConnectorDependencies.xml:
        if enabled:  present as an EDM4U dependencies file (name ends in Dependencies.xml, under an Editor folder)
        else:        hidden from EDM4U (see Open Question 4 for the exact mechanism)
    trigger EDM4U Android Resolver resolve
```

> **Decision:** Gate the Purchase Connector Java source with Unity plugin import settings, default off. This beat (a) always compiling it with the `purchase-connector` dependency, which fails today on the AGP namespace collision, and (b) rewriting it with reflection, which removes compile-time checks for about 380 lines.

> **Decision:** The `purchase-connector` dependency lives in its own file, `Assets/AppsFlyer/Plugins/Android/PurchaseConnector/Editor/AppsFlyerPurchaseConnectorDependencies.xml`. It moves with the Java source. Code never edits the main `AppsFlyerDependencies.xml`. This beat editing the main XML from the toggle, which conflicts with `bump-version.sh` and both package build scripts that `sed` that file.

### Stale-wrapper check

```
on IPostGenerateGradleAndroidProject(path):
    scan <path>/build.gradle and <path>/../**/*.gradle for "com.appsflyer:unity-wrapper"
    scan <path>/libs for "unity-wrapper*.aar"
    if found: throw BuildFailedException(
        "AppsFlyer: unity-wrapper is no longer used (bridge ships as source since <version>). " +
        "Remove '<matched line>' from <file> or run Assets > External Dependency Manager > Android Resolver > Force Resolve.")
```

## Error Handling

| Scenario | Detection | Recovery | Alert level |
|---|---|---|---|
| Customer `mainTemplate.gradle` still has `unity-wrapper` (custom template, resolver not re-run) | Stale-wrapper check at Gradle project generation | Build fails with the file and line to remove | Build error |
| Customer has a `unity-wrapper*.aar` in `Plugins/Android` (manual install) | Stale-wrapper check scans `libs` | Build fails with the file to delete | Build error |
| Duplicate `com.appsflyer.unity.*` classes reach D8 anyway (check bypassed) | Gradle `Duplicate class` error | Same instructions in `docs/Troubleshooting.md` | Build error |
| Purchase Connector source enabled without `purchase-connector` dependency | `javac` "package com.appsflyer.api does not exist" | Toggle adds the dependency in the same action. Docs explain the error. | Build error |
| Purchase Connector source disabled, C# calls connector | `TryGetConnector` catches `ClassNotFoundException` (existing code) | One logged warning. App continues. | Warning log |
| `af-android-plugin-bridge` missing (EDM4U not run, manual install incomplete) | `javac` cannot resolve `com.appsflyer.pluginbridge.*` | Docs: install bridge AAR | Build error |
| R8 strips `com.appsflyer.unity.*` in a minified customer build | `AndroidJavaClass` throws; `TryLoadAndroidBridge` logs "failed to load AppsFlyerRPCBridge" | Covered by the SDK consumer rule `-keep class com.appsflyer.** { <fields>; <methods>; }` (in `af-android-sdk-7.0.1.aar` `proguard.txt`). Minified E2E verifies it. | Error log; SDK inactive |
| Customer Unity version does not compile Java 8 lambdas in `Plugins/Android` | `javac` error | Port avoids lambdas: use anonymous inner classes for `Function0`/`Function1` | Build error |
| `UnityPlayer.currentActivity` is null on first RPC | `IllegalStateException` in context provider (existing behavior) | `executeJson` returns error 500; `fireJson` logs | Warning log |

## Security

- The Sonatype token (`SONATYPE_USERNAME`, `SONATYPE_PASSWORD`) and Maven signing key (`MAVEN_SIGNING_KEY_ID`, `MAVEN_SIGNING_KEY`, `MAVEN_SIGNING_PASSWORD`) leave this repo's workflows. This closes the workflow-input-injection and command-line-secret risks found in the earlier wrapper-publish audit, because the code paths that used them are deleted.
- The secrets stay defined in GitHub until the Android SDK team confirms no other workflow in this repo uses them. Removal from GitHub settings is an [Open Question](#open-questions).
- Supply chain gets smaller: customers download one fewer AppsFlyer artifact. The bridge code they run is visible in their project and in git.
- No new network endpoints. No new permissions in `AndroidManifest.xml`.

## Performance

- Customer build: `unityLibrary` compiles three Java classes (about 600 lines). Expected cost is under 1 s. Not measured.
- Customer build: one fewer Maven download on a cold Gradle cache.
- Runtime: no change. The same bytecode shape is called through the same JNI path.
- Release pipeline: removes the `publish-wrapper` and `validate-wrapper` jobs. `validate-wrapper` polls Maven Central up to 40 × 30 s (20 min) in `scripts/validate-unity-wrapper.sh`. That wait goes away.

## Deployment and Maintenance

Release flow before and after: [diagrams.md § Release pipeline](diagrams.md#5-release-pipeline).

| Item | After this change |
|---|---|
| `.github/workflows/publish-android-wrapper.yml` | deleted |
| `scripts/publish-android-wrapper.sh`, `scripts/validate-unity-wrapper.sh` | deleted |
| `rc-release.yml` jobs `publish-wrapper`, `validate-wrapper` | deleted. `build-package` depends on `prepare-branch` directly. |
| `rc-release.yml` input `unity_wrapper_version` and the `VERSION_CODE`/`VERSION_NAME`/`mainTemplate` wrapper checks | deleted. The `af-android-plugin-bridge` check in `mainTemplate.gradle` stays. |
| `promote-release.yml` "Validate unity-wrapper on Maven Central" step | deleted |
| `scripts/bump-version.sh` wrapper steps ([4/11], [7], [8], wrapper part of [11]) | removed. Bridge version bump stays. |
| `scripts/strip-rc-version.sh`, `promote-release.yml` file lists | drop `android-unity-wrapper/...` paths. The Java source moves under `Assets/AppsFlyer`, which these lists already cover. Not run: verify each list. |
| `android-unity-wrapper/` | repurposed as the CI source harness: no `publish.gradle`, no `nexusPublishing`, no `maven-publish`, no `signing`. `sourceSets.main.java.srcDirs` points at `Assets/AppsFlyer/Plugins/Android`. `libs/classes.jar` stays as the compile-only `UnityPlayer` stub. `libs/plugin_bridge-debug.aar` and the uncommitted `publish.gradle` debug change are removed. |
| Already-published `unity-wrapper` versions | stay on Maven Central, frozen. Last version: 7.0.16. |
| First release without the wrapper | 7.1.0. A minor bump signals that custom Gradle templates need a one-line change. 7.0.x keeps `unity-wrapper:7.0.16`. |

Customer migration: EDM4U regenerates `mainTemplate.gradle` on resolve and drops the removed entry. Customers with hand-edited templates hit the stale-wrapper check. `docs/MigrationGuide.md` gets one section.

## Testing

No `testing.md` exists for this change. The test plan:

| Level | What | Where | Pass criteria |
|---|---|---|---|
| Unit (JVM) | Port of `AppsFlyerRPCBridgeTest.kt` against the Java serializer helpers | CI source harness | All current cases pass unchanged |
| Compile | Core source alone (Purchase Connector off) | CI source harness, variant `core` | Compiles with only `af-android-plugin-bridge` + `classes.jar` |
| Compile | Core + Purchase Connector source, billing v7 and v8 | CI source harness, variants `pcBilling7`, `pcBilling8` | Compiles |
| Unity playmode | Existing Android/Shared suites | `unity-playmode-tests.yml` | No regressions |
| E2E Android | Init, launch event HTTP 200, conversion data (GCD), `onRPCEvent` delivered, `executeJson` getter round-trip | `rc-e2e-android.yml` on test-app | Same evidence as 7.0.2-rc5 baseline |
| E2E Android, minified | Same as above with R8 enabled in test-app | new matrix entry in `rc-e2e-android.yml` | Same evidence; no "failed to load AppsFlyerRPCBridge" in logcat |
| Upgrade | Project on 7.0.x with `unity-wrapper:7.0.16` in custom `mainTemplate.gradle`, then import new package | manual or scripted | Stale-wrapper check fails the build with the documented message; after Force Resolve, build passes |
| Package content | Both `.unitypackage` files contain `Plugins/Android/**/*.java` and `.meta` files with Android-only import settings | `build-release-packages.sh` output check | Files present; PC files disabled by default |

Test app note: `test-app/Assets/Plugins/Android` already contains `AppsFlyerUnityActivity.java`, so Unity source compilation of `.java` in `Plugins/Android` works on 6000.3.5f1 today. The minimum version 2023.1 is not run.

## Monitoring and Observability

Not applicable: no new runtime signal. The existing `TryLoadAndroidBridge` error log ("AppsFlyer: failed to load AppsFlyerRPCBridge") stays the field signal for a missing or stripped bridge class. Support should watch for it in tickets after release.

## Documentation

| Document | Change |
|---|---|
| `docs/Installation.md` | Manual install (line 71 area): remove the wrapper AAR step |
| `docs/MigrationGuide.md` | New section: wrapper removed; Force Resolve; stale-wrapper error meaning |
| `docs/Troubleshooting.md` | Duplicate-class and stale-wrapper errors; Purchase Connector compile error |
| `docs/purchase-connector.md` | How to enable the Purchase Connector toggle on Android |
| `CHANGELOG.md` | Breaking-for-custom-templates note |
| `CLAUDE.md` | Key files (`android-unity-wrapper/AppsFlyerAndroidWrapper.java` path), SDK targets (`unity-wrapper` line), version-file list |
| `.claude/skills/sdk-version-bump/SKILL.md`, `.claude/skills/plugin-release/SKILL.md`, `.claude/agents/unity-plugin-developer.md` | Remove wrapper publish and version-sync steps |
| `docs/RPC-Implementation-Plan.md` | Mark wrapper references historical |

## Cost Prediction (If Relevant)

Not applicable: no hosting or service cost. Removing the Sonatype publish removes about 20 minutes of CI time per RC.

## Open Questions

| # | Question | Owner | Blocks |
|---|---|---|---|
| 1 | Can the `SONATYPE_*` and `MAVEN_SIGNING_*` secrets be deleted from this repo's GitHub settings, or does another workflow still need them? | Repo admin | Secret cleanup only; not the code change |
| 2 | Should `af-android-plugin-bridge` add `-keep class com.appsflyer.unity.** { *; }` so R8 safety does not depend on the SDK's broad `com.appsflyer.**` rule? | Android SDK team | Nothing now; hardening if the SDK rule narrows |
| 3 | When will the Purchase Connector AGP namespace collision be fixed upstream, so the toggle can default on? | Android SDK team | Default value of the Purchase Connector toggle |
| 4 | How does the toggle hide `AppsFlyerPurchaseConnectorDependencies.xml` from EDM4U when disabled? EDM4U scans the whole `Assets` tree for `*Dependencies.xml` under `Editor` folders (not run). Options: rename to a non-matching extension (`.xml.disabled`), or move it in and out of an `Editor` folder. Pick during the proof of concept by testing EDM4U 1.2.187+. | Implementer (proof of concept) | Purchase Connector toggle only; core path unaffected |

## Impact Analysis

| Repo / system | Impact |
|---|---|
| `appsflyer-unity-plugin` | All changes in this design |
| Maven Central `com.appsflyer:unity-wrapper` | No new versions. Existing versions stay. |
| `af-android-plugin-bridge` | No change required. Optional keep rule (Open Question 2). |
| Customer projects | Re-resolve dependencies on upgrade. Custom templates need one line removed. |
| Support / docs site | Migration note |
| Other plugins | None. They do not use `unity-wrapper`. |

## Conclusion (Optional)

The wrapper is a Maven artifact only because it imports `UnityPlayer`. Unity's own build already provides that class. Moving about 600 lines of bridge code into the package as Java source removes the artifact, the Sonatype pipeline, and its secrets, with no runtime behavior change. The main risk is Purchase Connector source compilation. An editor toggle, default off, contains it.

## Appendix: Alternative Considered

**GitHub Packages.** GitHub's Maven registry needs a personal access token to install packages, including public ones. EDM4U and Unity's Gradle templates have no place for per-customer credentials. Rejected.

**Static Maven repo on GitHub Pages or `raw.githubusercontent.com`.** Gradle can resolve a static Maven layout over HTTPS without auth. EDM4U supports a per-package `<repositories>` element. Costs: versions are mutable (anyone with push access can overwrite one); signatures are not enforced; GitHub Pages has soft bandwidth and size limits and no uptime guarantee; corporate proxies must allow a new host. It keeps an artifact pipeline for code that can ship as source. Rejected.

**Prebuilt AAR in `Plugins/Android`.** Works on every Unity version without source compilation. Costs: binary in git, a build step per release, and the Purchase Connector classes either always present (compile coupling moves to D8 and runtime) or split into a second AAR. Fallback if the proof of concept shows source compilation fails on Unity 2023.1.

**Pure C# over `AndroidJavaProxy`.** C# would implement `kotlin.jvm.functions.Function0` and `Function1` as proxies, read `currentActivity` through JNI on a background thread, and marshal events to the main thread without `UnitySendMessage`. More JNI surface and new threading code to replace about 150 lines. Rejected.
