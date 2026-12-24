#!/usr/bin/env node
/**
 * Des pages des livres en images, 1200 sur 2040, telles que l'application les montre : pour une vidéo, un document, une relecture. (L'application, elle, ne reçoit pas d'image : `livres-application.js`.)
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node exporter.js <adresse de la page> <dossier> <page> <page>…
 *
 * Une page s'écrit `livre:âge:numéro`, le numéro écrit en bas de la page : `coran:enfants:5`, `lettres:adultes:1`. On peut ajouter `:f` (les dessins d'une fille ou d'une femme), `:lire` (la lecture en lettres latines et le sens), `:sombre`.
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path");
const [, , adresse, dossier, ...pages] = process.argv, LARGE = 1000, HAUT = 1700, FIN = 1.2;
(async () => {
  const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: LARGE, height: HAUT }, deviceScaleFactor: FIN })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
  await p.goto(adresse); await p.waitForFunction(() => window.__classe);
  // Les images attendent les polices : jamais une page dans une autre écriture.
  await p.evaluate(async () => { const F = [["40px UthmanicHafs", "ب"], ["40px Taha", "\uFDFA"], ["700 40px 'DM Sans'", "a"], ...[500, 600, 700].map((g) => [`${g} 40px 'Plus Jakarta Sans'`, "a"])]; for (const [f, x] of F) { await document.fonts.load(f, x); if (!document.fonts.check(f, x)) throw new Error("police absente : " + f); }
    const z = document.createElement("div"); z.id = "sortie"; z.style.cssText = "position:fixed;inset:0;z-index:99999"; document.body.append(z); });
  fs.mkdirSync(dossier, { recursive: true });
  for (const x of pages) {
    const [livre, age, n, ...options] = x.split(":");
    await p.evaluate(([livre, age, i, options]) => { const L = window.__classe; L.genre = livre; L.age = age; L.femme = options.includes("f"); L.lecture[age] = options.includes("lire"); L.sombre = options.includes("sombre"); L.i = i; if (i < 0 || i >= L.total) throw new Error(`page ${i + 1} : ce livre en a ${L.total}`); const z = document.querySelector("#sortie"), f = L.dessiner(1000, 1e4); f.style.cssText += ";margin:0;border-radius:0;box-shadow:none"; z.replaceChildren(f); }, [livre, age, Number(n) - 1, options]);
    const png = (await p.screenshot()).toString("base64"), webp = await p.evaluate(async (s) => { const i = new Image(); i.src = "data:image/png;base64," + s; await i.decode(); const c = document.createElement("canvas"); c.width = i.width; c.height = i.height; c.getContext("2d").drawImage(i, 0, 0); return c.toDataURL("image/webp", 0.94).split(",")[1]; }, png);
    const nom = `${x.replaceAll(":", "-")}.webp`; fs.writeFileSync(path.join(dossier, nom), Buffer.from(webp, "base64")); console.log(nom);
  }
  await b.close();
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 400)); process.exit(1); });
