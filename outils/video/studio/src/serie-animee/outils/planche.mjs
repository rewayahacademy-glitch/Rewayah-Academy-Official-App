// Planche d'images de la mini-série : node src/serie-animee/outils/planche.mjs <composition> <sortie.png> <instants "0.2,1,2.5" ou pas en secondes> [largeur] [colonnes]
import { createRequire } from "node:module";
import { mkdtempSync } from "node:fs";
import { execFileSync } from "node:child_process";
import path from "node:path";
import os from "node:os";
const studio = path.resolve(import.meta.dirname, "../../.."), req = createRequire(path.join(studio, "package.json")), cli = createRequire(req.resolve("@remotion/cli/package.json"));
const { bundle } = cli("@remotion/bundler"), { selectComposition, renderStill, openBrowser } = cli("@remotion/renderer");
const [comps, sortie, pas = "0.5", largeur = "270", colonnes = "8"] = process.argv.slice(2);
process.chdir(studio);
const serveUrl = await bundle({ entryPoint: path.join(studio, "src/serie-animee/index.tsx"), rspack: true, onProgress: () => undefined }), nav = await openBrowser("chrome"), dossier = mkdtempSync(path.join(os.tmpdir(), "planche-"));
const suite = [];
for (const id of comps.split(",")) { const c = await selectComposition({ serveUrl, id, puppeteerInstance: nav }), n = c.durationInFrames; const im = pas.includes(",") ? pas.split(",").map((x) => Math.round(Number(x) * 30)) : Array.from({ length: Math.ceil(n / 30 / Number(pas)) }, (_, i) => Math.round(i * Number(pas) * 30)); im.filter((f) => f < n).forEach((f) => suite.push([c, f])); }
let i = 0; const un = async () => { while (i < suite.length) { const k = i++, [c, f] = suite[k]; await renderStill({ composition: c, serveUrl, puppeteerInstance: nav, frame: f, imageFormat: "jpeg", jpegQuality: 92, output: path.join(dossier, `${String(k).padStart(4, "0")}.jpg`), scale: Number(largeur) / c.width, logLevel: "error" }); } };
await Promise.all([un(), un()]); await nav.close({ silent: true });
execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-framerate", "1", "-i", path.join(dossier, "%04d.jpg"), "-vf", `tile=${colonnes}x${Math.ceil(suite.length / Number(colonnes))}`, "-frames:v", "1", sortie]);
console.log(sortie, suite.length, "images"); process.exit(0);
