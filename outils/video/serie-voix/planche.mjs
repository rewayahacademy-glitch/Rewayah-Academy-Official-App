// Planche d'images d'une vidéo, sans la rendre en entier : un seul paquet, un seul navigateur.
// node planche.mjs <Composition> <sortie.png> [pas en secondes | liste d'instants "1.2,3,4.5"] [largeur d'une image] [colonnes]
import { createRequire } from "node:module";
import { mkdtempSync, readdirSync } from "node:fs";
import { execFileSync } from "node:child_process";
import path from "node:path";
import os from "node:os";
const studio = path.resolve(import.meta.dirname, "../studio");
const req = createRequire(path.join(studio, "package.json"));
const cli = createRequire(req.resolve("@remotion/cli/package.json"));
const { bundle } = cli("@remotion/bundler");
const { selectComposition, renderStill, openBrowser } = cli("@remotion/renderer");
const [comp, sortie, pas = "1", largeur = "270", colonnes = "8"] = process.argv.slice(2);
process.chdir(studio);
const serveUrl = await bundle({ entryPoint: path.join(studio, "src/index.ts"), rspack: true, onProgress: () => undefined }).catch(() => bundle({ entryPoint: path.join(studio, "src/index.ts") }));
const nav = await openBrowser("chrome");
const composition = await selectComposition({ serveUrl, id: comp, puppeteerInstance: nav });
const fps = composition.fps, n = composition.durationInFrames;
const images = pas.includes(",") ? pas.split(",").map((x) => Math.round(Number(x) * fps)) : Array.from({ length: Math.ceil(n / fps / Number(pas)) }, (_, i) => Math.round(i * Number(pas) * fps));
const dossier = mkdtempSync(path.join(os.tmpdir(), "planche-"));
let i = 0;
const suite = images.filter((f) => f < n);
const un = async () => { while (i < suite.length) { const k = i++; await renderStill({ composition, serveUrl, puppeteerInstance: nav, frame: suite[k], output: path.join(dossier, `${String(k).padStart(4, "0")}.png`), scale: Number(largeur) / composition.width, logLevel: "error" }); } };
await Promise.all([un(), un()]);
await nav.close({ silent: true });
execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-framerate", "1", "-i", path.join(dossier, "%04d.png"), "-vf", `tile=${colonnes}x${Math.ceil(suite.length / Number(colonnes))}`, "-frames:v", "1", sortie]);
console.log(sortie, readdirSync(dossier).length, "images, durée", (n / fps).toFixed(1), "s");
process.exit(0);
