// Les personnages en petites boucles, pour une page : node src/serie-animee/outils/boucles.mjs <dossier> <épisode=nom,épisode=nom…> [largeur] [image de l'affiche, en secondes]
// Chaque épisode fait 1080 × 1920 ; on garde le carré haut du milieu (1080 × 1350), là où `portraits.tsx` cadre le geste.
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import path from "node:path";
import { demarrer, filmer } from "./moteur.mjs";
const [dossier, quoi, largeur = "540", affiche = "1"] = process.argv.slice(2), D = path.resolve(dossier), file = quoi.split(",").map((x) => x.split("=")), l = 2 * Math.round(Number(largeur) / 2), h = 2 * Math.round((l * 1.25) / 2), t0 = Date.now(); mkdirSync(D, { recursive: true });
const m = await demarrer(), ouvrier = async () => { const p = await m.page(); for (let q = file.shift(); q; q = file.shift()) { const [id, nom] = q, f = path.join(D, `${nom}.mp4`); await filmer(p, id, 0, p.liste.find((x) => x.id === id).images, f, { crf: 23, filtre: `crop=1080:1350:0:285,scale=${l}:${h}` }); execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-ss", affiche, "-i", f, "-frames:v", "1", "-q:v", "4", path.join(D, `${nom}.jpg`)]); console.log(nom); } };
await Promise.all(Array.from({ length: Math.min(4, file.length) }, ouvrier)); await m.fin(); console.log(`BOUCLES_OK ${Math.round((Date.now() - t0) / 1000)} s`); process.exit(0);
