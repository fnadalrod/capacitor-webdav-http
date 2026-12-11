import {WebPlugin} from '@capacitor/core';

import {base64OfBytes, bytesOfBase64} from './base64.js';
import type {WebDavHttpErrorCode, WebDavHttpPlugin, WebDavHttpRequestOptions, WebDavHttpResponse} from './definitions.js';

const DEFAULT_TIMEOUT_MS = 120_000;
const DEFAULT_MAX_RESPONSE_BYTES = 64 * 1024 * 1024;

/**
 * Browser fallback on top of `fetch`, with the same contract as the native side.
 *
 * `fetch` already accepts WebDAV methods, but it is still bound by CORS: the server has to allow the
 * page's origin, the methods and the headers. A CORS failure and an unreachable server look the same
 * from inside the page, so both reject with `NETWORK`.
 */
export class WebDavHttpWeb extends WebPlugin implements WebDavHttpPlugin {
  private readonly inFlight = new Map<string, AbortController>();

  async request(options: WebDavHttpRequestOptions): Promise<WebDavHttpResponse> {
    const controller = new AbortController();
    const state = {timedOut: false};
    const timer = setTimeout(() => {
      state.timedOut = true;
      controller.abort();
    }, options.timeoutMs ?? DEFAULT_TIMEOUT_MS);

    this.track(options.requestId, controller);

    try {
      const response = await fetch(options.url, this.initOf(options, controller.signal));

      return await this.readResponse(response, options.maxResponseBytes ?? DEFAULT_MAX_RESPONSE_BYTES);
    } catch (error) {
      throw this.translate(error, state.timedOut);
    } finally {
      clearTimeout(timer);
      this.untrack(options.requestId);
    }
  }

  async cancel(options: {requestId: string}): Promise<void> {
    this.inFlight.get(options.requestId)?.abort();
  }

  private track(requestId: string | undefined, controller: AbortController): void {
    if (requestId) {
      this.inFlight.set(requestId, controller);
    }
  }

  private untrack(requestId: string | undefined): void {
    if (requestId) {
      this.inFlight.delete(requestId);
    }
  }

  private initOf(options: WebDavHttpRequestOptions, signal: AbortSignal): RequestInit {
    const method = options.method.toUpperCase();
    const carriesBody = method !== 'GET' && method !== 'HEAD' && !!options.body;

    return {
      method: options.method,
      headers: options.headers,
      credentials: 'omit',
      cache: 'no-store',
      signal,
      ...(carriesBody ? {body: bytesOfBase64(options.body as string) as BodyInit} : {})
    };
  }

  private async readResponse(response: Response, maxBytes: number): Promise<WebDavHttpResponse> {
    const bytes = new Uint8Array(await response.arrayBuffer());

    if (bytes.byteLength > maxBytes) {
      throw new WebDavHttpError('TOO_LARGE', `Response body exceeds ${maxBytes} bytes`);
    }

    const headers: Record<string, string> = {};
    response.headers.forEach((value, name) => {
      headers[name.toLowerCase()] = value;
    });

    return {status: response.status, headers, body: base64OfBytes(bytes)};
  }

  private translate(error: unknown, timedOut: boolean): Error {
    if (error instanceof WebDavHttpError) {
      return error;
    }

    if ((error as {name?: string})?.name === 'AbortError') {
      return timedOut
        ? new WebDavHttpError('TIMEOUT', 'The server did not answer in time')
        : new WebDavHttpError('CANCELLED', 'Request cancelled');
    }

    return new WebDavHttpError('NETWORK', error instanceof Error ? error.message : String(error));
  }
}

/** Same shape as a rejected native call: `message` plus `code`. */
class WebDavHttpError extends Error {
  constructor(public readonly code: WebDavHttpErrorCode, message: string) {
    super(message);
  }
}
