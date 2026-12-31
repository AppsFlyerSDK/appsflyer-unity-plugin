# Versions

## v7.1.0
* **Change:** RPC schema 1.3.1 (was 1.0.6), the same schema as the Cocos2d-x and Unreal 7.1.0 plugins.
* **New:** `disableAutomaticDeferredDeepLink()` and `performDeferredDeepLinking()` (deferred deep link hold). Call
  `disableAutomaticDeferredDeepLink()` before `init()`; call `performDeferredDeepLinking()` when the app is ready (for
  example after consent). Apps that call neither keep the automatic behavior.
* **New:** `MediationNetwork.GoogleAdManager` and `MediationNetwork.CloudX`.
* **Fix:** `logAdRevenue` sends the iOS wire names for `MediationNetwork.Custom` (`custom`) and
  `MediationNetwork.DirectMonetization` (`directmonetization`) on iOS. It used to send the Android names on both platforms.
  A null `AFAdRevenueData` is no longer sent (it was rejected by native); an unknown network falls back to custom.
* **Change (Android):** Purchase Connector 2.4.0 with **Google Play Billing Library 9**. Apps that use Purchase Connector
  need Unity IAP 5.4+ (Billing 9.0.0). Unity IAP 5.0-5.3 (Billing 8) are not supported.
* **Change (Android):** Minimum API Level is now **23** (was 21). Purchase Connector 2.4.0 sets `minSdkVersion` 23 and
  the plugin always declares it, so apps below 23 fail the manifest merge even if they don't use Purchase Connector.
* **Change (Android):** AppsFlyer Android artifacts come from `https://art.af-sdk.io/android/maven/` (no longer Maven
  Central). `AppsFlyerDependencies.xml` declares the repository for EDM4U.
* **Change (iOS):** CocoaPods is no longer supported. AppsFlyerFramework, AppsFlyerRPC and PurchaseConnector 7.1.0 are
  Swift Package Manager only. Keep EDM4U's "Use Swift Package Manager" setting on (EDM4U 1.2.187+); with it off,
  `pod install` fails. Projects that can't use SPM stay on 7.0.42.
* **Fix (DELIVERY-139830):** The iOS post-build step no longer lowers `IPHONEOS_DEPLOYMENT_TARGET`. It parsed the
  target with the machine's culture, so on comma-decimal locales (e.g. pl-PL) "15.0" failed to parse and was replaced
  with 13.0, which Xcode 27.3+ rejects. The target is now parsed culture-independently (also accepts "12.4.1"), checked
  per build config, and only raised when it is below 13.0. An empty or unreadable value is left unchanged with a warning.
* **Change (DELIVERY-137011):** The Android Unity bridge (`AppsFlyerRPCBridge`, `PurchaseRevenueBridge`,
  `AppsFlyerAndroidWrapper`) ships inside the package as a pre-built AAR, `Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar`.
  CI builds it from `android-unity-wrapper/unitywrapper` (same code and Gradle setup as before; only the Maven publish
  setup is removed). The `com.appsflyer:unity-wrapper` Maven artifact is removed
  from `AppsFlyerDependencies.xml` and is no longer published. Class names and the C# API are unchanged.
* New `AppsFlyerStaleWrapperCheck` fails the Android build with a clear message if
  `com.appsflyer:unity-wrapper` is still declared in the generated Gradle project or a `unity-wrapper*.aar` is present.
* Keep `com.appsflyer:purchase-connector` in `AppsFlyerDependencies.xml`. The bridge AAR does not bundle it;
  without it at runtime, Purchase Connector calls log an `[AppsFlyer]` warning and do nothing.
* `com.appsflyer:af-android-sdk` is now pinned in `AppsFlyerDependencies.xml` (7.1.0, same as the bridge). It used to be
  raised through the unity-wrapper's BOM.
* Release pipeline: the Maven publish/validate jobs are replaced by RC-BRIDGE-SOURCE (unit tests + AAR build). The AAR
  passes to the package job as a workflow artifact.

* Update af-android-plugin-bridge version - 7.1.0
* Update AppsFlyerRPC version - 7.1.0
* Update iOS Purchase Connector version - 7.1.0
* Update Android Purchase Connector version - 2.4.0
* Strict Mode iOS: the strict package moves from CocoaPods-only to Swift Package Manager (`AppsFlyerFramework-Strict` / `AppsFlyerLib-Strict`, `AppsFlyerRPCStrict` and `PurchaseConnector-Strict`), because the 7.1.0 iOS SDKs are SPM-only. The iOS Purchase Connector stays available in strict mode.

