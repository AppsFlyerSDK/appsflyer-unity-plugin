# Diagrams: Remove the unity-wrapper Maven artifact

Companion to [tech-design.md](tech-design.md). Each section shows **Before** (development @ c97b429, `unity-wrapper:7.0.16`) and **After**. Component names match the tech design.

Legend: dashed arrow = optional or build-time-only; `REMOVED` = does not exist after the change.

---

## 1. Dependency graph

What a customer's Android build depends on, and where each part comes from.

### Before

```mermaid
flowchart TB
    subgraph PKG["Unity package (Assets/AppsFlyer)"]
        CS["C# RPC client<br/>AppsFlyerRPCClient.cs"]
        CSPC["C# Purchase Connector<br/>AppsFlyerPurchaseConnector.cs"]
        DEPS["AppsFlyerDependencies.xml"]
    end

    subgraph MC["Maven Central"]
        WRAP["com.appsflyer:unity-wrapper:7.0.16<br/>AppsFlyerRPCBridge (Kotlin)<br/>PurchaseRevenueBridge (Kotlin)<br/>AppsFlyerAndroidWrapper (Java)"]
        BRIDGE["com.appsflyer:af-android-plugin-bridge:7.0.13"]
        SDK["com.appsflyer:af-android-sdk:7.0.1"]
        KT["kotlin-stdlib"]
        PC["com.appsflyer:purchase-connector:2.3.0<br/>(commented out in XML)"]
    end

    UNITY["Unity-generated Gradle<br/>unityLibrary + UnityPlayer"]

    DEPS -- "spec" --> WRAP
    DEPS -- "spec" --> BRIDGE
    WRAP -- "POM: implementation" --> BRIDGE
    WRAP -- "POM" --> KT
    BRIDGE -- "POM: compile" --> SDK
    BRIDGE -- "POM: compile" --> KT
    WRAP -. "compileOnly at wrapper build;<br/>missing at customer runtime" .-> PC
    WRAP -. "UnityPlayer: compileOnly classes.jar<br/>at wrapper build" .-> UNITY
    CS -- "AndroidJavaClass" --> WRAP
    CSPC -- "AndroidJavaClass / Proxy" --> WRAP
```

### After

```mermaid
flowchart TB
    subgraph PKG["Unity package (Assets/AppsFlyer)"]
        CS["C# RPC client"]
        CSPC["C# Purchase Connector"]
        DEPS["AppsFlyerDependencies.xml"]
        TOGGLE["Purchase Connector toggle (Editor)"]
        CHECK["Stale-wrapper build check (Editor)"]
        subgraph SRC["Plugins/Android (Java source)"]
            CORE["AppsFlyerRPCBridge.java"]
            subgraph PCDIR["PurchaseConnector/ (disabled by default)"]
                PRB["PurchaseRevenueBridge.java"]
                AAW["AppsFlyerAndroidWrapper.java"]
            end
        end
    end

    subgraph MC["Maven Central"]
        BRIDGE["af-android-plugin-bridge"]
        SDK["af-android-sdk"]
        KT["kotlin-stdlib"]
        PC["purchase-connector"]
        OLD["unity-wrapper<br/>REMOVED (no new versions)"]
    end

    UNITY["Unity-generated Gradle<br/>unityLibrary + UnityPlayer"]

    DEPS -- "spec" --> BRIDGE
    BRIDGE -- "POM: compile" --> SDK
    BRIDGE -- "POM: compile" --> KT
    CORE -- "compiled into" --> UNITY
    PCDIR -. "compiled into, only when enabled" .-> UNITY
    TOGGLE -. "enables PCDIR + adds spec" .-> PC
    CHECK -. "fails build if referenced" .-> OLD
    CS -- "AndroidJavaClass" --> CORE
    CSPC -- "AndroidJavaClass / Proxy" --> PCDIR
    CORE --> BRIDGE
```

**What changed:** the bridge code moves from a Maven artifact into the package. EDM4U resolves one fewer AppsFlyer artifact. Purchase Connector source is isolated so it cannot break a build when its dependency is absent.

