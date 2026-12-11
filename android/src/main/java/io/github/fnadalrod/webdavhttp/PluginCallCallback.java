package io.github.fnadalrod.webdavhttp;

import androidx.annotation.NonNull;

import com.getcapacitor.PluginCall;

import java.io.IOException;

import okhttp3.Call;
import okhttp3.Callback;
import okhttp3.Response;

/** Settles the JavaScript promise when OkHttp finishes, on OkHttp's thread. */
final class PluginCallCallback implements Callback {
    private final PluginCall pluginCall;
    private final String requestId;
    private final long maxResponseBytes;
    private final InFlightCalls inFlightCalls;
    private final ResponseConverter responseConverter;

    PluginCallCallback(
        PluginCall pluginCall,
        String requestId,
        long maxResponseBytes,
        InFlightCalls inFlightCalls,
        ResponseConverter responseConverter
    ) {
        this.pluginCall = pluginCall;
        this.requestId = requestId;
        this.maxResponseBytes = maxResponseBytes;
        this.inFlightCalls = inFlightCalls;
        this.responseConverter = responseConverter;
    }

    @Override
    public void onResponse(@NonNull Call call, @NonNull Response response) {
        try (response) {
            pluginCall.resolve(responseConverter.toJs(response, maxResponseBytes));
            inFlightCalls.finish(requestId);
        } catch (IOException error) {
            onFailure(call, error);
        }
    }

    @Override
    public void onFailure(@NonNull Call call, @NonNull IOException error) {
        boolean wasCancelled = inFlightCalls.finish(requestId);
        ErrorCode code = wasCancelled ? ErrorCode.CANCELLED : ErrorCode.of(error);

        pluginCall.reject(messageOf(error), code.name(), error);
    }

    private static String messageOf(IOException error) {
        String message = error.getMessage();

        return message == null ? error.getClass().getSimpleName() : message;
    }
}
