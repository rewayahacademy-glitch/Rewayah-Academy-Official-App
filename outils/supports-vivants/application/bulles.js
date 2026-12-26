/**
 * Chaque phrase de Bilal et de Khadija tient dans sa bulle, à chaque âge, du plus petit téléphone à l'ordinateur.
 * Couché, la page a la largeur que l'application lui laisse (80 points de moins à partir de 600). Puis les objectifs du début, et l'écran de fin au pire
 * cas : tous les gestes et toutes les paroles à renforcer (relecteur, 26/12/2026). Rien ne s'y couvre, et rien ne passe sur un personnage.
 * Et une phrase qui attendait son tour quand on quitte l'étape ne se dit pas dans la suivante.
 * Usage : node application/bulles.js <application> [ablutions] [priere]   (FIN=1 : l'écran de fin seulement)
 */
const { chromium } = require("playwright"), { servir } = require("./serveur"), mesurer = require("../essais/debords"); let fautes = 0;
(async () => {
  const [app, ...voulues] = process.argv.slice(2), S = await servir(app, 8945), b = await chromium.launch();
  for (const lecon of voulues.length ? voulues : ["ablutions", "priere"]) for (const ton of ["enfant", "adolescent", "adulte"]) for (const [w, h] of [[320, 568], [360, 640], [390, 844], [844, 390], [764, 390], [764, 330], [720, 360], [667, 375], [587, 375], [560, 360], [568, 320], [820, 1180], [1280, 800]]) {
    const p = await (await b.newContext({ viewport: { width: w, height: h }, hasTouch: w < 1000, isMobile: w < 1000, reducedMotion: "reduce" })).newPage(); await p.goto(`http://127.0.0.1:8945/supports/${lecon}.html?ton=${ton}`); await p.waitForSelector(".depart-b .fort"); await p.locator(".depart-b .fort").click(); await p.waitForFunction(() => window.__lecon.lecon && window.__lecon.lecon.i >= 0); const buts = lecon === "lettres" ? [] : (await p.waitForSelector(".buts li"), await p.waitForTimeout(1200), await p.evaluate(mesurer)); await p.waitForTimeout(300);
    const L = await p.evaluate(async ([ton, seuleFin]) => {
      const T = window.__lecon.troupe, R = window.__LECON.repliques[ton], B = document.querySelector("#troupe .bulle"), trop = [], attend = (ms) => new Promise((r) => setTimeout(r, ms)); let n = 0, petite = 99; clearInterval(window.__coupe);
      for (const [id, r] of seuleFin ? [] : Object.entries(R)) for (let seg = 0; seg < r.texte.split("|").length; seg++) {
        T.taire(); T.cacher(); const e = { vivante: true, attend: (x) => x, apres() {}, pause: attend }; void T.dire(e, id, { seg: r.texte.includes("|") ? seg : undefined, genre: "reaction" }).catch(() => {}); for (let k = 0; k < 40 && (B.hidden || !B.textContent.includes(r.texte.split("|")[seg].trim().split(" ")[0])); k++) await attend(15); if (B.hidden) { trop.push(id + " : ne s'affiche pas"); continue; }
        await attend(20); const g = document.createRange(); g.selectNodeContents(B.querySelector(".dit")); const t = g.getBoundingClientRect(), c = B.getBoundingClientRect(); n++; petite = Math.min(petite, parseFloat(getComputedStyle(B).fontSize)); if (t.top < c.top - 0.5 || t.bottom > c.bottom + 0.5 || t.left < c.left - 0.5 || t.right > c.right + 0.5) trop.push(`${id} dépasse de ${Math.round(Math.max(c.top - t.top, t.bottom - c.bottom, c.left - t.left, t.right - c.right))}`);
      }
      return { n, trop, petite };
    }, [ton, !!process.env.FIN]);
    L.trop.push(...buts.map((x) => `objectifs : ${x}`)); let liste = "";
    if (w === 390 && !process.env.FIN) L.trop.push(...(await p.evaluate(async (ton) => {
      const L = window.__lecon.lecon, T = window.__lecon.troupe, B = document.querySelector("#troupe .bulle"), R = window.__LECON.repliques[ton], ids = Object.keys(R).filter((k) => !R[k].texte.includes("|")), attend = (ms) => new Promise((r) => setTimeout(r, ms)), vus = new Set();
      L.e.finir(); T.taire(); await attend(1500); T.cacher(); const e = new L.e.constructor(); for (const [id, o] of [[ids[4], { genre: "reaction" }], [ids[5], {}]]) void T.dire(e, id, o).catch(() => {});
      await attend(400); e.finir(); T.taire(); T.cacher(); for (const t = performance.now(); performance.now() - t < 5000; await attend(30)) if (!B.hidden) vus.add(B.textContent.slice(0, 30)); return [...vus];
    }, ton)).map((x) => `« ${x} » attendait son tour et se dit après la fin de l'étape`));
    for (const aRevoir of [false, true]) {
      await p.evaluate(async (x) => {
        const L = window.__lecon.lecon, T = window.__lecon.troupe; L.e.finir(); T.taire(); await new Promise((r) => setTimeout(r, 300)); T.taire(); T.cacher();
        if (x) { for (const k of ["nombreFaux", "ordreFaux", "rates", "presses"]) if (k in L) L[k] = 99; if (L.oublis) Object.assign(L.oublis, { coude: 99, talon: 99 }); if (L.etat) for (const k in L.etat) L.etat[k] = L.etat[k].map((_, i) => (k === "ba" && i ? 0 : 1)); for (const n of L.paroles) { L.bilans[n] = { dites: 1, essaye: true, sue: false }; L.apprises[n] = "renforcer"; } } void L.bilan();
      }, aRevoir); await p.waitForTimeout(900); L.trop.push(...(await p.evaluate(mesurer)).map((x) => `fin : ${x}`)); if (aRevoir) liste = await p.evaluate(() => document.querySelector(".cloture .revoir")?.textContent ?? "");
    }
    if (L.trop.length) fautes++; console.log(L.trop.length ? "NON " : "OUI ", `${lecon} ${ton} ${w} x ${h} : ${L.n} phrases, la plus petite écrite à ${L.petite.toFixed(1)} px ; ${liste}${L.trop.length ? " ; " + L.trop.join(", ") : ""}`); await p.context().close();
  }
  await b.close(); S.close(); console.log(fautes ? `${fautes} FAUTES` : "TOUT PASSE"); process.exit(fautes ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
