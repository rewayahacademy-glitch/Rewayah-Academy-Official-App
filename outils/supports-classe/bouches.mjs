#!/usr/bin/env node
/**
 * D'où sort chaque lettre : la bouche en coupe de la leçon « Une forme, trois lettres » (`supports/lettres/bouche.ts`), une pose par lieu, pour le jeu « L'alphabet, lettre par lettre ».
 * Les dix-sept lieux sont ceux d'Ibn al-Jazarî (al-Muqaddima al-Jazariyya, vers 9 à 19 : https://app.turath.io, فتح رب البرية, p. 32) ; le jeu en montre seize, le nez (la ghunna) n'est pas une lettre.
 * Un rond doré montre le lieu. Le dessin, lui, n'est pas changé : seule la langue se lève, ou la mâchoire se ferme.
 *
 *   NODE_PATH=<construire/node_modules> node bouches.mjs <fichier .g.dart> [--planche <image>]
 */
import { createRequire } from "node:module"; import { writeFileSync } from "node:fs"; import { dirname, join } from "node:path"; import { fileURLToPath } from "node:url";
const { build } = createRequire(`${(process.env.NODE_PATH ?? "").split(":")[0]}/`)("esbuild");
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, "../supports-vivants"), { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), [, , sortie, ...reste] = process.argv, planche = reste.includes("--planche") ? reste[reste.indexOf("--planche") + 1] : null;

