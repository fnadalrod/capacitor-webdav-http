package io.github.fnadalrod.webdavhttp;

import android.util.Base64;

import com.getcapacitor.JSObject;

import java.io.IOException;
import java.util.Locale;

import okhttp3.Headers;
import okhttp3.Response;
import okhttp3.ResponseBody;
import okio.BufferedSource;

/** Turns an OkHttp response into {@code {status, headers, body}}, with the body base64-encoded. */
final class ResponseConverter {
    JSObject toJs(Response response, long maxBytes) throws IOException {
        JSObject result = new JSObject();
        result.put("status", response.code());
        result.put("headers", headersOf(response.headers()));
        result.put("body", bodyOf(response.body(), maxBytes));

        return result;
    }

    /** Lower-case names, repeated headers joined with ", " as RFC 9110 allows. */
    private static JSObject headersOf(Headers headers) {
        JSObject result = new JSObject();

        for (String name : headers.names()) {
            result.put(name.toLowerCase(Locale.ROOT), String.join(", ", headers.values(name)));
        }

        return result;
    }

    /** Reads at most one byte past the limit, so an oversized body is refused without loading it whole. */
    private static String bodyOf(ResponseBody body, long maxBytes) throws IOException {
        if (body == null) {
            return "";
        }

        BufferedSource source = body.source();

        if (source.request(maxBytes + 1)) {
            throw new ResponseTooLargeException(maxBytes);
        }

        return Base64.encodeToString(source.getBuffer().readByteArray(), Base64.NO_WRAP);
    }
}