* Unity plugin version - 7.1.0-rc1
## v7.0.42
* **Fix (DELIVERY-137580):** Android Purchase Connector is enabled again. `com.appsflyer:purchase-connector:2.3.0`
  had been commented out in `AppsFlyerDependencies.xml` because of a manifest-package collision with
  `af-android-sdk` (both `com.appsflyer`), so Purchase Connector calls on Android were no-ops. AGP 8.x
  only warns about the collision; AGP 9+ fails the build unless `android.uniquePackageNames=false` is set.
  The plugin now adds `android.uniquePackageNames=false` to the generated `gradle.properties` at build
  time (new `AppsFlyerGradlePropertiesProcessor`), unless the project already sets the property. Define
  `APPSFLYER_DISABLE_UNIQUE_PACKAGE_NAMES_FIX` to opt out (see README).
  Purchase Connector requires the app to provide Google Play Billing Library 8.x (e.g. Unity IAP 5.x);
  Billing 7 / Unity IAP 4.x is not supported. Apps that don't call `AppsFlyerPurchaseConnector` are
  unaffected.

* Update af-android-plugin-bridge version - 7.0.13
* Update AppsFlyerRPC version - 7.0.41
* Update Android unity-wrapper version - 7.0.16
* Update iOS Purchase Connector version - 7.0.4
* Update Android Purchase Connector version - 2.3.0
* Unity plugin version - 7.0.42
## v7.0.41
* **Fix (DELIVERY-135217):** `AFMiniJSON` formatted and parsed numbers using the device's current
  culture. On comma-decimal locales (e.g. `vi-VN`, `de-DE`, `fr-FR`, `ru-RU`) RPC requests carried
  `"revenue":0,0123`, which is invalid JSON, and the native RPC bridge rejected them. As a result,
  `logAdRevenue` and `logLocation` were silently dropped on Android and iOS, along with any request
  carrying float/double/decimal values (e.g. numeric values in `handlePushNotifications` payloads,
  Purchase Connector additional parameters). Numbers are now always serialized and parsed with
  `CultureInfo.InvariantCulture`.
* **Fix:** parsing payloads from native (conversion data, deep link data, `validateAndLogInAppPurchase`
  results, `CallbackStringToDictionary`) silently corrupted fractional values on comma-decimal locales
  (`0.5` → `5` or `0`). Numbers with an exponent (`1E-05`) were parsed as `0`, and so were integers
  beyond the `long` range. They are now parsed as `double`.
* **Fix:** `DeepLinkEventsArgs` getters (`getDeepLinkValue`, `getMediaSource`, ...) formatted numeric
  values with the current culture (`0.5` → `"0,5"`). They now use the invariant culture.
* **Behavior change:** `NaN` and `±Infinity` have no JSON representation and are now serialized as `0`
  (previously they produced invalid JSON). For example, `logAdRevenue` with a `NaN` revenue is sent
  with `revenue = 0` on both platforms.
* **Behavior change:** parsed numbers that have an exponent, or that are integers beyond the `long`
  range, are now returned as `double` instead of `long` `0`.

* Update af-android-plugin-bridge version - 7.0.13
* Update AppsFlyerRPC version - 7.0.41
* Update Android unity-wrapper version - 7.0.16
* Update iOS Purchase Connector version - 7.0.4
* Update Android Purchase Connector version - 2.3.0
* Unity plugin version - 7.0.41
## v7.0.4
* Update af-android-plugin-bridge version - 7.0.13
* Update AppsFlyerRPC version - 7.0.41
* Update Android unity-wrapper version - 7.0.16
* Update iOS Purchase Connector version - 7.0.4
* Update Android Purchase Connector version - 2.3.0
* Unity plugin version - 7.0.4


