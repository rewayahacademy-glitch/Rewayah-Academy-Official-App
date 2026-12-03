// Capture chaque cadre de chaque maquette en PNG (Playwright, echelle 1).
// Usage : node outils/capturer.mjs [prefixe-de-fichier]
import { createRequire } from 'node:module';
import { readdirSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
let pw;
try { pw = require('playwright'); } catch { pw = require('/opt/node-tools/node_modules/playwright'); }
const ICI = dirname(fileURLToPath(import.meta.url));
const MAQ = join(ICI, '..', 'maquettes');
const CAP = join(ICI, '..', 'captures');
mkdirSync(CAP, { recursive: true });
const filtre = process.argv[2];
const nav = await pw.chromium.launch();
const page = await nav.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1 });
let n = 0;
for (const f of readdirSync(MAQ).filter((x) => x.endsWith('.html') && (!filtre || x.startsWith(filtre)))) {
  await page.goto('file://' + join(MAQ, f));
  await page.evaluate(() => document.fonts.ready);
  for (const c of await page.locator('[data-capture]').all()) {
    const nom = await c.getAttribute('data-capture');
    if (nom.startsWith('index-')) continue;
    await c.screenshot({ path: join(CAP, nom + '.png') });
    n++;
  }
}
await nav.close();
console.log(n, 'captures dans', CAP);
