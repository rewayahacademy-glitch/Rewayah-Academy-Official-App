// La page « À relire par le directeur », avec une fausse base : répondre, changer d'avis, signaler un texte, écrire une note, tout retrouver en rouvrant ;
// les mots pris dans un verset : tous là, au signe près, dans leur vrai verset, et relus lot par lot ; et dire la vérité quand rien ne s'enregistre.
//   node essais/a-relire.js <adresse>
const { chromium } = require("playwright");
(async () => {
  const { mushaf } = await import("../page/donnees.mjs"), M = mushaf(), attendus = JSON.parse(require("fs").readFileSync(require("path").join(__dirname, "../../supports-classe/livres/morceaux.json"), "utf8")).morceaux.filter((m) => m.sorte === "mots"), uniques = new Set(attendus.map((m) => `${m.verset}/${m.de}`));
  const b = await chromium.launch(); let n = 0; const dit = (ok, t) => { if (!ok) n++; console.log(ok ? "  oui " : "  NON ", t); };
  /** Une base en mémoire, commune à toutes les ouvertures ; `panne` : elle refuse d'écrire. */
  const garde = {};
  const ouvrir = async (W, { base = true, panne = false } = {}) => {
    const p = await (await b.newContext({ viewport: { width: W, height: 844 }, reducedMotion: "reduce" })).newPage(); p.on("pageerror", (e) => { n++; console.log("ERREUR", e.message); });
    await p.exposeFunction("poser", (id, v) => { if (panne) throw new Error("refus"); garde[id] = v; });
    await p.addInitScript(([base, d]) => {
      const instantane = { docs: Object.entries(d).map(([id, v]) => ({ id, data: () => v })) };
      const fausse = { doc: (c) => ({ set: (v) => window.poser(c.split("/")[1], v) }), collection: () => ({ onSnapshot: (f) => { setTimeout(() => f(instantane), 30); return () => {}; } }) };
      window.claude = { use: async (q) => (q === "db" && base ? fausse : null) };
    }, [base, garde]);
    await p.goto(process.argv[2]); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(120); return p;
  };
  for (const W of [320, 390, 768, 1280, 1920]) {
    const p = await ouvrir(W); await p.evaluate(() => document.querySelectorAll(".lot").forEach((l) => { l.open = true; })); const d = await p.evaluate(() => ({
      tient: document.documentElement.scrollWidth <= innerWidth, petits: [...document.querySelectorAll("button,summary,nav a")].filter((x) => x.offsetParent && (x.offsetHeight < 43.5 || x.offsetWidth < 43.5)).length,
      coupes: [...document.querySelectorAll(".ar,.en,.quand,.source,.question p,button,.porte-m,summary")].filter((e) => e.offsetParent && e.scrollWidth > e.clientWidth + 2).map((e) => `${e.className || e.tagName} ${e.scrollWidth}/${e.clientWidth} ${e.textContent.slice(0, 40)}`), textes: document.querySelectorAll(".texte>.ar").length, mots: document.querySelectorAll(".lot .mots li").length, anglais: document.querySelectorAll(".anglais li").length,
      loin: [...document.querySelectorAll(".mots li")].filter((l) => l.querySelector(".signal").getBoundingClientRect().left - l.querySelector(".ar").getBoundingClientRect().right > 20).length,
    }));
    dit(d.tient && !d.petits && !d.coupes.length && !d.loin && d.textes === 34 && d.mots === uniques.size && d.anglais === 30, `${W} : rien ne dépasse, rien n'est coupé, tous les boutons se touchent, 34 textes, ${uniques.size} groupes de mots, 30 phrases en anglais ${JSON.stringify(d)}`); await p.context().close();
  }
  { const p = await ouvrir(1280), G = await p.$$eval(".lot .mots li", (L) => L.map((l) => ({ id: l.querySelector(".signal").dataset.id, noir: l.querySelector("b").textContent, dit: l.querySelector(".signal").dataset.mots, tout: l.querySelector(".ar").textContent.replace(/…/g, "").trim().replace(/\s+/g, " ") }))); await p.context().close();
    const faux = G.filter((g) => { const [, s, v] = g.id.split("-"); return g.noir !== g.dit || !(` ${M[`${s}:${v}`].replace(/\u06de /g, "")} `).includes(` ${g.tout} `) || !(` ${g.tout} `).includes(` ${g.noir} `); });
    dit(!faux.length && attendus.every((m) => G.some((g) => g.id === `v-${m.verset.replace(":", "-")}-${m.de}-${m.a}` && g.noir === m.mots)), `les ${attendus.length} groupes de mots du livre sont tous là, au signe près, chacun dans son verset ${faux.slice(0, 2).map((g) => g.id)}`); }
  // L'anglais : chaque parole des trois livres y est entière, avec son sens au mot près et l'adresse de sa source.
  { const D = JSON.parse(require("fs").readFileSync(require("path").join(__dirname, "../../supports-classe/illustres.json"), "utf8")), p = await ouvrir(1280), G = await p.$$eval(".anglais li", (L) => L.map((l) => ({ ar: l.querySelector(".ar").textContent.normalize("NFC").replace(/\s+/g, " ").trim(), en: l.querySelector(".en").textContent, lien: [...l.querySelectorAll(".source a")].map((a) => a.href), id: l.querySelector(".signal").dataset.id }))); await p.context().close();
    const plat = (x) => x.toLowerCase().replace(/[^a-zâîû ]/g, "").replace(/\s+/g, " ").trim(), manque = Object.entries(D.paroles).filter(([n, x]) => !G.some((g) => ` ${g.ar} `.includes(` ${x.ar.normalize("NFC").replace(/[،\s]+/g, " ").trim()} `) && plat(g.en).includes(plat(D.en.paroles[n].sens)) && D.en.paroles[n].sources.every(([, u]) => g.lien.some((l) => decodeURI(l) === u)))).map(([n]) => n);
    dit(!manque.length && new Set(G.map((g) => g.id)).size === G.length && G.every((g) => /^[A-Z].*[a-z]\.$/.test(g.en) && !/\.\.|,,/.test(g.en)), `l'anglais : les ${Object.keys(D.paroles).length} paroles y sont, avec leur sens et leur source ${manque}`); }
  let p = await ouvrir(390); const reste = () => p.textContent("#n-q"); dit((await reste()) === "16", "seize questions attendent"); await p.click("#aller");
  dit(await p.evaluate(() => { const r = document.querySelector("#q-revision").getBoundingClientRect(); return r.top > -200 && r.top < innerHeight; }), "« Voir la première question » y mène");
  const ids = await p.$$eval(".question", (Q) => Q.map((q) => q.id));
  for (const [i, id] of ids.entries()) { await p.click(`#${id} .choix button:nth-child(${i % 2 ? 2 : 1})`); if (i < ids.length - 1) await p.click(`#${id} .apres button`); }
  await p.waitForTimeout(100); dit((await reste()) === "0" && ids.every((id, i) => garde[id] && garde[id].reponse === (i % 2 ? "autre" : "proposee") && garde[id].mots), "une réponse par question, toutes enregistrées, avec leurs mots");
  dit((await p.isHidden("#aller")) && (await p.isHidden(`#${ids.at(-1)} .apres`)), "plus rien à voir ensuite");
  const premier = `#${ids[0]} .choix button:nth-child(1)`, second = `#${ids[0]} .choix button:nth-child(2)`;
  await p.click(second); await p.waitForTimeout(60); dit(garde[ids[0]].reponse === "autre" && (await p.getAttribute(premier, "aria-pressed")) === "false", "changer d'avis");
  await p.click(second); await p.waitForTimeout(60); dit(garde[ids[0]].reponse === "" && (await reste()) === "1", "retirer sa réponse");
  await p.click('.signal[data-id="p-ruku"]'); await p.fill("#note-p-ruku", "Un mot à revoir."); await p.waitForTimeout(1200); dit(garde["p-ruku"] && garde["p-ruku"].corriger && garde["p-ruku"].note === "Un mot à revoir.", "signaler un texte, avec une note");
  await p.click('.fini [data-id="relu-priere"]'); await p.fill("#mot", "Bien."); await p.waitForTimeout(1200); dit(garde["relu-priere"] && garde["relu-priere"].relu && garde.mot && garde.mot.note === "Bien.", "dire qu'on a relu, et un mot libre");
  await p.click('.signal[data-id="en-salat"]'); await p.fill("#note-en-salat", "Une autre phrase."); await p.waitForTimeout(1200); dit(garde["en-salat"]?.corriger && garde["en-salat"].note === "Une autre phrase." && /^O Allah, send Your grace/.test(garde["en-salat"].mots) && garde["en-salat"].ou === "en anglais", "signaler une phrase anglaise : la note et la phrase sont gardées");
  const ouverts = () => p.$$eval(".lot[open]", (L) => L.map((l) => l.id).join(" ")); dit((await ouverts()) === "lot-0", "les mots pris dans un verset : le premier lot est ouvert, les autres attendent");
  await p.click("#lot-0 .suite"); await p.waitForTimeout(80); dit(garde["lot-0"]?.relu === true && (await ouverts()) === "lot-5" && /relus/.test(await p.textContent("#lot-0 summary")), "« C'est relu » ferme le lot, le dit, et ouvre le suivant");
  const mot = await p.$eval("#lot-5 .signal", (x) => [x.dataset.id, x.dataset.mots]); await p.click(`[data-id="${mot[0]}"]`); await p.fill(`#note-${mot[0]}`, "À changer."); await p.waitForTimeout(1200); dit(garde[mot[0]]?.corriger && garde[mot[0]].note === "À changer." && garde[mot[0]].mots === mot[1] && /^(leçon|révision) \d+, ligne \d+$/.test(garde[mot[0]].ou), "signaler un groupe de mots : la note, les mots et la ligne sont gardés");
  dit(/, 1 à corriger/.test(await p.textContent("#lot-5 summary")) && (await ouverts()) === "lot-5", "le lot dit combien sont à corriger, et reste ouvert"); await p.click("#lot-5 .suite"); await p.waitForTimeout(80); await p.context().close();
  p = await ouvrir(1280); await p.waitForTimeout(150);
  dit((await reste()) === "1" && (await p.inputValue("#note-p-ruku")) === "Un mot à revoir." && (await p.isVisible("#note-p-ruku")) && (await p.inputValue("#mot")) === "Bien." && (await p.getAttribute('.fini [data-id="relu-priere"]', "aria-pressed")) === "true", "tout se retrouve en rouvrant, sur un autre écran");
  dit(/relus/.test(await p.textContent("#lot-0 summary")) && /relus, 1 à corriger/.test(await p.textContent("#lot-5 summary")) && (await p.$$eval(".lot[open]", (L) => L.map((l) => l.id).join(" "))) === "lot-6", "les lots relus sont fermés et le disent ; on reprend au premier qui attend");
  await p.click("#lot-5 summary"); dit((await p.inputValue(`#note-${mot[0]}`)) === "À changer.", "la note d'un groupe de mots se retrouve");
  await p.click("#sens"); dit(await p.isVisible(".sens"), "le sens en français, à la demande"); await p.context().close();
  p = await ouvrir(390, { base: false }); dit(/ne peuvent pas être gardées/.test(await p.textContent("#etat")), "sans base : la page le dit"); dit(await p.evaluate(() => { const r = document.querySelector("#etat").getBoundingClientRect(); return r.height <= 72 && r.left >= 15 && r.right <= innerWidth - 15; }), "ce message tient en deux lignes et ne sort pas de l'écran"); await p.click("#q-prie .choix button"); dit(/Pas enregistré/.test(await p.textContent("#etat")), "et ne prétend pas avoir enregistré"); await p.context().close();
  p = await ouvrir(390, { panne: true }); await p.click("#q-prie .choix button"); await p.waitForTimeout(150); dit(/Pas enregistré/.test(await p.textContent("#etat")), "si l'écriture échoue : la page le dit");
  await b.close(); console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
