---
title: Installation
category: 5f9705393c689a065c409b23
parentDoc: 6370c9e2441a4504d6bca3bd
order: 0
hnameden: false
---

# Adding appsflyer-unity-plugin to your project

## Requirements

- **Unity 2023.1 or newer** (raised from 2019.4). This is required for `Awaitable`/`Awaitable<T>`
  support, which the RPC bridge's public API (`init`, `start`, and most other methods) relies on
  — see [Breaking changes](/README.md#breaking-changes-7xx). If you're on an older Unity version,
  stay on the last plugin release that supported Unity 2019.4.
- **The External Dependency Manager for Unity (EDM4U) 1.2.187 or newer.** Earlier 1.2.x releases
  (e.g. 1.2.183) are known to mis-resolve this plugin's iOS Swift Package Manager dependencies
  (`AppsFlyerRPC`, introduced with the RPC bridge). If you're bundling EDM4U yourself rather than
  via the `.unitypackage`, update to at least 1.2.187 from the
  [unity-jar-resolver releases](https://github.com/googlesamples/unity-jar-resolver/releases).
- **iOS: Swift Package Manager (SPM) on.** From 7.1.0 the iOS SDKs are SPM-only and CocoaPods is not
  supported. Turn on **Assets > External Dependency Manager > iOS Resolver > Settings > "Use Swift
  Package Manager for iOS Cocoapod dependencies"**. With it off, `pod install` fails (see
  [Troubleshooting](/docs/Troubleshooting.md#ios-pod-install-fails-on-710)). If your project can't
  use SPM, stay on 7.0.42.

## Adding the SDK to your project

In order to add the plugin to your project, you can either add the *unitypackage* **or** use *Unity Package Manager*. 
- [Installation adding the unitypackage](#using-unitypackage)
- [Installation using Unity Package Manager](#using-unity-package-manager)

**Note:**  The plugin is built with [The External Dependency Manager for Unity](https://github.com/googlesamples/unity-jar-resolver) (EDM4U) (formerly Play Services Resolver / Jar Resolver)
* The External Dependency Manager for Unity is distributed with the `appsflyer-unity-plugin` by default.
* This will ease the integration process, by resolving dependency conflicts between your plugin and other plugins in your project.
* Adding the `appsflyer-unity-plugin.v*.unitypackage` will automatically import all the assets required for both the AppsFlyer SDK and the External Dependency Manager for Unity.

## Using unitypackage
1. Clone / download the [plugin repository](https://github.com/AppsFlyerSDK/appsflyer-unity-plugin).
2. [Import](https://docs.unity3d.com/Manual/AssetPackages.html) the `appsflyer-unity-plugin-*.unitypackage` or `appsflyer-unity-plugin-strict-mode.*.unitypackage` file from the `strict-mode-sdk` folder for the Strict version of the plugin, into your Unity project.
3. Go to Assets >> Import Package >> Custom Package.
4. Select the `appsflyer-unity-plugin-*.unitypackage` file or the `appsflyer-unity-plugin-strict-mode.*.unitypackage` file from the `strict-mode-sdk` folder for the Strict version of the plugin.

**Note:** If you do not wish to include [The External Dependency Manager for Unity](https://github.com/googlesamples/unity-jar-resolver), refer to the steps of this [installation](#installation-without-unity-jar-resolver).

**Note:** From 7.1.0 the Strict Mode package resolves its iOS dependencies via **Swift Package Manager**, like the regular plugin, because the 7.1.0 iOS SDKs are not published to CocoaPods. Enable "Use Swift Package Manager for iOS Cocoapod dependencies" (Assets > External Dependency Manager > iOS Resolver > Settings). The package uses `AppsFlyerFramework-Strict` (`AppsFlyerLib-Strict`), `AppsFlyerRPCStrict` and `PurchaseConnector-Strict`.

## Using Unity Package Manager

1. Follow Google's [guide](https://developers.google.com/unity/instructions) in order to integrate UPM (Unity Package Manager).
**Note:** If you do not wish to include [The External Dependency Manager for Unity](https://github.com/googlesamples/unity-jar-resolver), refer to steps 2 & 3 [here](#installation-without-unity-jar-resolver).


4. Add appsflyer-unity-plugin in the dependency :
Add this line for the latest version of the regular mode
```
 "appsflyer-unity-plugin": "https://github.com/AppsFlyerSDK/appsflyer-unity-plugin.git#upm"
```
 Or this line for latest version of the Strict mode :
```
 "appsflyer-unity-plugin": "https://github.com/AppsFlyerSDK/appsflyer-unity-plugin.git#Strict-upm"
```
**Note (Android):** From 7.1.0 the plugin needs Android Minimum API Level **23** or higher (Player Settings > Android > Minimum API Level), because Purchase Connector 2.4.0 sets `minSdkVersion` 23.

5. Download the [External Dependency Manager for Unity](https://github.com/googlesamples/unity-jar-resolver) to be able to resolve our Android / iOS dependencies.

**Note:** To choose an earlier version and not the latest, you can replace the `upm` or `Strict-upm` with the specific version, `v6.10.30` for the regular version of 6.10.30 or `Strict-v6.10.30` for the Strict version of 6.10.30.

---

# Installation without unity-jar-resolver
  
  * If you do not wish to include [The External Dependency Manager for Unity](https://github.com/googlesamples/unity-jar-resolver) then follow these steps:
  1. import `appsflyer-unity-plugin.v*.unitypackage` to your project but make sure to uncheck the `EDM4U` dependencies.
  <img src="https://user-images.githubusercontent.com/61788924/199495968-7aa911ed-27c4-4e5b-a496-3771d0405fd4.jpeg"  width="350">

  2. Download and add the required Android dependencies to the Assets/Plugins/Android folder:
      1. [AppsFlyer Android SDK](https://art.af-sdk.io/android/maven/com/appsflyer/af-android-sdk/7.1.0/af-android-sdk-7.1.0.aar)
      2. [AppsFlyer Android Plugin Bridge](https://art.af-sdk.io/android/maven/com/appsflyer/af-android-plugin-bridge/7.1.0/af-android-plugin-bridge-7.1.0.aar) (the Unity bridge itself ships in the package as AppsFlyerUnityBridge.aar)
      3. [AppsFlyer Purchase Connector](https://art.af-sdk.io/android/maven/com/appsflyer/purchase-connector/2.4.0/purchase-connector-2.4.0.aar) - needed only if you use Purchase Connector (without it, Purchase Connector calls log a warning and do nothing)
      4. [Kotlin standard library](https://repo1.maven.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.0.21/kotlin-stdlib-2.0.21.jar) - required by the plugin bridge
      5. [Google Installreferrer library](https://mvnrepository.com/artifact/com.android.installreferrer/installreferrer/2.1)
      6. [Google Play services ads identifier](https://maven.google.com/web/index.html#com.google.android.gms:play-services-ads-identifier:18.3.0) (`com.google.android.gms:play-services-ads-identifier:18.3.0`) - lets the SDK read the Google Advertising ID
      7. The transitive dependencies of these libraries (for example `af-android-sdk-base`). Installing with EDM4U resolves all of them for you, so it is the recommended way.
  3. Download and add the required iOS dependencies to the Assets/Plugins/iOS/AppsFlyer folder:
      1. [Download](https://github.com/AppsFlyerSDK/AppsFlyerFramework/releases/tag/7.1.0) the iOS SDK as a static library `AppsFlyerLib.xcframework.zip`
      2. Unzip the file you downloaded
      3. Drag & drop all the files into the `Assets/Plugins/iOS/AppsFlyer` folder
