import XCTest

@testable import WebDavHttpPlugin

final class WebDavHttpErrorTests: XCTestCase {
    func testClassifiesTransportFailuresWithTheAndroidCodes() {
        let expected: [(URLError.Code, WebDavHttpErrorCode)] = [
            (.cancelled, .cancelled),
            (.timedOut, .timeout),
            (.appTransportSecurityRequiresSecureConnection, .cleartextNotPermitted),
            (.serverCertificateUntrusted, .tls),
            (.serverCertificateHasUnknownRoot, .tls),
            (.secureConnectionFailed, .tls),
            (.dataLengthExceedsMaximum, .tooLarge),
            (.cannotConnectToHost, .network),
            (.notConnectedToInternet, .network),
            (.cannotFindHost, .network)
        ]

        for (urlErrorCode, code) in expected {
            XCTAssertEqual(WebDavHttpError.of(URLError(urlErrorCode)).code, code, "\(urlErrorCode)")
        }
    }

    func testAnythingElseIsANetworkFailure() {
        XCTAssertEqual(WebDavHttpError.of(NSError(domain: "other", code: 1)).code, .network)
    }

    func testCodesAreTheJavaScriptContract() {
        let names = [
            WebDavHttpErrorCode.invalidRequest, .cancelled, .timeout, .cleartextNotPermitted, .tls, .tooLarge, .network
        ].map(\.rawValue)

        XCTAssertEqual(names, ["INVALID_REQUEST", "CANCELLED", "TIMEOUT", "CLEARTEXT_NOT_PERMITTED", "TLS", "TOO_LARGE", "NETWORK"])
    }
}
