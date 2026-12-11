import {registerPlugin} from '@capacitor/core';

import type {WebDavHttpPlugin} from './definitions.js';

const WebDavHttp = registerPlugin<WebDavHttpPlugin>('WebDavHttp', {
  web: () => import('./web.js').then(module => new module.WebDavHttpWeb())
});

export * from './definitions.js';
export {WebDavHttp};
