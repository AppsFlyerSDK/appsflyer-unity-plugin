package com.appsflyer.unity;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;

import com.appsflyer.pluginbridge.model.RpcResponse;

import org.json.JSONObject;
import org.junit.Test;

// Exercises the real serializer AppsFlyerRPCBridge.executeJson() ultimately calls.
// AppsFlyerRPCClient.cs's ParseResponse rejects any response whose "id" doesn't echo the
// request's, so every branch here must round-trip it.
public class AppsFlyerRPCBridgeTest {

    @Test
    public void serializeResponse_success_echoesRequestId() throws Exception {
        String json = AppsFlyerRPCBridge.serializeResponse(new RpcResponse.Success<>("hello"), "req-1");
        JSONObject root = new JSONObject(json);
        assertEquals("req-1", root.getString("id"));
        assertEquals("hello", root.getJSONObject("result").getString("data"));
    }

    @Test
    public void serializeResponse_successWithNullResult_writesJsonNull() throws Exception {
        String json = AppsFlyerRPCBridge.serializeResponse(new RpcResponse.Success<>(null), "req-1b");
        assertEquals(JSONObject.NULL, new JSONObject(json).getJSONObject("result").get("data"));
    }

    @Test
    public void serializeResponse_voidSuccess_echoesRequestId() throws Exception {
        String json = AppsFlyerRPCBridge.serializeResponse(RpcResponse.VoidSuccess.INSTANCE, "req-2");
        JSONObject root = new JSONObject(json);
        assertEquals("req-2", root.getString("id"));
        assertEquals(JSONObject.NULL, root.getJSONObject("result").get("data"));
    }

    @Test
    public void serializeResponse_error_echoesRequestId() throws Exception {
        String json = AppsFlyerRPCBridge.serializeResponse(new RpcResponse.Error(42, "boom"), "req-3");
        JSONObject root = new JSONObject(json);
        assertEquals("req-3", root.getString("id"));
        assertEquals(42, root.getJSONObject("error").getInt("code"));
        assertEquals("boom", root.getJSONObject("error").getString("message"));
    }

    @Test
    public void serializeResponse_nullRequestId_omitsId() throws Exception {
        String json = AppsFlyerRPCBridge.serializeResponse(RpcResponse.VoidSuccess.INSTANCE, null);
        assertNull(new JSONObject(json).opt("id"));
    }

    @Test
    public void serializeError_echoesRequestId() throws Exception {
        String json = AppsFlyerRPCBridge.serializeError("req-4", 503, "not initialized");
        JSONObject root = new JSONObject(json);
        assertEquals("req-4", root.getString("id"));
        assertEquals(503, root.getJSONObject("error").getInt("code"));
    }

    @Test
    public void extractRequestId_parsesIdFromRequest() {
        String id = AppsFlyerRPCBridge.extractRequestId("{\"id\":\"getSdkVersion-1\",\"method\":\"getSdkVersion\",\"params\":{}}");
        assertEquals("getSdkVersion-1", id);
    }

    @Test
    public void extractRequestId_missingId_returnsNull() {
        assertNull(AppsFlyerRPCBridge.extractRequestId("{\"method\":\"getSdkVersion\",\"params\":{}}"));
    }

    @Test
    public void extractRequestId_malformedJson_returnsNull() {
        assertNull(AppsFlyerRPCBridge.extractRequestId("not json"));
    }

    @Test
    public void extractMethod_parsesMethodOnly() {
        assertEquals("start", AppsFlyerRPCBridge.extractMethod("{\"id\":\"x\",\"method\":\"start\",\"params\":{\"cuid\":\"pii\"}}"));
    }

    @Test
    public void executeJson_notInitialized_returns503Error() throws Exception {
        String json = AppsFlyerRPCBridge.executeJson("{\"id\":\"req-5\",\"method\":\"getSdkVersion\",\"params\":{}}");
        JSONObject root = new JSONObject(json);
        assertEquals("req-5", root.getString("id"));
        assertEquals(503, root.getJSONObject("error").getInt("code"));
    }

    @Test
    public void fireJson_notInitialized_doesNotThrow() {
        AppsFlyerRPCBridge.fireJson("{\"id\":\"req-6\",\"method\":\"start\",\"params\":{}}");
    }
}
