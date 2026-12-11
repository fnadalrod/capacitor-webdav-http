/**
 * Options for a single HTTP exchange.
 *
 * Unlike `CapacitorHttp`, the method is not restricted to the verbs `HttpURLConnection` knows:
 * `PROPFIND`, `MKCOL`, `MOVE`, `COPY`, `LOCK` and any other RFC 9110 token are sent as is.
 */
export interface WebDavHttpRequestOptions {
  /** Absolute `http://` or `https://` URL. */
  url: string;
  /** Any HTTP method token, for example `PROPFIND`. */
  method: string;
  /** Request headers. Values must not contain CR, LF or NUL. */
  headers?: Record<string, string>;
  /** Request body, base64-encoded. Ignored for `GET` and `HEAD`. */
  body?: string;
  /** Whole-call timeout in milliseconds (connect, write and read). Defaults to 120000. */
  timeoutMs?: number;
  /** Largest response body accepted, in bytes. Defaults to 64 MiB. Larger bodies reject with `TOO_LARGE`. */
  maxResponseBytes?: number;
  /** Caller-chosen id that {@link WebDavHttpPlugin.cancel} can refer to. */
  requestId?: string;
}

export interface WebDavHttpResponse {
  status: number;
  /** Header names in lower case. Repeated headers are joined with `, `. */
  headers: Record<string, string>;
  /** Response body, base64-encoded. Empty string when there is none. */
  body: string;
}

/**
 * The `code` a rejected {@link WebDavHttpPlugin.request} carries.
 *
 * - `INVALID_REQUEST`: bad URL, method or header; nothing was sent.
 * - `CANCELLED`: {@link WebDavHttpPlugin.cancel} was called.
 * - `TIMEOUT`: the call did not finish within `timeoutMs`.
 * - `CLEARTEXT_NOT_PERMITTED`: plain `http://` blocked by the app's network security policy.
 * - `TLS`: the certificate was not trusted or the handshake failed.
 * - `TOO_LARGE`: the response body exceeded `maxResponseBytes`.
 * - `NETWORK`: any other transport failure (DNS, refused connection, reset).
 */
export type WebDavHttpErrorCode =
  | 'INVALID_REQUEST'
  | 'CANCELLED'
  | 'TIMEOUT'
  | 'CLEARTEXT_NOT_PERMITTED'
  | 'TLS'
  | 'TOO_LARGE'
  | 'NETWORK';

export interface WebDavHttpPlugin {
  /** Sends one request and resolves with whatever status the server answered, 4xx and 5xx included. */
  request(options: WebDavHttpRequestOptions): Promise<WebDavHttpResponse>;
  /** Cancels the in-flight request with that id. Does nothing if there is none. */
  cancel(options: {requestId: string}): Promise<void>;
}
