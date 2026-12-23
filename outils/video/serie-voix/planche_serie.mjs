// Relire beaucoup de vidéos d'un coup d'œil : une rangée par vidéo, une image par phrase (à la fin de la phrase, tout est posé).
// node planche_serie.mjs <sortie.png> <largeur> v12 v13 …     (sans mesures : durées estimées ; FILS : navigateurs qui travaillent ensemble)
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import path from "node:path";
import os from "node:os";
const studio = path.resolve(import.meta.dirname, "../studio"), D = path.join(studio, "src/pubs/serie2/"), serie = path.join(studio, "src/serie-animee");
const { demarrer } = await import(path.join(serie, "outils/moteur.mjs")), [sortie, largeur, ...videos] = process.argv.slice(2), lire = (f) => JSON.parse(readFileSync(f, "utf8"));
const m = await demarrer({ contents: 'import { RemotionRoot } from "../Root"; import { monterCourtes } from "./compatible"; void monterCourtes(RemotionRoot);', alias: { remotion: path.join(serie, "compatible.tsx") }, echelle: Number(largeur) / 1080 });
const pages = await Promise.all(Array.from({ length: Number(process.env.FILS ?? 3) }, () => m.page())), dossier = mkdtempSync(path.join(os.tmpdir(), "planche-"));
const col = Math.max(...videos.map((v) => lire(`${D}textes/${v}.json`).lignes.length)), taches = [];
for (const [r, v] of videos.entries()) {
  const e = pages[0].liste.find((x) => x.id === `S-${v}`); if (!e) { console.log("RATE", v, "vidéo inconnue"); continue; }
  const L = lire(`${D}textes/${v}.json`).lignes, mes = existsSync(`${D}mesures/${v}.json`) ? lire(`${D}mesures/${v}.json`) : {};
  let t = 0.12;
  L.forEach((l, i) => { t += l.avant ?? 0; const d = mes[l.id]?.duree ?? 2; taches.push({ e, v, id: l.id, image: Math.round((t + (i === L.length - 1 ? Math.min(0.5, d * 0.3) : d - 0.12 + Math.min(l.apres ?? 0, 2.2))) * 30), k: r * col + i }); t += d + 0.12 + (l.apres ?? 0); });
}
let i = 0;
await Promise.all(pages.map(async (p) => { while (i < taches.length) { const x = taches[i++]; try { writeFileSync(path.join(dossier, `${x.k}.jpg`), await p.photo(x.e.id, Math.min(x.image, x.e.images - 1), 95)); } catch (e) { console.log("RATE", x.v, x.id, String(e).slice(0, 260)); p = await m.page(); } } }));
const w = Math.round(Number(largeur)), h = Math.round((w * 16) / 9);
execFileSync("/opt/outils-video/.venv/bin/python", ["-c", `
import sys,os
from PIL import Image
d,o,c,r,w,h=sys.argv[1],sys.argv[2],*map(int,sys.argv[3:7])
p=Image.new("RGB",(c*w,r*(h+8)),"#111")
for k in range(c*r):
    f=f"{d}/{k}.jpg"
    if os.path.exists(f): p.paste(Image.open(f).convert("RGB").resize((w-4,h)),((k%c)*w,(k//c)*(h+8)))
p.save(o)`, dossier, sortie, String(col), String(videos.length), String(w), String(h)]);
console.log(sortie, taches.length, "images"); rmSync(dossier, { recursive: true, force: true }); await m.fin(); process.exit(0);
