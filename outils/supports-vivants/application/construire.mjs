/**
 * Écrit dans l'application les pages vivantes qu'elle sert elle-même : un seul fichier par page, sans aucune voix dedans.
 * Usage : node application/construire.mjs <copie de l'application> [coran] [ablutions] [priere]      (npm ci d'abord ; sans nom : toutes)
 * Écrit : <application>/web/supports/<page>.html
 */
import { build, transform } from "esbuild";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { gzipSync } from "node:zlib";
import { donnees, lignes, repliques } from "../page/donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), [application, ...voulues] = process.argv.slice(2), lis = (f) => readFileSync(join(racine, f), "utf8");
if (!application) { console.error("usage : node application/construire.mjs <copie de l'application> [pages]"); process.exit(2); }
const veut = (n) => !voulues.length || voulues.includes(n);

const { coran } = donnees({ pages: false }), voix = JSON.parse(lis("lecons/coran-entier.json"));
/** Les styles de la page gardée par le directeur, pris tels quels : de ce titre jusqu'à cet autre. */
const modele = lis("page/modele.html"), styles = (de, a) => { const i = modele.indexOf(de), j = modele.indexOf(a, i + 1); if (i < 0 || j < 0) throw new Error("style introuvable : " + de); return modele.slice(i, j).trimEnd(); };
const compiler = async (entree, define, alias = {}) => (await build({ entryPoints: [join(ici, entree)], bundle: true, write: false, minify: !process.env.LISIBLE, target: ["es2019", "safari14"], format: "iife", jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime", ...alias }, define, legalComments: "none", nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const ecrire = async (page, gabarit, nom, valeur, js, style, plus = {}) => {
  const code = `window.${nom}=${JSON.stringify(valeur).replace(/</g, "\\u003c")};\n${js.replace(/<\/script/g, "<\\/script")}`; let html = lis(`application/${gabarit}`);
  for (const [a, b] of [["/*STYLE*/", `\n${style}\n`], ["/*ENTREE*/", (await transform(lis("application/entree.js"), { minify: true, target: "es2019" })).code.trim()], ["/*CODE*/", code], ...Object.entries(plus)]) { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); }
  mkdirSync(join(application, "web/supports"), { recursive: true }); writeFileSync(join(application, `web/supports/${page}.html`), html); console.log(`web/supports/${page}.html :`, Math.round(Buffer.byteLength(html) / 1024), "Ko, dont", Math.round(js.length / 1024), "de code ;", Math.round(gzipSync(html).length / 1024), "Ko sur le réseau");
};

// Chaque verset a sa voix, et chaque mot du texte a son instant : ni un de plus, ni un de moins.
const sourates = (lesquelles) => {
  const L = coran.filter(({ s }) => !lesquelles || lesquelles.includes(s)); for (const { s, v, basmala } of L) for (const [k, t] of [...(basmala ? [[0, basmala]] : []), ...v.map((t, i) => [i + 1, t])]) {
    const n = t.split(" ").filter(Boolean).length, dits = new Set((voix[s]?.v[k] ?? []).flatMap((p) => p.m.map((_, j) => p.i + j))); if (dits.size !== n || Math.max(...dits) !== n - 1) throw new Error(`${s}:${k} : ${n} mots écrits, ${dits.size} dits`);
  }
  return { sourates: L.map(({ s, nom, basmala, v, pauses }) => ({ s, nom, basmala, v, ...(pauses ? { pauses } : {}) })), voix: Object.fromEntries(L.map(({ s }) => [s, voix[s]])) };
};
const PAGE_CORAN = ["/* Le Coran aux grands mots, seulement le texte", "\n\n"];
if (veut("coran")) {
  await ecrire("coran", "coran.html", "__CORAN", sourates(), await compiler("coran.ts", { CORAN: "window.__CORAN" }), lis("application/coran.css") + styles(...PAGE_CORAN));
}

/**
 * Les leçons jouées. `paroles` : celles que la leçon apprend ; chacune a sa voix, mot par mot ; `aLire` : celles qui attendent encore la leur, la carte le dit.
 * `avant` : ce qui vient avant, la phrase du livre, mot pour mot ; `portee` : ce que la leçon ne fait pas, quand le livre en dit plus.
 * `moments` : chaque chapitre du livre, tel qu'il l'écrit, et l'étape de la leçon où « Jouer » l'ouvre (un essai de l'application relit les livres).
 * `ecrit` : ici, leurs phrases se lisent ; elles disent le sens d'une parole avec les mots du livre. `coran` : les sourates qu'on y récite.
 */
const LECONS = {
  ablutions: { titre: "Les ablutions", avant: "Avant, on enlève ce qui empêche l'eau de toucher la peau, comme le vernis à ongles ou la colle.", paroles: ["bismillah", "attestation", "tawwabin"],
    moments: { "Au début": 0, "Les mains": 1, "La bouche et le nez": 2, "Le visage": 3, "Les bras": 4, "La tête": 5, "Les oreilles": 5, "Les pieds": 6, "À la fin": 7, "Dans l'ordre": 8 } },
  priere: { titre: "La prière", avant: "On fait l'intention dans son cœur, sans la dire.", portee: "Ici, une unité (rak'a) et le salut\u00a0; le reste est dans le livre.", paroles: ["takbir", "ruku", "leve", "louange", "sujud", "pardon", "salut"], aLire: ["salut"], coran: [1],
    moments: { "Debout": 0, "L'inclinaison": 1, "Le redressement": 2, "La prosternation": 3, "L'assise": 4, "La deuxième unité": 0, "S'il reste des unités": 0, "Le salut": 5 },
    ecrit: { pe11: "On dit trois fois : gloire à mon Seigneur, l'Immense.", pe14: "On dit : notre Seigneur, à Toi la louange.", pe23: "On dit trois fois : gloire à mon Seigneur, le Très-Haut." } },
};
const P = JSON.parse(lis("lecons/paroles-entieres.json")), textes = Object.fromEntries([...lis("moteur/paroles.ts").matchAll(/^ {2}(\w+): \{ ar: "([^"]+)"/gm)].map(([, n, ar]) => [n, ar])), { bruits } = JSON.parse(lis("lecons/e1-l02/mesures.json")), illustres = JSON.parse(lis("../supports-classe/illustres.json"));
for (const [id, L] of Object.entries(LECONS)) if (veut(id)) {
  const paroles = {}; for (const n of L.paroles) { const x = P.paroles[`p-${n}`]; if (!x && L.aLire?.includes(n)) continue; if (!x || x.mots.length !== textes[n]?.split(" ").length) throw new Error(`${id} : la parole « ${n} » n'a pas sa voix, mot par mot`); paroles[`p-${n}`] = x; }
  // Les phrases de Bilal et de Khadija, sans ce qui ne sert qu'à fabriquer une voix.
  const dites = Object.fromEntries(Object.keys(repliques(id).tons).map((ton) => [ton, Object.fromEntries(lignes(id, ton).map(({ de, scene, dit, son, ...l }) => [l.id, L.ecrit?.[l.id] ? { ...l, texte: L.ecrit[l.id] } : l]))])), sources = { [P.source]: JSON.parse(lis("lecons/lecteur.json")).sources[P.source] };
  if (L.avant && !illustres.livres[id].pages.some((p) => p.note === L.avant || p.geste.includes(L.avant))) throw new Error(`${id} : « ${L.avant} » n'est plus la phrase du livre`);
  const petits = { ...bruits, fichier: `data:audio/mp4;base64,${readFileSync(join(ici, "bruits.m4a")).toString("base64")}`, poids: 0 };
  const C = L.coran && sourates(L.coran), donnees = { fatiha: C?.sourates[0].v ?? [], mot: "", verset: { fr: "", ref: "" }, mots: {}, coran: C?.sourates ?? [] };
  await ecrire(id, "lecon.html", "__LECON", { id, titre: L.titre, avant: [L.avant, L.portee].filter(Boolean).join(" "), moments: L.moments, textes: Object.fromEntries(L.paroles.map((n) => [n, textes[n]])), repliques: dites, paroles: { source: P.source, paroles }, sources, bruits: petits, donnees, ...(C ? { recitation: C.voix } : {}) }, await compiler("lecon.ts", { LECON_DONNEES: "window.__LECON" }, { lecon: join(ici, `lecons/${id}.ts`) }), lis("application/lecon.css") + [styles("/* La leçon ouverte */", "/* Le Coran aux grands mots */"), styles("/* Dans la scène */", "/* Les pages pour la classe */"), ...(C ? [styles(...PAGE_CORAN)] : []), lis("application/lecon-ecrans.css")].join("\n"), { "/*PAROLES*/": P.ou, "<!--RECITATION-->": C ? lis("application/coran.html").match(/<!-- La recitation[^]*?<meta name="recitation"[^>]*>/)[0] : "" });
}
