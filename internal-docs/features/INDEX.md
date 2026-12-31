# AppsFlyer Unity Plugin — Feature Catalog Index

72 catalogued features across 6 categories. Two are `removed` tombstones (F-071, F-072) pointing to the current API; one is `deprecated` (F-049). See `DIAGRAM.md` for the dependency and first-launch diagrams and the dependency table, and `TEMPLATE.md` for the entry format.

> **Verification status:** Every entry was built on **2026-12-14** from the `development` branch (plugin 7.0.43, pre-compiled Android bridge AAR) by reading the C# API (`Assets/AppsFlyer/*.cs`), the Android bridge (`android-unity-wrapper/unitywrapper`), the iOS native sources (`Assets/AppsFlyer/Plugins/iOS`), the editor processors, the RPC schema, the tests and the CI workflows. Call chains stop at the closed-source native RPC layers (`af-android-plugin-bridge` on Android, `AppsFlyerRPC` on iOS); the wire-method to native-SDK mapping beyond that point comes from `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`. `last_verified` records a source audit, not proof of device behavior; each entry's Tests and Known Limitations sections name the coverage gaps. Business Purpose sections were not enriched from Notion or Jira.

---

## sdkCore

SDK lifecycle, the C#-to-native RPC transport, native event routing and low-level SDK configuration.

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-001](F-001-sdk-initialization.md) | SDK Initialization | active | both |
| [F-002](F-002-sdk-start.md) | SDK Start (Launch and Sessions) | active | both |
| [F-003](F-003-rpc-transport.md) | C# to Native JSON-RPC Transport | active | both |
| [F-004](F-004-native-event-routing.md) | Native-to-C# Event Routing (onRPCEvent) | active | both |
| [F-005](F-005-plugin-metadata.md) | Plugin Metadata Reporting (setPluginInfo) | active | both |
| [F-006](F-006-stop-sdk.md) | Stop / Resume SDK | active | both |
| [F-007](F-007-session-ready-listener.md) | Session-Ready Listener | active | both |
| [F-008](F-008-sdk-version.md) | Native SDK Version Retrieval | active | both |
| [F-009](F-009-debug-logging.md) | Debug Logging | active | both |
| [F-010](F-010-custom-host.md) | Custom Host Configuration | active | both |
| [F-011](F-011-min-time-between-sessions.md) | Minimum Time Between Sessions | active | both |
| [F-012](F-012-android-manual-session.md) | Android Manual Session Logging | active | android |
| [F-013](F-013-android-launcher-activity-data.md) | Android Launcher Activity Data Collection | active | android |
| [F-072](F-072-prefab-setup-removed.md) | Prefab-Based Setup (removed) | removed | both |

## privacyAndIdentity

User and device identity, consent, privacy opt-outs and partner data sharing.

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-014](F-014-customer-user-id.md) | Customer User ID | active | both |
| [F-015](F-015-appsflyer-uid.md) | AppsFlyer UID | active | both |
| [F-016](F-016-custom-install-id.md) | Custom Install ID | active | both |
| [F-017](F-017-tcf-data-collection.md) | TCF Consent Data Collection | active | both |
| [F-018](F-018-manual-consent.md) | Manual Consent (GDPR / DMA) | active | both |
| [F-019](F-019-anonymize-user.md) | Anonymize User | active | both |
| [F-020](F-020-user-pii.md) | User PII Collection and Clearing | active | both |
| [F-021](F-021-advertising-id-opt-out.md) | Advertising Identifier Opt-Out | active | both |
| [F-022](F-022-android-device-identifiers.md) | Android Device Identifier Controls | active | android |
| [F-023](F-023-android-network-data-opt-out.md) | Android Network Data Opt-Out | active | android |
| [F-024](F-024-android-app-set-id-opt-out.md) | Android App Set ID Opt-Out | active | android |
| [F-025](F-025-ios-device-data-controls.md) | iOS Device Data Controls (IDFV, Device Name) | active | ios |
| [F-026](F-026-partner-sharing-filter.md) | Partner Sharing Filter | active | both |
| [F-027](F-027-partner-data.md) | Partner Data | active | both |
| [F-071](F-071-att-wait-timeout-removed.md) | ATT Wait Timeout (removed) | removed | ios |

## measurement

