// Brusquer la leçon des lettres : son coupé, étapes sautées pendant une phrase, carnet interrompu, recommencer, quitter au milieu : la leçon doit suivre, sans erreur.
//   node essais/brusque.js <adresse>
const { chromium } = require("playwright"); (async () => {
  const b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }), p = await (await b.newContext({ viewport: { width: 390, height: 760 }, hasTouch: true, isMobile: true })).newPage(); let n = 0; const dit = (oui, t) => { console.log(oui ? "  oui " : "  NON ", t); if (!oui) n++; };
  p.on("pageerror", (e) => { n++; console.log("ERREUR", e.message.slice(0, 300)); }); p.on("console", (m) => { if (["error", "warning"].includes(m.type())) { n++; console.log(m.type(), m.text().slice(0, 200)); } });
  await p.goto(process.argv[2]); await p.waitForSelector("[data-essai]"); await p.waitForTimeout(500);
  for (const ton of ["enfant", "adolescent", "adulte"]) {
    await p.locator(`[data-essai="${ton}"]`).click(); await p.waitForFunction(() => window.__lecon.lecon?.i === 0, null, { timeout: 30000 });
    // il saute d'une étape à l'autre au milieu des phrases
    for (const k of [4, 1, 7, 2, 5, 8, 6, 3]) { await p.waitForTimeout(500 + Math.random() * 900); await p.locator("#moments button").nth(k).click(); await p.waitForTimeout(300); const i = await p.evaluate(() => window.__lecon.lecon.i); if (i !== k) dit(false, `${ton} : étape ${k} demandée, ${i} ouverte`); }
    const restes = await p.evaluate(() => ({ carnets: document.querySelectorAll(".carnet").length, titres: document.querySelectorAll(".chapitre").length, corps: window.__lecon.lecon.monde.tous.size })); dit(restes.carnets === 0 && restes.titres <= 1, `${ton} : rien ne traîne après huit sauts ${JSON.stringify(restes)}`);
    // le son coupé : l'étape « On trie » ne demande plus de reconnaître à l'oreille
    await p.locator("#son").click(); await p.evaluate(() => void window.__lecon.lecon.aller(4)); await p.waitForTimeout(400); const o = await p.evaluate(async () => { const L = window.__lecon.lecon; const r = await L.oreille(); return r.total; }); dit(o === 0, `${ton} : son coupé, on ne demande rien à l'oreille`); await p.locator("#son").click();
    // les états : tout éteint, tout allumé, à moitié ; le carnet se dessine
    for (const E of [[0, 0, 0, 0, 0, 0], [2, 2, 2, 2, 2, 2], [2, 1, 2, 1, 0, 0]]) { const ok = await p.evaluate(async (E) => { const L = window.__lecon.lecon; L.etat = { ba: [...E], ta: [...E], tha: [...E] }; void L.aller(8); await new Promise((r) => setTimeout(r, 1500)); return document.querySelectorAll(".carnet .fenetre").length; }, E); if (ok < 15) dit(false, `${ton} : carnet ${ok}`); }
    await p.locator("#quitter").click(); await p.waitForTimeout(300); dit(await p.evaluate(() => document.querySelector("#salle").hidden), `${ton} : quitté au milieu d'une phrase`);
  }
  console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); await b.close(); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
