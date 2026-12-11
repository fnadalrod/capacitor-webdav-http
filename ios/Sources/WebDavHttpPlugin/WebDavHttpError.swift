import Foundation

/// The `code` a rejected call carries. The raw values are the JavaScript contract: do not rename them.
enum WebDavHttpErrorCode: String {
    case invalidRequest = "INVALID_REQUEST"
    case cancelled = "CANCELLED"
    case timeout = "TIMEOUT"
    case cleartextNotPermitted = "CLEARTEXT_NOT_PERMITTED"
    case tls = "TLS"
    case tooLarge = "TOO_LARGE"
    case network = "NETWORK"
}

struct WebDavHttpError: Error, Equatable {
    let code: WebDavHttpErrorCode
    let message: String

    static func invalidRequest(_ message: String) -> WebDavHttpError {
        WebDavHttpError(code: .invalidRequest, message: message)
    }

    static let cancelled = WebDavHttpError(code: .cancelled, message: "Request cancelled")
    static let timedOut = WebDavHttpError(code: .timeout, message: "The server did not answer in time")

    static func tooLarge(_ maxBytes: Int) -> WebDavHttpError {
        WebDavHttpError(code: .tooLarge, message: "Response body exceeds \(maxBytes) bytes")
    }

    /// Classifies a transport failure. App Transport Security reports a blocked `http://` call as
    /// `appTransportSecurityRequiresSecureConnection`, the iOS twin of Android's cleartext policy.
    static func of(_ error: Error) -> WebDavHttpError {
        let message = error.localizedDescription

        guard let urlError = error as? URLError else {
            return WebDavHttpError(code: .network, message: message)
        }

        return WebDavHttpError(code: code(of: urlError.code), message: message)
    }

    private static let tlsCodes: Set<URLError.Code> = [
        .secureConnectionFailed,
        .serverCertificateHasBadDate,
        .serverCertificateUntrusted,
        .serverCertificateHasUnknownRoot,
        .serverCertificateNotYetValid,
        .clientCertificateRejected,
        .clientCertificateRequired
    ]

    private static func code(of urlErrorCode: URLError.Code) -> WebDavHttpErrorCode {
        if tlsCodes.contains(urlErrorCode) {
            return .tls
        }

        switch urlErrorCode {
        case .cancelled:
            return .cancelled
        case .timedOut:
            return .timeout
        case .appTransportSecurityRequiresSecureConnection:
            return .cleartextNotPermitted
        case .dataLengthExceedsMaximum:
            return .tooLarge
        default:
            return .network
        }
    }
}