## v7.0.3
* **Fix:** Universal Links (OneLink) opened while the app builds with Unity's `UIScene`-based
  iOS export (`UnityScene`/`UIApplicationSceneManifest`, shipping since 6000.x/2022.3.72f1+)
  were silently misrouted through the SDK's legacy custom-URL-scheme entry point
  (`handleOpenURL:sourceApplication:withAnnotation:`) instead of the OneLink-specific
  `continueUserActivity:restorationHandler:`, for both cold and warm launches. Added
  `Assets/AppsFlyer/Plugins/iOS/AppsFlyer+UnityScene.m`, a scene-lifecycle counterpart to the
  existing `AppsFlyer+AppController.m`/`AppsFlyerAppController.mm` bridge, so Universal Links are
  routed correctly on scene-based exports without double-dispatching or affecting custom-URL-scheme
  deep links, which are unaffected and keep working as before. Pre-scene Unity exports are
  unaffected (existing `UnityAppController`-swizzle path keeps serving them).
* **Fix:** `AppsFlyerRPCClient.ParseResponse` threw `AppsFlyerRPCException(-1, "Unknown RPC error")`
  on every successful response when the native side returned an explicit `"error":null` key
  (present but null) instead of omitting the key entirely - iOS does this on success. The check
  only tested for key presence (`ContainsKey("error")`), not whether the value was non-null.

* Update af-android-plugin-bridge version - 7.0.13
* Update AppsFlyerRPC version - 7.0.13
* Update Android unity-wrapper version - 7.0.15
* Update iOS Purchase Connector version - 7.0.2
* Unity plugin version - 7.0.3
## v7.0.2
* **RPC bridge migration:** the C#/native bridge was migrated from per-method
  AndroidJavaClass/DllImport calls to a JSON-RPC transport (see
  `Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`).
