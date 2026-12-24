// Le cœur de notre moteur : fabrique la page des épisodes (esbuild), la sert sur cette machine, ouvre un navigateur, photographie une image.
import { createRequire } from "node:module";
import { execFile, spawn } from "node:child_process";
import { createReadStream, existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync } from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
export const studio = path.resolve(import.meta.dirname, "../../.."), serie = path.join(studio, "src/serie-animee"), IPS = 30;
const req = createRequire(path.join(studio, "package.json")), { build } = req("esbuild"), { chromium } = (() => { try { return req("playwright"); } catch { return createRequire("/opt/node22/lib/node_modules/")("playwright"); } })();
const GENRES = { ".png": "image/png", ".svg": "image/svg+xml", ".ttf": "font/ttf", ".otf": "font/otf", ".jpg": "image/jpeg" };
/** Ce que la page doit monter : sans rien, tous les épisodes de la mini-série. */
const serieEntiere = () => {
  const eps = readdirSync(path.join(serie, "prive")).filter((f) => /^ep.*\.tsx$/.test(f)).map((f) => f.replace(/\.tsx$/, ""));
  return `import { monter } from "./moteur"; import { PORTRAITS } from "./portraits"; ${eps.map((e, i) => `import * as e${i} from "./prive/${e}";`).join(" ")} void monter([...PORTRAITS, ${eps.map((_, i) => `...(e${i}.EPISODES ?? [])`).join(", ")}]);`;
};
/** Un film de `public/` : ses images sortent une seule fois, au premier besoin. Au-delà de la fin, la dernière reste (jamais un trou). */
const films = new Map(), lance = (c, a) => new Promise((ok, non) => execFile(c, a, { maxBuffer: 1 << 26 }, (e, x) => (e ? non(e) : ok(String(x)))));
const sortir = (f) => films.get(f) ?? films.set(f, (async () => {
  const d = mkdtempSync(path.join(os.tmpdir(), "film-")), [n, m = 1] = (await lance("ffprobe", ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=r_frame_rate", "-of", "default=nw=1:nk=1", f])).trim().split("/").map(Number);
  await lance("ffmpeg", ["-nostdin", "-loglevel", "error", "-i", f, "-vf", `fps=${n}/${m}`, "-c:v", "mjpeg", "-q:v", "2", path.join(d, "%06d.jpg")]);
  return { d, ips: n / m, total: readdirSync(d).length };
})()).get(f);
const imageDe = async (f, t) => { const { d, ips, total } = await sortir(f), k = Math.min(total, Math.max(0, Math.floor(t * ips + 0.001)) + 1); return readFileSync(path.join(d, `${String(k).padStart(6, "0")}.jpg`)); };
const fichiers = (d = "") => readdirSync(path.join(studio, "public", d), { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? fichiers(path.join(d, e.name)) : [path.join(d, e.name)]));
/**
 * Démarre tout. Rend `{ page(), fin() }` ; chaque `page()` est un navigateur à elle seule : elles travaillent vraiment en même temps.
 * `contents` : le petit programme de la page ; `alias` : un module mis à la place d'un autre (par défaut, le nôtre à la place de « remotion » : un film peut ainsi employer les personnages des vidéos courtes) ; `taille` : la fenêtre ; `echelle` : 1/3 pour un brouillon trois fois plus petit.
 */
export const demarrer = async ({ contents = serieEntiere(), alias = { remotion: path.join(serie, "compatible.tsx") }, taille = { width: 1080, height: 1920 }, echelle = 1 } = {}) => {
  const r = await build({ stdin: { contents, resolveDir: serie, loader: "tsx" }, alias, bundle: true, write: false, format: "iife", jsx: "automatic", target: "chrome120", define: { "process.env.NODE_ENV": '"production"' }, logLevel: "error" }), js = Buffer.from(r.outputFiles[0].contents);
  const html = '<!DOCTYPE html><meta charset="utf-8"><style>*{box-sizing:border-box}html,body{margin:0;background:#000}#image{position:relative;width:100vw;height:100vh;overflow:hidden}</style><div id="image"></div><script>window.__fichiers=' + JSON.stringify(fichiers()) + '</script><script src="/page.js"></script>';
  const serveur = http.createServer((q, s) => {
    const u = decodeURIComponent(new URL(q.url, "http://x").pathname); if (u === "/") return s.writeHead(200, { "content-type": "text/html" }).end(html); if (u === "/page.js") return s.writeHead(200, { "content-type": "text/javascript" }).end(js);
    const film = u.startsWith("/image-de/"), f = path.join(studio, film ? u.slice(9) : u); if (!f.startsWith(path.join(studio, "public") + path.sep) || !existsSync(f) || !statSync(f).isFile()) return s.writeHead(404).end();
    if (film) return imageDe(f, Number(new URL(q.url, "http://x").searchParams.get("t"))).then((x) => s.writeHead(200, { "content-type": "image/jpeg", "cache-control": "max-age=9999" }).end(x), () => s.writeHead(500).end());
    s.writeHead(200, { "content-type": GENRES[path.extname(f)] ?? "application/octet-stream", "cache-control": "max-age=9999" }); createReadStream(f).pipe(s);
  });
  await new Promise((ok) => serveur.listen(0, "127.0.0.1", ok));
  const navs = [], adresse = `http://127.0.0.1:${serveur.address().port}/`;
  const page = async () => {
    const nav = await chromium.launch({ args: ["--force-color-profile=srgb", "--disable-lcd-text", "--hide-scrollbars"] }); navs.push(nav);
    const p = await nav.newPage({ viewport: taille, deviceScaleFactor: echelle }), soucis = []; p.on("pageerror", (e) => soucis.push(String(e.stack ?? e.message).split("\n").slice(0, 4).join("\n"))); p.on("response", (x) => x.status() >= 400 && soucis.push(`introuvable : ${x.url()}`));
    await p.goto(adresse); await p.waitForFunction(() => window.__liste, null, { timeout: 30000 }).catch(() => { throw new Error(soucis.join("\n") || "la page ne démarre pas"); });
    const cdp = await p.context().newCDPSession(p), entendu = [];
    return { entendu, taille: (l, h) => p.setViewportSize({ width: l, height: h }), liste: await p.evaluate(() => window.__liste), photo: async (id, f, quality = 96) => { const sons = await p.evaluate(([i, n]) => window.__image(i, n), [id, f]); if (sons?.length) entendu.push([f, sons]); if (soucis.length) throw new Error(soucis.join("\n")); const { data } = await cdp.send("Page.captureScreenshot", { format: "jpeg", quality, optimizeForSpeed: true }); return Buffer.from(data, "base64"); } };
  };
  return { page, fin: async () => { await Promise.all(navs.map((n) => n.close())); serveur.close(); for (const x of films.values()) rmSync((await x).d, { recursive: true, force: true }); } };
};
/** Filme `n` images de l'épisode `id`, à partir de l'image `a` : chaque photo part aussitôt dans ffmpeg. `filtre` : un recadrage, une taille. */
export const filmer = async (p, id, a, n, sortie, { crf = 16, filtre = "" } = {}) => {
  const f = spawn("ffmpeg", ["-y", "-loglevel", "error", "-f", "image2pipe", "-framerate", String(IPS), "-c:v", "mjpeg", "-i", "-", "-vf", `${filtre ? `${filtre},` : ""}scale=in_color_matrix=bt601:in_range=pc:out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_inp+full_chroma_int,format=yuv420p`, "-c:v", "libx264", "-preset", "medium", "-crf", String(crf), "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-video_track_timescale", "15360", sortie], { stdio: ["pipe", "ignore", "inherit"] });
  const fini = new Promise((ok, non) => f.on("close", (c) => (c ? non(new Error(`ffmpeg ${c}`)) : ok())));
  for (let i = 0; i < n; i++) if (!f.stdin.write(await p.photo(id, a + i))) await new Promise((ok) => f.stdin.once("drain", ok));
  f.stdin.end(); await fini;
};
