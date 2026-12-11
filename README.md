# capacitor-webdav-http

HTTP with any method and binary bodies for Capacitor on Android (OkHttp) and iOS (URLSession).

Capacitor's own HTTP (`CapacitorHttp`) goes through `HttpURLConnection`, whose fixed method list
rejects `PROPFIND`, `MKCOL`, `MOVE` and the rest of WebDAV with a `ProtocolException`. This plugin
sends any RFC 9110 method token, so a Capacitor app can talk WebDAV (Nextcloud, ownCloud, a NAS)
without going through the WebView and its CORS rules. Both native sides keep the same contract, so
the JavaScript caller needs no platform branch.

## Platform support

| Platform | Status |
|---|---|
| Android | Supported, on OkHttp 4. No cookies, no cache: every exchange stands alone, and authentication is whatever headers you send |
| Web | Falls back to `fetch` with the same contract. Still subject to CORS: the server has to allow your origin |
| iOS (iPhone and iPad) | Supported from iOS 15, on `URLSession`. Same contract and error codes as Android: no cookies, no cache, no stored credentials |

## Install

```bash
npm install capacitor-webdav-http
npx cap sync
```

If your `capacitor.config.ts` lists `android.includePlugins` or `ios.includePlugins`, add
`capacitor-webdav-http` to it. On iOS the plugin works with Swift Package Manager (the default for
new Capacitor 8 projects) and with CocoaPods.

## Use

```ts
import {WebDavHttp} from 'capacitor-webdav-http';

const response = await WebDavHttp.request({
  url: 'https://cloud.example.com/remote.php/dav/files/alice/',
  method: 'PROPFIND',
  headers: {Authorization: 'Basic ' + btoa('alice:app-password'), Depth: '1'},
});

response.status;  // 207
response.headers; // lower-case names
atob(response.body); // the multistatus XML
```

Bodies travel base64-encoded in both directions:

```ts
await WebDavHttp.request({
  url: 'https://cloud.example.com/remote.php/dav/files/alice/notes/a.bin',
  method: 'PUT',
  headers: {Authorization: auth},
  body: base64OfYourBytes,
});
```

Do not return the plugin object itself from an `async` function: like every Capacitor plugin it is
a proxy that answers any property, so the promise asks it for `then` and fails with
`"WebDavHttp.then()" is not implemented`. Wrap it (`return {plugin: WebDavHttp}`) or call it directly.

## API

### `request(options)`

| Option | Type | Default | |
|---|---|---|---|
| `url` | `string` | | Absolute `http://` or `https://` URL |
| `method` | `string` | | Any method token, `PROPFIND` included |
| `headers` | `Record<string, string>` | `{}` | No CR, LF or NUL in values |
| `body` | `string` | | Base64. Ignored for `GET` and `HEAD` |
| `timeoutMs` | `number` | `120000` | Whole call: connect, write and read |
| `maxResponseBytes` | `number` | 64 MiB | Larger bodies reject with `TOO_LARGE` |
| `requestId` | `string` | | Lets `cancel` find the call |

Resolves with `{status, headers, body}` for every status the server answers, 4xx and 5xx included.

### `cancel({requestId})`

Cancels the in-flight request with that id; it rejects with `CANCELLED`.

### Error codes

A rejected `request` carries `code`: `INVALID_REQUEST`, `CANCELLED`, `TIMEOUT`,
`CLEARTEXT_NOT_PERMITTED` (plain `http://` blocked by the app's network security policy on Android or
by App Transport Security on iOS), `TLS`,
`TOO_LARGE` or `NETWORK`.

## Limits

- The whole body is held in memory and crosses the bridge as base64: fine for documents and images,
  not for gigabyte files.
- No upload or download progress.
- Certificates are validated against the system trust store. Android apps do not trust user-installed
  CAs by default, so a self-signed server needs a `network_security_config` in your app. On iOS a
  self-signed server works only once its CA is installed and trusted in Settings.
- iOS blocks plain `http://` to a host name (`CLEARTEXT_NOT_PERMITTED`) unless your `Info.plist`
  relaxes App Transport Security. Bare IP addresses (`http://192.168.1.20`) are outside ATS and go
  through.
- iOS asks the user for local network access the first time the app reaches a LAN address (a NAS at
  `192.168.x.x`); until it is granted the request fails with `NETWORK`. Add
  `NSLocalNetworkUsageDescription` to your `Info.plist` so the prompt says why.

## Development

```bash
npm install
npm test   # builds and runs the web-side tests with node --test
```

The Android side compiles as part of the host app (`npx cap sync android` and a Gradle build).

The iOS side has its own XCTest suite, run on a simulator:

```bash
npm run test:ios
# also against a real WebDAV server:
TEST_RUNNER_WEBDAV_TEST_URL=http://localhost:9600/remote.php/dav/files/admin \
TEST_RUNNER_WEBDAV_TEST_AUTH=admin:password npm run test:ios
```

## License

MIT