* **Breaking:** `initSDK`→`init`, `startSDK`→`start`, `stopSDK`→`stop`, `isSDKStopped`→`isStopped`,
  `getAppsFlyerId`→`getAppsFlyerUID`. Most of the public API is now `async Awaitable`/`Awaitable<T>`.
  No backward-compatible aliases — see [Breaking changes](/README.md#breaking-changes-7xx).
* **Breaking:** removed the obsolete `AppsFlyerConsent.ForGDPRUser(...)`/`ForNonGDPRUser()`
  factory methods. Use `new AppsFlyerConsent(isUserSubjectToGDPR:, hasConsentForDataUsage:,
  hasConsentForAdsPersonalization:, hasConsentForAdStorage:)` instead.
* **Breaking:** removed `waitForATTUserAuthorizationWithTimeoutInterval`. There is no plugin
  replacement — request ATT authorization yourself and delay `start()` until it resolves; see
  `RequestATTThenStart()` in `test-app/Assets/Scripts/QATestScript.cs` for a reference
  implementation.
* **Breaking:** removed the obsolete `setSharingFilterForAllPartners()` and `setSharingFilter(params
  string[])`. Use `setSharingFilterForPartners("all")` / `setSharingFilterForPartners(partners)`
  instead.
* **Breaking:** starting with 7.0.x, the `AppsFlyerObject.prefab` UI-based setup (and its
  `AppsFlyerObjectScript.cs`/`AppsFlyerObjectEditor.cs`) has been removed. Initialize the SDK
  manually instead — see [Manual integration](/docs/BasicIntegration.md#manual-integration).
* **New:** session-ready listener API — `OnSessionReady`, `registerSessionReadyListener()`,
  `unregisterSessionReadyListener()`, `isSessionReady()` — to defer `start()` until the native
  SDK reports session readiness.
* **New:** getters that need a return value (`getSdkVersion`, `getAppsFlyerUID`, `isSessionReady`,
  `isStopped`, `getOutOfStore`, `isPreInstalledApp`, `getAttributionId`, `getHostName`,
  `getHostPrefix`, and others) are `async Awaitable<T>` so native round-trips don't block Unity's
  main thread.
* **New:** `start(bool awaitResponse = false)` and `logEvent(eventName, eventValues, bool
  awaitResponse = false)` accept an optional `awaitResponse` flag — matching the schema's
  `awaitResponse` RPC parameter — so the returned `Awaitable` can wait for the actual server
  round trip instead of resolving as soon as the call is dispatched to native.
* **Minimum supported Unity version raised to 2023.1** (from 2019.4), required for
  `Awaitable`/`Awaitable<T>`.
* **EDM4U updated to 1.2.187** (from 1.2.183) — earlier 1.2.x releases mis-resolve the new iOS
  Swift Package Manager dependency (`AppsFlyerRPC`).
* Update Android SDK plugin bridge version - `af-android-plugin-bridge:7.0.12`
* iOS deep-link delivery (cold-start URL schemes and Universal Links) reworked — see
  [`docs/adr/0001-ios-deep-link-delivery-architecture.md`](/docs/adr/0001-ios-deep-link-delivery-architecture.md).
* **New (Android only):** `setImeiData(imei)`, `setOaidData(oaid)`, `setAndroidIdData(androidId)` —
  explicitly send device IMEI/OAID/Android ID to AppsFlyer. Added alongside the
  `af-android-plugin-bridge:7.0.13` bump, which fixes a regression where these three RPC methods
  were missing from the plugin bridge's RPC schema. See
  [`docs/API.md`](/docs/API.md#setimeidata) and [`Android-RPC-Mapping.md`](/Android-RPC-Mapping.md).
* RPC schema (`Assets/AppsFlyer/appsflyer-plugins-rpc-schema.json`) updated to `1.2.0` (from
  `1.0.6`).
* Update Android unity-wrapper version - 7.0.14
* Unity plugin version - 7.0.2


* Update af-android-plugin-bridge version - 7.0.13
* Update AppsFlyerRPC version - 7.0.13
* Update Android unity-wrapper version - 7.0.15
* Update iOS Purchase Connector version - 7.0.2
* Update Android Purchase Connector version - 2.3.0
* Unity plugin version - 7.0.2
## v6.17.900
* Update Android SDK version - 6.17.6
* Update iOS SDK version - 6.17.9
* Update iOS Purchase Connector version - 6.17.9
* Update Android unity-wrapper version - 6.17.900
* Update Android Purchase Connector version - 2.1.2
* Unity plugin version - 6.17.900


## v6.18.1
* Update Android SDK version - 6.18.1
* Update iOS SDK version - 6.18.1
* Update iOS Purchase Connector version - 6.18.2
* Update Android unity-wrapper version - 6.18.1
* Unity plugin version - 6.18.1


## v6.18.0
* **Single plugin line:** Purchase Connector remains in the main package; Android uses **Google Play Billing Library 8.0.0** only (no separate v7 plugin variant for 6.18.x).
* **Android:** `unity-wrapper` and Purchase Connector target Billing Library 8 (`billing:8.0.0`). Requires Unity IAP 5.x if you use Unity Purchasing.
* **Breaking change for Billing v7 users:** Migrate to Billing v8 before upgrading from 6.17.x. Stay on **`v6.17.90`** (Billing v7) or **`v6.17.91`** (Billing v8) if you are not ready.

* Update Android SDK version - 6.18.0
* Update iOS SDK version - 6.18.0
* Update iOS Purchase Connector version - 6.18.0
* Update Android unity-wrapper version - 6.18.01
* Unity plugin version - 6.18.0
* Unity plugin version - 6.18.0
## v6.17.91
* Update Android unity-wrapper to Billing Library 8 (billing:8.0.0)

## v6.17.90
* Update Android SDK version - 6.17.6
* Update iOS SDK version - 6.17.9
* Update iOS Purchase Connector version - 6.17.9
* Two unity-wrapper variants published:
  * v6.17.90 — Billing Library 7 (billing:5.2.0)
  * v6.17.91 — Billing Library 8 (billing:8.0.0)
* Update appsflyer_logo

## v6.17.81
* Update Android Purchase Connector version - 2.2.0

## v6.17.80
* Update Android SDK version - 6.17.5
* Update Android Purchase Connector version - 2.1.2
* Update iOS SDK version - 6.17.8
* Update iOS Purchase Connector version - 6.17.8

## v6.17.72
* Use Android Purchase Connector version - 2.1.1

## v6.17.71
* Use Android Purchase Connector version - 2.1.0
  
## v6.17.7
* Update iOS SDK version - 6.17.7
* Update iOS Purchase Connector version - 6.17.7
* Update Android Purchase Connector version - 2.2.0

## v6.17.5
* Update iOS SDK version - 6.17.5
* Update iOS Purchase Connector version - 6.17.5
* Update Android SDK ersion - 6.17.3
* Validate and log API changes.

## v6.17.1
* Purchase Connector support.
* Update iOS SDK version - 6.17.1
* Update Android SDK ersion - 6.17.0

## v6.16.21
* Bug fix - AppsflyerConsent - nonGDPR init

## v6.16.2
* Update iOS SDK version - 6.16.2
* Update Android SDK version - 6.16.2
* Update AppsflyerConsent object and methods + deprecation of old methods

## v6.16.0
* Update iOS SDK version - 6.16.0
* Update Android SDK version - 6.16.0

## v6.15.3
* Fix logAdRevenue - revenue value will not be rounded

## v6.15.2
* Update iOS SDK version - 6.15.2

## v6.15.1
* Update iOS SDK version - 6.15.1
* Update Android SDK version - 6.15.0
* Added new iOS and Android API `logAdRevenue`

## v6.14.5
* Update iOS SDK version - 6.14.5

## v6.14.4
* Update iOS SDK version - 6.14.4
* Update Android SDK version - 6.14.2

## v6.14.3
* Update iOS SDK version - 6.14.3
* Update Android SDK version - 6.14.0
* Added new version of iOS and Android API `validateAndSendInAppPurchase`
(This API is currently in closed beta. Please contact AppsFlyer before using it).
* Android Huawei install referrer update - [huawei-install-referrer](https://dev.appsflyer.com/hc/docs/install-android-sdk#huawei-install-referrer)


## v6.14.0
* Update iOS SDK version - 6.14.0
* iOS Privacy Manifest support, [for more information about privacy manifest](https://support.appsflyer.com/hc/en-us/articles/21677433322641-Privacy-Manifest)
* Xcode 15.3 bug fix

## v6.13.10
* Update iOS SDK version - 6.13.1

## v6.13.0
* Update iOS SDK version - 6.13.0
* Update Android SDK version - 6.13.0
* Added new iOS and Android API `setDeepLinkTimeout`
* Added new iOS and Android API `enableTCFDataCollection`
* Added new iOS and Android API `setConsentData`

## v6.12.22
* Update EDM4U - 1.2.177
* Fix AFUnityUtils import

## v6.12.21
* Update iOS SDK version - 6.12.2

## v6.12.20
* Update iOS SDK version - 6.12.1
* Update Android SDK version - 6.12.2
* UPM distribution change, [see breaking changes](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin/tree/development#------breaking-changes-when-updating-to-61220-).
* Added new iOS API `disableIDFVCollection`

## v6.12.10
* Update iOS SDK version - 6.12.0
* Update Android SDK version - 6.12.1

## v6.10.30
* Update iOS SDK version - 6.10.1
* Update Android SDK version - 6.10.3

## v6.10.10
* Update iOS SDK version - 6.10.0
* Update Android SDK version - 6.10.1
* Fix NullReferenceException when not using Request Listeners with UWP
* Align `setHost`, `disableSKAdNetwork` and `setCurrencyCode` to work if called prior to `initSdk`

## v6.9.4
* Update iOS SDK version - 6.9.1
* Update Android SDK version - 6.9.4
* Fix appsflyer logo on prefab
* Fix attributeAndOpenStore issue on Android

## v6.8.5
* Fix setHost API for iOS

## v6.8.4
* Fix package

## v6.8.3
* Fix android issue
* Fix in-app callback issue

## v6.8.2
* Fix dependency for strict mode

## v6.8.1
* Update iOS SDK version - 6.8.1
* Update Android SDK version - 6.8.0
* Added new Android API `setDisableNetworkData`

## v6.6.0
* Update iOS SDK version - 6.6.0
* Update Android SDK version - 6.6.0
* add new API setPartnerData
* Beta support for MacOS

## v6.5.4
* Update iOS SDK version - 6.5.4
* Update Android SDK version - 6.5.4

## v6.5.3
* Additional solution for Swizzling using macroprocessor

## v6.5.2
* Update iOS SDK version - 6.5.2
* Update Android SDK version - 6.5.2

## v6.4.41
* Fix issue with deep linking
* `getAppsFlyerUID` support for uwp

## v6.4.4
* Update iOS SDK version - 6.4.4
* Update Android SDK version - 6.4.3
* Fixed issue with deep linking

## v6.4.1
* Update iOS SDK version - 6.4.1
* Update Android SDK version - 6.4.1
* Fixed a bug causing a crash in Unity apps

## v6.4.0
* Update iOS SDK version - 6.4.0
* Update Android SDK version - 6.4.0
* new API `setSharingFilterForPartners`
* Deprecated API `setSharingFilterForAllPartners` and `setSharingFilter`
* Android Target API updated to 30

## v6.3.5
* Update iOS SDK version - 6.3.5
* Fix issue with Facebook login
* Fix issue with uwp

## v6.3.2
* Update iOS SDK version - 6.3.2
* Update Android SDK version - 6.3.2
* new Android API `setDisableAdvertisingIdentifiers`

## v6.3.1
* Update iOS SDK version - 6.3.1


## v6.3.0
* Support for UWP
* Update iOS SDK version - 6.3.0
* Update Android SDK version - 6.3.0

## v6.2.63
* fix swizzling DDL

## v6.2.62

* fix setOneLinkCustomDomains API
* fix swizzling

## v6.2.61

* Fix android dependency

## v6.2.6

* Update iOS SDK version - 6.2.6
* Update Android SDK version - 6.2.3

## v6.2.5

* Update iOS SDK version - 6.2.5
* Deprecated setShouldCollectDeviceName
* AttributionObject to handle DeepLink

## v6.2.41

* Fix Skad issue

## v6.2.4

* RD-59026 - iOS SDK Version - 6.2.4

## v6.2.3

* RD-54266 - iOS SDK Version - 6.2.3

## v6.2.2

* RD-54266 - iOS SDK Version - 6.2.2
* RD-54266 - Android SDK Version - 6.2.0

## v6.2.0

* RD-55161 - Fixed don't call start before startSDK() (iOS) 
* RD-55566 - Fix onAppOpenAttribution called from kill for swizziling class (iOS)
* RD-45032 - Send reponse code in Purchase Validation Error (iOS) 
* RD-54266 - iOS SDK Version - 6.2.0
* RD-54266 - Android SDK Version - 6.1.4

## v6.1.4

* RD-55566 - Fix onAppOpenAttribution called from kill

## v6.1.3

* RD-50954 - Added Unified Deep Linking API
* RD-54264 - Added addPushNotificationDeepLinkPath api for iOS & Android
* RD-54266 - iOS SDK Version - 6.1.3
* RD-54266 - Android SDK Version - 6.1.3

## v6.1.0

* iOS SDK Version - 6.1.1
* Android SDK Version - 6.1.0
* Added onRequestResponse and onInAppResponse events.

## v6.0.7

* RD-49435 - ios swizzle options fix
* iOS SDK Version - 6.0.7


## v6.0.6

* RD-48888 - continueUserActivity remove super call
* RD-48915 - AppsFlyer+AppController update to lastest version

## v6.0.5

* iOS SDK Version - 6.0.5


## 6.0.3

* RD-44538 - empty game object fix
* Added disableSKAdNetwork api
* Added waitForATTUserAuthorizationWithTimeoutInterval api
* Update android [installreferrer](https://mvnrepository.com/artifact/com.android.installreferrer/installreferrer) to 2.1 
* Android SDK Version - 5.4.3
* iOS SDK Version - 6.0.3


## 5.4.2

* RD-43178 - added setSharingFilterForAllPartners() api
* RD-43178 - added setSharingFilter(params string[] partners) api
* RD-42761 - fix validateAndSendInAppPurchase callback on iOS

## 5.4.1

* RD-40404 - add additional params for recordCrossPromoteImpression api (ios & android)
* RD-42760 - add setPhoneNumber api (ios & android)
* RD-42761 - fix validateAndSendInAppPurchase callback on iOS

* Android SDK Version - 5.4.1
* iOS SDK Version     - 5.4.1

## 5.3.1

* RD-39294 - add super call from continueUserActivity
* RD-39255 - make IAppsFlyerConversionData public	
* RD-39254 - add setCollectOaid api (android)
* RD-39216 - add handleOpenUrl api (iOS)


## 5.3.0

* Android SDK Version - 5.3.0
* iOS SDK Version.    - 5.3.0
* Prefab fix for unity 2018.2.21f

## 5.2.1

* RD-37433 - Fix for 'duplicate symbol '__sendEvent' issue

## 5.2.0


* Android SDK Version - 5.2.0
* iOS SDK Version.    - 5.2.0

Changes and fixes: 
 - New plugin with breaking changes. Please see migration doc with details.

