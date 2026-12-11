import Foundation

/// The JavaScript options, read and checked. Building one never touches the network.
struct WebDavHttpRequest {
    static let defaultTimeoutMs = 120_000.0
    static let defaultMaxResponseBytes = 64 * 1024 * 1024

    /// Methods that never carry a body, as on Android: a body sent with them is dropped.
    private static let methodsWithoutBody: Set<String> = ["GET", "HEAD"]

    /// RFC 9110 `tchar`: what a method or a header name may be made of.
    private static let tokenCharacters = CharacterSet(
        charactersIn: "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    )
    private static let forbiddenValueCharacters = CharacterSet(charactersIn: "\r\n\0")

    let urlRequest: URLRequest
    let timeoutMs: Double
    let maxResponseBytes: Int
    let requestId: String?

    /// Reads only the known keys: the options also carry the bridge's own bookkeeping.
    init(options: [String: Any]) throws {
        let method = try Self.requireMethod(options["method"])
        let timeoutMs = Self.positiveNumber(options["timeoutMs"])?.doubleValue ?? Self.defaultTimeoutMs
        var urlRequest = URLRequest(url: try Self.requireUrl(options["url"]))

        urlRequest.httpMethod = method
        urlRequest.timeoutInterval = timeoutMs / 1000
        urlRequest.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        urlRequest.httpShouldHandleCookies = false
        try Self.headers(of: options["headers"]).forEach { urlRequest.setValue($0.value, forHTTPHeaderField: $0.key) }
        urlRequest.httpBody = try Self.body(of: options["body"], method: method)

        self.urlRequest = urlRequest
        self.timeoutMs = timeoutMs
        self.maxResponseBytes = Self.positiveNumber(options["maxResponseBytes"])?.intValue ?? Self.defaultMaxResponseBytes
        self.requestId = options["requestId"] as? String
    }

    private static func requireMethod(_ value: Any?) throws -> String {
        guard let method = value as? String, isToken(method) else {
            throw WebDavHttpError.invalidRequest("method must be an HTTP method token")
        }

        return method
    }

    private static func requireUrl(_ value: Any?) throws -> URL {
        guard let text = value as? String, let url = URL(string: text), isHttp(url) else {
            throw WebDavHttpError.invalidRequest("url must be an absolute http or https URL")
        }

        return url
    }

    private static func isHttp(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()

        return (scheme == "http" || scheme == "https") && !(url.host ?? "").isEmpty
    }

    /// A value that is not a string is sent empty, like `JSObject.getString` with a default on Android.
    private static func headers(of value: Any?) throws -> [String: String] {
        let source = value as? [String: Any] ?? [:]
        var headers: [String: String] = [:]

        for (name, rawValue) in source {
            headers[name] = try checkedHeader(name: name, value: rawValue as? String ?? "")
        }

        return headers
    }

    private static func checkedHeader(name: String, value: String) throws -> String {
        guard isToken(name), value.rangeOfCharacter(from: forbiddenValueCharacters) == nil else {
            throw WebDavHttpError.invalidRequest("Invalid header \(name)")
        }

        return value
    }

    private static func body(of value: Any?, method: String) throws -> Data? {
        guard !methodsWithoutBody.contains(method.uppercased()), let base64 = value as? String, !base64.isEmpty else {
            return nil
        }

        guard let bytes = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else {
            throw WebDavHttpError.invalidRequest("body must be base64")
        }

        return bytes
    }

    private static func positiveNumber(_ value: Any?) -> NSNumber? {
        guard let number = value as? NSNumber, number.doubleValue > 0 else {
            return nil
        }

        return number
    }

    private static func isToken(_ text: String) -> Bool {
        !text.isEmpty && text.unicodeScalars.allSatisfy { tokenCharacters.contains($0) }
    }
}
