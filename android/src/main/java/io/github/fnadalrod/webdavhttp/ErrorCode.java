package io.github.fnadalrod.webdavhttp;

import java.io.IOException;
import java.io.InterruptedIOException;
import java.net.UnknownServiceException;

import javax.net.ssl.SSLException;

/** The {@code code} a rejected call carries. The names are the JavaScript contract: do not rename them. */
enum ErrorCode {
    INVALID_REQUEST,
    CANCELLED,
    TIMEOUT,
    CLEARTEXT_NOT_PERMITTED,
    TLS,
    TOO_LARGE,
    NETWORK;

    /** Classifies a transport failure. OkHttp reports a blocked cleartext call as UnknownServiceException. */
    static ErrorCode of(IOException error) {
        if (error instanceof ResponseTooLargeException) {
            return TOO_LARGE;
        }

        if (error instanceof UnknownServiceException && String.valueOf(error.getMessage()).contains("CLEARTEXT")) {
            return CLEARTEXT_NOT_PERMITTED;
        }

        if (error instanceof SSLException) {
            return TLS;
        }

        if (error instanceof InterruptedIOException) {
            return TIMEOUT;
        }

        return NETWORK;
    }
}
