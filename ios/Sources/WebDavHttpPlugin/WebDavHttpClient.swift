import Foundation

/// HTTP with any method and binary bodies, on `URLSession`. Knows nothing about Capacitor.
///
/// Every piece of state lives on one serial queue, which is also the session's delegate queue: the
/// delegate callbacks, `send`, `cancel` and the deadlines never run at the same time, and a `cancel`
/// sent right after its `send` always finds the request.
///
/// The session keeps no cookies, no cache and no credentials, so every exchange stands alone;
/// authentication is whatever headers the caller sends.
final class WebDavHttpClient: NSObject {
    private let queue = DispatchQueue(label: "io.github.fnadalrod.webdavhttp")
    private var exchanges: [Int: WebDavHttpExchange] = [:]
    private var session: URLSession?

    init(configuration: URLSessionConfiguration = WebDavHttpClient.defaultConfiguration()) {
        super.init()

        let delegateQueue = OperationQueue()
        delegateQueue.underlyingQueue = queue
        delegateQueue.maxConcurrentOperationCount = 1
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: delegateQueue)
    }

    static func defaultConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        return configuration
    }

    /// Calls `completion` once, on the client's queue, for every status the server answers.
    func send(_ request: WebDavHttpRequest, completion: @escaping (Result<WebDavHttpResponse, WebDavHttpError>) -> Void) {
        queue.async { [self] in
            guard let task = session?.dataTask(with: request.urlRequest) else {
                completion(.failure(WebDavHttpError(code: .network, message: "The client was shut down")))
                return
            }

            let exchange = WebDavHttpExchange(
                requestId: request.requestId,
                maxResponseBytes: request.maxResponseBytes,
                completion: completion
            )
            exchange.task = task
            exchange.deadline = scheduleDeadline(for: exchange, afterMs: request.timeoutMs)
            exchanges[task.taskIdentifier] = exchange
            task.resume()
        }
    }

    /// Does nothing if no request in flight carries that id.
    func cancel(requestId: String) {
        queue.async { [self] in
            exchanges.values.first { $0.requestId == requestId }?.stop(.cancelled)
        }
    }

    /// Cancels everything in flight and releases the session, which otherwise keeps its delegate alive.
    func shutDown() {
        queue.async { [self] in
            session?.invalidateAndCancel()
            session = nil
        }
    }

    /// Covers the whole call. `URLRequest.timeoutInterval` only bounds the silence between two packets.
    private func scheduleDeadline(for exchange: WebDavHttpExchange, afterMs timeoutMs: Double) -> DispatchWorkItem {
        let deadline = DispatchWorkItem { [weak exchange] in
            exchange?.stop(.timedOut)
        }

        queue.asyncAfter(deadline: .now() + .milliseconds(Int(timeoutMs)), execute: deadline)

        return deadline
    }
}

extension WebDavHttpClient: URLSessionDataDelegate {
    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        guard let exchange = exchanges[dataTask.taskIdentifier], let httpResponse = response as? HTTPURLResponse else {
            completionHandler(.cancel)
            return
        }

        guard exchange.accept(httpResponse) else {
            exchange.stop(.tooLarge(exchange.maxResponseBytes))
            completionHandler(.cancel)
            return
        }

        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let exchange = exchanges[dataTask.taskIdentifier], !exchange.append(data) else {
            return
        }

        exchange.stop(.tooLarge(exchange.maxResponseBytes))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let exchange = exchanges.removeValue(forKey: task.taskIdentifier) else {
            return
        }

        exchange.completion(exchange.finish(with: error))
    }
}
