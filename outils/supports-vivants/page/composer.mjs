/**
 * Compose les pages des livres de classe : où finit chaque ligne, où finit chaque page. Tout se mesure dans le navigateur qui dessine les pages (moteur/composer.ts) ; ici, on lui donne les livres, et on garde sa réponse.
 * Usage : node page/composer.mjs      (npm ci d'abord ; Playwright de la machine). Avant : python3 ../supports-classe/couts.py ; après : python3 ../supports-classe/grands_mots.py, lecture.py controler et sourates.py controler.
 * Écrit : ../supports-classe/livres/grands-mots-<âge>.json, <lettres|voyelles|lecture|sourates>-<âge>.json et paroles.json. Seulement des rangs de mots et de lignes : jamais un texte du Coran recopié.
 */
import { build } from "esbuild"; import { createRequire } from "node:module"; import { readFileSync, writeFileSync } from "node:fs"; import { dirname, join } from "node:path"; import { fileURLToPath } from "node:url";
import { donnees } from "./donnees.mjs";
const { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), dc = join(racine, "../supports-classe"), lis = (f) => JSON.parse(readFileSync(join(dc, f), "utf8"));
const js = (await build({ stdin: { contents: `import * as C from "./moteur/composer"; import { polices } from "./moteur/dessin"; window.__composer = { ...C, polices };`, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "iife", target: ["es2020"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const police = (f, nom, poids) => `@font-face{font-family:${nom};src:url(data:font/ttf;base64,${readFileSync(join(depot, "assets/fonts", f)).toString("base64")});font-weight:${poids}}`;
const html = `<!doctype html><meta charset=utf8><style>${police("UthmanicHafs-v-3.0.ttf", "UthmanicHafs", 400)}${police("UthmanTahaNaskh-Regular.otf", "Taha", 400)}${police("PlusJakartaSans-Variable.ttf", "'Plus Jakarta Sans'", "200 800")}${police("DMSans-Variable.ttf", "'DM Sans'", "100 1000")}</style><body></body>`;
const b = await chromium.launch(), p = await b.newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 500)); process.exitCode = 1; }); await p.setContent(html); await p.addScriptTag({ content: js });
const D = donnees({ pages: false }), K = lis("couts.json"), paroles = lis("illustres.json").paroles;
const R = await p.evaluate(async ([D, K, P]) => {
  const C = window.__composer; await C.polices(); const out = {};
  for (const age of ["enfants", "adolescents", "adultes"]) {
    const o = (out[age] = { coran: [[0, 0, []]], debuts: {}, longues: [] }); for (const s of D.coran) { const m = C.composerCoran(s, K.coran[s.s], age); o.debuts[s.s] = o.coran.length + 1; for (const { em, L, rappel } of m.pages) o.coran.push([s.s, em, L, ...(rappel ? [rappel] : [])]); o.longues.push(...m.faibles.map((f) => ({ ...f, age }))); }
    for (const nom of Object.keys(D.classe)) { o[nom] = C.composerLu(nom, age, D.classe[nom].unites, K.phrases[nom] ?? {}, o.coran); o.longues.push(...o[nom].faibles.map((f) => ({ ...f, ou: `${nom} ${f.ou}`, age }))); }
  }
  out.paroles = Object.fromEntries(Object.entries(P).map(([n, x]) => [n, Object.fromEntries(["enfants", "adolescents", "adultes"].map((age) => { const m = C.composerParole(x.ar.replaceAll("،", "").split(/\s+/), K.paroles[n], age, x.coran ? "UthmanicHafs" : "Taha"); return [age, [m.em, m.L, m.part]]; }))])); return out;
}, [{ coran: D.coran, classe: { lettres: D.classe.lettres, voyelles: D.classe.voyelles, lecture: D.classe.lecture, sourates: D.classe.sourates } }, K, paroles]);
await b.close();
const DIT = { enfants: "6 à 13 ans", adolescents: "14 à 17 ans", adultes: "adultes" }, TITRES = { lettres: "Les lettres et les voyelles brèves", voyelles: "De l'allongement à la chadda", lecture: "Les règles de récitation et l'écriture du Mushaf", sourates: "Les sourates courtes" }, ecrire = (f, d) => writeFileSync(join(dc, "livres", f), JSON.stringify(d) + "\n"), attribution = lis("livres/grands-mots-enfants.json").attribution;
for (const [age, o] of Object.entries(R)) {
  if (age === "paroles") continue; ecrire(`grands-mots-${age}.json`, { livre: `grands-mots-${age}`, titre: `Coran aux grands mots, ${DIT[age]}`, attribution, quoi: "Une page : [sourate, taille des mots, ses lignes] ; une ligne : [verset, premier mot, dernier mot exclu], a la suite. La premiere page, sans sourate, ouvre le livre. Un quatrieme element : le verset rappele en haut de la page, en plus clair. Le texte est celui du Moushaf de l'application.", debuts: o.debuts, donnees: o.coran });
  for (const nom of Object.keys(TITRES)) { const { P, debuts, rangees, tailles, coran } = o[nom]; ecrire(`${nom}-${age}.json`, { livre: `${nom}-${age}`, titre: `${TITRES[nom]}, ${DIT[age]}`, debuts, donnees: P, ...(Object.keys(tailles).length ? { rangees, tailles } : {}), ...(coran ? { coran } : {}) }); }
  console.log(`${age} : ${o.coran.length} pages du Coran, ${Object.keys(TITRES).map((n) => `${o[n].P.length} ${n}`).join(", ")}`);
}
ecrire("paroles.json", R.paroles); const L = Object.values(R).flatMap((o) => o.longues ?? []), coran = L.filter((x) => /^\d/.test(x.ou)); ecrire("longs-traits.json", L); console.log(`${coran.length} lignes du Coran a longs traits :`); for (const x of coran) console.log("  ", x.age, x.ou, x.mots); console.log(`${L.length - coran.length} dans les livres de lecture`);
