package com.appsflyer.unity;

import android.app.Activity;
import android.util.Log;

import com.appsflyer.AppsFlyerLib;
import com.appsflyer.pluginbridge.handler.AppsFlyerRpcHandler;
import com.appsflyer.pluginbridge.model.RpcResponse;
import com.appsflyer.pluginbridge.parser.JsonRpcRequestParser;
import com.unity3d.player.UnityPlayer;

import org.json.JSONException;
import org.json.JSONObject;

import kotlin.Unit;

/**
 * Unity-facing RPC bridge for the AppsFlyer Android SDK.
 * Called via AndroidJavaClass from AppsFlyerRPCClient.cs.
 *
 * Ships as source in the Unity package and is compiled by Unity into unityLibrary, where
 * com.unity3d.player.UnityPlayer is available. It replaces the Kotlin object of the same name
 * that the com.appsflyer:unity-wrapper AAR used to provide.
 *
 * Must be initialized once (via init) before any fireJson/executeJson calls.
 */
public final class AppsFlyerRPCBridge {

    private static final String TAG = "AppsFlyerUnity";

    private static volatile AppsFlyerRpcHandler sHandler;
    private static volatile String sCallbackObjectName;

    private AppsFlyerRPCBridge() {
    }

    /**
     * Initializes the bridge. Idempotent by design: AppsFlyer.cs's own BeforeSceneLoad bootstrap
     * calls this once with an empty callback name before any scene/GameObject exists, and
     * AppsFlyer.init() calls it again with the real one once it does - both calls are expected.
     * Only the first call builds sHandler; later calls just repoint sCallbackObjectName.
     * registerConversionListener/registerDeepLinkListener run before AppsFlyer.init(), so
     * rebuilding the handler would orphan them.
     *
     * @param callbackObjectName Unity GameObject name that receives "onRPCEvent" messages.
     */
    public static synchronized void init(String callbackObjectName) {
        sCallbackObjectName = callbackObjectName;
        if (sHandler != null) return;
        // AppsFlyerRpcHandler calls the context provider lazily, on the first RPC execution, so
        // UnityPlayer.currentActivity does not have to be set yet. The provider must return the
        // Activity itself, not applicationContext: collectDataFromLauncherActivity casts it to
        // Activity. AppsFlyerRpcHandler caches only its applicationContext, so this does not leak.
        sHandler = new AppsFlyerRpcHandler(
                () -> {
                    Activity activity = UnityPlayer.currentActivity;
                    if (activity == null) {
                        throw new IllegalStateException("No active Activity available for RPC context");
                    }
                    return activity;
                },
                eventJson -> {
                    String obj = sCallbackObjectName;
                    if (obj != null && !obj.isEmpty()) {
                        UnityPlayer.UnitySendMessage(obj, "onRPCEvent", eventJson);
                    }
                    return Unit.INSTANCE;
                },
                AppsFlyerLib.getInstance(),
                new JsonRpcRequestParser());
    }

    /**
     * Fire-and-forget: dispatches an RPC request without blocking for a result.
     * Used for setter methods and other void operations.
     */
    public static void fireJson(String jsonRequest) {
        AppsFlyerRpcHandler handler = sHandler;
        if (handler == null) {
            Log.w(TAG, "Dropped fire-and-forget RPC call, bridge not initialized — method: " + extractMethod(jsonRequest));
            return;
        }
        try {
            handler.execute(jsonRequest);
        } catch (Exception e) {
            Log.w(TAG, "Fire-and-forget RPC call threw: " + e.getMessage(), e);
        }
    }

    /**
     * Synchronous execute: dispatches an RPC request and returns a JSON response.
     * Used for getter methods that return data to C#.
     */
    public static String executeJson(String jsonRequest) {
        String requestId = extractRequestId(jsonRequest);
        AppsFlyerRpcHandler handler = sHandler;
        if (handler == null) {
            return serializeError(requestId, 503, "RPC bridge not initialized — call init() first");
        }
        try {
            return serializeResponse(handler.execute(jsonRequest), requestId);
        } catch (Exception e) {
            Log.w(TAG, "executeJson threw: " + e.getMessage(), e);
            String message = e.getMessage();
            return serializeError(requestId, 500, message != null ? message : "native RPC handler threw");
        }
    }

    // Package-private (not private) so AppsFlyerRPCBridgeTest can exercise the real serializer.
    static String serializeError(String requestId, int code, String message) {
        try {
            JSONObject json = new JSONObject();
            if (requestId != null) json.put("id", requestId);
            json.put("error", new JSONObject().put("code", code).put("message", message));
            return json.toString();
        } catch (JSONException e) {
            // Unreachable: keys are non-null and values are a String/int. Kotlin hid the checked
            // exception; Java has to handle it.
            return "{\"error\":{\"code\":500,\"message\":\"Response serialization failed\"}}";
        }
    }

    // AppsFlyerRPCClient.cs's ParseResponse rejects any response whose "id" doesn't match the
    // request it sent, so every response — success or error — must echo it back.
    static String extractRequestId(String jsonRequest) {
        return optString(jsonRequest, "id");
    }

    // For log lines only — never log the full jsonRequest, since its "params" can carry PII/revenue
    // data (setCustomerUserId, logEvent/logAdRevenue, setPhoneNumber, etc.).
    static String extractMethod(String jsonRequest) {
        return optString(jsonRequest, "method");
    }

    static String serializeResponse(RpcResponse response, String requestId) {
        try {
            JSONObject json = new JSONObject();
            if (requestId != null) json.put("id", requestId);
            if (response instanceof RpcResponse.VoidSuccess) {
                json.put("result", new JSONObject().put("data", JSONObject.NULL));
            } else if (response instanceof RpcResponse.Success) {
                Object result = ((RpcResponse.Success<?>) response).getResult();
                json.put("result", new JSONObject().put("data", result != null ? result : JSONObject.NULL));
            } else if (response instanceof RpcResponse.Error) {
                RpcResponse.Error error = (RpcResponse.Error) response;
                json.put("error", new JSONObject()
                        .put("code", error.getCode())
                        .put("message", error.getMessage()));
            } else {
                String type = response != null ? response.getClass().getName() : "null";
                return serializeError(requestId, 500, "Unhandled RPC response type: " + type);
            }
            return json.toString();
        } catch (JSONException e) {
            return serializeError(requestId, 500, "Response serialization failed");
        }
    }

    private static String optString(String jsonRequest, String key) {
        if (jsonRequest == null) return null;
        try {
            JSONObject request = new JSONObject(jsonRequest);
            return request.has(key) ? request.getString(key) : null;
        } catch (JSONException e) {
            return null;
        }
    }
}
