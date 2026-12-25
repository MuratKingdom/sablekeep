import { describe, it, expect } from 'vitest';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';

// STATİK GUARD: TypeScript kaynağında (packages + apps) hassas materyal LOGLANMAZ.
// Bir log çağrısı (console.* / logger.*) aşağıdaki tanımlayıcıları İÇERMEMELİ.
// İzinli loglar: olay adı + içeriksiz bağlam (roomId/memberId/mediaId/jobId/status).
// Flutter karşılığı: apps/mobile/test/no_secret_guard_test.dart

const FORBIDDEN = [
  'plaintext',
  'tokenplain',
  'privatekey',
  'sharedsecret',
  'sharedrx',
  'sharedtx',
  'sessionkey',
  'mediakey',
  'secretkey',
  'ciphertext',
  'env.ct',
  'rawenvelope',
  'jwt',
];

const LOG_CALL = /(console\.(log|info|warn|error|debug)|logger\.(log|info|warn|error|debug)|\.logger\.(info|warn|error|debug))\s*\(/;

function collectTsFiles(dir: string, out: string[]): void {
  let entries: string[];
  try {
    entries = readdirSync(dir);
  } catch {
    return;
  }
  for (const name of entries) {
    if (name === 'node_modules' || name === 'dist' || name === 'build') continue;
    const p = join(dir, name);
    if (statSync(p).isDirectory()) {
      collectTsFiles(p, out);
    } else if ((p.endsWith('.ts') || p.endsWith('.tsx')) && !p.endsWith('.test.ts')) {
      out.push(p);
    }
  }
}

describe('TS no-secret static guard', () => {
  it('packages + apps src içinde log çağrılarında hassas materyal yok', () => {
    const repoRoot = join(process.cwd(), '..', '..');
    const roots = [join(repoRoot, 'packages'), join(repoRoot, 'apps')];
    const files: string[] = [];
    roots.forEach((r) => collectTsFiles(r, files));

    const hits: string[] = [];
    for (const file of files) {
      const lines = readFileSync(file, 'utf8').split('\n');
      lines.forEach((line, i) => {
        if (!LOG_CALL.test(line)) return;
        const lower = line.toLowerCase();
        for (const f of FORBIDDEN) {
          if (lower.includes(f)) hits.push(`${file}:${i + 1}: ${f}`);
        }
      });
    }
    expect(hits, `Hassas materyal log çağrısında bulundu:\n${hits.join('\n')}`).toEqual([]);
  });
});
