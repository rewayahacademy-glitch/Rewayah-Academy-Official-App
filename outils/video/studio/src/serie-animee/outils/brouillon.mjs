// Quelques secondes pour juger tôt, avant le calcul complet : petit (360 × 640), 15 images par seconde, sans finition. Depuis outils/video/studio :
//   node src/serie-animee/outils/brouillon.mjs <épisode> <début, s> <durée, s> <sortie.mp4> [son.wav]
// Écrit aussi <sortie>.png : une image toutes les demi-secondes, pour qui ne peut pas lire une vidéo.
import { spawnSync } from "node:child_process";
import { demarrer, IPS } from "./moteur.mjs";
const [id, debut, duree, sortie, son] = process.argv.slice(2), t0 = Date.now(), a = Math.round(Number(debut) * IPS), n = Math.floor((Number(duree) * IPS) / 2), images = new Array(n);
const m = await demarrer({ echelle: 1 / 3 }); let k = 0;
const ouvrier = async () => { const p = await m.page(); while (k < n) { const i = k++; images[i] = await p.photo(id, a + i * 2, 82); } };
await Promise.all([1, 2, 3, 4].map(ouvrier)); await m.fin();
const ff = (args, x) => { const r = spawnSync("ffmpeg", ["-nostdin", "-y", "-loglevel", "error", ...args], { input: Buffer.concat(x), maxBuffer: 1 << 28 }); if (r.status) throw new Error(String(r.stderr)); };
const entree = (ips) => ["-f", "image2pipe", "-framerate", String(ips), "-c:v", "mjpeg", "-i", "-"];
ff([...entree(IPS / 2), ...(son ? ["-ss", debut, "-t", duree, "-i", son, "-af", "loudnorm=I=-18:TP=-1.5", "-ar", "48000", "-c:a", "aac", "-b:a", "128k", "-shortest"] : []), "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", sortie], images);
const vues = images.filter((_, i) => i % Math.round(IPS / 4) === 0); ff([...entree(1), "-vf", `scale=200:-1,tile=10x${Math.ceil(vues.length / 10)}`, "-frames:v", "1", sortie.replace(/\.mp4$/, ".png")], vues);
console.log(`BROUILLON_OK ${n} images en ${Math.round((Date.now() - t0) / 1000)} s : ${sortie}`); process.exit(0);
