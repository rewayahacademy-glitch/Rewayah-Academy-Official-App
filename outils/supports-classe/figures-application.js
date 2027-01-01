#!/usr/bin/env node
/**
 * Le petit signe de l'âge, en haut d'un livre (directeur, 24/12/2026 : « un petit icône en haut qui désigne l'enfant ou l'adulte. On doit savoir le mode activé »), pour l'application : un garçon, un adolescent, un homme,
 * une fille, une adolescente, une femme, tels que les pages les dessinent. Dans le format des livres (`decrire.js`) : l'application les peint avec le peintre de ses pages. Rien à charger : ils sont dans l'application.
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node figures-application.js <adresse de la page> <signes_age.g.dart>      puis `dart format` sur ce fichier
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), [, , adresse, sortie] = process.argv, AGES = ["enfants", "adolescents", "adultes"];
(async () => {
  const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: 400, height: 400 } })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
  await p.goto(adresse); await p.waitForFunction(() => window.__classe); await p.addScriptTag({ path: path.join(__dirname, "decrire.js") });
  const D = await p.evaluate((AGES) => {
    const L = window.__classe, X = window.__decrire, z = document.createElement("div"), versions = {}; z.style.cssText = "position:fixed;left:0;top:0"; document.body.append(z); X.vide({});
    for (const q of ["h", "f"]) for (const a of AGES) { const f = L.signe(a, q === "f"); z.textContent = ""; z.append(f); versions[`${a}-${q}`] = { pages: [{ l: [1], o: X.page(f) }], chapitres: [] }; }
    return { format: 1, livre: "signes", l: 370, h: 370, ...X.resultat(), versions };
  }, AGES);
  const texte = JSON.stringify(D); if (/['$\\]/.test(texte)) throw new Error("un signe à échapper"); const M = texte.match(/.{1,74}/gs);
  fs.writeFileSync(sortie, `// GENERE par outils/supports-classe/figures-application.js : ne pas modifier a la main.

/// Le petit signe de chaque age, en haut d'un livre : la personne des pages, vue
/// dans un cadre qui ne bouge pas. Au format des livres de classe, une version
/// par age et par personne (« enfants-h », « adultes-f »).
const String signesDeLAge =
${M.map((l) => `    '${l}'`).join("\n")};
`);
  console.log(`${Object.keys(D.versions).length} signes, ${Math.round(texte.length / 102.4) / 10} Ko, ${D.couleurs.length} couleurs`); await b.close();
})().catch((e) => { console.log("ECHEC", e.stack.slice(0, 900)); process.exit(1); });
