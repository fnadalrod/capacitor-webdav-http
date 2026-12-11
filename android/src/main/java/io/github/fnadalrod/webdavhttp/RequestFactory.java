package io.github.fnadalrod.webdavhttp;

import android.util.Base64;

import com.getcapacitor.JSObject;
import com.getcapacitor.PluginCall;

import java.util.Arrays;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;

import okhttp3.Headers;
import okhttp3.HttpUrl;
import okhttp3.Request;
import okhttp3.RequestBody;

/** Turns the JavaScript options into an OkHttp request. Throws IllegalArgumentException for bad input. */
final class RequestFactory {
    /** Methods OkHttp refuses to send without a body: an empty PUT still needs an empty one. */
    private static final List<String> METHODS_REQUIRING_BODY = Arrays.asList("POST", "PUT", "PATCH", "PROPPATCH", "REPORT");
    private static final List<String> METHODS_WITHOUT_BODY = Arrays.asList("GET", "HEAD");

    Request from(PluginCall call) {
        String method = requireMethod(call.getString("method"));

        return new Request.Builder()
            .url(requireUrl(call.getString("url")))
            .headers(headersOf(call.getObject("headers", new JSObject())))
            .method(method, bodyOf(method, call.getString("body")))
            .build();
    }

    private static String requireMethod(String method) {
        if (method == null || method.isEmpty()) {
            throw new IllegalArgumentException("method is required");
        }

        return method;
    }

    private static HttpUrl requireUrl(String url) {
        HttpUrl parsed = url == null ? null : HttpUrl.parse(url);

        if (parsed == null) {
            throw new IllegalArgumentException("url must be an absolute http or https URL");
        }

        return parsed;
    }

    /** Headers.Builder.add rejects malformed names and CR, LF or NUL in values. */
    private static Headers headersOf(JSObject source) {
        Headers.Builder builder = new Headers.Builder();
        Iterator<String> names = source.keys();

        while (names.hasNext()) {
            String name = names.next();
            builder.add(name, source.getString(name, ""));
        }

        return builder.build();
    }

    private static RequestBody bodyOf(String method, String base64) {
        String upperMethod = method.toUpperCase(Locale.ROOT);

        if (METHODS_WITHOUT_BODY.contains(upperMethod)) {
            return null;
        }

        if (base64 != null && !base64.isEmpty()) {
            return RequestBody.create(Base64.decode(base64, Base64.DEFAULT), null);
        }

        return METHODS_REQUIRING_BODY.contains(upperMethod) ? RequestBody.create(new byte[0], null) : null;
    }
}
