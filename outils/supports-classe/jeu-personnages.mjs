/**
 * Bilal et Khadija dans l'application (le jeu « Les points ») : les dessins de la maquette (`moteur/Presentateur.tsx`), pris tels quels, une pose par dessin.
 * Personne ne les redessine : ce programme demande au moteur chaque pose, la décrit en formes (`decrire.js`, comme les pages des livres), puis la redessine et la compare à l'original.
 *
 *   NODE_PATH=<construire/node_modules> node jeu-personnages.mjs <fichier .g.dart> [--planche <image>] [--verifier <dossier>]
 */
import { createRequire } from "node:module"; import { mkdirSync, readFileSync, writeFileSync } from "node:fs"; import { dirname, join } from "node:path"; import { fileURLToPath } from "node:url";
const { build } = createRequire(`${(process.env.NODE_PATH ?? "").split(":")[0]}/`)("esbuild");
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, "../supports-vivants"), { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), [, , sortie, ...reste] = process.argv, option = (o) => (reste.includes(o) ? reste[reste.indexOf(o) + 1] : null);

/** Une pose : le visage (visages.ts), où va la tête (vers le milieu de la scène), la bouche, le geste. Bilal se tient à droite et regarde à gauche ; Khadija, l'inverse. */
const POSES = {
  "b-calme": { v: "tendre" }, "b-cligne": { v: "tendre", yeux: 0 }, "b-parle": { v: "invite", ouvre: 0.42 }, "b-montre": { v: "enthousiaste", ouvre: 0.4, geste: "ouvertes" },
  "b-ah": { v: "surpris", ouvre: 0.55, haut: 0.62 }, "b-atchoum": { v: "surpris", yeux: 0, ouvre: 0.75, large: 0.62, haut: -0.95 }, "b-louange": { v: "tendre", ouvre: 0.2, geste: "coeur" }, "b-gene": { v: "gene", ouvre: 0.2, geste: "haussement" }, "b-bravo": { v: "rire", ouvre: 0.5 },
  "k-calme": { v: "tendre" }, "k-cligne": { v: "tendre", yeux: 0 }, "k-parle": { v: "invite", ouvre: 0.42 }, "k-surprise": { v: "surpris", ouvre: 0.42 }, "k-montre": { v: "invite", ouvre: 0.36, geste: "index" }, "k-bravo": { v: "rire", ouvre: 0.5 },
};
const js = (await build({ stdin: { contents: `import { h, render } from "preact"; import { Presentateur } from "./moteur/Presentateur"; import { EXPRESSIONS } from "./moteur/visages"; window.__gens = { h, render, Presentateur, EXPRESSIONS };`, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "iife", target: ["es2020"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: 600, height: 760 } })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 400)); process.exitCode = 1; });
await p.setContent('<!doctype html><meta charset=utf8><style>body{margin:0;background:#4E2983}#ou{position:relative;width:600px;height:760px;overflow:hidden}</style><div id=ou></div>'); await p.addScriptTag({ content: js }); await p.addScriptTag({ path: join(ici, "decrire.js") });
const poser = (nom) => p.evaluate(([nom, P]) => {
  const G = window.__gens, qui = nom[0], sens = qui === "k" ? 1 : -1, v = { ...G.EXPRESSIONS[P.v] }; if (P.yeux != null) v.yeux = P.yeux; const ou = document.querySelector("#ou"); G.render(null, ou);
  // `t` : le même instant pour toutes les poses, choisi loin d'un clignement ; seul le visage change d'une pose à l'autre.
  G.render(G.h(G.Presentateur, { qui, x: 300, y: 760, taille: 760, t: qui === "k" ? 41.6 : 1.9, lacet: 0.36 * sens, tangage: P.haut ?? 0.2, roulis: 0, regard: { x: 0.34 * sens, y: 0.3 }, visage: v, bouche: { ouvre: P.ouvre ?? 0, large: P.large ?? 1, ferme: 0 }, force: 0, ecoute: 0, geste: P.geste ? { nom: P.geste, k: 1 } : undefined }), ou);
}, [nom, POSES[nom]]);
await p.evaluate(() => window.__decrire.vide({})); const pages = {}, vrais = {};
// La main qui montre (`moteur/main.ts`) : le bout de son index est au point (120, 60) de son dessin.
const source = readFileSync(join(racine, "moteur/main.ts"), "utf8"), morceaux = source.match(/const MORCEAUX = `([^`]+)`/)[1], main = source.match(/const DESSIN = `([^`]+)`/)[1].replaceAll("${MORCEAUX}", morceaux);
for (const nom of Object.keys(POSES)) { await poser(nom); vrais[nom] = await p.screenshot(); pages[nom] = await p.evaluate(() => window.__decrire.page(document.querySelector("#ou"))); }
await p.evaluate((m) => { const ou = document.querySelector("#ou"); window.__gens.render(null, ou); ou.innerHTML = `<svg width="600" height="760" viewBox="0 0 600 760"><g transform="translate(120 60)">${m}</g></svg>`; }, main); vrais.main = await p.screenshot(); pages.main = await p.evaluate(() => window.__decrire.page(document.querySelector("#ou")));
const R = await p.evaluate(() => window.__decrire.resultat()), D = { format: 1, livre: "jeu", age: "enfants", l: 600, h: 760, ...R, chapitres: [], versions: { "": { pages: Object.values(pages).map((o) => ({ l: [0], o })) } } };
const texte = JSON.stringify(D); if (texte.includes("'")) throw new Error("une apostrophe dans les données"); console.log(`${Object.keys(pages).length} dessins, ${Math.round(texte.length / 1024)} Ko, ${R.traces.length} tracés, ${R.couleurs.length} couleurs`);
const planche = option("--planche"); if (planche) { mkdirSync(planche, { recursive: true }); for (const [n, s] of Object.entries(vrais)) writeFileSync(join(planche, `${n}.png`), s); }

/**
 * Les lettres du jeu, en cadratins depuis le milieu de la lettre et sa ligne : ce que `points.py` a mesuré sur l'image (la police n'est ni ouverte ni modifiée).
 * `trous` : ce qu'on ne peint pas, pour que la lettre perde les losanges de la police ; `dessus`, `dessous` : où se pose un point ; `seuil` : la hauteur qui les sépare.
 * Une lettre sans point a les places de ses sœurs (ح celles de خ et de ج) ; une place qu'aucune sœur n'a : juste au-dessus, ou juste au-dessous du corps.
 */
const P = JSON.parse(readFileSync(join(ici, "points.json"), "utf8")), FAMILLES = ["بتث", "جحخ", "دذ", "رز", "سش", "صض", "طظ", "عغ", "ف", "ق", "ن", "ي", "ا", "ء", "ك", "ل", "م", "ه", "و"], SEUILS = { بتث: 0.04, جحخ: -0.26, ن: 0.06, ي: 0.02, ف: -0.02, ق: 0.02 }, n3 = (v) => Number(v.toFixed(3));
const lettres = FAMILLES.flatMap((F) => {
  // Le corps sans ses points : ce que toutes les sœurs ont en commun ; une lettre sans sœur (ف ق ن ي) s'arrête juste sous son point, ou juste au-dessus.
  const B = [...F].map((c) => P.boites[c]), nue = [Math.max(...B.map((b) => b[0])), Math.max(...B.map((b) => b[1])), Math.min(...B.map((b) => b[2])), Math.min(...B.map((b) => b[3]))]; if (F.length === 1) for (const [, y] of P.points[F] ?? []) if (y < 0) nue[1] = Math.max(nue[1], n3(y + 0.1)); else nue[3] = Math.min(nue[3], n3(y - 0.09));
  const centre = (haut) => { for (const c of F) for (const [x, y, k] of P.points[c] ?? []) if ((haut ? y < (SEUILS[F] ?? -0.3) : y >= (SEUILS[F] ?? -0.3)) && !(P.points[c].length > 1 && k === 1)) return [x, y]; return null; };
  const milieu = (nue[0] + nue[2]) / 2, dessus = centre(true) ?? [n3(milieu), n3(nue[1] - 0.11)], dessous = centre(false) ?? [n3(milieu), n3(nue[3] + 0.13)], seuil = SEUILS[F] ?? n3((nue[1] + nue[3]) / 2);
  return [...F].map((c) => {
    const L = P.points[c] ?? [], paire = L.find((q) => q[2] === 2), trous = L.map(([a, b, k]) => { const l = k === 2 ? 0.118 : 0.066, bas = k === 1 && paire && b < paire[1] ? Math.min(b + 0.072, paire[1] - 0.072) : b + 0.072; return [a - l, b - 0.072, a + l, bas].map(n3); });
    const nombre = L.reduce((t, q) => t + q[2], 0), zone = !nombre ? "aucune" : (paire ?? L[0])[1] < seuil ? "dessus" : "dessous", corps = nue;
    return { c, nombre, zone, corps, dessus, dessous, seuil, trous };
  });
});
const q = (L) => L.map((v) => (Number.isInteger(v) ? v.toFixed(0) : String(v))).join(", ");
const dart = `// GENERE par outils/supports-classe/jeu-personnages.mjs (branche
// claude/supports-vivants) : ne pas modifier a la main.
//
// Bilal, Khadija et la main qui montre : les dessins de la maquette que le
// directeur a vue le 22/12/2026, pris tels quels. Les lettres : leurs places,
// mesurees sur l'image ; la police n'est ni ouverte ni modifiee.

import 'partie_points.dart';

/// Les dessins du jeu, dans l'ordre des pages de [dessinsDuJeu].
enum DessinJeu {
${Object.keys(pages).map((n) => `  ${nomDart(n)},`).join("\n")}
}

/// Les formes des lettres du jeu.
const Map<String, FormeLettre> formesDesLettres = <String, FormeLettre>{
${lettres.map((l) => `  '${l.c}': FormeLettre(
    nombre: ${l.nombre},
    zone: ZonePoints.${l.zone === "aucune" ? "dessus" : l.zone},
    corps: (${q(l.corps)}),
    dessus: (${q(l.dessus)}),
    dessous: (${q(l.dessous)}),
    seuil: ${l.seuil},
    trous: <(double, double, double, double)>[${l.trous.map((t) => `(${q(t)})`).join(", ")}],
  ),`).join("\n")}
};

/// Le meme format que les pages des livres de classe (\`LivreLu\`).
const String dessinsDuJeu =
    r'${texte}';
`;
function nomDart(n) { const [q, m] = n.split("-"); return m ? { b: "bilal", k: "khadija" }[q] + m[0].toUpperCase() + m.slice(1) : n; }
if (sortie && sortie !== "-") writeFileSync(sortie, dart);
await b.close();
