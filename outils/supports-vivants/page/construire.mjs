/**
 * Assemble la page : le moteur, les quatre supports, les répliques, les mesures des voix, le Coran de l'application.
 * Usage : node page/construire.mjs <dossier de sortie>      (npm ci d'abord)
 * Lit   : lecons/<leçon>/repliques.json et mesures.json (voix/rassembler.py), web/livres (voir page/donnees.mjs)
 * Écrit : <sortie>/index.html, <sortie>/polices/. Les voix (<sortie>/voix/*.mp4) viennent de voix/rassembler.py ; jamais dans le dépôt.
 */
import { build } from "esbuild";
import { copyFileSync, mkdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { donnees as lireDonnees } from "./donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [sortie = join(racine, "sortie")] = process.argv.slice(2);
const donnees = lireDonnees();
const js = await build({ entryPoints: [join(racine, "moteur/page.ts")], bundle: true, write: false, minify: !process.env.LISIBLE, target: ["es2019", "safari14"], format: "iife", jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, define: { DONNEES: "window.__DONNEES" }, legalComments: "none", nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) });
const code = `window.__DONNEES=${JSON.stringify(donnees).replace(/</g, "\\u003c")};\n${js.outputFiles[0].text.replace(/<\/script/g, "<\\/script")}`;
const marque = readFileSync(join(depot, "assets/brand/logo/blanc/symbole-plein.svg"), "utf8").replace("<svg ", '<svg class="marque" role="img" aria-label="Rewayah Academy" ');
const version = (t, nom) => `<article class="version" data-avis="${t}"><h3>${nom}</h3><div class="deux"><button type="button" data-choix="garder" aria-pressed="false">Je garde</button><button type="button" data-choix="revoir" aria-pressed="false">À revoir</button></div><label for="note-${t}">Ce qui doit changer (facultatif)</label><textarea id="note-${t}" maxlength="1500"></textarea><p class="dit" data-dit="${t}" aria-live="polite"></p></article>`;
let html = readFileSync(join(ici, "modele.html"), "utf8"); const met = (a, b) => { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); };
met("<!--MARQUE-->", marque); met("<!--VERSIONS-->", [["v5-tailles", "Les trois tailles de caractères"], ["v9-sourates", "Le livre « Les sourates courtes »"], ["v8-lecture", "Le livre « Lire dans le Coran »"], ["v7-voyelles", "Le livre des voyelles"], ["v6-lettres", "Le livre des lettres"], ["v6-ablutions", "Les pages des ablutions"], ["v6-priere", "Les pages de la prière"], ["v6-invocations", "Les pages des invocations"], ["v4-paroles", "Les paroles à répéter, à dire par cœur"], ["v4-texte", "Le Coran, seulement le texte"], ["v4-coran", "Le Coran, avec Bilal et Khadija"], ["v4-ablutions", "Les gestes et les dialogues des ablutions"], ["v4-voix", "Les voix des paroles"], ["v3-lettres", "Les lettres, avec le nouveau scénario"], ["v3-lettre-voix", "La nouvelle voix des lettres"], ["v2-priere", "La prière"], ["v2-lien", "L'enseignant et l'élève"]].map(([t, n]) => version(t, n)).join(""));
// Les images des quatre portes viennent des dessins eux-mêmes.
const images = await build({ stdin: { contents: `import { IMAGES } from "./supports/lettres/images"; import * as D from "./supports/ablutions/dessins"; import { dessinCorps, POSITIONS } from "./supports/priere/corps"; import { paysage } from "./supports/coran/pages";
export const P = {
  lettres: '<rect width="200" height="250" fill="#9A6CF0"/><path d="M0 150 q25 -12 50 0 t50 0 t50 0 t50 0 V250 H0Z" fill="#6636C6"/><g transform="translate(100 76) scale(.5)">' + IMAGES[2].svg + '</g><text x="98" y="182" font-size="150" text-anchor="middle" font-family="UthmanicHafs" fill="#fff">ٮ</text><circle cx="84.5" cy="125.6" r="7.4" fill="#fff"/><circle cx="104.9" cy="124.4" r="7.4" fill="#fff"/><path d="M0 214 q25 -13 50 0 t50 0 t50 0 t50 0 V250 H0Z" fill="#4E2983"/>',
  ablutions: '<rect width="200" height="250" fill="#7A48DA"/><g transform="translate(0 30) scale(.2)">' + D.robinet({ metal: "#DCCAFD", ombre: "#A989E6", clair: "#F3ECFF" }) + '<path d="M478 116 H 522 V 1100 H 478 Z" fill="#8FD3FF"/>' + D.mains("#EEEAF4", "#C9C0D8").svg + '</g>',
  priere: '<rect width="200" height="250" fill="#7A48DA"/><path d="M58 208 V 98 A 42 42 0 0 1 142 98 V 208 Z" fill="#6C3DCB"/><rect y="207" width="200" height="50" fill="#4E2983"/><rect x="26" y="205" width="150" height="5" rx="2.5" fill="#C9AEFF"/><g transform="translate(-46 5) scale(.235)">' + dessinCorps(POSITIONS.incline) + '</g>',
  coran: '<rect width="200" height="250" fill="#F6EEDF"/><svg x="0" y="196" width="200" height="54" viewBox="0 0 1000 210" preserveAspectRatio="xMidYMax slice">' + paysage("aube", 0.8) + '</svg>',
};`, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "esm", platform: "neutral", mainFields: ["module", "main"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) });
const { P } = await import("data:text/javascript;base64," + Buffer.from(images.outputFiles[0].text).toString("base64"));
P.coran += `<text x="100" y="86" font-size="46" text-anchor="middle" direction="rtl" font-family="UthmanicHafs" fill="#1C1D21">${donnees.fatiha[1].split(" ").slice(0, 2).join(" ")}</text><text x="100" y="158" font-size="46" text-anchor="middle" direction="rtl" font-family="UthmanicHafs" fill="#1C1D21">${donnees.fatiha[1].split(" ").slice(2).join(" ")}</text>`;
for (const k of Object.keys(P)) met(`<!--PORTE-${k}-->`, P[k]);
met("/*CODE*/", code);
// Les espaces insécables du français, dans le texte seulement (jamais dans les styles ni dans le code).
{ const i = html.indexOf("<main"), j = html.indexOf("</main>"); html = html.slice(0, i) + html.slice(i, j).replace(/>[^<]+</g, (t) => t.replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0")) + html.slice(j); }
mkdirSync(join(sortie, "polices"), { recursive: true }); for (const f of ["UthmanicHafs-v-3.0.ttf", "UthmanTahaNaskh-Regular.otf", "NotoSansArabic-Variable.ttf"]) copyFileSync(join(depot, "assets/fonts", f), join(sortie, "polices", f)); writeFileSync(join(sortie, "index.html"), html);
console.log("PAGE", Math.round(statSync(join(sortie, "index.html")).size / 1024), "Ko ; moteur", Math.round(js.outputFiles[0].text.length / 1024), "Ko ;", donnees.coran.length, "sourates");
