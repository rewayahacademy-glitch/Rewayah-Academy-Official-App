/**
 * Pour les essais : sert `web/` d'une copie de l'application (et ses polices là où l'application les sert), et donne la récitation depuis un dossier déjà
 * pris, sans redemander mille fois les mêmes fichiers à mp3quran.net. `poser(contexte, dossier)` : à appeler sur chaque contexte de Playwright.
 */
const http = require("http"), fs = require("fs"), path = require("path");
const TYPES = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".json": "application/json", ".ttf": "font/ttf", ".png": "image/png", ".svg": "image/svg+xml", ".wasm": "application/wasm" };
exports.servir = (application, port) => new Promise((ok) => { const s = http.createServer((q, r) => { const u = decodeURIComponent(q.url.split("?")[0]), f = u.startsWith("/assets/assets/fonts/") ? path.join(application, "assets/fonts", path.basename(u)) : path.join(application, "web", path.normalize(u)); if (!f.startsWith(application) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; } r.writeHead(200, { "content-type": TYPES[path.extname(f)] ?? "application/octet-stream" }); fs.createReadStream(f).pipe(r); }).listen(port, "127.0.0.1", () => ok(s)); });
/** Les sons d'un site, depuis un dossier : un fichier entier, ou le passage demandé. `vu` : ce que chaque demande a coûté, en octets. */
const sons = (motif) => (contexte, dossier, vu = []) => contexte.route(motif, (route) => {
  const f = path.join(dossier, decodeURIComponent(path.basename(new URL(route.request().url()).pathname))), m = /bytes=(\d+)-(\d+)/.exec(route.request().headers().range ?? ""), h = { "access-control-allow-origin": "*", "access-control-allow-headers": "range", "access-control-expose-headers": "Content-Length,Content-Range,ETag,Accept-Ranges", "content-type": "audio/mpeg" };
  if (route.request().method() === "OPTIONS") return route.fulfill({ status: 204, headers: h }); const t = fs.statSync(f).size; if (!m) { vu.push(t); return route.fulfill({ status: 200, headers: h, path: f }); }
  const a = Number(m[1]), b = Math.min(t - 1, Number(m[2])), d = Buffer.alloc(b - a + 1), k = fs.openSync(f, "r"); fs.readSync(k, d, 0, d.length, a); fs.closeSync(k); vu.push(d.length); return route.fulfill({ status: 206, headers: { ...h, "content-range": `bytes ${a}-${b}/${t}` }, body: d });
});
/** La récitation (mp3quran.net), et les paroles et les lettres (archive.org). */
exports.poser = sons("https://cdn.mp3quran.net/**"); exports.poserParoles = sons("https://archive.org/**");
