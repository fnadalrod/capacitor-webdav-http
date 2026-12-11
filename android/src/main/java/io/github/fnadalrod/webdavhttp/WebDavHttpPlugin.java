package io.github.fnadalrod.webdavhttp;

import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

import java.util.concurrent.TimeUnit;

import okhttp3.Call;
import okhttp3.OkHttpClient;
import okhttp3.Request;

/**
 * HTTP with any method and binary bodies, on OkHttp.
 *
 * Capacitor's own HTTP goes through HttpURLConnection, whose fixed method list rejects PROPFIND, MKCOL
 * and MOVE with a ProtocolException. OkHttp sends any RFC 9110 token. The client keeps no cookies and
 * no cache, so every exchange stands alone; authentication is whatever headers the caller sends.
 */
@CapacitorPlugin(name = "WebDavHttp")
public class WebDavHttpPlugin extends Plugin {
    private static final long DEFAULT_TIMEOUT_MS = 120_000L;
    private static final long DEFAULT_MAX_RESPONSE_BYTES = 64L * 1024 * 1024;

    private final OkHttpClient client = new OkHttpClient();
    private final RequestFactory requestFactory = new RequestFactory();
    private final ResponseConverter responseConverter = new ResponseConverter();
    private final InFlightCalls inFlightCalls = new InFlightCalls();

    @PluginMethod
    public void request(PluginCall pluginCall) {
        Request request;

        try {
            request = requestFactory.from(pluginCall);
        } catch (IllegalArgumentException error) {
            pluginCall.reject(error.getMessage(), ErrorCode.INVALID_REQUEST.name());
            return;
        }

        String requestId = pluginCall.getString("requestId");
        Call call = clientWithTimeout(longOption(pluginCall, "timeoutMs", DEFAULT_TIMEOUT_MS)).newCall(request);
        long maxResponseBytes = longOption(pluginCall, "maxResponseBytes", DEFAULT_MAX_RESPONSE_BYTES);

        inFlightCalls.track(requestId, call);
        call.enqueue(new PluginCallCallback(pluginCall, requestId, maxResponseBytes, inFlightCalls, responseConverter));
    }

    @PluginMethod
    public void cancel(PluginCall pluginCall) {
        inFlightCalls.cancel(pluginCall.getString("requestId"));
        pluginCall.resolve();
    }

    /**
     * Not PluginCall.getLong: it only accepts a Long, and org.json parses any number that fits in an int
     * as an Integer, so getLong would silently fall back to the default for 30000 or 1024.
     */
    private static long longOption(PluginCall pluginCall, String name, long defaultValue) {
        Object value = pluginCall.getData().opt(name);

        return value instanceof Number ? ((Number) value).longValue() : defaultValue;
    }

    /** newBuilder() shares the connection pool and dispatcher: only the timeout differs per call. */
    private OkHttpClient clientWithTimeout(long timeoutMs) {
        return client.newBuilder().callTimeout(timeoutMs, TimeUnit.MILLISECONDS).build();
    }
}
