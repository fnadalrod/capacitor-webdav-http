import Foundation

/// One request in flight: what has arrived so far and, if it was stopped on purpose, why.
///
/// `URLSession` reports a cancelled task as `URLError.cancelled` whatever the reason, so the reason
/// (the caller cancelled, the deadline passed, the body grew too big) is kept here before cancelling.
final class WebDavHttpExchange {
    let requestId: String?
    let maxResponseBytes: Int
    let completion: (Result<WebDavHttpResponse, WebDavHttpError>) -> Void
    private(set) var response: HTTPURLResponse?
    private(set) var body = Data()
    private(set) var stopReason: WebDavHttpError?
    var deadline: DispatchWorkItem?
    weak var task: URLSessionTask?

    init(
        requestId: String?,
        maxResponseBytes: Int,
        completion: @escaping (Result<WebDavHttpResponse, WebDavHttpError>) -> Void
    ) {
        self.requestId = requestId
        self.maxResponseBytes = maxResponseBytes
        self.completion = completion
    }

    /// The first reason wins: a deadline that fires while a cancel is already under way stays a cancel.
    func stop(_ reason: WebDavHttpError) {
        if stopReason == nil {
            stopReason = reason
        }

        task?.cancel()
    }

    /// False when the declared length is already over the limit.
    func accept(_ response: HTTPURLResponse) -> Bool {
        self.response = response

        return response.expectedContentLength <= Int64(maxResponseBytes)
    }

    /// False once the body has grown past the limit.
    func append(_ data: Data) -> Bool {
        body.append(data)

        return body.count <= maxResponseBytes
    }

    func finish(with error: Error?) -> Result<WebDavHttpResponse, WebDavHttpError> {
        deadline?.cancel()

        if let stopReason {
            return .failure(stopReason)
        }

        if let error {
            return .failure(.of(error))
        }

        guard let response else {
            return .failure(WebDavHttpError(code: .network, message: "The server sent no HTTP response"))
        }

        return .success(WebDavHttpResponse(response: response, body: body))
    }
}
