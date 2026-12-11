package io.github.fnadalrod.webdavhttp;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import okhttp3.Call;

/**
 * The calls that carry a {@code requestId}, so {@code cancel} can find them.
 *
 * It also remembers which ones were cancelled on purpose: OkHttp reports a cancelled call as a plain
 * IOException, indistinguishable from a dropped connection.
 */
final class InFlightCalls {
    private final Map<String, Call> calls = new ConcurrentHashMap<>();
    private final Map<String, Boolean> cancelled = new ConcurrentHashMap<>();

    void track(String requestId, Call call) {
        if (requestId != null) {
            calls.put(requestId, call);
        }
    }

    void cancel(String requestId) {
        Call call = requestId == null ? null : calls.get(requestId);

        if (call == null) {
            return;
        }

        cancelled.put(requestId, Boolean.TRUE);
        call.cancel();
    }

    /** Forgets the call and tells whether it ended because someone cancelled it. */
    boolean finish(String requestId) {
        if (requestId == null) {
            return false;
        }

        calls.remove(requestId);

        return cancelled.remove(requestId) != null;
    }
}
