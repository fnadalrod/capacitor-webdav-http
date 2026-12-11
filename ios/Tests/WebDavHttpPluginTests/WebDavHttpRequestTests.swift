import XCTest

@testable import WebDavHttpPlugin

final class WebDavHttpRequestTests: XCTestCase {
    private let url = "https://cloud.test/dav/"

    func testKeepsAWebDavMethodAsIs() throws {
        let request = try WebDavHttpRequest(options: ["url": url, "method": "PROPFIND"])

        XCTAssertEqual(request.urlRequest.httpMethod, "PROPFIND")
        XCTAssertEqual(request.urlRequest.url?.absoluteString, url)
    }

    func testDecodesTheBase64Body() throws {
        let request = try WebDavHttpRequest(options: ["url": url, "method": "PUT", "body": "AP8BAg=="])

        XCTAssertEqual(request.urlRequest.httpBody, Data([0, 255, 1, 2]))
    }

    func testDropsTheBodyOfGetAndHead() throws {
        for method in ["GET", "head"] {
            let request = try WebDavHttpRequest(options: ["url": url, "method": method, "body": "AP8BAg=="])

            XCTAssertNil(request.urlRequest.httpBody, method)
        }
    }

    func testSendsTheHeadersAndAnEmptyValueForANonString() throws {
        let request = try WebDavHttpRequest(options: ["url": url, "method": "PROPFIND", "headers": ["Depth": "1", "X-Count": 3]])

        XCTAssertEqual(request.urlRequest.value(forHTTPHeaderField: "Depth"), "1")
        XCTAssertEqual(request.urlRequest.value(forHTTPHeaderField: "X-Count"), "")
    }

    func testReadsTheLimitsAndTheIdWithDefaultsForMissingOrNonPositiveValues() throws {
        let explicit = try WebDavHttpRequest(options: ["url": url, "method": "GET", "timeoutMs": 1500, "maxResponseBytes": 2, "requestId": "r1"])
        let defaulted = try WebDavHttpRequest(options: ["url": url, "method": "GET", "timeoutMs": 0])

        XCTAssertEqual(explicit.timeoutMs, 1500)
        XCTAssertEqual(explicit.urlRequest.timeoutInterval, 1.5)
        XCTAssertEqual(explicit.maxResponseBytes, 2)
        XCTAssertEqual(explicit.requestId, "r1")
        XCTAssertEqual(defaulted.timeoutMs, WebDavHttpRequest.defaultTimeoutMs)
        XCTAssertEqual(defaulted.maxResponseBytes, WebDavHttpRequest.defaultMaxResponseBytes)
        XCTAssertNil(defaulted.requestId)
    }

    func testRejectsWhatCannotBeSent() {
        let invalid: [[String: Any]] = [
            ["url": "nope", "method": "GET"],
            ["url": "ftp://cloud.test/", "method": "GET"],
            ["method": "GET"],
            ["url": url],
            ["url": url, "method": "BAD METHOD"],
            ["url": url, "method": "GET", "headers": ["X-Evil": "a\r\nInjected: 1"]],
            ["url": url, "method": "GET", "headers": ["Bad Name": "1"]],
            ["url": url, "method": "PUT", "body": "%%%"]
        ]

        for options in invalid {
            XCTAssertThrowsError(try WebDavHttpRequest(options: options), "\(options)") { error in
                XCTAssertEqual((error as? WebDavHttpError)?.code, .invalidRequest)
            }
        }
    }
}
