// Étape « Les mots » : un doigt maladroit promène chaque image au-dessus des trois lettres avant de la poser, et se trompe une fois. À chaque
// instant, on regarde si une image passe DEVANT les points d'une lettre (directeur, 22/12/2026 : « les trois points disparaissent »).
//   node essais/rien-ne-se-cache.js <adresse> [enfant|adolescent|adulte] [390x760]      Sortie : RIEN NE SE CACHE, ou ce qui a été caché.
const { chromium } = require("playwright");
(async () => {
  const [url, ton = "enfant", dim = "390x760"] = process.argv.slice(2), [l, h] = dim.split("x").map(Number), b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }), p = await (await b.newContext({ viewport: { width: l, height: h }, hasTouch: true, isMobile: l < 700 })).newPage(); let erreurs = 0;
  p.on("pageerror", (e) => { erreurs++; console.log("ERREUR", e.message.slice(0, 200)); }); await p.goto(url); await p.waitForSelector("#portes .porte"); await p.mouse.click(5, 5);
  await p.evaluate(([t]) => { window.__fini = null; void window.__lecon.ouvrir("lettres", t, { mode: "rattraper", etapes: [5] }, (r) => (window.__fini = r)); }, [ton]); await p.waitForFunction(() => window.__lecon.lecon?.i === 5, null, { timeout: 60000 });
  // Le guetteur : toutes les 25 ms, les ronds des lettres contre les cartes dessinées devant elles.
  await p.evaluate(() => { window.__caches = {}; window.__vues = 0; setInterval(() => { const L = window.__lecon.lecon, m = L?.monde; if (!m) return; const C = [...m.devant.querySelectorAll(".im")].filter((g) => { const o = getComputedStyle(g.parentNode); return o.visibility !== "hidden" && Number(o.opacity) > 0.3; }).map((g) => g.firstElementChild.getBoundingClientRect()); window.__vues++; [...m.corps.querySelectorAll(".siens circle, .corps-l + .siens circle")].forEach((r) => { const q = r.getBoundingClientRect(); if (!q.width) return; for (const c of C) if (q.right > c.left + 1 && q.left < c.right - 1 && q.bottom > c.top + 1 && q.top < c.bottom - 1) { const k = `${Math.round(q.left)}`; window.__caches[k] = (window.__caches[k] ?? 0) + 1; } }); }, 25); });
  const px = (L) => p.evaluate((L) => { const m = window.__lecon.lecon.monde, r = m.svg.getBoundingClientRect(); return L.map(([x, y]) => [r.left + m.ox + x * m.echelle, r.top + m.oy + y * m.echelle]); }, L), debut = Date.now(); let poses = 0;
  while (Date.now() - debut < 100000) {
    const s = await p.evaluate(() => { const L = window.__lecon.lecon; if (!L || L.i !== 5 || window.__fini) return null; const g = L.modele?.(); return { pret: !!g, de: g ? [g[1][0].x, g[1][0].y] : null, bouton: !!document.querySelector("#mains .cloture") }; }); if (!s || s.bouton) break;
    if (!s.pret) { await p.waitForTimeout(150); continue; }
    const Q = await px([s.de, [180, 520], [820, 600], [500, 420], [350, 760], [660, 640], [180, 700]]); await p.mouse.move(...Q[0]); await p.mouse.down(); for (const q of Q.slice(1)) await p.mouse.move(q[0], q[1], { steps: 9 });
    const cible = [820, 500, 180][poses % 3]; const [z] = await px([[cible, 640]]); await p.mouse.move(z[0], z[1], { steps: 8 }); await p.waitForTimeout(60); await p.mouse.up(); poses++; await p.waitForTimeout(420);
  }
  const r = await p.evaluate(() => ({ c: window.__caches, n: window.__vues })), k = Object.values(r.c).reduce((a, v) => a + v, 0); console.log(k || erreurs ? `CACHÉ ${k} fois sur ${r.n} regards : ${JSON.stringify(r.c).slice(0, 200)}` : `RIEN NE SE CACHE : ${ton} ${dim}, ${poses} gestes, ${r.n} regards`); await b.close(); process.exit(k || erreurs ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
