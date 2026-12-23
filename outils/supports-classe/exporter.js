#!/usr/bin/env node
/**
 * Un livre de classe en images, une par page, toutes aux mêmes dimensions : ce que la salle de l'application sait déjà partager (`SupportDeSalle.images`).
 * Tous les livres sauf le Coran, qui reste du texte dans le lecteur de l'application.
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node exporter.js <adresse de la page> <dossier> <lettres|voyelles|lecture|ablutions|priere|invocations> <enfants|adolescents|adultes> [--femme] [--lecture] [--anglais] [--pages 5,6,7]
 *
 * Écrit `000.png` (la page de garde, sans numéro : elle dit ce qui attend la relecture d'un enseignant), `001.png`, `002.png`… et `livre.json` : identifiant, titre, nombre de pages, largeur, hauteur, ce que porte chaque page (« Leçon 3 · lignes 4 à 7 », « L'inclinaison »), et les versets qu'on y lit (« Ash-Shams 2 à 4 »),
 * et la langue des phrases (`--anglais` : seulement les livres illustrés), pour que l'application dise l'endroit à une personne, et le retrouve quand on change de taille. Les images ne vont pas dans le dépôt : on les refait.
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path");
const [, , adresse, dossier, livre, age, ...reste] = process.argv, femme = reste.includes("--femme"), lecture = reste.includes("--lecture"), langue = reste.includes("--anglais") ? "en" : "fr", choix = reste.includes("--pages") ? reste[reste.indexOf("--pages") + 1].split(",").map(Number) : null;
const LARGE = 1000, HAUT = 1700, FIN = 1.2; // 1200 sur 2040 : net sur un téléphone, et en grand sur un ordinateur
(async () => {
  const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: LARGE, height: HAUT }, deviceScaleFactor: FIN })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
  await p.goto(adresse); await p.waitForFunction(() => window.__classe);
  // Les images attendent les polices : jamais une page dans une autre écriture.
  await p.evaluate(async () => { const F = [["40px UthmanicHafs", "ب"], ["40px Taha", "\uFDFA"], ["700 40px 'DM Sans'", "a"], ...[500, 600, 700].map((g) => [`${g} 40px 'Plus Jakarta Sans'`, "a"])]; for (const [f, x] of F) { await document.fonts.load(f, x); if (!document.fonts.check(f, x)) throw new Error("police absente : " + f); } });
  const [total, reperes, versets, enAnglais] = await p.evaluate(([livre, age, femme, lecture, langue]) => {
    const L = window.__classe; L.genre = livre; L.age = age; L.femme = femme; if (langue === "en" && !L.illustre) throw new Error("pas de phrases en anglais dans ce livre"); L.langue = langue; if (lecture) L.lecture[age] = true; const s = document.createElement("style"); s.textContent = "#sortie{position:fixed;inset:0;z-index:99999;background:#fff}#sortie>*{border-radius:0!important;box-shadow:none!important;margin:0!important}"; const z = document.createElement("div"); z.id = "sortie"; document.body.append(s, z);
    const reperes = [], versets = []; for (L.i = 0; L.i < L.total; L.i++) { reperes.push(L.illustre ? L.PI[L.i].moment : L.feuille().reperes[0]); versets.push(L.versets()); } return [L.total, reperes, versets, langue === "en" ? L.C.illustres.en.livres[livre].titre : ""];
  }, [livre, age, femme, lecture, langue]);
  fs.mkdirSync(dossier, { recursive: true }); const pages = choix ?? Array.from({ length: total + 1 }, (_, i) => i); // 0 : la page de garde
  for (const n of pages) { await p.evaluate(([n, l, h]) => { const L = window.__classe, z = document.querySelector("#sortie"); L.i = n - 1; z.textContent = ""; z.append(L.dessiner(l, h)); }, [n, LARGE, HAUT]); await p.screenshot({ path: path.join(dossier, `${String(n).padStart(3, "0")}.png`) }); }
  const titre = enAnglais || { lettres: "Les lettres", voyelles: "Les voyelles", lecture: "Lire dans le Coran", ablutions: "Les ablutions", priere: "La prière", invocations: "Les invocations" }[livre];
  fs.writeFileSync(path.join(dossier, "livre.json"), JSON.stringify({ garde: "000.png", id: `${livre}-${age}${femme ? "-femme" : ""}${lecture ? "-lecture" : ""}${langue === "en" ? "-en" : ""}`, langue, titre, pages: total, largeur: LARGE * FIN, hauteur: HAUT * FIN, reperes, ...(versets.some(Boolean) ? { versets } : {}) }));
  console.log(`${titre}, ${age} : ${pages.filter(Boolean).length} pages sur ${total}${pages.includes(0) ? ", et la page de garde" : ""}`); await b.close();
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
