# AppsFlyer Unity Plugin — Feature Diagrams

> **Verification status:** Dependency metadata was checked on **2026-12-14** against the C# API, the Android bridge, the iOS native sources, the editor processors and the workflows on `development`. Removed tombstones (F-071, F-072) are absent from the diagrams.

## Section 1 — Declared Feature Dependencies

`A --> B` means **feature A declares B in `depends_on`**. These are implementation or workflow prerequisites, not related topics.

To keep the graph readable, edges to **F-003 (C# to Native JSON-RPC Transport)** are omitted: 52 features declare that dependency (all listed in Section 3). Features whose only dependency is F-003 therefore do not appear below.

```mermaid
flowchart TD
    subgraph sdkCore ["sdkCore"]
        F001["F-001<br/>SDK Initialization"]:::sdkCore
        F002["F-002<br/>SDK Start (Launch and Sessions)"]:::sdkCore
        F003["F-003<br/>C# to Native JSON-RPC Transport"]:::sdkCore
        F004["F-004<br/>Native-to-C# Event Routing (onRPCEvent)"]:::sdkCore
        F005["F-005<br/>Plugin Metadata Reporting (setPluginInfo)"]:::sdkCore
        F007["F-007<br/>Session-Ready Listener"]:::sdkCore
        F012["F-012<br/>Android Manual Session Logging"]:::sdkCore
    end

    subgraph measurement ["measurement"]
        F028["F-028<br/>In-App Event Logging"]:::measurement
        F042["F-042<br/>Push Notification Measurement"]:::measurement
    end

    subgraph purchaseValidation ["purchaseValidation"]
        F045["F-045<br/>Purchase Connector Setup and Lifecycle"]:::purchaseValidation
        F046["F-046<br/>Purchase Connector Validation Result Callbacks"]:::purchaseValidation
        F047["F-047<br/>Purchase Connector Additional Parameters Data Source"]:::purchaseValidation
        F048["F-048<br/>Purchase Connector StoreKit 2 Support"]:::purchaseValidation
    end

    subgraph deepLinking ["deepLinking"]
        F050["F-050<br/>Conversion Data Callback (GCD)"]:::deepLinking
        F051["F-051<br/>Unified Deep Linking (UDL)"]:::deepLinking
        F052["F-052<br/>iOS Automatic Deep-Link Capture"]:::deepLinking
        F054["F-054<br/>Manual Deep-Link Resolution (performDeepLinking)"]:::deepLinking
        F055["F-055<br/>Deep-Link Timeout"]:::deepLinking
        F058["F-058<br/>Push Notification Deep-Link Path"]:::deepLinking
        F061["F-061<br/>App Invite OneLink ID"]:::deepLinking
        F062["F-062<br/>User Invite Link Generation"]:::deepLinking
    end

    subgraph buildAndPackaging ["buildAndPackaging"]
        F065["F-065<br/>Android Bridge AAR Build and Packaging"]:::buildAndPackaging
        F066["F-066<br/>Native Dependency Resolution (EDM4U)"]:::buildAndPackaging
        F067["F-067<br/>Gradle uniquePackageNames Fix (AGP 9)"]:::buildAndPackaging
        F068["F-068<br/>iOS Xcode Post-Build Processing"]:::buildAndPackaging
        F070["F-070<br/>Distribution Packages (.unitypackage, UPM, Strict Mode)"]:::buildAndPackaging
    end

    F002 --> F001
    F003 --> F065
    F003 --> F066
    F003 --> F068
    F004 --> F001
    F005 --> F001
    F007 --> F004
    F012 --> F001
    F028 --> F002
    F045 --> F001
    F045 --> F065
    F045 --> F066
    F045 --> F067
    F045 --> F068
    F046 --> F045
    F047 --> F045
    F048 --> F045
    F050 --> F002
    F050 --> F004
    F051 --> F002
    F051 --> F004
    F052 --> F002
    F054 --> F051
    F055 --> F051
    F058 --> F042
    F062 --> F061
    F067 --> F066
    F070 --> F065
    F070 --> F066

    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef privacyAndIdentity fill:#12B886,color:#fff
    classDef measurement fill:#E8590C,color:#fff
    classDef purchaseValidation fill:#F59F00,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
    classDef buildAndPackaging fill:#7048E8,color:#fff
```

Isolated by design: F-049 (legacy interface declarations, no runtime caller) and F-069 (Windows UWP, a separate code path that bypasses the RPC transport).

---

## Section 2 — Build and First-Launch Workflow

Chronological, not a `depends_on` graph. Build-time features prepare the native project; at runtime the bridge is initialized before the first scene, then the app drives `init()`, configuration, listener registration and `start()`.

```mermaid
flowchart LR
    subgraph build ["App build (Unity Editor)"]
        F066["F-066 · EDM4U native dependencies"]:::buildAndPackaging
        F065["F-065 · Bridge AAR present<br/>(AppsFlyerStaleWrapperCheck)"]:::buildAndPackaging
        F067["F-067 · gradle.properties<br/>uniquePackageNames=false"]:::buildAndPackaging
        F068["F-068 · Xcode post-build<br/>iOS 13, Swift libs, embed frameworks"]:::buildAndPackaging
    end
    F003["F-003 · InitBridgeOnLoad<br/>(BeforeSceneLoad)"]:::sdkCore
    F001["F-001 · init(devKey, appID, gameObject)"]:::sdkCore
    F005["F-005 · setPluginInfo"]:::sdkCore
    CONFIG["Pre-start configuration<br/>consent F-017/F-018, CUID F-014,<br/>privacy F-019..F-025, debug F-009"]:::config
    LISTEN["Register listeners<br/>F-050 conversion, F-051 UDL,<br/>F-007 session-ready"]:::listeners
    F002["F-002 · start()"]:::sdkCore
    F052["F-052 · iOS deep-link gate opens<br/>queued link replayed"]:::deepLinking
    EVENTS["F-004 · onRPCEvent<br/>conversion, deep link, session ready"]:::event
    F045["F-045 · Purchase Connector<br/>build + startObservingTransactions"]:::purchaseValidation
    F066 --> F065 --> F067
    F066 --> F068
    build --> F003 --> F001 --> F005 --> CONFIG --> LISTEN --> F002
    F002 --> F052
    F002 --> EVENTS
    F002 -.->|optional| F045
    classDef sdkCore fill:#4C6EF5,color:#fff
    classDef purchaseValidation fill:#F59F00,color:#fff
    classDef deepLinking fill:#E64980,color:#fff
    classDef buildAndPackaging fill:#7048E8,color:#fff
    classDef config fill:#495057,color:#fff
    classDef listeners fill:#12B886,color:#fff
    classDef event fill:#E8590C,color:#fff
```

Listener registration may happen before or after `init()`, but must precede `start()` so the first conversion and deep-link events have a callback. Events only reach C# when the GameObject passed to `init()` carries an `AppsFlyer` component (see F-001 Known Limitations).

---

## Section 3 — Dependency Table

| Feature | Depends On | Note |
|---------|------------|------|
| F-001 · SDK Initialization | F-003 · C# to Native JSON-RPC Transport | sends init over |
| F-002 · SDK Start (Launch and Sessions) | F-001 · SDK Initialization | requires dev key from |
| F-002 · SDK Start (Launch and Sessions) | F-003 · C# to Native JSON-RPC Transport | sends start over |
| F-003 · C# to Native JSON-RPC Transport | F-065 · Android Bridge AAR Build and Packaging | Android bridge classes ship in |
| F-003 · C# to Native JSON-RPC Transport | F-066 · Native Dependency Resolution (EDM4U) | native RPC libraries resolved by |
| F-003 · C# to Native JSON-RPC Transport | F-068 · iOS Xcode Post-Build Processing | iOS Swift runtime embedded by |
| F-004 · Native-to-C# Event Routing (onRPCEvent) | F-001 · SDK Initialization | callback object named by |
| F-004 · Native-to-C# Event Routing (onRPCEvent) | F-003 · C# to Native JSON-RPC Transport | handler installed by |
| F-005 · Plugin Metadata Reporting (setPluginInfo) | F-001 · SDK Initialization | sent at the end of |
| F-006 · Stop / Resume SDK | F-003 · C# to Native JSON-RPC Transport | sends stop over |
| F-007 · Session-Ready Listener | F-003 · C# to Native JSON-RPC Transport | registers over |
| F-007 · Session-Ready Listener | F-004 · Native-to-C# Event Routing (onRPCEvent) | delivered by |
| F-008 · Native SDK Version Retrieval | F-003 · C# to Native JSON-RPC Transport | queries over |
| F-009 · Debug Logging | F-003 · C# to Native JSON-RPC Transport | configures native logging over |
| F-010 · Custom Host Configuration | F-003 · C# to Native JSON-RPC Transport | configures host over |
| F-011 · Minimum Time Between Sessions | F-003 · C# to Native JSON-RPC Transport | configures session counting over |
| F-012 · Android Manual Session Logging | F-001 · SDK Initialization | requires initialized SDK from |
| F-013 · Android Launcher Activity Data Collection | F-003 · C# to Native JSON-RPC Transport | sends request over |
| F-014 · Customer User ID | F-003 · C# to Native JSON-RPC Transport | sends CUID over |
| F-015 · AppsFlyer UID | F-003 · C# to Native JSON-RPC Transport | queries over |
| F-016 · Custom Install ID | F-003 · C# to Native JSON-RPC Transport | sends install ID over |
| F-017 · TCF Consent Data Collection | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-018 · Manual Consent (GDPR / DMA) | F-003 · C# to Native JSON-RPC Transport | sends consent over |
| F-019 · Anonymize User | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-020 · User PII Collection and Clearing | F-003 · C# to Native JSON-RPC Transport | sends PII over |
| F-021 · Advertising Identifier Opt-Out | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-022 · Android Device Identifier Controls | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-023 · Android Network Data Opt-Out | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-024 · Android App Set ID Opt-Out | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-025 · iOS Device Data Controls (IDFV, Device Name) | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-026 · Partner Sharing Filter | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-027 · Partner Data | F-003 · C# to Native JSON-RPC Transport | sends partner data over |
| F-028 · In-App Event Logging | F-002 · SDK Start (Launch and Sessions) | events attributed after launch from |
| F-028 · In-App Event Logging | F-003 · C# to Native JSON-RPC Transport | sends events over |
| F-029 · Ad Revenue Logging | F-003 · C# to Native JSON-RPC Transport | sends ad revenue over |
| F-030 · Currency Code | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-031 · Additional Custom Data | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-032 · Location Logging | F-003 · C# to Native JSON-RPC Transport | sends location over |
| F-033 · Uninstall Measurement | F-003 · C# to Native JSON-RPC Transport | sends token over |
| F-034 · Android Update vs Install Flag | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-035 · Android Out-of-Store Attribution | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-036 · Android Preinstall Attribution | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-037 · Android App ID Override | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-038 · Android Facebook Attribution ID | F-003 · C# to Native JSON-RPC Transport | queries over |
| F-039 · SKAdNetwork Opt-Out | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-040 · Apple Ads Attribution Opt-Out | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-041 · iOS Device Language | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-042 · Push Notification Measurement | F-003 · C# to Native JSON-RPC Transport | sends push payload over |
| F-043 · In-App Purchase Validation and Logging (V2) | F-003 · C# to Native JSON-RPC Transport | validates over |
| F-044 · iOS Receipt Validation Sandbox | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-045 · Purchase Connector Setup and Lifecycle | F-001 · SDK Initialization | requires initialized SDK from |
| F-045 · Purchase Connector Setup and Lifecycle | F-065 · Android Bridge AAR Build and Packaging | Android wrapper class ships in |
| F-045 · Purchase Connector Setup and Lifecycle | F-066 · Native Dependency Resolution (EDM4U) | purchase-connector libraries resolved by |
| F-045 · Purchase Connector Setup and Lifecycle | F-067 · Gradle uniquePackageNames Fix (AGP 9) | AGP 9 build enabled by |
| F-045 · Purchase Connector Setup and Lifecycle | F-068 · iOS Xcode Post-Build Processing | PurchaseConnector.framework embedded by |
| F-046 · Purchase Connector Validation Result Callbacks | F-045 · Purchase Connector Setup and Lifecycle | listeners registered on |
| F-047 · Purchase Connector Additional Parameters Data Source | F-045 · Purchase Connector Setup and Lifecycle | data source attached to |
| F-048 · Purchase Connector StoreKit 2 Support | F-045 · Purchase Connector Setup and Lifecycle | configures |
| F-050 · Conversion Data Callback (GCD) | F-002 · SDK Start (Launch and Sessions) | result requested by launch from |
| F-050 · Conversion Data Callback (GCD) | F-003 · C# to Native JSON-RPC Transport | registers over |
| F-050 · Conversion Data Callback (GCD) | F-004 · Native-to-C# Event Routing (onRPCEvent) | delivered by |
| F-051 · Unified Deep Linking (UDL) | F-002 · SDK Start (Launch and Sessions) | resolved on launch from |
| F-051 · Unified Deep Linking (UDL) | F-003 · C# to Native JSON-RPC Transport | subscribes over |
| F-051 · Unified Deep Linking (UDL) | F-004 · Native-to-C# Event Routing (onRPCEvent) | delivered by |
| F-052 · iOS Automatic Deep-Link Capture | F-002 · SDK Start (Launch and Sessions) | gate opened by start in |
| F-053 · iOS Manual Deep-Link API | F-003 · C# to Native JSON-RPC Transport | forwards links over |
| F-054 · Manual Deep-Link Resolution (performDeepLinking) | F-051 · Unified Deep Linking (UDL) | result delivered through |
| F-055 · Deep-Link Timeout | F-051 · Unified Deep Linking (UDL) | limits the wait of |
| F-056 · Resolve Wrapped Deep-Link URLs | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-057 · Append Parameters to Deep-Link URL | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-058 · Push Notification Deep-Link Path | F-042 · Push Notification Measurement | applies to push payloads of |
| F-059 · Facebook Deferred App Links | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-060 · Custom OneLink Domains | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-061 · App Invite OneLink ID | F-003 · C# to Native JSON-RPC Transport | configures over |
| F-062 · User Invite Link Generation | F-061 · App Invite OneLink ID | uses OneLink template from |
| F-062 · User Invite Link Generation | F-003 · C# to Native JSON-RPC Transport | generates over |
| F-063 · Invite Logging | F-003 · C# to Native JSON-RPC Transport | sends event over |
| F-064 · Cross-Promotion | F-003 · C# to Native JSON-RPC Transport | sends events over |
| F-067 · Gradle uniquePackageNames Fix (AGP 9) | F-066 · Native Dependency Resolution (EDM4U) | works around a conflict between libraries resolved by |
| F-070 · Distribution Packages (.unitypackage, UPM, Strict Mode) | F-065 · Android Bridge AAR Build and Packaging | includes the AAR built by |
| F-070 · Distribution Packages (.unitypackage, UPM, Strict Mode) | F-066 · Native Dependency Resolution (EDM4U) | rewrites dependencies of |

Features with no declared dependency: F-049 (the legacy interfaces are type declarations kept for source compatibility; nothing in the current runtime calls them); F-065 (it is a root build input; the RPC transport (F-003), Purchase Connector (F-045) and the distribution packages (F-070) depend on it); F-066 (it is a root build input; F-003, F-045, F-067 and F-070 depend on it); F-068 (it is a root build input for iOS; F-003 and F-045 depend on it); F-069 (Windows UWP is a separate code path (`AppsFlyerWindows`) that bypasses the RPC transport entirely; it is isolated by design); F-071 (tombstone for a removed API); F-072 (tombstone for a removed setup flow).
