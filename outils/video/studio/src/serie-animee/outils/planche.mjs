// Planche d'images de la mini-série : node src/serie-animee/outils/planche.mjs <épisode[,épisode…]> <sortie.png> <instants "0.2,1,2.5" ou pas en secondes> [largeur] [colonnes]
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { demarrer, IPS } from "./moteur.mjs";
const [comps, sortie, pas = "0.5", largeur = "270", colonnes = "8"] = process.argv.slice(2), m = await demarrer(), un = await m.page(), dossier = mkdtempSync(path.join(os.tmpdir(), "planche-")), suite = [];
for (const id of comps.split(",")) { const c = un.liste.find((x) => x.id === id); if (!c) throw new Error(`épisode inconnu : ${id} (${un.liste.map((x) => x.id).join(", ")})`); (pas.includes(",") ? pas.split(",").map((x) => Math.round(Number(x) * IPS)) : Array.from({ length: Math.ceil(c.images / IPS / Number(pas)) }, (_, i) => Math.round(i * Number(pas) * IPS))).filter((f) => f < c.images).forEach((f) => suite.push([id, f])); }
let i = 0; const travaille = async (p) => { while (i < suite.length) { const k = i++; writeFileSync(path.join(dossier, `${String(k).padStart(4, "0")}.jpg`), await p.photo(...suite[k], 94)); } };
await Promise.all([travaille(un), ...(suite.length > 3 ? [m.page().then(travaille)] : [])]); await m.fin();
execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-framerate", "1", "-i", path.join(dossier, "%04d.jpg"), "-vf", `scale=${largeur}:-1,tile=${colonnes}x${Math.ceil(suite.length / Number(colonnes))}`, "-frames:v", "1", sortie]);
console.log(sortie, suite.length, "images"); process.exit(0);
