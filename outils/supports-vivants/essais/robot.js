// Un élève-robot joue un support du début à la fin, avec de vrais touchers. Il ne connaît pas la leçon : il fait ce que la main lui montre, il
// touche les cartes et les boutons qui se présentent. S'il va au bout, c'est que la main montre juste à chaque étape.
//   node essais/robot.js <adresse> <lettres|ablutions|priere|coran> <enfant|adolescent|adulte> [reviser|rattraper|devoir:de-a]
// Il coupe la parole aux personnages pour aller vite. Sortie : le temps de chaque étape, puis FINI.
const { chromium } = require("playwright");
(async () => {
  const [url, support, ton, demande] = process.argv.slice(2), nom = `${support}-${ton}`, b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }), p = await (await b.newContext({ viewport: { width: 390, height: 760 }, hasTouch: true, isMobile: true })).newPage(); let erreurs = 0;
  p.on("pageerror", (e) => { erreurs++; console.log("ERREUR", e.message.slice(0, 300)); }); p.on("console", (m) => { if (["error", "warning"].includes(m.type())) { erreurs++; console.log(m.type(), m.text().slice(0, 300)); } });
  await p.goto(url); await p.waitForSelector("#portes .porte");
  const D = demande ? (([m, r]) => { const [a, z] = r.split("-").map(Number); return { mode: m, etapes: Array.from({ length: z - a + 1 }, (_, i) => a + i) }; })(demande.split(":")) : null;
  await p.evaluate(([s, t, d]) => { window.__fini = null; void window.__lecon.ouvrir(s, t, d, d ? (r) => { window.__fini = r; } : null); }, [support, ton, D]); await p.waitForFunction(() => window.__lecon.lecon && window.__lecon.lecon.i >= 0, null, { timeout: 60000 });
  await p.evaluate(() => { window.__coupe = setInterval(() => window.__lecon.troupe?.taire(), 240); });
  const attend = (s) => p.waitForTimeout(s * 1000), pts = (L) => p.evaluate((L) => { const m = window.__lecon.lecon?.monde; if (!m) return null; const r = m.svg.getBoundingClientRect(); return L.map(([x, y]) => [r.left + m.ox + x * m.echelle, r.top + m.oy + y * m.echelle]); }, L);
  const glisse = async (L, pas = 5) => { const Q = await pts(L); if (!Q) return; await p.mouse.move(...Q[0]); await p.mouse.down(); for (const q of Q.slice(1)) await p.mouse.move(q[0], q[1], { steps: pas }); await p.mouse.up(); };
  const etat = () => p.evaluate(() => {
    const L = window.__lecon.lecon; if (!L) return null; const vis = (e) => e && e.offsetParent !== null && !e.closest(".part"), B = [...document.querySelectorAll("#mains .rang button")].filter(vis).map((x) => x.textContent), g = L.modele ? L.modele() : null, tri = document.querySelector("#mains .quais"), l = [...L.monde.tous].filter((c) => c.points && c.nom && c.o.c === 1).pop();
    return { i: L.i, boutons: B, dire: [...document.querySelectorAll("#mains .dire")].filter(vis).length, sourate: !!document.querySelector("#mains .sourate"), g: g ? [g[0], g[1].map((q) => [q.x, q.y])] : null, tri: tri && l ? ["ba", "ta", "tha"].indexOf(l.nom) : -1, passes: L.passes ?? 0, eau: window.__eau, attendu: L.attendu ?? null, fini: window.__fini };
  });
  let avant = -1, t0 = Date.now(), vide = 0, vus = 0; const debut = Date.now(), CHOIX = [/J'ai fini$/, /Je sais la lire/, /Passer à la lecture/, /trompé/, /C'est juste/, /^1 fois/, /Encore une fois/, /Revanche/, /Continuer/, /J'ai fini de réciter/, /J'ai fait ma leçon/, /Envoyer/, /Terminer/];
  for (;;) {
    const s = await etat(); if (!s || s.fini) break; if (s.i !== avant) { if (avant >= 0) console.log(`  étape ${avant + 1} : ${((Date.now() - t0) / 1000).toFixed(1)} s`); avant = s.i; t0 = Date.now(); vus = 0; }
    if (Date.now() - t0 > 75000 || Date.now() - debut > 420000) { console.log("BLOQUÉ à l'étape", s.i + 1, nom, JSON.stringify(s).slice(0, 300)); await p.screenshot({ path: `bloque-${nom}.png` }); await b.close(); process.exit(1); }
    let fait = true;
    if (s.sourate) await p.locator("#mains .sourate").nth(1).click().catch(() => {});
    else if (s.dire && !s.boutons.length) await p.locator("#mains .dire").first().click({ timeout: 900 }).catch(() => {});
    else if (s.tri >= 0) await p.locator("#mains .quais .choix").nth(s.tri).click({ timeout: 700 }).catch(() => {});
    else if (s.boutons.includes("Terminé") && s.passes === 3) await p.locator("#mains .rang button", { hasText: "Terminé" }).last().click({ timeout: 700 }).catch(() => {});
    else if (s.boutons.some((x) => CHOIX.some((c) => c.test(x)))) {
      let x = CHOIX.map((c) => s.boutons.find((y) => c.test(y))).find(Boolean); if (support === "lettres" && s.i === 3 && s.boutons.length === 2) x = s.boutons.find((y) => (vus++ ? /C'est juste/ : /trompé/).test(y)); if (support === "lettres" && s.i === 7 && s.boutons.length === 3) x = s.boutons[2];
      if (x === "Terminer") { await p.locator("#mains .rang button", { hasText: x }).last().click({ timeout: 900 }).catch(() => {}); await attend(0.4); break; } await p.locator("#mains .rang button", { hasText: x }).last().click({ timeout: 900 }).catch(() => {}); await attend(0.2);
    } else if (support === "lettres" && s.i === 7 && s.boutons.length === 3) await p.locator(".compteurs .choix").nth(2).click({ timeout: 700 }).catch(() => {});
    else if (support === "lettres" && s.i === 7) { for (const x of [0.4, 0.1, -0.43]) { await glisse([[500 + x * 540, 470], [501 + x * 540, 470]], 1); await attend(0.12); } }
    else if (support === "lettres" && s.i === 3 && ton !== "enfant") { await glisse([[500, 260], [501, 260]], 1); await glisse([[500, 700], [501, 700]], 1); }
    else if (s.attendu === "libre") { if (!s.boutons.length) await glisse([[0.262, -0.3], [0.316, -0.18], [0.2, -0.088], [0, -0.045], [-0.19, -0.046], [-0.312, -0.145], [-0.292, -0.283]].map(([a, c]) => [500 + a * 900, 560 + c * 900]), 5); }
    else if (s.attendu && !s.g) { if (s.attendu === "ba") await glisse([[790, 512], [791, 512]], 1); else await glisse(s.attendu === "ta" ? [[632, 536], [660, 470], [694, 398]] : [[632, 536], [690, 520], [788, 488]]); await attend(0.6); }
    else if (s.g) { const [g, L] = s.g; if (g === "tenir") { const Q = await pts([L[0]]); await p.mouse.move(...Q[0]); await p.mouse.down(); await attend(2.8); await p.mouse.up(); } else if (g === "toucher") for (const q of L) { await glisse([q, [q[0] + 1, q[1]]], 1); await attend(0.1); } else if (g === "frotter" && s.eau && support === "ablutions" && s.i !== 2) { const [x0, y0, x1, y1] = s.eau, Z = []; for (let y = y0 + 20, k = 0; y <= y1; y += 58, k++) Z.push(k % 2 ? [x1, y] : [x0, y], k % 2 ? [x0, y] : [x1, y]); await glisse(Z, 9); } else await glisse(L, support === "lettres" && s.i === 6 ? 4 : 7); }
    else fait = false;
    if (fait) vide = 0; else if (++vide > 9) { vide = 0; await glisse([[500, 500], [501, 500]], 1); }
    await attend(0.2);
  }
  const r = await p.evaluate(() => window.__fini).catch(() => null); await b.close(); console.log(`FINI ${nom} ${demande ?? "entier"} en ${((Date.now() - debut) / 1000).toFixed(0)} s, ${erreurs} erreur(s)${r ? ", " + JSON.stringify(r) : ""}`); process.exit(erreurs ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
