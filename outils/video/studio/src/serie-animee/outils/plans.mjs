// L'image d'un épisode, plan par plan, sur plusieurs navigateurs à la fois : corriger un plan ne refait que ce plan.
// Usage (depuis outils/video/studio) : node src/serie-animee/outils/plans.mjs <épisode> <dossier privé> [plans à refaire "vol,classe" | tout]
// Sans troisième mot : seuls les plans qui manquent. Un plan dont la durée a changé est refait tout seul. Sortie : <dossier>/<épisode>-image.mp4
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs";
import path from "node:path";
const studio = path.resolve(import.meta.dirname, "../../.."), req = createRequire(path.join(studio, "package.json")), cli = createRequire(req.resolve("@remotion/cli/package.json"));
const { bundle } = cli("@remotion/bundler"), { selectComposition, renderMedia, openBrowser } = cli("@remotion/renderer");
const [ep, dossier, quoi = "", ouvriers = "4"] = process.argv.slice(2), IPS = 30;
process.chdir(studio);
const D = path.join(path.resolve(dossier), `${ep}-plans`); mkdirSync(D, { recursive: true });
const fiche = JSON.parse(readFileSync(path.join(studio, `src/serie-animee/prive/${ep}.json`), "utf8")), debut = Date.now(), refaire = new Set(quoi.split(",").filter(Boolean));
let f = 0; const plans = fiche.plans.map((p) => { const n = Math.round(p.d * IPS), r = { id: p.id, a: f, n }; f += n; return r; });
const fichier = (p) => path.join(D, `${p.id}.mp4`), note = (p) => path.join(D, `${p.id}.txt`), images = (p) => (existsSync(note(p)) ? Number(readFileSync(note(p), "utf8")) : 0);
const file = plans.filter((p) => quoi === "tout" || refaire.has(p.id) || !existsSync(fichier(p)) || images(p) !== p.n).sort((a, b) => b.n - a.n);
for (const r of refaire) if (r !== "tout" && !plans.some((p) => p.id === r)) throw new Error(`plan inconnu : ${r}`);
console.log(`${file.length} plans à calculer sur ${plans.length}, ${file.reduce((s, p) => s + p.n, 0)} images`);
if (file.length) {
  const serveUrl = await bundle({ entryPoint: path.join(studio, "src/serie-animee/index.tsx"), rspack: true, onProgress: () => undefined });
  const ouvrier = async () => {
    const nav = await openBrowser("chrome");
    for (let p = file.shift(); p; p = file.shift()) {
      const t = Date.now(), composition = await selectComposition({ serveUrl, id: ep, puppeteerInstance: nav }), brouillon = path.join(D, `${p.id}.encours.mp4`); rmSync(note(p), { force: true });
      if (composition.durationInFrames !== f) throw new Error(`la fiche dit ${f} images, l'épisode ${composition.durationInFrames}`);
      await renderMedia({ composition, serveUrl, puppeteerInstance: nav, codec: "h264", crf: 16, pixelFormat: "yuv420p", muted: true, frameRange: [p.a, p.a + p.n - 1], concurrency: 2, outputLocation: brouillon, logLevel: "error", x264Preset: "medium" });
      renameSync(brouillon, fichier(p)); writeFileSync(note(p), String(p.n)); console.log(`${p.id} ${p.n} images en ${Math.round((Date.now() - t) / 1000)} s`);
    }
    await nav.close({ silent: true });
  };
  await Promise.all(Array.from({ length: Number(ouvriers) }, ouvrier));
}
// Bout à bout, sans perte. On compte les images : une de moins et le son glisserait.
const liste = path.join(D, "liste.txt"), sortie = path.join(path.resolve(dossier), `${ep}-image.mp4`); writeFileSync(liste, plans.map((p) => `file '${fichier(p)}'\nduration ${(p.n / IPS).toFixed(6)}`).join("\n"));
execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", liste, "-c", "copy", "-video_track_timescale", "15360", sortie]);
const n = Number(execFileSync("ffprobe", ["-v", "error", "-count_packets", "-select_streams", "v:0", "-show_entries", "stream=nb_read_packets", "-of", "csv=p=0", sortie]).toString().trim());
if (n !== f) throw new Error(`il manque des images : ${n} sur ${f}`);
console.log(`PLANS_OK ${n} images, ${Math.round((Date.now() - debut) / 1000)} s`); process.exit(0);