---

## 2. Class diagram

Class names and static members stay the same. Only the language (Kotlin → Java) and the location change.

### Before

```mermaid
classDiagram
    direction LR
    class AppsFlyerRPCBridge {
        <<Kotlin object, unity-wrapper.aar>>
        -sHandler: AppsFlyerRpcHandler
        -sCallbackObjectName: String
        +init(callbackObjectName)$
        +fireJson(jsonRequest)$
        +executeJson(jsonRequest)$ String
        ~serializeError(id, code, message)$ String
        ~extractRequestId(json)$ String
        ~extractMethod(json)$ String
        ~serializeResponse(response, id)$ String
    }
    class PurchaseRevenueBridge {
        <<Kotlin object, unity-wrapper.aar>>
        -unityBridge: UnityPurchaseRevenueBridge
        +setUnityBridge(bridge)$
        +configurePurchaseClient(builder)$ Builder
    }
    class UnityPurchaseRevenueBridge {
        <<interface, nested in PurchaseRevenueBridge>>
        +getAdditionalParameters(productsJson, transactionsJson) String
    }
    class AppsFlyerAndroidWrapper {
        <<Java, unity-wrapper.aar>>
        +initPurchaseConnector(objectName, store)$
        +build()$
        +setIsSandbox(bool)$
        +setAutoLogSubscriptions(bool)$
        +setAutoLogInApps(bool)$
        +setPurchaseRevenueValidationListeners(bool)$
        +startObservingTransactions()$
        +stopObservingTransactions()$
    }
    class AppsFlyerRpcHandler {
        <<af-android-plugin-bridge>>
        +execute(json) RpcResponse
    }
    class UnityPlayer {
        <<Unity runtime>>
        +currentActivity$
        +UnitySendMessage(obj, method, msg)$
    }
    class PurchaseClient {
        <<purchase-connector>>
    }

    AppsFlyerRPCBridge --> AppsFlyerRpcHandler : owns one
    AppsFlyerRPCBridge ..> UnityPlayer : activity + events
    PurchaseRevenueBridge *-- UnityPurchaseRevenueBridge
    PurchaseRevenueBridge ..> PurchaseClient
    AppsFlyerAndroidWrapper ..> PurchaseClient
    AppsFlyerAndroidWrapper ..> PurchaseRevenueBridge
    AppsFlyerAndroidWrapper ..> UnityPlayer
```

### After

```mermaid
classDiagram
    direction LR
    class AppsFlyerRPCBridge {
        <<final Java class, Plugins/Android>>
        -sHandler: AppsFlyerRpcHandler
        -sCallbackObjectName: String
        -AppsFlyerRPCBridge()
        +init(callbackObjectName)$
        +fireJson(jsonRequest)$
        +executeJson(jsonRequest)$ String
        ~serializeError(id, code, message)$ String
        ~extractRequestId(json)$ String
        ~extractMethod(json)$ String
        ~serializeResponse(response, id)$ String
    }
    class PurchaseRevenueBridge {
        <<final Java class, Plugins/Android/PurchaseConnector>>
        -unityBridge: UnityPurchaseRevenueBridge
        +setUnityBridge(bridge)$
        +configurePurchaseClient(builder)$ Builder
    }
    class UnityPurchaseRevenueBridge {
        <<interface, nested in PurchaseRevenueBridge>>
        +getAdditionalParameters(productsJson, transactionsJson) String
    }
    class AppsFlyerAndroidWrapper {
        <<Java, Plugins/Android/PurchaseConnector>>
        +same public static members as before
    }
    class AppsFlyerRpcHandler {
        <<af-android-plugin-bridge>>
        +execute(json) RpcResponse
    }
    class UnityPlayer {
        <<Unity runtime, same Gradle module>>
    }
    class PurchaseClient {
        <<purchase-connector, only when toggle on>>
    }

    AppsFlyerRPCBridge --> AppsFlyerRpcHandler : owns one
    AppsFlyerRPCBridge ..> UnityPlayer
    PurchaseRevenueBridge *-- UnityPurchaseRevenueBridge
    PurchaseRevenueBridge ..> PurchaseClient
    AppsFlyerAndroidWrapper ..> PurchaseClient
    AppsFlyerAndroidWrapper ..> PurchaseRevenueBridge
    AppsFlyerAndroidWrapper ..> UnityPlayer
```

