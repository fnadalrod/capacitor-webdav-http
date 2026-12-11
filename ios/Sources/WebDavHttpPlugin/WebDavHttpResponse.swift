import Foundation

/// `{status, headers, body}`, with lower-case header names and the body base64-encoded.
struct WebDavHttpResponse: Equatable {
    let status: Int
    let headers: [String: String]
    let body: Data

    /// `HTTPURLResponse` already joins repeated headers with ", ", as RFC 9110 allows.
    init(response: HTTPURLResponse, body: Data) {
        var headers: [String: String] = [:]

        for (name, value) in response.allHeaderFields {
            headers[String(describing: name).lowercased()] = String(describing: value)
        }

        self.status = response.statusCode
        self.headers = headers
        self.body = body
    }

    var asJs: [String: Any] {
        ["status": status, "headers": headers, "body": body.base64EncodedString()]
    }
}
