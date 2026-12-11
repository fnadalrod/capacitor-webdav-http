import XCTest

@testable import WebDavHttpPlugin

final class WebDavHttpClientTests: XCTestCase {
    private var client: WebDavHttpClient!

    override func setUp() {
        super.setUp()
        StubURLProtocol.reset()
        client = WebDavHttpClient(configuration: StubURLProtocol.configuration())
    }

    override func tearDown() {
        client.shutDown()
        StubURLProtocol.reset()
        super.tearDown()
    }

    func testSendsAWebDavMethodWithItsBytesAndReturnsTheAnswer() throws {
        StubURLProtocol.handler = { _, _ in
            StubURLProtocol.Reply(status: 207, headers: ["ETag": "\"e1\"", "Content-Type": "application/xml"], body: Data([0, 255]))
        }

        let response = try sendAndWait(["url": "https://cloud.test/dav/a.bin", "method": "PROPPATCH", "body": "AQID"]).get()

        XCTAssertEqual(StubURLProtocol.receivedRequests.first?.httpMethod, "PROPPATCH")
        XCTAssertEqual(StubURLProtocol.receivedBodies.first ?? nil, Data([1, 2, 3]))
        XCTAssertEqual(response.status, 207)
        XCTAssertEqual(response.headers["etag"], "\"e1\"")
        XCTAssertEqual(response.body, Data([0, 255]))
        XCTAssertEqual(response.asJs["body"] as? String, "AP8=")
    }

    func testResolvesErrorStatusesInsteadOfRejecting() throws {
        StubURLProtocol.handler = { _, _ in StubURLProtocol.Reply(status: 404) }

        let response = try sendAndWait(["url": "https://cloud.test/missing", "method": "GET"]).get()

        XCTAssertEqual(response.status, 404)
        XCTAssertEqual(response.asJs["body"] as? String, "")
    }

    func testSendsNoCookies() throws {
        StubURLProtocol.handler = { _, _ in StubURLProtocol.Reply(status: 200, headers: ["Set-Cookie": "session=1"]) }

        _ = try sendAndWait(["url": "https://cloud.test/a", "method": "GET"]).get()
        _ = try sendAndWait(["url": "https://cloud.test/a", "method": "GET"]).get()

        XCTAssertNil(StubURLProtocol.receivedRequests.last?.value(forHTTPHeaderField: "Cookie"))
    }

    func testRejectsABodyOverTheLimit() {
        StubURLProtocol.handler = { _, _ in StubURLProtocol.Reply(body: Data(count: 3)) }

        let result = sendAndWait(["url": "https://cloud.test/big", "method": "GET", "maxResponseBytes": 2])

        XCTAssertEqual(failureCode(result), .tooLarge)
    }

    func testCancelsByRequestId() {
        StubURLProtocol.handler = { _, _ in nil }
        let finished = expectation(description: "finished")
        var result: Result<WebDavHttpResponse, WebDavHttpError>?

        send(["url": "https://cloud.test/slow", "method": "GET", "requestId": "r1"]) {
            result = $0
            finished.fulfill()
        }
        client.cancel(requestId: "r1")

        wait(for: [finished], timeout: 5)
        XCTAssertEqual(failureCode(result!), .cancelled)
    }

    func testCancellingAnUnknownIdLeavesTheRestAlone() throws {
        StubURLProtocol.handler = { _, _ in StubURLProtocol.Reply(status: 204) }
        client.cancel(requestId: "nobody")

        XCTAssertEqual(try sendAndWait(["url": "https://cloud.test/a", "method": "DELETE", "requestId": "r2"]).get().status, 204)
    }

    func testTimesOutTheWholeCall() {
        StubURLProtocol.handler = { _, _ in nil }

        let result = sendAndWait(["url": "https://cloud.test/slow", "method": "PROPFIND", "timeoutMs": 50])

        XCTAssertEqual(failureCode(result), .timeout)
    }

    private func send(_ options: [String: Any], completion: @escaping (Result<WebDavHttpResponse, WebDavHttpError>) -> Void) {
        client.send(try! WebDavHttpRequest(options: options), completion: completion)
    }

    private func sendAndWait(_ options: [String: Any]) -> Result<WebDavHttpResponse, WebDavHttpError> {
        let finished = expectation(description: "finished")
        var result: Result<WebDavHttpResponse, WebDavHttpError>?

        send(options) {
            result = $0
            finished.fulfill()
        }
        wait(for: [finished], timeout: 5)

        return result!
    }

    private func failureCode(_ result: Result<WebDavHttpResponse, WebDavHttpError>) -> WebDavHttpErrorCode? {
        guard case .failure(let error) = result else {
            return nil
        }

        return error.code
    }
}
