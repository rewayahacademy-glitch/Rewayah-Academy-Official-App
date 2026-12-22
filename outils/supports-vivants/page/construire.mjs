/**
 * Assemble la page d'une leçon : le moteur, les répliques, les mesures des voix, le verset lu dans le Coran de l'application.
 * Usage : node page/construire.mjs <leçon> <dossier de sortie>      (npm ci d'abord)
 * Lit   : lecons/<leçon>/repliques.json, lecons/<leçon>/mesures.json (voix/rassembler.py), web/livres/tanzil-*.json
 * Écrit : <sortie>/index.html, <sortie>/polices/. Les voix (<sortie>/voix/*.m4a) viennent de voix/rassembler.py ; jamais dans le dépôt.
 */
import { build } from "esbuild";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [lecon = "e1-l02", sortie = join(racine, "sortie")] = process.argv.slice(2);
const lis = (f) => JSON.parse(readFileSync(f, "utf8")), L = join(racine, "lecons", lecon), R = lis(join(L, "repliques.json")), M = existsSync(join(L, "mesures.json")) ? lis(join(L, "mesures.json")) : { tons: {}, bruits: null };
// Le Coran ne se retape jamais : il se lit dans les livres de l'application.
const verset = (s, v) => { for (const f of readdirSync(join(depot, "web/livres")).filter((x) => x.startsWith("tanzil-p"))) { let t = null; const va = (o) => { if (Array.isArray(o)) { if (o.length === 4 && o[0] === s && o[1] === v && typeof o[3] === "string") t = o[3]; else o.forEach(va); } else if (o && typeof o === "object") Object.values(o).forEach(va); }; va(lis(join(depot, "web/livres", f))); if (t) return t; } throw new Error(`verset ${s}:${v} introuvable`); };
const fatiha = [1, 2, 3, 4, 5, 6, 7].map((v) => verset(1, v)), mot = verset(14, 27).split(" ")[0];
if ([...fatiha.join("")].filter((c) => c === "ث").length) throw new Error("la Fatiha contient ث ?");
const tons = {}; for (const [t, S] of Object.entries(R.tons)) { const rep = {}; for (const s of S) for (const l of R.scenes[s]) rep[l.id] = l; tons[t] = { repliques: { ...rep, ...(t === "enfant" ? {} : { e72: Object.values(R.scenes).flat().find((l) => l.id === "e72") }) }, piste: M.tons[t]?.piste ?? { fichier: "", repliques: {} }, poids: M.tons[t]?.poids ?? 0 }; }
// Traduction publiée (King Fahd / Montada, quranenc.com, lue le 22/12/2026) : seulement le début du verset.
const donnees = { tons, bruits: M.bruits, fatiha, mot, verset: { fr: "Allah affermit les croyants par la parole ferme…", ref: "Coran, sourate Ibrâhîm (14), verset 27" } };
const js = await build({ entryPoints: [join(racine, "moteur/page.ts")], bundle: true, write: false, minify: !process.env.LISIBLE, target: ["es2019", "safari14"], format: "iife", jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, define: { DONNEES: "window.__DONNEES" }, legalComments: "none", nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) });
const code = `window.__DONNEES=${JSON.stringify(donnees).replace(/</g, "\\u003c")};\n${js.outputFiles[0].text.replace(/<\/script/g, "<\\/script")}`;
const marque = readFileSync(join(depot, "assets/brand/logo/blanc/symbole-plein.svg"), "utf8").replace("<svg ", '<svg class="marque" role="img" aria-label="Rewayah Academy" ');
const version = (t, nom) => `<article class="version" data-avis="${t}"><h3>${nom}</h3><div class="deux"><button type="button" data-choix="garder" aria-pressed="false">Je garde</button><button type="button" data-choix="revoir" aria-pressed="false">À revoir</button></div><label for="note-${t}">Ce qui doit changer (facultatif)</label><textarea id="note-${t}" maxlength="1500"></textarea><p class="dit" data-dit="${t}" aria-live="polite"></p></article>`;
let html = readFileSync(join(ici, "modele.html"), "utf8"); const met = (a, b) => { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); };
met("<!--MARQUE-->", marque); met("<!--VERSIONS-->", version("strategie", "La stratégie : du cours à la maison").replace('class="version"', 'class="version large-v"') + version("enfant", "Le ton enfant") + version("adolescent", "Le ton adolescent") + version("adulte", "Le ton adulte"));
// Les 28 lettres et la leçon qui les enseigne (PROGRAMME-SEANCE-PAR-SEANCE.md, étape 1, 6 à 9 ans).
const LECONS = [["ا", "ب"], ["ت", "ث"], ["ج", "ح"], ["خ"], ["د", "ذ"], ["ر", "ز"], ["س", "ش"], ["ص", "ض"], ["ط", "ظ"], ["ع", "غ"], ["ف", "ق"], ["ك", "ل"], ["م", "ن"], ["ه", "و", "ي"]];
met("<!--BANQUE-->", LECONS.flatMap((L, i) => L.map((c) => `<button type="button" lang="ar" data-dit="Vide : ce son attend un lecteur. Il servira d'abord dans la leçon ${i + 1}, puis dans toutes les révisions et tous les mots où cette lettre apparaît.">${c}</button>`)).join("")); met("/*CODE*/", code);
// Les espaces insécables du français, dans le texte seulement (jamais dans les styles ni dans le code).
{ const i = html.indexOf("<main"), j = html.indexOf("</main>"); html = html.slice(0, i) + html.slice(i, j).replace(/>[^<]+</g, (t) => t.replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0")) + html.slice(j); }
mkdirSync(join(sortie, "polices"), { recursive: true }); copyFileSync(join(depot, "assets/fonts/UthmanicHafs-v-3.0.ttf"), join(sortie, "polices/UthmanicHafs-v-3.0.ttf")); writeFileSync(join(sortie, "index.html"), html);
console.log("PAGE", Math.round(statSync(join(sortie, "index.html")).size / 1024), "Ko ; moteur", Math.round(js.outputFiles[0].text.length / 1024), "Ko ; mot", mot);
