import { createRequire } from 'node:module';
import type Sodium from 'libsodium-wrappers';

// libsodium-wrappers@0.7.16 ESM build'i bozuk relative import içerir ('./libsodium.mjs' shipped DEĞİL).
// CJS build (exports.require) sağlamdır; createRequire ile onu yüklüyoruz. (Geçici packaging workaround.)
const req = createRequire(import.meta.url);
const sodium = req('libsodium-wrappers') as typeof Sodium;

export default sodium;
