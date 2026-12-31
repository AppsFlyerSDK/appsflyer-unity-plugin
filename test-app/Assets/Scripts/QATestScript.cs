using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using UnityEngine;
using UnityEngine.Networking;
using AppsFlyerSDK;
using System.Text;

public class QATestScript : MonoBehaviour, IAppsFlyerConversionData, IAppsFlyerPurchaseValidation, IAppsFlyerPurchaseRevenueDataSource
{
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    static void AutoInit()
    {
        var go = new GameObject("QATestObject");
        DontDestroyOnLoad(go);
        go.AddComponent<AppsFlyer>();
        go.AddComponent<QATestScript>();
        go.AddComponent<AppsFlyerAPITester>();
    }

#if UNITY_IOS
    [DllImport("__Internal")]
    private static extern void _afqaRequestTrackingAuthorization();
#endif

    private string _devKey;
    private string _iosAppId;
    private string _androidAppId;
    // Defaults to skipping the ATT system prompt: CI simulators have no one to answer it, and
    // once it's shown the whole app - including AppsFlyer's own network requests - is suspended
    // at the OS level until it's dismissed, which it never is. Opt in via .env (REQUEST_ATT=true)
    // to exercise the real ATT flow on a real device/manual run.
    private bool _requestATT = false;
    private bool _conversionDataReceived = false;
    private bool _sessionReadySignaled = false;

    void Start()
    {
        // CI's headless Android emulator (-gpu swiftshader_indirect, -no-window) has been seen
        // disabling its Choreographer callback after an Activity pause/resume (e.g. from
        // triggerLifecycleNudge) and never re-enabling it - with vSyncCount>0, Choreographer is
        // the engine's only frame clock, so the player loop stalls permanently when that happens.
        // targetFrameRate gives it an independent timer to pace off instead (requires vSyncCount
        // == 0 in QualitySettings, set for Android's quality level).
        Application.targetFrameRate = 60;
        InitAsync();
    }

    // Invoked by ATTPermissionRequest.mm via UnitySendMessage once the user has answered the
    // ATT system prompt (or the OS reports it can't be shown at all, on iOS < 14).
    void OnATTAuthorizationDetermined(string status)
    {
        AFQALogger.Log("[AF_QA][ATT] authorization determined status=" + status);
    }

