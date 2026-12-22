// Un élève-robot joue une leçon du début à la fin, avec de vrais touchers, et dit où elle bloque.
//   node essais/robot.js <adresse de la page> <enfant|adolescent|adulte> [reviser|rattraper:de-a]      (npm i playwright, ou celui de la session)
// Il coupe la parole aux personnages pour aller vite (comme un élève qui touche la bulle). Sortie : le temps de chaque étape, puis FINI.
const { chromium } = require("playwright");
(async () => {
  const [url, ton, demande] = process.argv.slice(2), b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }), p = await (await b.newContext({ viewport: { width: 390, height: 760 }, hasTouch: true, isMobile: true })).newPage(); let erreurs = 0;
  p.on("pageerror", (e) => { erreurs++; console.log("ERREUR", e.message.slice(0, 300)); }); p.on("console", (m) => { if (["error", "warning"].includes(m.type())) { erreurs++; console.log(m.type(), m.text().slice(0, 300)); } });
  await p.goto(url); await p.waitForSelector(".porte");
  const D = demande ? (([m, r]) => { const [a, z] = r.split("-").map(Number); return { mode: m, etapes: Array.from({ length: z - a + 1 }, (_, i) => a + i) }; })(demande.split(":")) : null;
  await p.evaluate(([t, d]) => { window.__fini = false; void window.__lecon.ouvrir(t, d, d ? () => { window.__fini = true; } : null); }, [ton, D]); await p.waitForFunction(() => window.__lecon.lecon && window.__lecon.lecon.i >= 0);
  await p.evaluate(() => { window.__coupe = setInterval(() => window.__lecon.troupe?.taire(), 260); });
  const pt = (x, y) => p.evaluate(([x, y]) => { const m = window.__lecon.lecon.monde, r = m.svg.getBoundingClientRect(); return [r.left + m.ox + x * m.echelle, r.top + m.oy + y * m.echelle]; }, [x, y]), attend = (s) => p.waitForTimeout(s * 1000);
  const tape = async (x, y) => { const [a, c] = await pt(x, y); await p.mouse.click(a, c); }, glisse = async (L) => { const Q = await Promise.all(L.map(([x, y]) => pt(x, y))); await p.mouse.move(...Q[0]); await p.mouse.down(); for (const q of Q.slice(1)) { await p.mouse.move(q[0], q[1], { steps: 4 }); } await p.mouse.up(); };
  const bouton = async (t) => { const l = p.locator("#mains button", { hasText: t }).last(); if (await l.count() && await l.isVisible().catch(() => false)) { await l.click({ timeout: 800 }).catch(() => {}); return true; } return false; };
  // Les lettres vivantes de la scène, de droite à gauche.
  const lettres = () => p.evaluate(() => [...window.__lecon.lecon.monde.tous].filter((c) => c.points && c.monde).map((l) => ({ x: l.p.x, y: l.p.y, k: l.k.x, nom: l.nom, lue: l.lue, dessus: l.points.dessus.length, dessous: l.points.dessous.length, o: l.o.x, pts: [...l.points.dessous, ...l.points.dessus].map((q) => ({ x: q.p.x, y: q.p.y })) }))), points = () => p.evaluate(() => [...window.__lecon.lecon.monde.tous].filter((c) => c.libre === true && c.o.x > 0.5).length);
  const EM = 330, BUT = { ba: ["dessous", 1], ta: ["dessus", 2], tha: ["dessus", 3] }, ici = () => p.evaluate(() => window.__lecon.lecon?.i ?? -1); let avant = -1, t0 = Date.now(), debut = Date.now(), vu = "";
  const TRAIT = [[0.262, -0.3], [0.296, -0.245], [0.316, -0.18], [0.3, -0.128], [0.2, -0.088], [0.1, -0.06], [0, -0.045], [-0.1, -0.039], [-0.19, -0.046], [-0.27, -0.086], [-0.312, -0.145], [-0.32, -0.2], [-0.305, -0.25], [-0.292, -0.283]];
  while (Date.now() - debut < 150000) {
    const i = await ici(); if (i !== avant) { if (avant >= 0) console.log(`  étape ${avant + 1} : ${((Date.now() - t0) / 1000).toFixed(1)} s`); avant = i; t0 = Date.now(); if (i < 0) break; }
    if (Date.now() - t0 > 40000) { console.log("BLOQUÉ à l'étape", i + 1, ton); await p.screenshot({ path: `bloque-${ton}.png` }); await b.close(); process.exit(1); }
    for (const t of ["J'ai rattrapé ce cours", "J'ai révisé", "J'ai fait ma leçon", "Terminer", "Continuer", "Je l'ai fait", "C'est fait"]) if (await bouton(t)) { vu = t; break; }
    if (vu === "Terminer" || (await p.evaluate(() => window.__fini))) break;
    if (i === 0) await tape(ton === "enfant" ? 180 : 820, 500);
    if (i === 1 && !(await points()) && ton === "adulte") await tape(820, 505);
    if (i === 1 && (await points())) { const L = (await lettres()).filter((l) => l.o > 0.5 && !l.nom), l = ton === "enfant" ? L.find((x) => x.k > 1.3) : L[0]; if (l) { const T = await lettres(), n = ton === "enfant" ? ["ba", "ta", "tha"][T.filter((x) => x.nom).length] : l.x > 650 ? "ba" : l.x > 340 ? "ta" : "tha"; if (n && l[BUT[n][0]] < BUT[n][1]) await tape(l.x, l.y + (BUT[n][0] === "dessous" ? 0.33 : -0.25) * EM * l.k); } }
    if (i === 2) { if (ton === "enfant") await tape(785, 505); await glisse([[632, 536], [660, 470], [694, 398]]); await attend(0.25); await glisse([[668, 378], [720, 440], [788, 488]]); }
    if (i === 3 && ton !== "enfant") { await tape(500, 260); await tape(500, 700); }
    if (i === 3 && ton === "enfant") { if (!(await bouton("trompé"))) await bouton("C'est juste"); const l = (await lettres()).filter((x) => x.o > 0.5 && !x.nom)[0]; if (l && l.dessous && l.dessous + l.dessus === 2) { const q = l.pts[0]; await glisse([[q.x, q.y], [q.x, l.y], [l.x, l.y - 0.12 * EM * l.k]]); } else if (l && l.dessus === 1 && !l.dessous) { const q = l.pts[0]; await glisse([[q.x, q.y], [q.x, l.y], [l.x, l.y + 0.6 * EM * l.k]]); } }
    if (i === 4) { const n = await p.evaluate(() => { const L = [...window.__lecon.lecon.monde.tous].filter((c) => c.points && c.nom && c.o.c === 1); return L.length ? L[L.length - 1].nom : null; }); if (n) { const q = p.locator(".quais .choix").nth(["ba", "ta", "tha"].indexOf(n)); if (await q.count()) await q.click({ timeout: 700 }).catch(() => {}); } }
    if (i === 5) { const trace = await p.evaluate(() => !!document.querySelector(".marche")); if (trace) await glisse(TRAIT.map(([a, c]) => [500 + a * 800, 590 + c * 800])); else { const l = (await lettres())[0]; if (l && !l.dessous) await tape(l.x, l.y + 0.33 * EM * l.k); } }
    if (i === 6) { const f = p.locator(".compteurs .choix").nth(2); if (await f.count()) await f.click({ timeout: 700 }).catch(() => {}); else for (const x of [0.4, 0.1, -0.43]) { await tape(500 + x * 540, 470); await attend(0.12); } }
    await attend(0.22);
  }
  await b.close(); console.log(`FINI ${ton} ${demande ?? "entière"} en ${((Date.now() - debut) / 1000).toFixed(0)} s, ${erreurs} erreur(s)`); process.exit(erreurs ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
