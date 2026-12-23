// La page « À relire par le directeur », avec une fausse base : répondre, changer d'avis, signaler un texte, écrire une note, tout retrouver en rouvrant ;
// et dire la vérité quand rien ne s'enregistre.
//   node essais/a-relire.js <adresse>
const { chromium } = require("playwright");
(async () => {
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
    const p = await ouvrir(W), d = await p.evaluate(() => ({
      tient: document.documentElement.scrollWidth <= innerWidth, petits: [...document.querySelectorAll("button")].filter((x) => x.offsetParent && (x.offsetHeight < 43.5 || x.offsetWidth < 43.5)).length,
      coupes: [...document.querySelectorAll(".ar,.quand,.source,.question p,button")].filter((e) => e.offsetParent && e.scrollWidth > e.clientWidth + 2).length, textes: document.querySelectorAll(".texte>.ar").length,
    }));
    dit(d.tient && !d.petits && !d.coupes && d.textes === 34, `${W} : rien ne dépasse, rien n'est coupé, tous les boutons se touchent, 34 textes ${JSON.stringify(d)}`); await p.context().close();
  }
  let p = await ouvrir(390); const reste = () => p.textContent("#n-q"); dit((await reste()) === "8", "huit questions attendent"); await p.click("#aller");
  dit(await p.evaluate(() => { const r = document.querySelector("#q-tawwabin").getBoundingClientRect(); return r.top > -200 && r.top < innerHeight; }), "« Voir la première question » y mène");
  const ids = await p.$$eval(".question", (Q) => Q.map((q) => q.id));
  for (const [i, id] of ids.entries()) { await p.click(`#${id} .choix button:nth-child(${i % 2 ? 2 : 1})`); if (i < ids.length - 1) await p.click(`#${id} .apres button`); }
  await p.waitForTimeout(100); dit((await reste()) === "0" && ids.every((id, i) => garde[id] && garde[id].reponse === (i % 2 ? "autre" : "proposee") && garde[id].mots), "huit réponses, huit enregistrées, avec leurs mots");
  dit((await p.isHidden("#aller")) && (await p.isHidden(`#${ids.at(-1)} .apres`)), "plus rien à voir ensuite");
  const premier = `#${ids[0]} .choix button:nth-child(1)`, second = `#${ids[0]} .choix button:nth-child(2)`;
  await p.click(second); await p.waitForTimeout(60); dit(garde[ids[0]].reponse === "autre" && (await p.getAttribute(premier, "aria-pressed")) === "false", "changer d'avis");
  await p.click(second); await p.waitForTimeout(60); dit(garde[ids[0]].reponse === "" && (await reste()) === "1", "retirer sa réponse");
  await p.click('.signal[data-id="p-ruku"]'); await p.fill("#note-p-ruku", "Un mot à revoir."); await p.waitForTimeout(1200); dit(garde["p-ruku"] && garde["p-ruku"].corriger && garde["p-ruku"].note === "Un mot à revoir.", "signaler un texte, avec une note");
  await p.click('.fini [data-id="relu-priere"]'); await p.fill("#mot", "Bien."); await p.waitForTimeout(1200); dit(garde["relu-priere"] && garde["relu-priere"].relu && garde.mot && garde.mot.note === "Bien.", "dire qu'on a relu, et un mot libre"); await p.context().close();
  p = await ouvrir(1280); await p.waitForTimeout(150);
  dit((await reste()) === "1" && (await p.inputValue("#note-p-ruku")) === "Un mot à revoir." && (await p.isVisible("#note-p-ruku")) && (await p.inputValue("#mot")) === "Bien." && (await p.getAttribute('.fini [data-id="relu-priere"]', "aria-pressed")) === "true", "tout se retrouve en rouvrant, sur un autre écran");
  await p.click("#sens"); dit(await p.isVisible(".sens"), "le sens en français, à la demande"); await p.context().close();
  p = await ouvrir(390, { base: false }); dit(/ne peuvent pas être gardées/.test(await p.textContent("#etat")), "sans base : la page le dit"); await p.click("#q-prie .choix button"); dit(/Pas enregistré/.test(await p.textContent("#etat")), "et ne prétend pas avoir enregistré"); await p.context().close();
  p = await ouvrir(390, { panne: true }); await p.click("#q-prie .choix button"); await p.waitForTimeout(150); dit(/Pas enregistré/.test(await p.textContent("#etat")), "si l'écriture échoue : la page le dit");
  await b.close(); console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
