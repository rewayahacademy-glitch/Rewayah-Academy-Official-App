// Rien n'est coupé, rien ne dépasse, sur sept écrans : chaque page du livre (38 sourates, trois grandeurs), chaque parole, chaque page du jeu.
//   node essais/ecrans.js <adresse>
const { chromium } = require("playwright"); const ECRANS = [[320, 568], [360, 600], [390, 844], [844, 390], [768, 1024], [1280, 720], [1920, 1080]];
(async () => {
  const b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }); let n = 0;
  await Promise.all(ECRANS.map(async ([l, h]) => {
    const p = await (await b.newContext({ viewport: { width: l, height: h }, hasTouch: true, isMobile: l < 900 })).newPage(), L = []; p.on("pageerror", (e) => L.push("ERREUR " + e.message.slice(0, 200))); await p.goto(process.argv[2]); await p.waitForSelector("#portes .porte"); await p.mouse.click(5, 5);
    // 1. Le livre : tous les mots, toutes les pages.
    await p.evaluate(() => void window.__lecon.ouvrir("coran", "enfant", null, null, true)); await p.waitForSelector(".mot-m"); await p.waitForTimeout(400);
    const R = await p.evaluate(async () => {
      const m = window.__lecon.lecon.mushaf, C = m.D.coran, F = []; let pages = 0, mots = 0, petit = 1e9, grand = 0;
      for (const taille of [0, 1, 2]) for (const S of C) {
        m.vue?.d.remove(); m.vue = null; m.garder({ s: S.s, v: 1, taille }); m.composer(S.s); const em = parseFloat(getComputedStyle(m.d).getPropertyValue("--em")); petit = Math.min(petit, em); grand = Math.max(grand, em); let vus = 0;
        for (let i = 0; i < m.P.length; i += m.n) { m.vue?.d.remove(); m.vue = null; m.montrer(i, 0); pages++; const Z = [...m.livre.querySelectorAll(".feuille-m")]; Z.forEach((z) => { const r = z.getBoundingClientRect(); z.querySelectorAll(".mot-m,.fin-m").forEach((w) => { const q = w.getBoundingClientRect(); if (w.classList.contains("mot-m")) vus++; if (q.left < r.left - 1 || q.right > r.right + 1 || q.top < r.top - 1 || q.bottom > r.bottom + 1) F.push(`${S.s} grandeur ${taille} page ${i + 1} : « ${w.textContent} » dépasse`); }); }); if (pages % 60 === 0) await new Promise((x) => setTimeout(x)); }
        const attendus = S.v.reduce((a, v) => a + v.split(" ").filter(Boolean).length, 0) + (S.basmala ? S.basmala.split(" ").length : 0); mots += vus; if (vus !== attendus) F.push(`${S.s} grandeur ${taille} : ${vus} mots montrés sur ${attendus}`);
      }
      return { pages, mots, petit: Math.round(petit), grand: Math.round(grand), F: F.slice(0, 5), nb: F.length };
    }); if (R.nb) L.push(`LIVRE ${R.nb} défaut(s) : ${R.F.join(" ; ")}`);
    // Les boutons du livre : tous visibles, aucun mot coupé.
    const boutons = (z) => p.evaluate((z) => { const F = []; document.querySelectorAll(z).forEach((x) => { if (!x.offsetParent || getComputedStyle(x).visibility === "hidden") return; const r = x.getBoundingClientRect(); if (r.left < -1 || r.right > innerWidth + 1 || r.top < -1 || r.bottom > innerHeight + 1) F.push(`« ${x.textContent} » sort de l'écran`); if (x.scrollWidth > x.clientWidth + 2) F.push(`« ${x.textContent} » est coupé`); if (Math.min(r.width, r.height) < 33) F.push(`« ${x.textContent} » est trop petit (${Math.round(r.width)} × ${Math.round(r.height)})`); }); return F; }, z);
    L.push(...(await boutons(".mushaf button:not(.mot-m), .haut button")));
    // 2. Chaque parole, dans ses trois temps.
    for (const [s, k] of [["ablutions", 2], ["priere", 7]]) for (const ton of ["enfant", "adulte"]) {
      await p.evaluate(([s, t]) => void window.__lecon.ouvrir(s, t, null, null, true), [s, ton]); await p.waitForSelector(".liste-i"); await p.waitForTimeout(200);
      for (let i = 0; i < k; i++) {
        await p.locator(".ligne-i").nth(i).click(); await p.waitForSelector(".invoc"); await p.waitForTimeout(260);
        for (const t of [0, 1, 2]) { if (t) { await p.locator(".un-temps").nth(t).click(); await p.waitForTimeout(240); } const F = await p.evaluate(() => { const z = document.querySelector(".feuille-i"), r = z.getBoundingClientRect(), F = []; [...z.querySelectorAll(".mot-i,.tr,.fr")].filter((x) => x.offsetParent).forEach((x) => { const q = x.getBoundingClientRect(); if (q.top < r.top - 3 || q.bottom > r.bottom + 3 || q.left < r.left - 1 || q.right > r.right + 1) F.push(`« ${x.textContent.slice(0, 30)} » dépasse de la carte`); }); const a = parseFloat(getComputedStyle(z.querySelector(".ar")).fontSize); if (a < 21) F.push(`l'arabe est trop petit : ${a.toFixed(0)}`); return F; }); L.push(...F.map((x) => `${s} ${ton} parole ${i + 1} temps ${t + 1} : ${x}`), ...(await boutons(".invoc button:not(.mot-i)")).map((x) => `${s} ${ton} parole ${i + 1} : ${x}`)); }
        await p.evaluate(() => void window.__lecon.lecon.sansGestes()); await p.waitForSelector(".liste-i"); await p.waitForTimeout(80);
      }
    }
    // 3. Le Coran avec Bilal et Khadija : la page remplit sa place, et tient dedans.
    for (const ton of ["enfant", "adolescent"]) for (const s of [1, 114, 98, 78]) {
      await p.evaluate((t) => void window.__lecon.ouvrir("coran", t, null, null, false), ton); await p.waitForSelector(".sourate"); await p.evaluate((s) => { const L = window.__lecon.lecon; L.choisir(s); L.i = -1; L.refaire(); void L.aller(0); }, s); await p.waitForSelector(".nav-c"); await p.waitForTimeout(420); const N = await p.evaluate(() => window.__lecon.lecon.moments.length);
      for (const i of [0, Math.floor(N / 2), N - 1]) { await p.evaluate((i) => void window.__lecon.lecon.aller(i), i); await p.waitForTimeout(460); const F = await p.evaluate(() => { const g = document.querySelector(".grand-coran:not(.part)"), M = document.querySelector(".mains").getBoundingClientRect(), r = g.getBoundingClientRect(), t = g.querySelector(".texte-g").getBoundingClientRect(), F = []; if (Math.abs(r.width - M.width) > 3 || Math.abs(r.height - M.height) > 3) F.push("la page ne remplit pas sa place"); g.querySelectorAll(".mot-g").forEach((w) => { const q = w.getBoundingClientRect(); if (q.left < r.left - 1 || q.right > r.right + 1 || q.top < t.top - 6 || q.bottom > t.bottom + 6) F.push(`« ${w.textContent} » dépasse`); }); const n = g.querySelector(".nav-c").getBoundingClientRect(); if (n.bottom > r.bottom + 1) F.push("les boutons du bas sont coupés"); return F; }); L.push(...F.slice(0, 3).map((x) => `coran ${ton} sourate ${s} page ${i + 1} : ${x}`), ...(await boutons(".nav-c button, .temps-c button")).map((x) => `coran ${ton} : ${x}`)); }
    }
    const U = [...new Set(L)]; n += U.length; console.log(`${l} × ${h} : ${R.pages} pages du livre, ${R.mots} mots, de ${R.petit} à ${R.grand} points ; ${U.length ? U.length + " défaut(s)\n    " + U.slice(0, 12).join("\n    ") : "rien ne dépasse"}`); await p.context().close();
  }));
  console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); await b.close(); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 700)); process.exit(1); });
