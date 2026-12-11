import Foundation

@testable import WebDavHttpPlugin

/// Answers the client's requests in-process. Each test sets `handler`; a handler that returns nil
/// never answers, which is how a test holds a request in flight.
final class StubURLProtocol: URLProtocol {
    struct Reply {
        var status = 200
        var headers: [String: String] = [:]
        var body = Data()
    }

    static var handler: ((URLRequest, Data?) -> Reply?)?
    static var receivedRequests: [URLRequest] = []
    static var receivedBodies: [Data?] = []

    static func reset() {
        handler = nil
        receivedRequests = []
        receivedBodies = []
    }

    static func configuration() -> URLSessionConfiguration {
        let configuration = WebDavHttpClient.defaultConfiguration()
        configuration.protocolClasses = [StubURLProtocol.self]

        return configuration
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let body = Self.bodyOf(request)

        Self.receivedRequests.append(request)
        Self.receivedBodies.append(body)

        guard let reply = Self.handler?(request, body) else {
            return
        }

        let response = HTTPURLResponse(url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: reply.headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: reply.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    /// URLSession hands a protocol the body as a stream, not as `httpBody`.
    private static func bodyOf(_ request: URLRequest) -> Data? {
        if let body = request.httpBody {
            return body
        }

        guard let stream = request.httpBodyStream else {
            return nil
        }

        return read(stream)
    }

    private static func read(_ stream: InputStream) -> Data {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)

        stream.open()
        defer { stream.close() }

        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }

        return data
    }
}
