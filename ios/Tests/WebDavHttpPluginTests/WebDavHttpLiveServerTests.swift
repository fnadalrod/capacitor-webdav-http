import XCTest

@testable import WebDavHttpPlugin

/// Runs against a real WebDAV server, only when one is given:
/// `TEST_RUNNER_WEBDAV_TEST_URL=http://localhost:9600/remote.php/dav/files/admin TEST_RUNNER_WEBDAV_TEST_AUTH=admin:secret scripts/test-ios.sh`.
/// `xcodebuild` hands `TEST_RUNNER_` variables to the tests without the prefix. The simulator shares
/// the Mac's network, so `localhost` is the Mac.
final class WebDavHttpLiveServerTests: XCTestCase {
    private var client: WebDavHttpClient!
    private var base = ""
    private var authorization = ""

    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let url = environment["WEBDAV_TEST_URL"], let auth = environment["WEBDAV_TEST_AUTH"] else {
            throw XCTSkip("Set WEBDAV_TEST_URL and WEBDAV_TEST_AUTH to run against a real server")
        }

        base = url + "/probe-\(UUID().uuidString)"
        authorization = "Basic " + Data(auth.utf8).base64EncodedString()
        client = WebDavHttpClient()
    }

    override func tearDown() {
        client?.shutDown()
        super.tearDown()
    }

    func testRoundTripsAFileThroughEveryWebDavMethod() throws {
        XCTAssertEqual(try status("MKCOL", base), 201)
        XCTAssertEqual(try status("PUT", base + "/a.bin", body: "AP8BAg=="), 201)
        XCTAssertEqual(try status("MOVE", base + "/a.bin", headers: ["Destination": base + "/b.bin"]), 201)
        XCTAssertEqual(try status("PROPFIND", base, headers: ["Depth": "1"]), 207)

        let download = try exchange("GET", base + "/b.bin").get()
        XCTAssertEqual(download.status, 200)
        XCTAssertEqual(download.body, Data([0, 255, 1, 2]))
        XCTAssertNotNil(download.headers["etag"])

        XCTAssertEqual(try status("DELETE", base), 204)
    }

    func testRefusesAnOversizedBodyAndAClosedPort() throws {
        XCTAssertEqual(try status("MKCOL", base), 201)
        XCTAssertEqual(try status("PUT", base + "/a.bin", body: "AP8BAg=="), 201)

        XCTAssertEqual(failureCode(exchange("GET", base + "/a.bin", extra: ["maxResponseBytes": 2])), .tooLarge)
        XCTAssertEqual(failureCode(exchange("GET", "http://localhost:1/")), .network)

        XCTAssertEqual(try status("DELETE", base), 204)
    }

    private func status(_ method: String, _ url: String, headers: [String: String] = [:], body: String? = nil) throws -> Int {
        try exchange(method, url, headers: headers, extra: body.map { ["body": $0] } ?? [:]).get().status
    }

    private func exchange(
        _ method: String,
        _ url: String,
        headers: [String: String] = [:],
        extra: [String: Any] = [:]
    ) -> Result<WebDavHttpResponse, WebDavHttpError> {
        let finished = expectation(description: method)
        var result: Result<WebDavHttpResponse, WebDavHttpError>?
        var options: [String: Any] = ["url": url, "method": method, "headers": headers.merging(["Authorization": authorization]) { first, _ in first }]
        options.merge(extra) { _, new in new }

        client.send(try! WebDavHttpRequest(options: options)) {
            result = $0
            finished.fulfill()
        }
        wait(for: [finished], timeout: 30)

        return result!
    }

    private func failureCode(_ result: Result<WebDavHttpResponse, WebDavHttpError>) -> WebDavHttpErrorCode? {
        guard case .failure(let error) = result else {
            return nil
        }

        return error.code
    }
}
