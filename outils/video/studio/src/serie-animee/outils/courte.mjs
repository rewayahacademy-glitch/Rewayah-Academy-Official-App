// Une vidéo courte avec notre moteur, sans toucher à un seul de ses fichiers : mêmes identifiants, mêmes textes, mêmes sons. Depuis outils/video/studio :
//   node src/serie-animee/outils/courte.mjs liste                                          tous les identifiants
//   node src/serie-animee/outils/courte.mjs S-v05 planche.png "0.5,3,10" [largeur]         des images fixes
//   node src/serie-animee/outils/courte.mjs S-v05 film.mp4 [ouvriers]                      le film fini : image, son, niveau (jamais pendant un enregistrement de voix)
import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { demarrer, filmer, IPS, serie, studio } from "./moteur.mjs";
const [id, sortie, quoi, largeur = "540"] = process.argv.slice(2), D = mkdtempSync(path.join(os.tmpdir(), "courte-")), debut = Date.now(), ff = (...a) => execFileSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", ...a]);
const m = await demarrer({ contents: 'import { RemotionRoot } from "../Root"; import { monterCourtes } from "./compatible"; void monterCourtes(RemotionRoot);', alias: { remotion: path.join(serie, "compatible.tsx") } });
const un = await m.page(), e = un.liste.find((x) => x.id === id);
if (id === "liste") { console.log(un.liste.map((x) => `${x.id} ${(x.images / IPS).toFixed(1)} s`).join("\n")); process.exit(0); }
if (!e) throw new Error(`vidéo inconnue : ${id} (« liste » les donne toutes)`);
await un.taille(e.l, e.h);
if (!sortie.endsWith(".mp4")) {
  const T = quoi.split(",").map(Number); for (const [k, t] of T.entries()) writeFileSync(path.join(D, `${k}.jpg`), await un.photo(id, Math.min(e.images - 1, Math.round(t * IPS)), 95));
  ff("-framerate", "1", "-i", path.join(D, "%d.jpg"), "-vf", `scale=${largeur}:-1,tile=${T.length}x1`, "-frames:v", "1", sortie); console.log(sortie, T.length, "images");
} else {
  const n = Number(quoi ?? 4), pas = Math.ceil(e.images / n), pages = [un, ...(await Promise.all(Array.from({ length: n - 1 }, async () => { const p = await m.page(); await p.taille(e.l, e.h); return p; })))], bout = (k) => path.join(D, `${k}.mp4`);
  await Promise.all(pages.map((p, k) => filmer(p, id, k * pas, Math.max(0, Math.min(pas, e.images - k * pas)), bout(k), { crf: 18 })));
  writeFileSync(path.join(D, "liste.txt"), pages.map((_, k) => `file '${bout(k)}'`).join("\n")); writeFileSync(path.join(D, "sons.json"), JSON.stringify({ ips: IPS, images: e.images, entendu: pages.flatMap((p) => p.entendu) }));
  ff("-f", "concat", "-safe", "0", "-i", path.join(D, "liste.txt"), "-c", "copy", "-video_track_timescale", "15360", path.join(D, "image.mp4"));
  const py = "/opt/outils-video/.venv/bin/python"; execFileSync(py, [path.join(serie, "outils/sons_courtes.py"), path.join(D, "sons.json"), path.join(studio, "public"), path.join(D, "son.wav")], { stdio: "inherit" });
  ff("-i", path.join(D, "image.mp4"), "-i", path.join(D, "son.wav"), "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "pcm_s16le", path.join(D, "brut.mov")); execFileSync(py, [path.join(studio, "../serie-voix/finir.py"), path.join(D, "brut.mov"), sortie], { stdio: "inherit" });
  console.log(`COURTE_OK ${id} ${e.images} images, ${Math.round((Date.now() - debut) / 1000)} s`);
}
rmSync(D, { recursive: true, force: true }); await m.fin(); process.exit(0);
