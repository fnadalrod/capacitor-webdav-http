import assert from 'node:assert/strict';
import {beforeEach, test} from 'node:test';

import {WebDavHttpWeb} from '../dist/esm/web.js';

let calls;

function respondWith(status, body = '', headers = {}) {
  globalThis.fetch = async (url, init) => {
    calls.push({url, init});
    return new Response(body, {status, headers});
  };
}

beforeEach(() => {
  calls = [];
});

test('sends a WebDAV method as is and returns status, lower-case headers and a base64 body', async () => {
  respondWith(207, '<multistatus/>', {ETag: '"e1"'});

  const response = await new WebDavHttpWeb().request({url: 'https://cloud.test/dav/', method: 'PROPFIND', headers: {Depth: '1'}});

  assert.equal(calls[0].init.method, 'PROPFIND');
  assert.equal(calls[0].init.headers.Depth, '1');
  assert.equal(response.status, 207);
  assert.equal(response.headers.etag, '"e1"');
  assert.equal(atob(response.body), '<multistatus/>');
});

test('decodes the base64 body it sends, and sends none with GET', async () => {
  respondWith(201);
  const plugin = new WebDavHttpWeb();

  await plugin.request({url: 'https://cloud.test/a.bin', method: 'PUT', body: btoa(String.fromCharCode(0, 255, 7))});
  await plugin.request({url: 'https://cloud.test/a.bin', method: 'GET', body: btoa('ignored')});

  assert.deepEqual([...calls[0].init.body], [0, 255, 7]);
  assert.equal(calls[1].init.body, undefined);
});

test('a 4xx answer resolves: only transport failures reject', async () => {
  respondWith(401);

  const response = await new WebDavHttpWeb().request({url: 'https://cloud.test/', method: 'GET'});

  assert.equal(response.status, 401);
});

test('a body over maxResponseBytes rejects with TOO_LARGE', async () => {
  respondWith(200, 'abcdef');

  await assert.rejects(
    new WebDavHttpWeb().request({url: 'https://cloud.test/', method: 'GET', maxResponseBytes: 3}),
    {code: 'TOO_LARGE'}
  );
});

test('cancel rejects the request with that id with CANCELLED', async () => {
  globalThis.fetch = (_url, init) => new Promise((_resolve, reject) => {
    init.signal.addEventListener('abort', () => reject(Object.assign(new Error('aborted'), {name: 'AbortError'})));
  });
  const plugin = new WebDavHttpWeb();

  const pending = plugin.request({url: 'https://cloud.test/', method: 'GET', requestId: 'r1'});
  await plugin.cancel({requestId: 'r1'});

  await assert.rejects(pending, {code: 'CANCELLED'});
});

test('a network failure rejects with NETWORK', async () => {
  globalThis.fetch = async () => {
    throw new TypeError('Failed to fetch');
  };

  await assert.rejects(new WebDavHttpWeb().request({url: 'https://cloud.test/', method: 'GET'}), {code: 'NETWORK'});
});
