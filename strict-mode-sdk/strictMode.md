## Strict Mode SDK


* Use the [strict mode SDK](https://support.appsflyer.com/hc/en-us/articles/360001422989-User-opt-in-opt-out-in-the-AppsFlyer-SDK#strict-mode-sdk) to completely remove IDFA collection functionality and AdSupport framework dependencies (for example, when developing apps for kids).
* [Strict mode](https://support.appsflyer.com/hc/en-us/articles/207032066-iOS-SDK-V6-X-integration-guide-for-developers#integration-strict-mode-sdk) SDK used pod `pod 'AppsFlyerFramework/Strict','6.1.3'`
* As of 7.x, `disableAdvertisingIdentifier` and `waitForATTUserAuthorizationWithTimeoutInterval` were removed from the public API entirely (regular and strict alike) as part of the RPC bridge rewrite, so they're no longer strict-mode-specific.
* To implement strict mode use the appsflyer-unity-plugin-\*.\*.\*-strict-mode.unitypackage
* From 7.1.0 the strict-mode package resolves iOS dependencies via **Swift Package Manager** (the 7.1.0 iOS SDKs are SPM-only). `deploy/strict_mode_build_package.sh` swaps the SPM packages to `AppsFlyerFramework-Strict` (`AppsFlyerLib-Strict`, a static xcframework) and `AppsFlyerRPCStrict`, renames the matching `iosPods` to `AppsFlyerFramework/Strict` and `AppsFlyerRPC/Strict`, and turns off dynamic framework embedding in `AppsFlyerPostBuildProcessor`.
* The iOS Purchase Connector is not part of the 7.1.0 strict-mode package. `PurchaseConnector-Dynamic` needs the dynamic `AppsFlyerLib.framework`, and the `PurchaseConnector` SPM product depends on the regular `AppsFlyerFramework-Static`. Android Purchase Connector is unchanged.
* 6.x to 7.0.x strict-mode packages were CocoaPods-only (`/Strict` subspecs).