---

## 3. Customer build (build time)

### Before

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Customer developer
    participant U as Unity Editor
    participant EDM as EDM4U Android Resolver
    participant G as Gradle (unityLibrary)
    participant MC as Maven Central

    Dev->>U: Import AppsFlyer package
    U->>EDM: Read AppsFlyerDependencies.xml
    EDM->>G: Write mainTemplate.gradle:<br/>implementation unity-wrapper:7.0.16<br/>implementation af-android-plugin-bridge:7.0.13
    Dev->>U: Build Android
    U->>G: Generate Gradle project
    G->>MC: Download unity-wrapper.aar
    G->>MC: Download af-android-plugin-bridge, af-android-sdk, kotlin-stdlib
    G->>G: D8 / R8 merge AARs into APK
    G-->>U: APK
```

### After

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Customer developer
    participant U as Unity Editor
    participant EDM as EDM4U Android Resolver
    participant CHK as Stale-wrapper build check
    participant G as Gradle (unityLibrary)
    participant MC as Maven Central

    Dev->>U: Import AppsFlyer package
    U->>EDM: Read AppsFlyerDependencies.xml
    EDM->>G: Write mainTemplate.gradle:<br/>implementation af-android-plugin-bridge (no unity-wrapper)
    Dev->>U: Build Android
    U->>G: Generate Gradle project<br/>copy Plugins/Android/*.java into unityLibrary/src
    U->>CHK: IPostGenerateGradleAndroidProject
    alt unity-wrapper still referenced
        CHK-->>Dev: BuildFailedException with file + line to remove
    else clean
        G->>MC: Download af-android-plugin-bridge, af-android-sdk, kotlin-stdlib
        G->>G: javac AppsFlyerRPCBridge.java (UnityPlayer on classpath)
        G->>G: D8 / R8 (SDK keep rule covers com.appsflyer.**)
        G-->>U: APK
    end
```

---

## 4. Runtime: init, RPC call, event

The call flow is the same. Only the box that holds the bridge changes.

### Before

```mermaid
sequenceDiagram
    autonumber
    participant CS as AppsFlyerRPCClient (C#)
    box unity-wrapper.aar from Maven Central
        participant BR as AppsFlyerRPCBridge
    end
    participant H as AppsFlyerRpcHandler (plugin-bridge)
    participant UP as UnityPlayer
    participant GO as Callback GameObject

    CS->>BR: CallStatic init("")  [BeforeSceneLoad bootstrap]
    BR->>BR: create handler (once)
    CS->>BR: CallStatic init(objectName)  [AppsFlyer.init]
    BR->>BR: repoint callback name only
    CS->>BR: CallStatic string executeJson(request)
    BR->>H: execute(request)
    H->>UP: contextProvider() -> currentActivity
    H-->>BR: RpcResponse
    BR-->>CS: JSON {id, result | error}
    H-)BR: eventSink(eventJson)
    BR-)UP: UnitySendMessage(objectName, "onRPCEvent", eventJson)
    UP-)GO: onRPCEvent(eventJson) on main thread
```

### After

