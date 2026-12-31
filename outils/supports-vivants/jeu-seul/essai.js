// Joue une partie entière au doigt, aux trois âges, dans un navigateur qui refuse tout ce qui n'est pas dans la page, comme une page privée. Rien ne doit être demandé ailleurs, rien ne doit échouer.
//   node essai.js <dossier de la page> [dossier d'images]
// MOTEUR=plein : avec le moteur de dessin que chargent Safari (donc tout iPhone) et Firefox ; sans lui, celui de Chrome.
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path"), { dedans } = require("../application/serveur");
const [page, images] = process.argv.slice(2), plein = process.env.MOTEUR === "plein", TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".json": "application/json" };
const REGLES = "default-src 'none'; script-src 'self' 'unsafe-inline' 'unsafe-eval' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self' data: blob:; worker-src 'self' blob:; base-uri 'self'";
// Le nombre de points, et leur côté : ceux de la leçon 1.
const POINTS = { "bâ": ["dessous", 1], "tâ": ["dessus", 2], "thâ": ["dessus", 3] };
(async () => {
  const serveur = http.createServer((q, r) => {
    let u = ""; try { u = decodeURIComponent(q.url.split("?")[0]); } catch { /* une adresse mal écrite : rien */ }
    const f = u.startsWith("/p/abc/") ? dedans(page, u.slice("/p/abc/".length) || "index.html") : null, vu = f && !(plein && f.includes("/chromium/"));
    r.writeHead(vu ? 200 : 404, { "Content-Type": TYPES[path.extname(f ?? "")] ?? "application/octet-stream", "Content-Security-Policy": REGLES }); const lu = vu ? fs.readFileSync(f) : ""; r.end(plein && vu && f.endsWith("flutter_bootstrap.js") ? String(lu).replace("canvasKitBaseUrl: 'canvaskit/'", "$&, canvasKitVariant: 'full'") : lu);
  }).listen(0, "127.0.0.1"); await new Promise((f) => serveur.once("listening", f));
  const adresse = `http://127.0.0.1:${serveur.address().port}`, b = await chromium.launch(); let fautes = 0; const dit = (ok, t) => { if (!ok) fautes++; console.log(ok ? "  oui " : "  NON ", t); };
  const p = await (await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, locale: "fr-FR" })).newPage(), ailleurs = [], erreurs = [];
  p.on("request", (q) => { if (!q.url().startsWith(adresse) && !/^(data|blob):/.test(q.url())) ailleurs.push(q.url()); }); p.on("pageerror", (e) => erreurs.push(String(e))); p.on("console", (m) => { if (m.type() === "error") erreurs.push(m.text()); });
  await p.goto(`${adresse}/p/abc/`); await p.waitForSelector("flt-glass-pane,flutter-view", { timeout: 60000 }); await p.waitForTimeout(3000); await p.evaluate(() => document.querySelector("flt-semantics-placeholder")?.click()); await p.waitForTimeout(800);
  const lire = () => p.evaluate(() => { const R = [], v = (n) => { for (const e of n.querySelectorAll("*")) { if (e.shadowRoot) v(e.shadowRoot); const bouton = e.getAttribute("role") === "button", a = e.getAttribute("aria-label") ?? (bouton ? e.textContent : ""); if (a) { const q = e.getBoundingClientRect(); R.push({ a: a.trim(), bouton, x: q.x + q.width / 2, y: q.y + q.height / 2, bas: q.bottom }); } } }; v(document); return R; });
  const toucher = async (x, attente = 700) => { await p.touchscreen.tap(x.x, x.y); await p.waitForTimeout(attente); }, photo = async (n) => { if (images) await p.screenshot({ path: path.join(images, `${n}.png`) }); };
  const mots = await p.evaluate(() => { const v = (n) => [...n.childNodes].map((e) => (e.nodeType === 3 ? e.data : (e.shadowRoot ? v(e.shadowRoot) : "") + v(e))).join(" "); return v(document.body); });
  dit(/C'est un essai\s*: rien n'est gardé/.test(mots), "l'entrée dit que c'est un essai, et que rien n'est gardé"); await photo("entree");
  // Couché, sous la barre de la visionneuse, il ne reste que 230 points de haut sur un petit téléphone : les trois boutons tiennent entiers.
  await p.setViewportSize({ width: 667, height: 230 }); await p.waitForTimeout(700); dit(await p.evaluate(() => { const R = [], v = (n) => { for (const e of n.querySelectorAll("*")) { if (e.shadowRoot) v(e.shadowRoot); if (e.getAttribute("role") === "button") R.push(e.getBoundingClientRect()); } }; v(document); return R.length === 3 && R.every((r) => r.top >= 0 && r.bottom <= innerHeight && r.left >= 0 && r.right <= innerWidth && r.height >= 48); }), "téléphone couché : les trois boutons de l'entrée tiennent entiers"); await photo("entree-couche"); await p.setViewportSize({ width: 390, height: 844 }); await p.waitForTimeout(700);
  for (const qui of ["Un enfant", "Un adolescent", "Un adulte"]) {
    const entree = (await lire()).find((x) => x.bouton && x.a === qui); if (!entree) { dit(false, `${qui} : pas à l'entrée`); continue; } await toucher(entree, 3000);
    const debut = Date.now(), poses = {}; let tour = "guide", fini = false, commence = false;
    while (!fini && Date.now() - debut < 120000) {
      const L = await lire(), bouton = (re) => L.find((x) => x.bouton && re.test(x.a));
      if (bouton(/Rejouer|Recommencer/i)) { await p.waitForTimeout(2500); await photo(`fin-${qui.split(" ")[1]}`); fini = true; break; }
      const regarde = bouton(/regard|retenu/i); if (regarde && !commence) { commence = true; await toucher(regarde, 1500); continue; }
      const suite = bouton(/Continuer$/i); if (suite) { await toucher(suite); continue; }
      const places = L.map((x) => [x, x.a.match(/^Au-(dessus|dessous) de la lettre (\d), ([^,.]+)/)]).filter(([, m]) => m && POINTS[m[3]]?.[0] === m[1]); if (places.length > 1) tour = "seul";
      const reste = places.find(([, m]) => (poses[tour + m[3]] ?? 0) < POINTS[m[3]][1]); if (reste) { const k = tour + reste[1][3]; poses[k] = (poses[k] ?? 0) + 1; await toucher(reste[0], 750); continue; }
      await p.waitForTimeout(500);
    }
    dit(fini, `${qui} : une partie entière au doigt, ${Math.round((Date.now() - debut) / 1000)} s`); if (!fini) { await photo(`arret-${qui.split(" ")[1]}`); break; }
    // Un double toucher sur « Rejouer » : le second tombe la ou « J'ai regardé » vient d'apparaître. Il ne doit pas le passer.
    const encore = (await lire()).find((x) => x.bouton && /Rejouer/i.test(x.a)); if (encore) { const [x, y] = [encore.x, encore.bas - 8]; await p.touchscreen.tap(x, y); await p.waitForTimeout(140); await p.touchscreen.tap(x, y); await p.waitForTimeout(1500); } dit(Boolean(encore) && (await lire()).some((x) => x.bouton && /regard|retenu/i.test(x.a)), `${qui} : un double toucher sur « Rejouer » laisse regarder les lettres`);
    const retour = (await lire()).find((x) => x.bouton && /Revenir au livre/i.test(x.a)); if (retour) await toucher(retour, 1500); dit(Boolean(retour) && (await lire()).some((x) => x.a === "Un enfant"), `${qui} : « Revenir au livre » ramène à l'entrée`);
  }
  dit(!ailleurs.length, `rien n'est demandé ailleurs ${ailleurs.slice(0, 3).join(" ")}`); dit(!erreurs.length, `aucune erreur ${erreurs.slice(0, 2).join(" | ").slice(0, 300)}`);
  await b.close(); serveur.close(); console.log(fautes ? `${fautes} FAUTE(S)` : "TOUT PASSE"); process.exit(fautes ? 1 : 0);
})();
