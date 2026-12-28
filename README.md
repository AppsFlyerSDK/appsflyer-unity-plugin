<img src="https://massets.appsflyer.com/wp-content/uploads/2018/06/20092440/static-ziv_1TP.png"  width="400" >

# appsflyer-unity-plugin

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![GitHub tag](https://img.shields.io/github/v/release/AppsFlyerSDK/appsflyer-unity-plugin)](https://img.shields.io/github/v/release/AppsFlyerSDK/appsflyer-unity-plugin)
[![RC Release Pipeline](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/actions/workflows/rc-release.yml/badge.svg)](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/actions/workflows/rc-release.yml)
[![check packages](https://github.com/af-margot/appsflyer-unity-plugin-beta/actions/workflows/checksums_files.yml/badge.svg)](https://github.com/af-margot/appsflyer-unity-plugin-beta/actions/workflows/checksums_files.yml)


🛠 In order for us to provide optimal support, please contact AppsFlyer support through the Customer Assistant Chatbot for assistance with troubleshooting issues or product guidance. </br>
To do so, please follow [this article](https://support.appsflyer.com/hc/en-us/articles/23583984402193-Using-the-Customer-Assistant-Chatbot)


## 📖 The Unity documentation also be found [here](https://dev.appsflyer.com/hc/docs/unity-plugin)

### <a id="plugin-build-for"> This plugin is built for

- Android AppsFlyer SDK v7.1.0
- Android Purchase Connector 2.4.0
- iOS AppsFlyer SDK v7.1.0
- iOS Purchase Connector 7.1.0
---
## 📌 New in 7.1.0

- **Android artifacts moved to AppsFlyer's Maven repository.** From 7.1.0, `af-android-sdk`, `af-android-plugin-bridge` and `purchase-connector` are published to `https://art.af-sdk.io/android/maven/`, not Maven Central. `AppsFlyerDependencies.xml` declares this repository, so EDM4U adds it to the generated Gradle project. If you manage Gradle repositories yourself (for example `repositoriesMode` set to `FAIL_ON_PROJECT_REPOS`, or a custom `settingsTemplate.gradle`), add `maven { url "https://art.af-sdk.io/android/maven/" }` there.
- **Google Play Billing Library 9.** The Android Purchase Connector is now 2.4.0, built for Billing 9. Apps that call `AppsFlyerPurchaseConnector` on Android need **Unity IAP (`com.unity.purchasing`) 5.4 or newer**, which includes Billing 9.0.0. See [Google Play Billing Library 9](#billing-9).
- **Android minSdk 23.** Purchase Connector 2.4.0 sets `minSdkVersion` 23, and the plugin always declares it, so the Android manifest merge fails for any app with Minimum API Level below 23, even if the app never calls `AppsFlyerPurchaseConnector`. Set Player Settings > Android > Minimum API Level to 23 or higher. (af-android-sdk and af-android-plugin-bridge 7.1.0 still need 21.)
- **Deferred deep link hold.** New `AppsFlyer.disableAutomaticDeferredDeepLink()` (call before `init()`) and `AppsFlyer.performDeferredDeepLinking()` let the app send the deferred deep link request later, for example after its consent screen.
- **New mediation networks:** `MediationNetwork.GoogleAdManager` and `MediationNetwork.CloudX` for `logAdRevenue`.
- **iOS: Swift Package Manager only, CocoaPods is not supported.** AppsFlyerFramework, AppsFlyerRPC and PurchaseConnector 7.1.0 are published only as Swift packages. Keep **Assets > External Dependency Manager > iOS Resolver > Settings > "Use Swift Package Manager for iOS Cocoapod dependencies"** on, with EDM4U 1.2.187 or newer. With it off, `pod install` fails. If your project can't use SPM, stay on 7.0.42. See [Troubleshooting](/docs/Troubleshooting.md#ios-pod-install-fails-on-710).

## 📌 Android bridge ships in the package (7.1.0+)

From **v7.1.0** the Android Unity bridge (`com.appsflyer.unity.*`) ships inside the package as a pre-built AAR, `Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar`. The `com.appsflyer:unity-wrapper` Maven artifact is no longer used or published.

- **After upgrading, run Assets > External Dependency Manager > Android Resolver > Force Resolve once.** EDM4U usually re-resolves on import, but if auto-resolution is off, the old `com.appsflyer:unity-wrapper` line stays in `mainTemplate.gradle` and the build stops with an `[AppsFlyer]` error that lists what to remove.
- **If you added `com.appsflyer:unity-wrapper` yourself** (in `mainTemplate.gradle`, a custom `*Dependencies.xml`, or a `unity-wrapper*.aar` in `Assets/Plugins/Android`), remove it and run **Assets > External Dependency Manager > Android Resolver > Force Resolve**. Otherwise the build stops with an `[AppsFlyer]` error that lists what to remove.
- **Keep `com.appsflyer:purchase-connector` in `AppsFlyerDependencies.xml`.** Without it, `AppsFlyerPurchaseConnector` calls log an `[AppsFlyer]` warning and do nothing. It only runs when you call `AppsFlyerPurchaseConnector`, and the app still supplies Google Play Billing (see below).
- If you force a different `purchase-connector` version, use a 2.x version. The bridge is compiled against 2.x.
- The public C# API does not change.

## 📌 RPC-schema-aligned plugin core + new async API surface

The plugin's C#/native bridge was migrated to a JSON-RPC transport
(`Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`), replacing the legacy per-method
AndroidJavaClass/DllImport bridge. Alongside this, getters that need a return value
(e.g. `getAppsFlyerUID`, `getSdkVersion`, `isSessionReady`) are `async Awaitable<T>` too,
matching the pattern already used by `generateInviteLink`, so none of them need to block
Unity's main thread for the native round trip. iOS deep-link
delivery (cold-start URL schemes and Universal Links) was also reworked — see
[`docs/adr/0001-ios-deep-link-delivery-architecture.md`](/docs/adr/0001-ios-deep-link-delivery-architecture.md)
for the delivery-path rationale.

---
## <a id="breaking-changes-7xx">     ❗❗ Breaking changes when updating to 7.x.x ❗❗

The RPC bridge migration (see above) renames several core APIs and makes most of the public
surface `async Awaitable`/`Awaitable<T>`. There is no backward-compatible alias for the renamed
methods — update call sites when you upgrade.

| Old (synchronous) | New (`async Awaitable`) |
|---|---|
| `AppsFlyer.initSDK(devKey, appID, gameObject)` | `await AppsFlyer.init(devKey, appID, gameObject)` |
| `AppsFlyer.startSDK()` | `await AppsFlyer.start()` |
| `AppsFlyer.stopSDK(bool)` | `await AppsFlyer.stop(bool)` |
| `AppsFlyer.isSDKStopped()` | `await AppsFlyer.isStopped()` |
| `AppsFlyer.getAppsFlyerId()` | `await AppsFlyer.getAppsFlyerUID()` |

**Breaking:** starting with 7.0.x, the `AppsFlyerObject.prefab` UI-based setup has been removed.
Initialize the SDK manually instead — see
[Manual integration](/docs/BasicIntegration.md#manual-integration).

**New:** a session-ready listener API — `AppsFlyer.OnSessionReady`,
`registerSessionReadyListener()`, `unregisterSessionReadyListener()`, `isSessionReady()`
— lets you defer `start()` until the native SDK reports session
readiness instead of calling it unconditionally right after `init()`. See
[Session Ready Listener](/docs/BasicIntegration.md#session-ready-listener) and the
[API reference](/docs/API.md#session-ready-listener).

**Requirements:** Unity 2023.1+ (see below) and **EDM4U 1.2.187 or newer** — earlier 1.2.x
releases mis-resolve the new iOS Swift Package Manager dependency (`AppsFlyerRPC`). See
[Installation](/docs/Installation.md#requirements).

---
## 📌 Minimum supported Unity version raised to 2023.1

Starting from this release, the plugin requires **Unity 2023.1 or newer** (raised from 2019.4). This is required for `Awaitable`/`Awaitable<T>` support, used by the new async APIs (e.g. `generateInviteLink`, `getAppsFlyerUID`). If you're on an older Unity version, stay on the last plugin release that supported Unity 2019.4.

---
## <a id="billing-9"> 📌 Google Play Billing Library 9 (7.1.0+)

From **v7.1.0**, the Android Purchase Connector (2.4.0) uses **Google Play Billing Library 9**, which has breaking API changes from Billing 8.

- **Unity IAP:** Use **Unity IAP (`com.unity.purchasing`) 5.4 or newer**, which includes Billing 9.0.0. Unity IAP 5.0-5.3 include Billing 8 and do **not** work with Purchase Connector in 7.1.0.
- **The app provides Billing:** if you call `AppsFlyerPurchaseConnector` on Android, your app must include `com.android.billingclient:billing` 9.x, normally through Unity IAP 5.4+. Without it, Purchase Connector does not work and logs a warning. Apps that never call `AppsFlyerPurchaseConnector` are not affected.
- **Android minSdk 23:** Purchase Connector 2.4.0 requires Minimum API Level 23. The plugin always declares it, so this applies to every app on 7.1.0, not only apps that use Purchase Connector.
- **Still on Billing 8 or below minSdk 23?** Stay on Unity plugin 7.0.42 (Purchase Connector 2.3.0, minSdk 21).

## 📌 Google Play Billing Library 8 (6.18.0 - 7.0.x)

From **v6.18.0** onward, the Unity plugin ships as a **single release line** with **Google Play Billing Library 8.0.0** on Android (Purchase Connector included in the main package). There is no separate v7 plugin variant for new 6.18.x releases.

- **Unity IAP:** Use **Unity IAP (`com.unity.purchasing`) 5.0.0 or newer** (recommended: latest 5.x). Unity IAP 4.x does **not** include Billing v8.
- **Migration:** Apps still on Billing v7 must migrate to Billing v8 APIs before upgrading to 6.18.0+.
- **The app provides Billing:** `com.appsflyer:purchase-connector` does not pull in Google Play Billing itself (it is a compile-only dependency). If you call `AppsFlyerPurchaseConnector` on Android, your app must include `com.android.billingclient:billing` 8.x, normally through Unity IAP 5.x. Without it (or with Unity IAP 4.x / Billing 7) Purchase Connector does not work and logs a warning. Apps that never call `AppsFlyerPurchaseConnector` are not affected.

### Still on Billing Library v7?

Use the last **6.17.x** dual-line release: **`v6.17.90`** (Billing v7) or **`v6.17.91`** (Billing v8). Their Android dependencies, including the `com.appsflyer:unity-wrapper` version, are listed in each tag's `AppsFlyerDependencies.xml`: [v6.17.90](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/blob/v6.17.90/Editor/AppsFlyerDependencies.xml), [v6.17.91](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/blob/v6.17.91/Editor/AppsFlyerDependencies.xml).

---  
## <a id="new-in-6171">     🎉 New in 6.17.1 - Purchase Connector Integration 
- Starting from version 6.17.1, the **Purchase Connector is now integrated directly into the main AppsFlyer Unity plugin**. You no longer need to download, import, or maintain a separate Purchase Connector package.
- If you were previously using the standalone Purchase Connector from a separate repository, simply remove any references to `using AppsFlyerConnector;` from your codebase, as its functionality is now included in the main plugin under the `AppsFlyerSDK` namespace.
- The Purchase Connector now supports **StoreKit 2** for iOS 15+ alongside the existing StoreKit 1 support.
- For detailed migration instructions and new features, see our [Purchase Connector documentation](/docs/purchase-connector.md).
- **Android + AGP 9**: `com.appsflyer:purchase-connector` and `com.appsflyer:af-android-sdk` share the manifest package `com.appsflyer`. AGP 8.x only logs a warning (`Namespace 'com.appsflyer' is used in multiple modules and/or libraries`), but AGP 9.0 changed the default of `android.uniquePackageNames` to `true`, which turns it into a build error. The plugin handles this for you: at build time it adds `android.uniquePackageNames=false` to the generated `gradle.properties`, unless your project already sets that property. To opt out, add the scripting define symbol `APPSFLYER_DISABLE_UNIQUE_PACKAGE_NAMES_FIX` and set the property yourself in `Assets/Plugins/Android/gradleTemplate.properties` (enable **Custom Gradle Properties Template** in Player Settings > Publishing Settings).

---
## <a id="breaking-changes-6175">     ❗❗ Breaking changes when updating to 6.17.5 ❗❗
- **In-App Purchase Validation API Changes**: The `validateAndSendInAppPurchase` method signatures have been updated for better type safety and cleaner code.
- **V2 Methods (Recommended)**: New overloads using structured data classes (`AFPurchaseDetailsAndroid`/`AFSDKPurchaseDetailsIOS`) are now the recommended approach.
- **Legacy Methods (Deprecated)**: The old string-based parameter methods are now deprecated but maintained for backward compatibility.
- **Migration Required**: If you're using the old `validateAndSendInAppPurchase` methods, consider migrating to the V2 versions for better maintainability.
- For detailed API documentation and migration examples, see our [API reference](/docs/API.md).

---  
## <a id="breaking-changes">     ❗❗ Breaking changes when updating to 6.12.20 ❗❗
- Starting from version 6.12.20, we have changed the way we distribute the plugin via UPM. The UPM branches will no longer hold a dependency for `com.google.external-dependency-manager` as it was proved to cause issues in different versions of Unity - to be clear, this dependency is still required to utilize our plugin, we just can't distribute the plugin with it in UPM form as the EDM4U dependency is [not available via UPM for quite a while already](https://github.com/googlesamples/unity-jar-resolver/issues/434#issuecomment-827028132) but is still available via `.unitypackage` or `.tgz` files, if you use UPM to fetch our plugin - [please download a suitable version of EDM4U](https://github.com/googlesamples/unity-jar-resolver) so you will be able to resolve the dependencies, or opt for [an installation without EDM4U](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/blob/master/docs/Installation.md#installation-without-unity-jar-resolver).
---  

## <a id="breaking-changes">     ❗❗ Breaking changes when updating to 6.6.0 ❗❗
- Starting version 6.6.0, there is no more need to differentiate between iOS and Android APIs. All APIs must be called with `AppsFlyer` class (even if the API is only iOS or Android).
- Please take into consideration that since version 6.6.0, most of the APIs require `initSDK` to be called prior to using them, and since version 6.10.10 only a handful of APIs will properly work when called prior to initialization: `setIsDebug`, `setCurrencyCode`, `setHost`, `disableSKAdNetwork`.

Example:

Before 6.6.0:
```c#
#if UNITY_IOS && !UNITY_EDITOR
    AppsFlyeriOS.waitForATTUserAuthorizationWithTimeoutInterval(60);
#endif
```
---

After 6.6.0:
```c#
#if UNITY_IOS && !UNITY_EDITOR
    AppsFlyer.waitForATTUserAuthorizationWithTimeoutInterval(60);
#endif
```
---

## <a id="strict-mode"> Strict Mode
The plugin supports a Strict Mode which completely removes the IDFA collection functionality and AdSupport framework dependencies.
Use the Strict Mode when developing apps for kids, for example.
More information about how to install the Strict Mode is available [here](/docs/Installation.md).


### <a id="init-sdk-deeplink"> AD_ID permission for Android

In v6.8.0 of the AppsFlyer SDK, we added the normal permission com.google.android.gms.permission.AD_ID to the SDK's AndroidManifest, to allow the SDK to collect the Android Advertising ID on apps targeting API 33. If your app is targeting children, you need to revoke this permission to comply with Google's Data policy. You can read more about it [here](https://dev.appsflyer.com/hc/docs/install-android-sdk#the-ad_id-permission).



 ---
## <a id="plugin-build-for"> 🚀 Getting Started
- [Installation](/docs/Installation.md)
- [Integration](/docs/BasicIntegration.md)
- [Test integration](/docs/Testing.md)
- [In-app events](/docs/InAppEvents.md)
- [Send Consent for DMA Compliance](/docs/DMAConsent.md)
- [Uninstall measurement](/docs/UninstallMeasurement.md)
## <a id="plugin-build-for"> 💰 Purchase Connector
- [Purchase Connector (ROI360)](/docs/purchase-connector.md)
## <a id="plugin-build-for"> 🔗 Deep Linking
- [Integration](/docs/DeepLinkIntegrate.md)
- [Unified Deep Link (UDL)](/docs/UnifiedDeepLink.md)
- [User invite](/docs/UserInvite.md)
## <a id="plugin-build-for"> 🧪 Sample App
- [ButterFlyer](https://github.com/AppsFlyerSDK/appsflyer-unity-sample-app)

----  
### [API reference](/docs/API.md)    
### [Troubleshooting](/docs/Troubleshooting.md)