    void OnDestroy()
    {
        // [REPRO] InitAsync/RequestATTThenStart are async Awaitable methods, not coroutines -
        // unlike StartCoroutine, Unity does NOT cancel an in-flight async Awaitable when this
        // component is destroyed, so this marker firing mid-run no longer explains a silently
        // abandoned start() the way it did when these ran as coroutines. Kept as a timing marker
        // for RunPostStartApis/RunRPCCoverageApis, which are still coroutines and ARE killed here.
        AFQALogger.Log($"[AF_QA][REPRO] QATestScript.OnDestroy t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
        AppsFlyer.OnSessionReady -= OnSessionReadyHandler;
    }

    void OnDisable()
    {
        // [REPRO] same caveat as OnDestroy above: only affects the still-coroutine-based
        // RunPostStartApis/RunRPCCoverageApis, not the async Awaitable init/start chain.
        AFQALogger.Log($"[AF_QA][REPRO] QATestScript.OnDisable t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
    }

    // ── Initialisation ────────────────────────────────────────────────────────

    async Awaitable InitAsync()
    {
        await LoadConfig();

        if (string.IsNullOrEmpty(_devKey))
            return;

        // Subscribed before registerSessionReadyListener() below so the event can't fire
        // before we're listening. start() is called from inside OnSessionReadyHandler,
        // matching the native contract: call start inside the session-ready block, not
        // unconditionally right after registering it.
        AppsFlyer.OnSessionReady += OnSessionReadyHandler;

        string appId = Application.platform == RuntimePlatform.IPhonePlayer ? _iosAppId : _androidAppId;

        // Awaited (rather than fired-and-forgotten) so each RPC's native round trip actually
        // completes, in order, before the next one is dispatched - narrowed to this init
        // sequence since it's the one the CI GCD-timing investigation cares about; the bulk
        // RPC-coverage calls further down stay fire-and-forget.
        await AppsFlyer.registerDeepLinkListener(OnDeepLinkReceived);
        // Must be set before init(): registerConversionListener assigns the local delegate
        // synchronously before its own RPC round trip, but native can fire onInstallConversionData
        // as soon as init()'s "initialize" RPC call lands - registering after init() left a window
        // where the event arrived with no delegate to route to and was silently dropped.
        await AppsFlyer.registerConversionListener(onConversionDataSuccess, onConversionDataFail);
        await AppsFlyer.init(_devKey, appId, GetComponent<AppsFlyer>() ?? this as MonoBehaviour);
        await AppsFlyer.enableDebug(true);
        AFQALogger.Log("[AF_QA][registerDeepLinkListener] registered");

        // SDK 7 flow: session readiness gates start().
        AwaitSessionReadyRegistration();

#if UNITY_ANDROID
        // AppsFlyerLib registers its own ActivityLifecycleCallbacks as a side effect of the
        // init() call above, but that registration only happens once Unity's managed layer has
        // booted - which is always after Android's real, launch-triggering onResume() already
        // fired. Left alone, session readiness/start() would never be (re-)evaluated until the
        // user backgrounds/foregrounds the app for real. This forces that missed resume signal
        // via a momentary translucent Activity - no AppsFlyerLib/RPC call involved.
        using (var unityPlayer = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
        using (var activity = unityPlayer.GetStatic<AndroidJavaObject>("currentActivity"))
        {
            activity.Call("triggerLifecycleNudge");
        }
        AFQALogger.Log("[AF_QA][lifecycleNudge] triggered");
#endif

        RunPreStartApis();

        AFQALogger.Log("[AF_QA][registerSessionReadyListener] registered");
    }

    // ── Config loading ────────────────────────────────────────────────────────

    async Awaitable LoadConfig()
    {
        string content = null;

#if UNITY_ANDROID && !UNITY_EDITOR
        // On Android, StreamingAssets are inside the APK — use UnityWebRequest.
        // The CI workflow bakes .env into StreamingAssets before calling unity-builder.
        string url = Path.Combine(Application.streamingAssetsPath, ".env");
        using var req = UnityWebRequest.Get(url);
        var op = req.SendWebRequest();
        while (!op.isDone)
            await Awaitable.NextFrameAsync();
        if (req.result == UnityWebRequest.Result.Success)
            content = req.downloadHandler.text;
        else
            AFQALogger.Log("[AF_QA][CONFIG] .env read failed: " + req.error);
#else
        // iOS / Editor: StreamingAssets are on the regular filesystem.
        string envPath = Path.Combine(Application.streamingAssetsPath, ".env");
        if (File.Exists(envPath))
            content = File.ReadAllText(envPath);
        else
        {
            string editorEnv = Path.Combine(Application.dataPath, "../.env");
            if (File.Exists(editorEnv))
                content = File.ReadAllText(editorEnv);
        }
        await Awaitable.NextFrameAsync();
#endif

        if (string.IsNullOrEmpty(content))
        {
            AFQALogger.Log("[AF_QA][CONFIG] DEV_KEY missing");
            return;
        }

        foreach (var line in content.Split('\n'))
        {
            string trimmed = line.Trim();
            if (trimmed.StartsWith("DEV_KEY="))             _devKey       = trimmed.Substring("DEV_KEY=".Length);
            else if (trimmed.StartsWith("IOS_APP_ID="))     _iosAppId     = trimmed.Substring("IOS_APP_ID=".Length);
            else if (trimmed.StartsWith("ANDROID_APP_ID=")) _androidAppId = trimmed.Substring("ANDROID_APP_ID=".Length);
            else if (trimmed.StartsWith("REQUEST_ATT="))    _requestATT   = trimmed.Substring("REQUEST_ATT=".Length).Trim().ToLowerInvariant() == "true";
        }

        if (string.IsNullOrEmpty(_devKey))
        {
            AFQALogger.Log("[AF_QA][CONFIG] DEV_KEY missing");
            return;
        }

        AFQALogger.Log("[AF_QA][CONFIG] loaded");
    }

    // ── Session ready handler (SDK 7) ─────────────────────────────────────────

    void OnSessionReadyHandler(object sender, EventArgs args)
    {
        HandleSessionReady("event");
    }

    // registerSessionReadyListener() streams a one-shot onSessionReady event to whichever
    // listener is registered at the moment native's session becomes ready - it isn't replayed.
    // Since registration is itself an async RPC round-trip, a fast session (e.g. warm cache)
    // can become ready before that round-trip lands, and the stream event is then lost with no
    // listener to catch it. isSessionReady() is a synchronous query API precisely for closing
    // that race: once registration completes, poll current state once and fall through to the
    // same session-ready path if it's already true.
    async void AwaitSessionReadyRegistration()
    {
        await AppsFlyer.registerSessionReadyListener();

        bool alreadyReady = await AppsFlyer.isSessionReady();
        if (alreadyReady)
            HandleSessionReady("query");
    }

    void HandleSessionReady(string source)
    {
        if (_sessionReadySignaled) return;
        _sessionReadySignaled = true;

        AppsFlyer.OnSessionReady -= OnSessionReadyHandler;
        AFQALogger.Log("[AF_QA][SESSION_READY] received via " + source);
        // [REPRO] pin down the exact clock/frame this fired on the main thread, so a delayed
        // "[AF_QA][start]" can be attributed to time elapsed vs. frames elapsed (a stalled
        // player loop advances neither; a merely slow coroutine still advances frames).
        AFQALogger.Log($"[AF_QA][REPRO] HandleSessionReady t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
        RequestATTThenStart();
    }

    // [REPRO] Correlates Activity background/foreground blips (e.g. from triggerLifecycleNudge)
    // with any stall in the RequestATTThenStart coroutine below.
    void OnApplicationPause(bool pause)
    {
        AFQALogger.Log($"[AF_QA][REPRO] OnApplicationPause({pause}) t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
    }

    void OnApplicationFocus(bool focus)
    {
        AFQALogger.Log($"[AF_QA][REPRO] OnApplicationFocus({focus}) t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
    }

    // Triggers ATT authorization and calls start() right away, without waiting on the
    // user's decision: AppsFlyer.start() doesn't gate on ATT at the SDK level (see
    // Tests_Suite.cs's WaitForATT_NoLongerFiresAnyRPCCall, which asserts the old
    // waitForATTUserAuthorizationWithTimeoutInterval API is gone), and a real device/
    // simulator showing the system prompt suspends the app's player loop until the prompt
    // is answered — any in-app coroutine timeout meant to rescue an unanswered prompt
    // (WaitForSeconds- or Time.realtimeSinceStartup-based alike) never gets to run while
    // suspended, so a wait-then-start ordering here can hang indefinitely with no fallback.
    // ATT resolution (OnATTAuthorizationDetermined) still logs asynchronously whenever it
    // eventually fires; it just no longer blocks start().
    async Awaitable RequestATTThenStart()
    {
        // [REPRO] entry marker: proves the coroutine was scheduled at all, before whatever
        // follows (yield/ATT) has a chance to stall it.
        AFQALogger.Log($"[AF_QA][REPRO] RequestATTThenStart entered t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
#if UNITY_IOS && !UNITY_EDITOR
        if (_requestATT)
        {
            // Safe to trigger now: AppsFlyer's own init flow has already fully run, so the
            // resign/become-active cycle the ATT system prompt causes can't race it (see
            // ATTPermissionRequest.mm for why any earlier hook point is unsafe).
            _afqaRequestTrackingAuthorization();
            AFQALogger.Log("[AF_QA][ATT] requestTrackingAuthorization triggered");
        }
        else
        {
            AFQALogger.Log("[AF_QA][ATT] requestTrackingAuthorization skipped (REQUEST_ATT not set)");
        }
#endif
        await Awaitable.NextFrameAsync();

        // [REPRO] if this is late relative to the entry marker above, the stall is between
        // yielding and resuming - i.e. the player loop itself paused (matches an Activity
        // transition), not something inside AppsFlyer.start().
        AFQALogger.Log($"[AF_QA][REPRO] RequestATTThenStart resumed t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");

        // Awaited (see InitAsync) so "[AF_QA][start] result: SUCCESS" only logs once native has
        // actually acknowledged the start() RPC, not merely dispatched it.
        await AppsFlyer.start();
        AFQALogger.Log("[AF_QA][start] result: SUCCESS");

        StartCoroutine(RunPostStartApis());
    }

    // ── Pre-start APIs ────────────────────────────────────────────────────────

    void RunPreStartApis()
    {
        AppsFlyer.setCustomerUserId("e2e_user_42");
        AFQALogger.Log("[AF_QA][setCustomerUserId] result: e2e_user_42");

        AppsFlyer.setCurrencyCode("EUR");
        AFQALogger.Log("[AF_QA][setCurrencyCode] result: EUR");

        var additionalData = new Dictionary<string, string>
        {
            { "tenant",     "qa_eu" },
            { "experiment", "rc_pipeline_v1" }
        };
        AppsFlyer.setAdditionalData(additionalData);
        AFQALogger.Log("[AF_QA][setAdditionalData] tenant=qa_eu experiment=rc_pipeline_v1");

        SetupPurchaseConnector();

        AFQALogger.Log("[AF_QA][AUTO_APIS] --- Pre-start auto APIs complete ---");
    }

    // ── Purchase Connector ────────────────────────────────────────────────────

    // Must run before AppsFlyer.start().
    // Android: Billing comes from Assets/Editor/TestAppDependencies.xml. E2E phase_8 checks the
    // native "[PurchaseConnector]: Start Observing Transactions" log; if purchase-connector is
    // missing from the APK the C# guard turns these calls into no-ops and logs
    // "Purchase Connector is unavailable on Android" instead.
    // iOS: E2E phase_9 checks the native "[PurchaseConnector] AppsFlyerARS has been set to Sandbox
    // environment" log. If PurchaseConnector isn't linked, AppsFlyeriOSWrapper.mm compiles silent
    // stubs, so that log is the only sign the real framework ran.
    void SetupPurchaseConnector()
    {
#if (UNITY_ANDROID || UNITY_IOS) && !UNITY_EDITOR
        AppsFlyerPurchaseConnector.init(this, Store.GOOGLE);
#if UNITY_IOS
        AppsFlyerPurchaseConnector.setStoreKitVersion(StoreKitVersion.SK2);
#endif
        AppsFlyerPurchaseConnector.setIsSandbox(true);
        AppsFlyerPurchaseConnector.setAutoLogPurchaseRevenue(
            AppsFlyerAutoLogPurchaseRevenueOptions.AppsFlyerAutoLogPurchaseRevenueOptionsAutoRenewableSubscriptions,
            AppsFlyerAutoLogPurchaseRevenueOptions.AppsFlyerAutoLogPurchaseRevenueOptionsInAppPurchases);
        AppsFlyerPurchaseConnector.setPurchaseRevenueValidationListeners(true);
#if UNITY_ANDROID
        // Exercises PurchaseRevenueBridge.setUnityBridge and the AndroidJavaProxy interface
        // com.appsflyer.unity.PurchaseRevenueBridge$UnityPurchaseRevenueBridge. Both ship in
        // Plugins/Android/AppsFlyerUnityBridge.aar since DELIVERY-137011; a wrong binary name throws here.
        try
        {
            AppsFlyerPurchaseConnector.setPurchaseRevenueDataSource(this);
            AFQALogger.Log("[AF_QA][PurchaseConnector] data source registered");
        }
        catch (Exception e)
        {
            AFQALogger.Log("[AF_QA][PurchaseConnector] data source registration failed: " + e);
        }
        // Round trip through the Java interface, the way the native bridge calls it during a purchase:
        // Java calls getAdditionalParameters(...) on the registered proxy, which must reach this script.
        // A renamed interface method or a broken proxy fails here (no purchase is needed).
        // The call goes through java.lang.reflect.Method.invoke, so Java calls the proxy as
        // PurchaseRevenueBridge does. Calling the proxy straight from C# (registered.Call<string>)
        // aborts the app under CheckJNI, which emulators turn on: "the return type of
        // CallObjectMethodA does not match ... getAdditionalParameters". Production never does that.
        try
        {
            using (var bridgeClass = new AndroidJavaClass("com.appsflyer.unity.PurchaseRevenueBridge"))
            using (var registered = bridgeClass.GetStatic<AndroidJavaObject>("unityBridge"))
            using (var bridgeInterface = new AndroidJavaClass("com.appsflyer.unity.PurchaseRevenueBridge$UnityPurchaseRevenueBridge"))
            {
                string json = InvokeFromJava(bridgeInterface, registered, "getAdditionalParameters",
                    "(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;", "{\"products\":[]}", "");
                AFQALogger.Log(json != null && json.Contains("af_qa_source")
                    ? "[AF_QA][PurchaseConnector] bridge round-trip ok: " + json
                    : "[AF_QA][PurchaseConnector] bridge round-trip failed: unexpected result " + json);
            }
        }
        catch (Exception e)
        {
            AFQALogger.Log("[AF_QA][PurchaseConnector] bridge round-trip failed: " + e);
        }
#endif
        AppsFlyerPurchaseConnector.build();
        AppsFlyerPurchaseConnector.startObservingTransactions();
        AFQALogger.Log("[AF_QA][PurchaseConnector] init+build+startObservingTransactions done");
#endif
    }

#if UNITY_ANDROID && !UNITY_EDITOR
    // Calls an interface method on target through java.lang.reflect.Method.invoke, so the call into
    // target comes from Java, not from a JNI call in C#. Both arguments and the result are strings.
    // Throws if the method is missing or the call throws.
    static string InvokeFromJava(AndroidJavaClass declaringInterface, AndroidJavaObject target,
        string methodName, string signature, string arg0, string arg1)
    {
        IntPtr ifaceClass = declaringInterface.GetRawClass();
        IntPtr methodId = AndroidJNI.GetMethodID(ifaceClass, methodName, signature);
        ThrowIfJavaException("GetMethodID " + methodName);
        IntPtr method = AndroidJNI.ToReflectedMethod(ifaceClass, methodId, false);
        IntPtr methodClass = AndroidJNI.GetObjectClass(method);
        IntPtr invoke = AndroidJNI.GetMethodID(methodClass, "invoke",
            "(Ljava/lang/Object;[Ljava/lang/Object;)Ljava/lang/Object;");
        ThrowIfJavaException("GetMethodID invoke");
        IntPtr objectClass = AndroidJNI.FindClass("java/lang/Object");
        IntPtr args = AndroidJNI.NewObjectArray(2, objectClass, IntPtr.Zero);
        IntPtr s0 = AndroidJNI.NewStringUTF(arg0);
        IntPtr s1 = AndroidJNI.NewStringUTF(arg1);
        AndroidJNI.SetObjectArrayElement(args, 0, s0);
        AndroidJNI.SetObjectArrayElement(args, 1, s1);
        var jargs = new jvalue[2];
        jargs[0].l = target.GetRawObject();
        jargs[1].l = args;
        IntPtr result = AndroidJNI.CallObjectMethod(method, invoke, jargs);
        try
        {
            ThrowIfJavaException("Method.invoke " + methodName);
            return result == IntPtr.Zero ? null : AndroidJNI.GetStringUTFChars(result);
        }
        finally
        {
            foreach (IntPtr localRef in new[] { result, s1, s0, args, objectClass, methodClass, method })
                if (localRef != IntPtr.Zero) AndroidJNI.DeleteLocalRef(localRef);
        }
    }

    static void ThrowIfJavaException(string step)
    {
        IntPtr exception = AndroidJNI.ExceptionOccurred();
        if (exception == IntPtr.Zero) return;
        AndroidJNI.ExceptionClear();
        string message;
        using (var javaException = new AndroidJavaObject(exception))
            message = javaException.Call<string>("toString");
        AndroidJNI.DeleteLocalRef(exception);
        throw new Exception(step + ": " + message);
    }
#endif

    public void didReceivePurchaseRevenueValidationInfo(string validationInfo)
    {
        AFQALogger.Log("[AF_QA][PurchaseConnector] validation info: " + validationInfo);
    }

    public void didReceivePurchaseRevenueError(string error)
    {
        AFQALogger.Log("[AF_QA][PurchaseConnector] validation error: " + error);
    }

    public Dictionary<string, object> PurchaseRevenueAdditionalParametersForProducts(HashSet<object> products, HashSet<object> transactions)
    {
        AFQALogger.Log("[AF_QA][PurchaseConnector] additional parameters requested");
        return new Dictionary<string, object> { { "af_qa_source", "e2e" } };
    }

    // ── Post-start APIs ───────────────────────────────────────────────────────

    async void LogSdkVersion()
    {
        string sdkVersion = await AppsFlyer.getSdkVersion();
        AFQALogger.Log("[AF_QA][getSDKVersion] result: " + sdkVersion);
    }

    async void LogAppsFlyerUid()
    {
        string uid = await AppsFlyer.getAppsFlyerUID();
        AFQALogger.Log("[AF_QA][getAppsFlyerUID] result: " + uid);
    }

    IEnumerator RunPostStartApis()
    {
        // [REPRO] proves the coroutine was scheduled at all, before the WaitForSeconds below
        // has a chance to stall it — see RequestATTThenStart's matching entry/resumed markers.
        AFQALogger.Log($"[AF_QA][REPRO] RunPostStartApis entered t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");
        yield return new WaitForSeconds(1f);
        AFQALogger.Log($"[AF_QA][REPRO] RunPostStartApis resumed t={Time.realtimeSinceStartup:F3} frame={Time.frameCount}");

        LogSdkVersion();
        LogAppsFlyerUid();

        // E2E-001: three standard events
        AppsFlyer.logEvent("af_demo_launch", null);
        AFQALogger.Log("[AF_QA][logEvent(af_demo_launch)] result: SUCCESS");

        AppsFlyer.logEvent("af_purchase", new Dictionary<string, string>
        {
            { "af_revenue",      "9.99" },
            { "af_currency",     "USD" },
            { "af_content_type", "subscription" }
        });
        AFQALogger.Log("[AF_QA][logEvent: af_purchase sent] result: SUCCESS");

        AppsFlyer.logEvent("af_content_view", new Dictionary<string, string>
        {
            { "af_content_id", "qa_content_1" }
        });
        AFQALogger.Log("[AF_QA][logEvent: af_content_view sent] result: SUCCESS");

        // E2E-004: custom event with revenue, currency, and nested metadata
        var customParams = new Dictionary<string, string>
        {
            { "af_revenue", "19.99" },
            { "af_currency", "EUR" },
            { "metadata", "{\"source\":\"qa\",\"variant\":\"A\"}" }
        };
        AFQALogger.Log("[AF_QA][logEvent] name=af_qa_custom_purchase params=" + DictToJson(customParams));
        AppsFlyer.logEvent("af_qa_custom_purchase", customParams);

        yield return new WaitForSeconds(1f);

        // E2E-005: identity check event — customer_user_id propagation
        var identityParams = new Dictionary<string, string>
        {
            { "customer_user_id", "e2e_user_42" },
            { "tenant",           "qa_eu" },
            { "experiment",       "rc_pipeline_v1" }
        };
        AFQALogger.Log("[AF_QA][logEvent] name=af_qa_identity_check params={customer_user_id: e2e_user_42, tenant: qa_eu, experiment: rc_pipeline_v1}");
        AppsFlyer.logEvent("af_qa_identity_check", identityParams);

        // Wait for conversion data before stopping — prevents ClearCache from evicting the
        // in-flight conversion request. Falls back after 120s so the test can still complete.
        float _conversionWaitTimeout = 120f;
        while (!_conversionDataReceived && _conversionWaitTimeout > 0f)
        {
            yield return new WaitForSeconds(1f);
            _conversionWaitTimeout -= 1f;
        }

        // E2E-006: stop / resume toggle
        AppsFlyer.stop(true);
        AFQALogger.Log("[AF_QA][stop] result: true");

        AppsFlyer.logEvent("af_qa_suppressed", null);

        AppsFlyer.stop(false);
        AFQALogger.Log("[AF_QA][stop] result: false");

        AppsFlyer.logEvent("af_qa_resumed", null);

        AFQALogger.Log("[AF_QA][AUTO_APIS] --- Post-start auto APIs complete ---");

        yield return StartCoroutine(RunRPCCoverageApis());

        AFQALogger.Log("[AF_QA][AUTO_APIS] --- Auto run complete ---");
    }

    // ── RPC payload coverage ──────────────────────────────────────────────────

    IEnumerator RunRPCCoverageApis()
    {
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] --- start ---");

        // Configuration
        AppsFlyer.setAppInviteOneLink("rpc_onelink_id");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setAppInviteOneLink oneLinkID=rpc_onelink_id");

        AppsFlyer.setDeepLinkTimeout(1500);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDeepLinkTimeout timeout=1500");

        AppsFlyer.setResolveDeepLinkURLs("rpc_url_1", "rpc_url_2", "testunity6.onelink.me");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setResolveDeepLinkURLs urls=rpc_url_1,rpc_url_2,testunity6.onelink.me");

        AppsFlyer.setOneLinkCustomDomain("rpc_domain_1", "rpc_domain_2");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setOneLinkCustomDomain domains=rpc_domain_1,rpc_domain_2");

        AppsFlyer.setMinTimeBetweenSessions(7);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setMinTimeBetweenSessions seconds=7");

        // setHost intentionally not exercised here — it already has unit-test coverage
        // (Tests_Suite.cs, against a mocked RPC client), and calling it here with a real,
        // running SDK would redirect every subsequent network call in this session to a
        // fake domain (see AF_QA logs from earlier "rpc_hostname.com" runs).

        AppsFlyer.setCurrentDeviceLanguage("rpc_lang");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setCurrentDeviceLanguage lang=rpc_lang");

        AppsFlyer.setUserPhone("1", "rpc_phone_123");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setUserPhone countryCode=1 phone=rpc_phone_123");

        AppsFlyer.setUserEmail("rpc_email@test.com");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setUserEmail email=rpc_email@test.com");

        AppsFlyer.setPartnerData("rpc_partner_id", new Dictionary<string, string> { { "rpc_key", "rpc_val" } });
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setPartnerData partnerId=rpc_partner_id key=rpc_key val=rpc_val");

        AppsFlyer.setAdditionalData(new Dictionary<string, string> { { "rpc_data_key", "rpc_data_val" } });
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setAdditionalData key=rpc_data_key val=rpc_data_val");

        // Privacy / consent
        AppsFlyer.anonymizeUser(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] anonymizeUser anonymize=false");

        AppsFlyer.enableTCFDataCollection(true);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] enableTCFDataCollection enabled=true");

        var consent = new AppsFlyerConsent(isUserSubjectToGDPR: true, hasConsentForDataUsage: true, hasConsentForAdsPersonalization: true);
        AppsFlyer.setConsentData(consent);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setConsentData gdpr=true hasConsent=true hasDataUsageConsent=true");

        // Sharing filters
        AppsFlyer.setSharingFilterForPartners("rpc_partner_a", "rpc_partner_b");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setSharingFilterForPartners partners=rpc_partner_a,rpc_partner_b");

        // iOS-specific flags
        AppsFlyer.setDisableCollectASA(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDisableCollectASA disabled=false");

        AppsFlyer.setShouldCollectDeviceName(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setShouldCollectDeviceName shouldCollect=false");

        AppsFlyer.setDisableAppleAdsAttribution(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDisableAppleAdsAttribution disabled=false");

        AppsFlyer.setUseReceiptValidationSandbox(true);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setUseReceiptValidationSandbox useSandbox=true");

        AppsFlyer.setUseUninstallSandbox(true);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setUseUninstallSandbox useSandbox=true");

        AppsFlyer.setDisableSKAdNetwork(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDisableSKAdNetwork disabled=false");

        AppsFlyer.setDisableIDFVCollection(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDisableIDFVCollection disabled=false");

        // Location / cross-promo
        AppsFlyer.logLocation(37.7749, -122.4194);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] logLocation lat=37.7749 lon=-122.4194");

        string crossPromoteAppId = Application.platform == RuntimePlatform.IPhonePlayer ? _iosAppId : _androidAppId;
        AppsFlyer.logCrossPromoteImpression(crossPromoteAppId, "rpc_campaign", new Dictionary<string, string> { { "rpc_imp_key", "rpc_imp_val" } });
        AFQALogger.Log($"[AF_QA][RPC_COVERAGE] logCrossPromoteImpression appId={crossPromoteAppId} campaign=rpc_campaign key=rpc_imp_key val=rpc_imp_val");

        AppsFlyer.logAndOpenStore(crossPromoteAppId, "rpc_store_campaign", new Dictionary<string, string> { { "rpc_store_key", "rpc_store_val" } });
        AFQALogger.Log($"[AF_QA][RPC_COVERAGE] logAndOpenStore appId={crossPromoteAppId} campaign=rpc_store_campaign key=rpc_store_key val=rpc_store_val");

        // Push / deeplink paths
        AppsFlyer.addPushNotificationDeepLinkPath("rpc_path_root", "rpc_path_child");
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] addPushNotificationDeepLinkPath path=rpc_path_root,rpc_path_child");

        // Ad revenue
        var adRevenue = new AFAdRevenueData("rpc_network", MediationNetwork.GoogleAdMob, "USD", 0.42);
        AppsFlyer.logAdRevenue(adRevenue, new Dictionary<string, string> { { "rpc_rev_key", "rpc_rev_val" } });
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] logAdRevenue network=rpc_network currency=USD amount=0.42 key=rpc_rev_key val=rpc_rev_val");

        // Uninstall token (dummy bytes)
        AppsFlyer.updateServerUninstallToken(Encoding.UTF8.GetBytes("rpc_dummy_token"));
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] updateServerUninstallToken token=rpc_dummy_token");

        // Identifiers
        AppsFlyer.setDisableAdvertisingIdentifiers(false);
        AFQALogger.Log("[AF_QA][RPC_COVERAGE] setDisableAdvertisingIdentifiers disabled=false");

        yield return new WaitForSeconds(1f);

        AFQALogger.Log("[AF_QA][RPC_COVERAGE] --- end ---");
    }

    // ── IAppsFlyerConversionData ──────────────────────────────────────────────

    public void onConversionDataSuccess(string conversionData)
    {
        _conversionDataReceived = true;
        AFQALogger.Log("[AF_QA][CALLBACK][onInstallConversionData] " + conversionData);
    }

    public void onConversionDataFail(string error)
    {
        _conversionDataReceived = true;
        AFQALogger.Log("[AF_QA][CALLBACK][onInstallConversionData] error: " + error);
    }

    // ── Deep link callback ────────────────────────────────────────────────────

    void OnDeepLinkReceived(DeepLinkEventsArgs dlArgs)
    {
        if (dlArgs == null)
        {
            AFQALogger.Log("[AF_QA][CALLBACK][onDeepLinking] received: null args");
            return;
        }
        string status = dlArgs.status.ToString();
        string deepLinkValue = dlArgs.getDeepLinkValue() ?? "";
        AFQALogger.Log("[AF_QA][CALLBACK][onDeepLinking] received: status=" + status + ", deepLinkValue=" + deepLinkValue + ", rawStatus=" + dlArgs.rawStatus);
    }

    // ── Utilities ─────────────────────────────────────────────────────────────

    static string DictToJson(Dictionary<string, string> d)
    {
        var parts = new List<string>();
        foreach (var kv in d)
            parts.Add("\"" + kv.Key + "\":\"" + kv.Value + "\"");
        return "{" + string.Join(",", parts) + "}";
    }
}
