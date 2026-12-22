// Les personnages en petites boucles, pour une page : node src/serie-animee/outils/boucles.mjs <dossier> <composition=nom,composition=nom…> [largeur] [image de l'affiche, en secondes]
// Chaque composition fait 1080 × 1920 ; on garde le carré haut du milieu (1080 × 1350), là où `portraits.tsx` cadre le geste.
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { mkdirSync, rmSync } from "node:fs";
import path from "node:path";
const studio = path.resolve(import.meta.dirname, "../../.."), req = createRequire(path.join(studio, "package.json")), cli = createRequire(req.resolve("@remotion/cli/package.json"));
const { bundle } = cli("@remotion/bundler"), { selectComposition, renderMedia, openBrowser } = cli("@remotion/renderer");
const [dossier, quoi, largeur = "540", affiche = "1"] = process.argv.slice(2), D = path.resolve(dossier); mkdirSync(D, { recursive: true }); process.chdir(studio);
const file = quoi.split(",").map((x) => x.split("=")), k = Number(largeur) / 1080, pair = (x) => 2 * Math.round(x / 2), t0 = Date.now();
const serveUrl = await bundle({ entryPoint: path.join(studio, "src/serie-animee/index.tsx"), rspack: true, onProgress: () => undefined });
const ouvrier = async () => {
  const nav = await openBrowser("chrome");
  for (let p = file.shift(); p; p = file.shift()) {
    const [id, nom] = p, composition = await selectComposition({ serveUrl, id, puppeteerInstance: nav }), brut = path.join(D, `${nom}.brut.mp4`), f = path.join(D, `${nom}.mp4`);
    await renderMedia({ composition, serveUrl, puppeteerInstance: nav, codec: "h264", crf: 14, pixelFormat: "yuv420p", muted: true, scale: k, concurrency: 2, outputLocation: brut, logLevel: "error" });
    execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-i", brut, "-vf", `crop=${pair(1080 * k)}:${pair(1350 * k)}:0:${pair(285 * k)}`, "-c:v", "libx264", "-crf", "23", "-preset", "slow", "-pix_fmt", "yuv420p", "-an", "-movflags", "+faststart", f]);
    execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", "-ss", affiche, "-i", f, "-frames:v", "1", "-q:v", "4", path.join(D, `${nom}.jpg`)]); rmSync(brut); console.log(nom);
  }
  await nav.close({ silent: true });
};
await Promise.all(Array.from({ length: 4 }, ouvrier)); console.log(`BOUCLES_OK ${Math.round((Date.now() - t0) / 1000)} s`); process.exit(0);
