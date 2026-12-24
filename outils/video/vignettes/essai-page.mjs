// La page avec une fausse base : une réponse, « Je garde les six », le téléchargement, et la relecture après rechargement
import { createRequire } from "node:module"; import http from "node:http"; import { readFileSync, existsSync } from "node:fs"; import path from "node:path";
const { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), dossier = process.argv[2], T = { html: "text/html;charset=utf-8", jpg: "image/jpeg", png: "image/png", woff2: "font/woff2" };
const s = http.createServer((q, r) => { const f = path.join(dossier, q.url.split("?")[0].replace(/\/$/, "/index.html")); if (!existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { "content-type": T[f.split(".").pop()] }); r.end(readFileSync(f)); }).listen(0);
const nav = await chromium.launch(), c = await nav.newContext({ viewport: { width: 390, height: 844 } }); await c.addInitScript(() => {
  const lire = () => JSON.parse(localStorage.getItem("avis") || "{}"), ecoute = [], dire = () => { const d = lire(); for (const f of ecoute) f({ docs: Object.entries(d).map(([id, x]) => ({ id, data: () => x })) }); };
  window.sauves = []; window.claude = { use: async (n) => n === "db" ? { doc: (p) => ({ set: async (x) => { const d = lire(); d[p.split("/")[1]] = x; localStorage.setItem("avis", JSON.stringify(d)); dire(); } }), collection: () => ({ onSnapshot: (f) => { ecoute.push(f); dire(); } }) } : n === "downloads" ? { save: async (x) => { window.sauves.push([x.filename, x.data.size]); return "saved"; } } : null };
});
const p = await c.newPage(), soucis = []; p.on("pageerror", (e) => soucis.push(e.message)); const u = `http://127.0.0.1:${s.address().port}/`, avis = () => p.evaluate(() => JSON.parse(localStorage.getItem("avis") || "{}")); const v = (n, x) => console.log(x ? "vrai " : "FAUX ", n);
await p.goto(u); v("29 cartes à juger et trois avant/après", await p.locator("article").count() === 32);
await p.click("#v66 [data-c=revoir]"); await p.fill("#mot66", "Plus grand"); await p.click("#v66 .envoi"); await p.waitForTimeout(100); v("« À revoir » et sa remarque", (await avis()).v66?.choix === "revoir" && (await avis()).v66.note === "Plus grand");
await p.click(".tout[data-z=six]"); await p.waitForTimeout(500); const d = await avis(); v("« Je garde les six » ne touche pas à la 66", d.v66.choix === "revoir" && ["v40", "v71", "v65", "v50", "v24"].every((k) => d[k]?.choix === "garder") && Object.keys(d).length === 6);
v("la phrase sous la 40", (await p.textContent("#v40 .etat")).includes("Facebook"));
await p.click("#v40 .prendre"); await p.waitForTimeout(400); v("télécharger la 40", (await p.evaluate(() => window.sauves))[0]?.[0] === "vignette-40.png" && (await p.evaluate(() => window.sauves))[0][1] > 100000);
await p.reload(); await p.waitForTimeout(300); v("tout est là après rechargement", await p.getAttribute("#v40 [data-c=garder]", "aria-pressed") === "true" && await p.inputValue("#mot66") === "Plus grand" && await p.isVisible("#v66 form"));
v("aucune erreur", soucis.length === 0); if (soucis.length) console.log(soucis); await nav.close(); s.close();