/** `d` : sans ombre dessous. `l` : la ligne centrale de la langue [x, y, demi-épaisseur], depuis sa racine ; absente : au repos. `f` : les dents se ferment (0 à 1). `b` : la lèvre du bas seule, [x, y]. `r` : les lèvres s'arrondissent. `ou` : le lieu, [x, y], un ou plusieurs. */
const R = [[430, 1080, 116], [424, 800, 114]];
const POSES = {
  repos: { ou: [] },
  // Le vide de la bouche et de la gorge.
  vide: { ou: [[292, 800], [330, 560], [520, 420], [690, 455]] },
  gorgeBas: { ou: [[290, 900]] },
  gorgeMilieu: { ou: [[288, 740]] },
  gorgeHaut: { ou: [[292, 570]] },
  langueFond: { d: 1, l: [[430, 1080, 116], [414, 760, 116], [398, 500, 124], [470, 490, 96], [560, 540, 58], [638, 560, 26]], ou: [[372, 326]] },
  langueFondAvant: { d: 1, l: [[430, 1080, 116], [424, 780, 116], [436, 560, 118], [486, 410, 104], [584, 500, 58], [652, 556, 26]], ou: [[462, 300]] },
  langueMilieu: { d: 1, l: [[...R[0]], [426, 800, 114], [444, 610, 110], [520, 440, 98], [606, 410, 62], [668, 500, 30]], ou: [[566, 296]] },
  langueBord: { l: [[...R[0]], [424, 790, 114], [440, 610, 108], [530, 440, 82], [610, 402, 50], [664, 384, 23]], ou: [[556, 352]] },
  langueGencive: { l: [[...R[0]], [424, 800, 114], [436, 632, 108], [512, 528, 80], [596, 448, 50], [662, 366, 23]], ou: [[668, 342]] },
  langueGenciveNez: { l: [[...R[0]], [424, 800, 114], [436, 632, 108], [512, 528, 80], [594, 446, 50], [658, 360, 23]], ou: [[664, 336]] },
  langueGenciveArriere: { l: [[...R[0]], [424, 800, 114], [436, 628, 108], [512, 520, 80], [592, 446, 48], [634, 352, 22]], ou: [[634, 326]] },
  langueRacine: { l: [[...R[0]], [424, 800, 114], [436, 632, 108], [516, 530, 80], [604, 452, 50], [672, 384, 23]], ou: [[686, 366]] },
  langueSifflet: { l: [[...R[0]], [424, 800, 114], [436, 632, 108], [520, 540, 82], [612, 500, 52], [682, 492, 22]], f: 0.55, ou: [[706, 474]] },
  langueBordDents: { l: [[...R[0]], [424, 800, 114], [436, 632, 108], [524, 544, 82], [650, 486, 50], [762, 468, 22]], ou: [[738, 446]] },
  levreDents: { b: [-34, -42], f: 0.3, ou: [[752, 462]] },
  levres: { f: 1, ou: [[790, 470]] },
  levresRondes: { f: 0.62, r: 1, ou: [[820, 476]] },
};
const js = (await build({ stdin: { contents: `import { Bouche, langueDe } from "./supports/lettres/bouche"; window.__b = { Bouche, langueDe };`, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "iife", target: ["es2020"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, nodePaths: (process.env.NODE_PATH ?? "").split(":"), loader: { ".woff2": "dataurl", ".ttf": "dataurl", ".json": "json", ".m4a": "dataurl" }, logLevel: "error" })).outputFiles[0].text;
const nav = await chromium.launch(), p = await (await nav.newContext({ viewport: { width: 1000, height: 1000 } })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 400)); process.exitCode = 1; });
await p.setContent('<!doctype html><meta charset=utf8><style>body{margin:0;background:#4E2983}</style><svg id=s width=1000 height=1000 viewBox="0 0 1000 1000"><defs id=d></defs><g id=c></g></svg>'); await p.addScriptTag({ content: js }); await p.addScriptTag({ path: join(ici, "decrire.js") }); await p.evaluate(() => window.__decrire.vide({}));
const pages = [], images = [];
for (const P of Object.values(POSES)) {
  pages.push(await p.evaluate(({ l, d = 0, f = 0, b = [0, 0], r = 0, ou }) => {
    const { Bouche, langueDe } = window.__b, c = document.querySelector("#c"); c.innerHTML = ""; const fin = [];
    const m = { ton: "enfant", defs: document.querySelector("#d"), corps: c, theme: { accent: "#6535E0", carte: "#fff", surCarte: "#2B1A52" }, prise: () => () => {} }, B = new Bouche(m, { apres: (g) => fin.push(g) });
    B.arret(); B.lev.x = f; B.dessine(); const g = B.g.children[0]; g.removeAttribute("clip-path"); g.querySelector("rect").remove();
    if (l) { const t = langueDe(l.map(([x, y, e]) => ({ x, y, e }))); B.langue.setAttribute("d", t.bord); B.reflet.setAttribute("d", t.reflet); if (d) { B.ombre.remove(); B.langue.setAttribute("stroke", "#DD7782"); B.langue.setAttribute("stroke-width", "26"); B.langue.setAttribute("stroke-linejoin", "round"); } else B.ombre.setAttribute("d", t.ombre); B.grains.setAttribute("d", t.grains); }
    if (b[0] || b[1]) { const L = [...B.bas.children].slice(-2), w = document.createElementNS("http://www.w3.org/2000/svg", "g"); w.setAttribute("transform", `translate(${b[0]} ${b[1]})`); L.forEach((x) => w.append(x)); g.append(w); }
    if (r) { B.haut.setAttribute("transform", "translate(20 8)"); const L = [...B.bas.children].slice(-2), w = document.createElementNS("http://www.w3.org/2000/svg", "g"); w.setAttribute("transform", "translate(22 2)"); L.forEach((x) => w.append(x)); B.bas.append(w); }
    [...B.g.children].slice(1).forEach((x) => x.remove()); g.querySelectorAll("path").forEach((x) => { if (x.hasAttribute("opacity") && x.getAttribute("fill") === "none" && !x.getAttribute("stroke")) x.remove(); });
    const S = (r, c, o) => ou.forEach(([x, y]) => { const q = document.createElementNS("http://www.w3.org/2000/svg", "circle"); q.setAttribute("cx", x); q.setAttribute("cy", y); q.setAttribute("r", r); q.setAttribute("fill", c); if (o) q.setAttribute("opacity", o); g.append(q); });
    S(54, "#FFD27A", 0.4); S(27, "#FFD27A"); return window.__decrire.page(document.body);
  }, P));
  if (planche) images.push((await p.screenshot({ type: "jpeg", quality: 60 })).toString("base64"));
}
const D = { format: 1, livre: "bouches", age: "enfants", l: 1000, h: 1000, ...(await p.evaluate(() => window.__decrire.resultat())), chapitres: [], versions: { "": { pages: pages.map((o) => ({ l: [0], o })) } } }, texte = JSON.stringify(D); if (texte.includes("'")) throw new Error("une apostrophe dans les données");
console.log(`${pages.length} bouches, ${Math.round(texte.length / 1024)} Ko`);
if (planche) { await p.setViewportSize({ width: 1500, height: 750 }); await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(6,250px);background:#4E2983;color:#fff;font:14px sans-serif">${images.map((s, i) => `<div style="position:relative"><img width=250 src="data:image/jpeg;base64,${s}"><b style="position:absolute;left:8px;top:6px">${Object.keys(POSES)[i]}</b></div>`).join("")}</body>`); await p.waitForTimeout(300); await p.screenshot({ path: planche }); }
if (sortie && sortie !== "-") writeFileSync(sortie, `// GENERE par outils/supports-classe/bouches.mjs : ne pas modifier a la main.
//
// La bouche en coupe, une pose par lieu d'ou sortent les lettres.

/// Les poses, dans l'ordre des pages de [dessinsDesBouches].
enum LieuDeLettre {
${Object.keys(POSES).map((n) => `  ${n},`).join("\n")}
}

/// Le meme format que les pages des livres de classe (\`LivreLu\`).
const String dessinsDesBouches =
    r'${texte}';
`);
await nav.close();
