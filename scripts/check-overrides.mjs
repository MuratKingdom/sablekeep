/**
 * pnpm override drift kontrolü.
 *
 * Override'lar iki yerde durmak zorunda:
 *   - package.json > pnpm.overrides      → pnpm 9 burayı okur (packageManager pini)
 *   - pnpm-workspace.yaml > overrides    → pnpm 10+ burayı okur
 *
 * pnpm 10+ artık package.json'daki "pnpm" alanını okumuyor. packageManager
 * bir gün pnpm@10/11'e çekilirse, tek yerde duran override'lar HATA VERMEDEN
 * düşer ve `pnpm audit` sessizce 0'dan 13'e geri çıkar. Bu betik ikisini
 * karşılaştırır ve ayrışma anında CI'yı kırar.
 */
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');

/**
 * pnpm-workspace.yaml'daki `overrides:` bloğunu okur.
 * Tam bir YAML ayrıştırıcı değil; bu dosyanın formatını bilerek dar tutuyoruz:
 * her satır `  "anahtar": "değer"` olmak zorunda. Tanınmayan satırda susmak
 * yerine hata fırlatır — sessiz eksik okuma, kontrolün kendisini yalancı yapar.
 */
function readWorkspaceOverrides(text) {
  const lines = text.split(/\r?\n/);
  const start = lines.findIndex((l) => /^overrides:\s*$/.test(l));
  if (start === -1) return null;

  const out = {};
  for (let i = start + 1; i < lines.length; i++) {
    const line = lines[i];
    if (line.trim() === '' || line.trimStart().startsWith('#')) continue;
    if (!/^\s/.test(line)) break; // blok bitti

    const m = line.match(/^\s+"([^"]+)":\s*"([^"]+)"\s*$/);
    if (!m) {
      throw new Error(
        `pnpm-workspace.yaml overrides bloğunda ayrıştırılamayan satır: ${JSON.stringify(line)}\n` +
          'Beklenen biçim:   "paket@aralık": "^sürüm"',
      );
    }
    out[m[1]] = m[2];
  }
  return out;
}

const pkg = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'));
const fromPkg = pkg.pnpm?.overrides ?? {};
const fromWs = readWorkspaceOverrides(readFileSync(join(ROOT, 'pnpm-workspace.yaml'), 'utf8'));

if (fromWs === null) {
  console.error('HATA: pnpm-workspace.yaml içinde `overrides:` bloğu yok.');
  console.error('pnpm 10+ override\'ları yalnızca oradan okur; blok eksikse sessizce kaybolurlar.');
  process.exit(1);
}

const keys = [...new Set([...Object.keys(fromPkg), ...Object.keys(fromWs)])].sort();
const drift = keys
  .filter((k) => fromPkg[k] !== fromWs[k])
  .map((k) => `  ${k}\n    package.json:        ${fromPkg[k] ?? '(yok)'}\n    pnpm-workspace.yaml: ${fromWs[k] ?? '(yok)'}`);

if (drift.length > 0) {
  console.error('HATA: pnpm override\'ları iki dosya arasında ayrışmış:\n');
  console.error(drift.join('\n'));
  console.error('\nİkisini de aynı tutun (pnpm 9 package.json\'ı, pnpm 10+ pnpm-workspace.yaml\'ı okur).');
  process.exit(1);
}

console.log(`pnpm override'ları eşleşiyor (${keys.length} kayıt).`);
