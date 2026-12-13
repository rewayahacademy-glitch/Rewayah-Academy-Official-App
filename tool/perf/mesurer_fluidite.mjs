// FLUIDITE (lot 2, 13/12/2026) : ouvre le banc construit
// (`bench_fluidite_web.dart`, mode profile) dans Chromium et resume ses
// mesures. Usage :
//   node tool/perf/mesurer_fluidite.mjs <dossier construit> [echelle] [essais]
// Le dossier est servi en local ; rien ne sort sur le reseau.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

// Playwright installe globalement : PLAYWRIGHT_MODULE donne son chemin.
const { chromium } = createRequire(import.meta.url)(
  process.env.PLAYWRIGHT_MODULE ?? 'playwright',
);

const dossier = path.resolve(process.argv[2]);
const echelle = process.argv[3] ?? '1';
const essais = Number(process.argv[4] ?? '3');

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.wasm': 'application/wasm', '.json': 'application/json', '.ttf': 'font/ttf',
  '.otf': 'font/otf', '.png': 'image/png', '.svg': 'image/svg+xml',
};
const serveur = http.createServer((req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dossier, p);
  if (!f.startsWith(dossier) || !fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'content-type': types[path.extname(f)] ?? 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
});
await new Promise((r) => serveur.listen(0, '127.0.0.1', r));
const port = serveur.address().port;

const q = (v, p) => {
  const s = [...v].sort((a, b) => a - b);
  return s.length ? s[Math.min(s.length - 1, Math.floor(p * (s.length - 1) + 0.5))] : NaN;
};
const r1 = (x) => Math.round(x * 10) / 10;

const navigateur = await chromium.launch({ args: ['--enable-unsafe-swiftshader', '--use-gl=angle', '--use-angle=swiftshader'] });
const resultats = [];
for (let e = 0; e < essais; e++) {
  const page = await navigateur.newPage({ viewport: { width: 1440, height: 900 } });
  const mesure = new Promise((resoudre) => {
    page.on('console', (m) => {
      const t = m.text();
      if (t.startsWith('MESURE ')) resoudre(JSON.parse(t.slice(7)));
    });
  });
  await page.goto(`http://127.0.0.1:${port}/?echelle=${echelle}`);
  const r = await Promise.race([mesure, new Promise((_, rej) => setTimeout(() => rej(new Error('delai')), 180000))]);
  resultats.push(r);
  await page.close();
}
await navigateur.close();
serveur.close();

const premiere = resultats.map((r) => r.premiere_image);
const retours = resultats.flatMap((r) => r.retours);
const defil = resultats.flatMap((r) => r.defilement);
const travaux = resultats.flatMap((r) => r.defilement_travail_ms);
const budget = 1000 / 90;
const resume = {
  dossier: path.basename(dossier), echelle, essais,
  premiere_image_construction_ms: premiere.map((x) => r1(x.construction_ms)),
  premiere_image_jusqu_a_fin_ms: premiere.map((x) => r1(x.jusqu_a_fin_image_ms)),
  premiere_image_travail_ms: premiere.map((x) => r1(x.travail_image_ms)),
  premiere_image_dessin_ms: premiere.map((x) => r1(x.dessin_ms)),
  retour_travail_mediane_ms: r1(q(retours.map((x) => x.travail_image_ms), 0.5)),
  retour_travail_p95_ms: r1(q(retours.map((x) => x.travail_image_ms), 0.95)),
  retour_construction_mediane_ms: r1(q(retours.map((x) => x.construction_ms), 0.5)),
  retour_construction_p95_ms: r1(q(retours.map((x) => x.construction_ms), 0.95)),
  retour_jusqu_a_fin_mediane_ms: r1(q(retours.map((x) => x.jusqu_a_fin_image_ms), 0.5)),
  retour_jusqu_a_fin_p95_ms: r1(q(retours.map((x) => x.jusqu_a_fin_image_ms), 0.95)),
  defilement_images: defil.length,
  defilement_travail_mediane_ms: r1(q(travaux, 0.5)),
  defilement_travail_p95_ms: r1(q(travaux, 0.95)),
  defilement_travail_max_ms: r1(Math.max(...travaux)),
  defilement_part_travail_au_dela_90hz: r1(100 * travaux.filter((x) => x > budget).length / Math.max(1, travaux.length)),
  defilement_construction_mediane_ms: r1(q(defil.map((x) => x.construction_ms), 0.5)),
  defilement_construction_p95_ms: r1(q(defil.map((x) => x.construction_ms), 0.95)),
  defilement_construction_max_ms: r1(Math.max(...defil.map((x) => x.construction_ms))),
  defilement_part_construction_au_dela_90hz: r1(100 * defil.filter((x) => x.construction_ms > budget).length / Math.max(1, defil.length)),
  defilement_total_mediane_ms: r1(q(defil.map((x) => x.total_ms), 0.5)),
  defilement_total_p95_ms: r1(q(defil.map((x) => x.total_ms), 0.95)),
};
console.log(JSON.stringify(resume, null, 1));
