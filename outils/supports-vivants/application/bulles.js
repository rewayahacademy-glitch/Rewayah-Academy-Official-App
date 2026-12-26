/**
 * Chaque phrase de Bilal et de Khadija tient dans sa bulle, à chaque âge, du plus petit téléphone à l'ordinateur.
 * Couché, la page a la largeur que l'application lui laisse (80 points de moins à partir de 600). Puis l'écran de fin : rien ne s'y couvre.
 * Usage : node application/bulles.js <application> [ablutions] [priere]   (FIN=1 : l'écran de fin seulement)
 */
const { chromium } = require("playwright"), { servir } = require("./serveur"), mesurer = require("../essais/debords"); let fautes = 0;
(async () => {
  const [app, ...voulues] = process.argv.slice(2), S = await servir(app, 8945), b = await chromium.launch();
  for (const lecon of voulues.length ? voulues : ["ablutions", "priere"]) for (const ton of ["enfant", "adolescent", "adulte"]) for (const [w, h] of [[320, 568], [360, 640], [390, 844], [844, 390], [764, 390], [764, 330], [720, 360], [587, 375], [560, 360], [568, 320], [820, 1180], [1280, 800]]) {
    const p = await (await b.newContext({ viewport: { width: w, height: h }, hasTouch: w < 1000, isMobile: w < 1000, reducedMotion: "reduce" })).newPage(); await p.goto(`http://127.0.0.1:8945/supports/${lecon}.html?ton=${ton}`); await p.waitForSelector(".depart-b .fort"); await p.locator(".depart-b .fort").click(); await p.waitForFunction(() => window.__lecon.lecon && window.__lecon.lecon.i >= 0); await p.waitForTimeout(600);
    const L = await p.evaluate(async ([ton, seuleFin]) => {
      const T = window.__lecon.troupe, R = window.__LECON.repliques[ton], B = document.querySelector("#troupe .bulle"), trop = [], attend = (ms) => new Promise((r) => setTimeout(r, ms)); let n = 0, petite = 99; clearInterval(window.__coupe);
      for (const [id, r] of seuleFin ? [] : Object.entries(R)) for (let seg = 0; seg < r.texte.split("|").length; seg++) {
        T.taire(); T.cacher(); const e = { vivante: true, attend: (x) => x, apres() {}, pause: attend }; void T.dire(e, id, { seg: r.texte.includes("|") ? seg : undefined, genre: "reaction" }).catch(() => {}); for (let k = 0; k < 40 && (B.hidden || !B.textContent.includes(r.texte.split("|")[seg].trim().split(" ")[0])); k++) await attend(15); if (B.hidden) { trop.push(id + " : ne s'affiche pas"); continue; }
        await attend(20); const g = document.createRange(); g.selectNodeContents(B.querySelector(".dit")); const t = g.getBoundingClientRect(), c = B.getBoundingClientRect(); n++; petite = Math.min(petite, parseFloat(getComputedStyle(B).fontSize)); if (t.top < c.top - 0.5 || t.bottom > c.bottom + 0.5 || t.left < c.left - 0.5 || t.right > c.right + 0.5) trop.push(`${id} dépasse de ${Math.round(Math.max(c.top - t.top, t.bottom - c.bottom, c.left - t.left, t.right - c.right))}`);
      }
      return { n, trop, petite };
    }, [ton, !!process.env.FIN]);
    for (const aRevoir of [false, true]) {
      await p.evaluate((x) => { const L = window.__lecon.lecon, r = Object.getPrototypeOf(L).retour.bind(L); L.retour = () => ({ ...r(), ...(x ? { renforcer: ["x"], quoi: {} } : {}) }); L.revoir = () => Object.assign(document.createElement("span"), { textContent: "À renforcer : les deux dernières paroles, puis le bon ordre des gestes, demain." }); window.__lecon.troupe.taire(); void L.bilan(); }, aRevoir); await p.waitForTimeout(700);
      L.trop.push(...(await p.evaluate(mesurer)).filter((x) => !x.includes("bulle «")).map((x) => `fin : ${x}`)); // la bulle : celle du début, que cet essai coupe ; à la vraie fin il n'y en a pas
    }
    if (L.trop.length) fautes++; console.log(L.trop.length ? "NON " : "OUI ", `${lecon} ${ton} ${w} x ${h} : ${L.n} phrases, la plus petite écrite à ${L.petite.toFixed(1)} px${L.trop.length ? " ; " + L.trop.join(", ") : ""}`); await p.context().close();
  }
  await b.close(); S.close(); console.log(fautes ? `${fautes} FAUTES` : "TOUT PASSE"); process.exit(fautes ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