In-app events, revenue, location, push, uninstall and platform-specific attribution inputs.

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-028](F-028-in-app-events.md) | In-App Event Logging | active | both |
| [F-029](F-029-ad-revenue.md) | Ad Revenue Logging | active | both |
| [F-030](F-030-currency-code.md) | Currency Code | active | both |
| [F-031](F-031-additional-data.md) | Additional Custom Data | active | both |
| [F-032](F-032-location-logging.md) | Location Logging | active | both |
| [F-033](F-033-uninstall-measurement.md) | Uninstall Measurement | active | both |
| [F-034](F-034-android-is-update.md) | Android Update vs Install Flag | active | android |
| [F-035](F-035-android-out-of-store.md) | Android Out-of-Store Attribution | active | android |
| [F-036](F-036-android-preinstall.md) | Android Preinstall Attribution | active | android |
| [F-037](F-037-android-app-id-override.md) | Android App ID Override | active | android |
| [F-038](F-038-android-attribution-id.md) | Android Facebook Attribution ID | active | android |
| [F-039](F-039-skadnetwork-opt-out.md) | SKAdNetwork Opt-Out | active | ios |
| [F-040](F-040-apple-ads-attribution-opt-out.md) | Apple Ads Attribution Opt-Out | active | ios |
| [F-041](F-041-ios-device-language.md) | iOS Device Language | active | ios |
| [F-042](F-042-push-notification-measurement.md) | Push Notification Measurement | active | both |

## purchaseValidation

Server-side purchase validation: the RPC validate-and-log API and the Purchase Connector (Android Billing / StoreKit).

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-043](F-043-validate-and-log-purchase.md) | In-App Purchase Validation and Logging (V2) | active | both |
| [F-044](F-044-ios-receipt-validation-sandbox.md) | iOS Receipt Validation Sandbox | active | ios |
| [F-045](F-045-purchase-connector-setup.md) | Purchase Connector Setup and Lifecycle | active | both |
| [F-046](F-046-purchase-connector-validation-callbacks.md) | Purchase Connector Validation Result Callbacks | active | both |
| [F-047](F-047-purchase-connector-data-source.md) | Purchase Connector Additional Parameters Data Source | active | both |
| [F-048](F-048-purchase-connector-storekit2.md) | Purchase Connector StoreKit 2 Support | active | ios |
| [F-049](F-049-legacy-callback-interfaces.md) | Legacy Callback Interfaces | deprecated | both |

## deepLinking

Conversion data, unified deep linking, iOS link capture, OneLink configuration, invites and cross-promotion.

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-050](F-050-conversion-data.md) | Conversion Data Callback (GCD) | active | both |
| [F-051](F-051-unified-deep-linking.md) | Unified Deep Linking (UDL) | active | both |
| [F-052](F-052-ios-automatic-deep-link-capture.md) | iOS Automatic Deep-Link Capture | active | ios |
| [F-053](F-053-ios-manual-deep-link-api.md) | iOS Manual Deep-Link API | active | ios |
| [F-054](F-054-perform-deep-linking.md) | Manual Deep-Link Resolution (performDeepLinking) | active | both |
| [F-055](F-055-deep-link-timeout.md) | Deep-Link Timeout | active | both |
| [F-056](F-056-resolve-deep-link-urls.md) | Resolve Wrapped Deep-Link URLs | active | both |
| [F-057](F-057-append-deep-link-parameters.md) | Append Parameters to Deep-Link URL | active | both |
| [F-058](F-058-push-deep-link-path.md) | Push Notification Deep-Link Path | active | both |
| [F-059](F-059-facebook-deferred-app-links.md) | Facebook Deferred App Links | active | both |
| [F-060](F-060-onelink-custom-domains.md) | Custom OneLink Domains | active | both |
| [F-061](F-061-app-invite-onelink.md) | App Invite OneLink ID | active | both |
| [F-062](F-062-invite-link-generation.md) | User Invite Link Generation | active | both |
| [F-063](F-063-invite-logging.md) | Invite Logging | active | both |
| [F-064](F-064-cross-promotion.md) | Cross-Promotion | active | both |

## buildAndPackaging

Editor build processors, native dependency resolution, the Android bridge AAR, Windows UWP and distribution packages.

| ID | Name | Status | Platform |
|----|------|--------|----------|
| [F-065](F-065-android-bridge-aar.md) | Android Bridge AAR Build and Packaging | active | android |
| [F-066](F-066-native-dependency-resolution.md) | Native Dependency Resolution (EDM4U) | active | both |
| [F-067](F-067-gradle-unique-package-names-fix.md) | Gradle uniquePackageNames Fix (AGP 9) | active | android |
| [F-068](F-068-ios-xcode-post-build.md) | iOS Xcode Post-Build Processing | active | ios |
| [F-069](F-069-windows-uwp.md) | Windows UWP Support | active | windows |
| [F-070](F-070-distribution-packages.md) | Distribution Packages (.unitypackage, UPM, Strict Mode) | active | both |
