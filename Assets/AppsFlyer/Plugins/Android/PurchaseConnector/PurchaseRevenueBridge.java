package com.appsflyer.unity;

import android.util.Log;

import com.appsflyer.api.PurchaseClient;

import org.json.JSONObject;

import java.util.Collections;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;

/**
 * Lets C# (AppsFlyerPurchaseConnector.cs) supply additional purchase-event parameters to the
 * Purchase Connector. Ships as source; replaces the Kotlin object of the same name from the
 * com.appsflyer:unity-wrapper AAR. The binary names C# uses stay the same:
 * com.appsflyer.unity.PurchaseRevenueBridge and
 * com.appsflyer.unity.PurchaseRevenueBridge$UnityPurchaseRevenueBridge.
 */
public final class PurchaseRevenueBridge {

    private static final String TAG = "AppsFlyerUnity";

    /** Implemented in C# through AndroidJavaProxy. */
    public interface UnityPurchaseRevenueBridge {
        String getAdditionalParameters(String productsJson, String transactionsJson);
    }

    private static volatile UnityPurchaseRevenueBridge unityBridge;

    private PurchaseRevenueBridge() {
    }

    public static void setUnityBridge(UnityPurchaseRevenueBridge bridge) {
        unityBridge = bridge;
    }

    public static PurchaseClient.Builder configurePurchaseClient(PurchaseClient.Builder builder) {
        return builder
                .setInAppPurchaseEventDataSource(purchaseEvents -> additionalParameters(purchaseEvents, true))
                .setSubscriptionPurchaseEventDataSource(purchaseEvents -> additionalParameters(purchaseEvents, false));
    }

    private static Map<String, Object> additionalParameters(Object purchaseEvents, boolean inApp) {
        try {
            Map<String, Object> wrapper = new HashMap<>();
            wrapper.put("events", purchaseEvents);
            String eventsJson = new JSONObject(wrapper).toString();
            UnityPurchaseRevenueBridge bridge = unityBridge;
            String response = bridge == null ? null
                    : inApp ? bridge.getAdditionalParameters(eventsJson, "")
                    : bridge.getAdditionalParameters("", eventsJson);
            if (response != null) {
                return jsonToMap(new JSONObject(response));
            }
        } catch (Exception e) {
            Log.e(TAG, "Failed to get additional params from Unity", e);
        }
        return Collections.emptyMap();
    }

    private static Map<String, Object> jsonToMap(JSONObject json) throws Exception {
        Map<String, Object> map = new HashMap<>();
        Iterator<String> keys = json.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            map.put(key, json.get(key));
        }
        return map;
    }
}
