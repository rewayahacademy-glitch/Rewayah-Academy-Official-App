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
 * `ecrit` : ici, leurs phrases se lisent ; elles disent les gestes et le sens des paroles avec les mots du texte relu par le directeur (CONTENU-PRIERE-ET-ABLUTIONS.md).
 * `coran` : les sourates qu'on y récite.
 */
const AK = "On dit «\u00a0Allâhu akbar\u00a0»";
const LECONS = {
  ablutions: { titre: "Les ablutions", avant: "Avant, on enlève ce qui empêche l'eau de toucher la peau, comme le vernis à ongles ou la colle.", paroles: ["bismillah", "attestation", "tawwabin"],
    moments: { "Au début": 0, "Les mains": 1, "La bouche et le nez": 2, "Le visage": 3, "Les bras": 4, "La tête": 5, "Les oreilles": 5, "Les pieds": 6, "À la fin": 7, "Dans l'ordre": 8 },
    // Rien qui ne soit pas dans le texte relu (pilote, 26/12/2026) : ni l'eau qu'on ne gaspille pas, ni « toujours la droite en premier », ni le verset et la sunna.
    ecrit: { we15: "Bilal, ferme un peu le robinet, s'il te plaît.", we16: "Oups. Voilà.", we22: "Puis le nez. On aspire l'eau avec la main droite, et on la rejette avec la main gauche.", we44: "Le bras droit est fait. Au tour du gauche !",
      wa01: "Les ablutions ? Je les fais tous les jours. Je n'oublie jamais rien.", wa10: "Les mains. C'est toi qui comptes : trois fois.", wa11: "Stop ! On a dit trois. Tu vas vider le robinet.",
      wd01: "Les ablutions, on les refait chaque jour. Autant bien les apprendre, une bonne fois.", wd02: "On garde l'ordre, et on enchaîne sans longue pause.",
      we50: "La tête, maintenant : une seule fois ! On part du front, on va jusqu'au bas des cheveux… et on revient.", we60: "Et pour finir, les pieds. Le droit, puis le gauche, chevilles comprises.", we83: "Et les pieds, chevilles comprises !", wd16: "La tête : un seul passage, du front au bas des cheveux, et retour. Puis les oreilles." } },
  priere: { titre: "La prière", avant: "On fait l'intention dans son cœur, sans la dire.", portee: "Ici, une unité (rak'a) et le salut\u00a0; le reste est dans le livre.", paroles: ["takbir", "ruku", "leve", "louange", "sujud", "pardon", "salut"], aLire: ["salut"], coran: [1],
    moments: { "Debout": 0, "L'inclinaison": 1, "Le redressement": 2, "La prosternation": 3, "L'assise": 4, "La deuxième unité": 0, "S'il reste des unités": 0, "Le salut": 5 },
    // Rien de religieux qui ne soit pas dans le texte relu, même juste (pilote, 26/12/2026) : ni le silence, ni la tranquillité, ni « au plus près d'Allah ».
    ecrit: {
      pe02: "Je suis prêt. Je te suis !", pe03: "Sans rien oublier ?", pe04: "Rien du tout ! Enfin… aide-moi quand même.",
      pe10: `${AK} en levant les mains, et on s'incline. Le dos bien droit, les mains sur les genoux.`, pe11: "On dit trois fois : gloire à mon Seigneur, l'Immense.", pe12: "Encore un peu. Son dos doit être bien droit.",
      pe05: "Debout, face à la qibla. On lève les mains, et on dit\u00a0: Allah est le plus grand.", pa03: "Debout, face à la qibla. Les mains se lèvent, puis se posent sur la poitrine, la droite sur la gauche.", pd03: "Debout, face à la qibla. Les mains se lèvent, puis la droite se pose sur la gauche, sur la poitrine.",
      pe13: "On se relève, en levant les mains comme au début.", pe14: "On dit : notre Seigneur, à Toi la louange.", pe15: "Pas encore. Relève-le jusqu'en haut.",
      pe20: `${AK}, sans lever les mains, et on se prosterne. Sept parties du corps touchent le sol. Tu les trouves ?`, pe22: "Le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds.", pe23: "On dit trois fois : gloire à mon Seigneur, le Très-Haut.",
      pe24: `${AK}, et on s'assoit. On dit : Seigneur, pardonne-moi.`, pe25: `${AK}, et on se prosterne encore une fois, pareil.`, pe30: "À la fin, après le tachahhoud, on tourne la tête à droite, puis à gauche. C'est le salut.",
      pe32: "Très bien ! Chaque geste à sa place.", pe33: "C'est grâce à mon guide !", pe39: "Et moi, je m'entraîne encore !",
      pa02: "Et moi, je te suis, geste après geste.", pa04: `${AK} en levant les mains, et on s'incline : le dos droit, les mains sur les genoux.`, pa05: "On se redresse, en levant les mains comme au début.",
      pa06: `${AK}, sans lever les mains, et on se prosterne. Sept appuis. Trouve-les tous.`, pa07: `${AK}, et on s'assoit. Puis on se prosterne une seconde fois.`, pa08: "Et après le tachahhoud, le salut : à droite, puis à gauche.", pa11: "Propre. Chaque geste à sa place.", pa12: "Avec un bon guide, c'est plus facile.", pa13: "Maintenant, l'ordre des gestes. De mémoire.", pa15: "Dans l'ordre. Tu peux l'apprendre à quelqu'un.",
      pd02: "Et je vous suis, geste après geste.", pd04: `${AK} en levant les mains, et on s'incline : le dos droit, les mains sur les genoux.`, pd05: "On se redresse, en levant les mains comme au début.",
      pd06: `${AK}, sans lever les mains, et on se prosterne, sur sept appuis. Touchez-les.`, pd07: `${AK}, on s'assoit, on demande pardon, et l'on se prosterne une seconde fois.`, pd08: "Et pour finir, après le tachahhoud, le salut : à droite, puis à gauche.",
      pd11: "On apprend une parole à la fois. Les autres sont dans le livre.", pd12: "Et le livre s'ouvre quand on veut.", pd13: "C'est cela, Bilal.", pd14: "Remettez les gestes dans l'ordre.", pd16: "C'est exact. La suite est dans le livre : le tachahhoud, puis la dernière assise.",
    } },
};
const P = JSON.parse(lis("lecons/paroles-entieres.json")), textes = Object.fromEntries([...lis("moteur/paroles.ts").matchAll(/^ {2}(\w+): \{ ar: "([^"]+)"/gm)].map(([, n, ar]) => [n, ar])), { bruits } = JSON.parse(lis("lecons/e1-l02/mesures.json")), illustres = JSON.parse(lis("../supports-classe/illustres.json"));
for (const [id, L] of Object.entries(LECONS)) if (veut(id)) {
  const paroles = {}; for (const n of L.paroles) { const x = P.paroles[`p-${n}`]; if (!x && L.aLire?.includes(n)) continue; if (!x || x.mots.length !== textes[n]?.split(" ").length) throw new Error(`${id} : la parole « ${n} » n'a pas sa voix, mot par mot`); paroles[`p-${n}`] = x; }
  // Les phrases de Bilal et de Khadija, sans ce qui ne sert qu'à fabriquer une voix.
  const dites = Object.fromEntries(Object.keys(repliques(id).tons).map((ton) => [ton, Object.fromEntries(lignes(id, ton).map(({ de, scene, dit, son, ...l }) => [l.id, L.ecrit?.[l.id] ? { ...l, texte: L.ecrit[l.id] } : l]))])), sources = { [P.source]: JSON.parse(lis("lecons/lecteur.json")).sources[P.source] };
  for (const n of Object.keys(L.ecrit ?? {})) { const x = Object.values(dites).map((d) => d[n]).find(Boolean); if (!x || x.texte !== L.ecrit[n]) throw new Error(`${id} : la phrase « ${n} » n'existe pas`); }
  if (L.avant && !illustres.livres[id].pages.some((p) => p.note === L.avant || p.geste.includes(L.avant))) throw new Error(`${id} : « ${L.avant} » n'est plus la phrase du livre`);
  const petits = { ...bruits, fichier: `data:audio/mp4;base64,${readFileSync(join(ici, "bruits.m4a")).toString("base64")}`, poids: 0 };
  const C = L.coran && sourates(L.coran), donnees = { fatiha: C?.sourates[0].v ?? [], mot: "", verset: { fr: "", ref: "" }, mots: {}, coran: C?.sourates ?? [] };
  await ecrire(id, "lecon.html", "__LECON", { id, titre: L.titre, avant: [L.avant, L.portee].filter(Boolean).join(" "), moments: L.moments, textes: Object.fromEntries(L.paroles.map((n) => [n, textes[n]])), repliques: dites, paroles: { source: P.source, paroles }, sources, bruits: petits, donnees, ...(C ? { recitation: C.voix } : {}) }, await compiler("lecon.ts", { LECON_DONNEES: "window.__LECON" }, { lecon: join(ici, `lecons/${id}.ts`) }), lis("application/lecon.css") + [styles("/* La leçon ouverte */", "/* Le Coran aux grands mots */"), styles("/* Dans la scène */", "/* Les pages pour la classe */"), ...(C ? [styles(...PAGE_CORAN)] : []), lis("application/lecon-ecrans.css")].join("\n"), { "/*PAROLES*/": P.ou, "<!--RECITATION-->": C ? lis("application/coran.html").match(/<!-- La recitation[^]*?<meta name="recitation"[^>]*>/)[0] : "" });
}
