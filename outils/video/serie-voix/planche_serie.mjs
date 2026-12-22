// Relire beaucoup de vidéos d'un coup d'œil : une rangée par vidéo, une image par phrase (à la fin de la phrase, tout est posé).
// node planche_serie.mjs <sortie.png> <largeur> v12 v13 …     (sans mesures : durées estimées ; FILS : images en parallèle)
import { createRequire } from "node:module";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import path from "node:path";
import os from "node:os";
const studio = path.resolve(import.meta.dirname, "../studio"), D = path.join(studio, "src/pubs/serie2/");
const req = createRequire(path.join(studio, "package.json")), cli = createRequire(req.resolve("@remotion/cli/package.json"));
const { bundle } = cli("@remotion/bundler"), { selectComposition, renderStill, openBrowser } = cli("@remotion/renderer");
const [sortie, largeur, ...videos] = process.argv.slice(2);
process.chdir(studio);
const lire = (f) => JSON.parse(readFileSync(f, "utf8"));
const serveUrl = await bundle({ entryPoint: path.join(studio, "src/index.ts"), rspack: true, onProgress: () => undefined }).catch(() => bundle({ entryPoint: path.join(studio, "src/index.ts") }));
const nav = await openBrowser("chrome"), dossier = mkdtempSync(path.join(os.tmpdir(), "planche-"));
const col = Math.max(...videos.map((v) => lire(`${D}textes/${v}.json`).lignes.length)), taches = [];
for (const [r, v] of videos.entries()) {
  let composition;
  try { composition = await selectComposition({ serveUrl, id: `S-${v}`, puppeteerInstance: nav }); } catch (e) { console.log("RATE", v, String(e).slice(0, 200)); continue; }
  const L = lire(`${D}textes/${v}.json`).lignes, m = existsSync(`${D}mesures/${v}.json`) ? lire(`${D}mesures/${v}.json`) : {};
  let t = 0.12;
  L.forEach((l, i) => { t += l.avant ?? 0; const d = m[l.id]?.duree ?? 2; taches.push({ composition, v, id: l.id, frame: Math.round((t + (i === L.length - 1 ? Math.min(0.5, d * 0.3) : d - 0.12 + Math.min(l.apres ?? 0, 2.2))) * 30), k: r * col + i }); t += d + 0.12 + (l.apres ?? 0); });
}
let i = 0;
const un = async () => { while (i < taches.length) { const x = taches[i++]; try { await renderStill({ composition: x.composition, serveUrl, puppeteerInstance: nav, frame: Math.min(x.frame, x.composition.durationInFrames - 1), output: path.join(dossier, `${x.k}.png`), scale: Number(largeur) / 1080, logLevel: "error" }); } catch (e) { console.log("RATE", x.v, x.id, String(e).slice(0, 260)); } } };
await Promise.all(Array.from({ length: Number(process.env.FILS ?? 3) }, un));
await nav.close({ silent: true });
const w = Math.round(Number(largeur)), h = Math.round((w * 16) / 9);
execFileSync("/opt/outils-video/.venv/bin/python", ["-c", `
import sys,os
from PIL import Image
d,o,c,r,w,h=sys.argv[1],sys.argv[2],*map(int,sys.argv[3:7])
p=Image.new("RGB",(c*w,r*(h+8)),"#111")
for k in range(c*r):
    f=f"{d}/{k}.png"
    if os.path.exists(f): p.paste(Image.open(f).convert("RGB").resize((w-4,h)),((k%c)*w,(k//c)*(h+8)))
p.save(o)`, dossier, sortie, String(col), String(videos.length), String(w), String(h)]);
console.log(sortie, taches.length, "images");
process.exit(0);
