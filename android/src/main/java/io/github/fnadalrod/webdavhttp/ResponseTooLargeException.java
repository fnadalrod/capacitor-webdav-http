package io.github.fnadalrod.webdavhttp;

import java.io.IOException;

/** The response body is bigger than the caller's {@code maxResponseBytes}. */
final class ResponseTooLargeException extends IOException {
    ResponseTooLargeException(long maxBytes) {
        super("Response body exceeds " + maxBytes + " bytes");
    }
}
