import Capacitor
import Foundation

/// Capacitor bridge over `WebDavHttpClient`.
///
/// Same contract as the Android side, so the JavaScript caller needs no platform branch: any RFC 9110
/// method token, base64 bodies, a whole-call timeout, a response size cap, cancellation by
/// `requestId` and the same error codes.
@objc(WebDavHttpPlugin)
public class WebDavHttpPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "WebDavHttpPlugin"
    public let jsName = "WebDavHttp"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "request", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cancel", returnType: CAPPluginReturnPromise)
    ]

    private let client = WebDavHttpClient()

    @objc func request(_ call: CAPPluginCall) {
        let request: WebDavHttpRequest

        do {
            request = try WebDavHttpRequest(options: optionsOf(call))
        } catch let error as WebDavHttpError {
            call.reject(error.message, error.code.rawValue)
            return
        } catch {
            call.reject(error.localizedDescription, WebDavHttpErrorCode.invalidRequest.rawValue)
            return
        }

        client.send(request) { result in
            switch result {
            case .success(let response):
                call.resolve(response.asJs)
            case .failure(let error):
                call.reject(error.message, error.code.rawValue)
            }
        }
    }

    @objc func cancel(_ call: CAPPluginCall) {
        if let requestId = call.getString("requestId") {
            client.cancel(requestId: requestId)
        }

        call.resolve()
    }

    private func optionsOf(_ call: CAPPluginCall) -> [String: Any] {
        var options: [String: Any] = [:]

        for (key, value) in call.options ?? [:] {
            if let name = key as? String {
                options[name] = value
            }
        }

        return options
    }
}