```mermaid
sequenceDiagram
    autonumber
    participant CS as AppsFlyerRPCClient (C#)
    box unityLibrary, compiled from package source
        participant BR as AppsFlyerRPCBridge
    end
    participant H as AppsFlyerRpcHandler (plugin-bridge)
    participant UP as UnityPlayer
    participant GO as Callback GameObject

    CS->>BR: CallStatic init("")
    BR->>BR: create handler (once)
    CS->>BR: CallStatic init(objectName)
    BR->>BR: repoint callback name only
    CS->>BR: CallStatic string executeJson(request)
    BR->>H: execute(request)
    H->>UP: contextProvider() -> currentActivity
    H-->>BR: RpcResponse
    BR-->>CS: JSON {id, result | error}  [same bytes]
    H-)BR: eventSink(eventJson)
    BR-)UP: UnitySendMessage(objectName, "onRPCEvent", eventJson)
    UP-)GO: onRPCEvent(eventJson) on main thread
```

---

## 5. Release pipeline

### Before

```mermaid
flowchart LR
    A["rc-release.yml<br/>prepare-branch"] --> B["bump-version.sh<br/>(plugin + wrapper + bridge versions,<br/>VERSION_CODE, mainTemplate)"]
    B --> C["publish-wrapper<br/>publish-android-wrapper.yml"]
    C --> C1["Gradle publish + sign<br/>SONATYPE_* + MAVEN_SIGNING_* secrets"]
    C1 --> C2["Sonatype staging -> release"]
    C2 --> D["validate-wrapper<br/>poll Maven Central<br/>up to 40 x 30 s"]
    D --> E["build-package<br/>.unitypackage x2"]
    E --> F["E2E Android / iOS<br/>playmode tests"]
    F --> G["promote-release.yml<br/>validate wrapper on Central again"]
```

### After

```mermaid
flowchart LR
    A["rc-release.yml<br/>prepare-branch"] --> B["bump-version.sh<br/>(plugin + bridge versions only)"]
    B --> H["source harness<br/>compile core / pcBilling7 / pcBilling8<br/>+ JVM unit tests"]
    H --> E["build-package<br/>.unitypackage x2<br/>(includes Plugins/Android/*.java)"]
    E --> F["E2E Android (+ minified) / iOS<br/>playmode tests"]
    F --> G["promote-release.yml<br/>(no wrapper step)"]
    X["publish-wrapper, validate-wrapper,<br/>Sonatype, signing secrets"]:::removed
    classDef removed stroke-dasharray: 5 5,color:#999
```

---

## 6. Repository layout

### Before

```
android-unity-wrapper/                 Gradle project that builds + publishes unity-wrapper.aar
  build.gradle                         nexusPublishing (Sonatype)
  gradle.properties                    VERSION_NAME / VERSION_CODE / POM_*
  unitywrapper/
    build.gradle, publish.gradle       maven-publish + signing
    libs/classes.jar                   UnityPlayer stub (compileOnly)
    libs/plugin_bridge-debug.aar       local debug leftover
    src/main/java/com/appsflyer/unity/ AppsFlyerRPCBridge.kt, PurchaseRevenueBridge.kt, AppsFlyerAndroidWrapper.java
    src/test/java/...                  AppsFlyerRPCBridgeTest.kt
Assets/AppsFlyer/Editor/AppsFlyerDependencies.xml   unity-wrapper + plugin-bridge specs
```

### After

```
Assets/AppsFlyer/Plugins/Android/
  com/appsflyer/unity/AppsFlyerRPCBridge.java         Android-only import settings
  PurchaseConnector/com/appsflyer/unity/
    PurchaseRevenueBridge.java                        disabled by default
    AppsFlyerAndroidWrapper.java                      disabled by default
  PurchaseConnector/Editor/
    AppsFlyerPurchaseConnectorDependencies.xml        purchase-connector spec; hidden from EDM4U when disabled
Assets/AppsFlyer/Editor/
  AppsFlyerDependencies.xml                           plugin-bridge spec only
  (stale-wrapper build check, menu: Assets > AppsFlyer > Enable Purchase Connector (Android))
android-unity-wrapper/                                CI source harness only (no publishing)
  unitywrapper/build.gradle                           srcDirs -> Assets/AppsFlyer/Plugins/Android
  unitywrapper/libs/classes.jar                       UnityPlayer stub (compileOnly)
  unitywrapper/src/test/...                           ported unit tests
```
