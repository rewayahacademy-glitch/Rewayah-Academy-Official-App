/**
 * Écrit dans l'application les pages vivantes qu'elle sert elle-même : un seul fichier par page, sans aucune voix dedans.
 * Usage : node application/construire.mjs <copie de l'application> [coran] [ablutions] [priere] [lettres]      (npm ci d'abord ; sans nom : toutes)
 * Écrit : <application>/web/supports/<page>.html
 */
import { build, transform } from "esbuild";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { gzipSync } from "node:zlib";
import { LECONS as DOSSIERS, donnees, lignes, repliques } from "../page/donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), [application, ...voulues] = process.argv.slice(2), lis = (f) => readFileSync(join(racine, f), "utf8");
if (!application) { console.error("usage : node application/construire.mjs <copie de l'application> [pages]"); process.exit(2); }
const veut = (n) => !voulues.length || voulues.includes(n);

const { coran, fatiha, mot, verset } = donnees({ pages: false }), voix = JSON.parse(lis("lecons/coran-entier.json"));
/** Les styles de la page gardée par le directeur, pris tels quels : de ce titre jusqu'à cet autre. */
const modele = lis("page/modele.html"), styles = (de, a) => { const i = modele.indexOf(de), j = modele.indexOf(a, i + 1); if (i < 0 || j < 0) throw new Error("style introuvable : " + de); return modele.slice(i, j).trimEnd(); };
const compiler = async (entree, define, alias = {}) => (await build({ entryPoints: [join(ici, entree)], bundle: true, write: false, minify: !process.env.LISIBLE, target: ["es2019", "safari14"], format: "iife", jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime", ...alias }, define, legalComments: "none", nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
/**
 * Les phrases des autres langues (langues/<langue>.json) : `dites`, ce que disent Bilal et Khadija ; `ecran`, tout ce qui s'écrit ailleurs. Une page et une langue : un fichier, que seule la personne
 * qui lit cette langue demande. Une phrase dite qui n'a pas la sienne arrête tout ; une phrase de l'écran, les robots la refusent (moteur/mots.ts, `manquants`).
 */
const LANGUES = ["en", "es", "pt", "ar"], PHRASES = Object.fromEntries(LANGUES.map((l) => [l, JSON.parse(lis(`langues/${l}.json`))])), ATTENTE = Object.fromEntries(LANGUES.map((l) => [l, Object.fromEntries(["La leçon arrive…", "Un instant…"].map((k) => [k, PHRASES[l].ecran[k]]))]));
const langues = (page, dites = [], voix = {}) => { mkdirSync(join(application, "web/supports/langues"), { recursive: true }); for (const l of LANGUES) { const P = PHRASES[l], D = {}; for (const t of dites) { const x = Array.isArray(t) && !P.dites[t.join(" ")] ? t.map((y) => P.dites[y]) : [P.dites[[t].flat().join(" ")]]; if (x.some((y) => !y)) throw new Error(`${page}, ${l} : pas de phrase pour « ${[t].flat().join(" ")} »`); if ([t].flat().join(" ").split("|").length !== x.join(" ").split("|").length) throw new Error(`${page}, ${l} : « ${t} » ne se coupe pas au même endroit`); D[[t].flat().join(" ")] = x.join(" "); }
  const s = JSON.stringify({ dites: D, ecran: P.ecran, ...(voix[l] ? { voix: voix[l] } : {}) }); writeFileSync(join(application, `web/supports/langues/${page}-${l}.json`), s); console.log(`  ${l} :`, Object.keys(D).length, "phrases,", Math.round(gzipSync(s).length / 1024), "Ko sur le réseau"); } };
const ecrire = async (page, gabarit, nom, valeur, js, style, plus = {}) => {
  const code = `window.${nom}=${JSON.stringify(valeur).replace(/</g, "\\u003c")};\n${js.replace(/<\/script/g, "<\\/script")}`; let html = lis(`application/${gabarit}`);
  for (const [a, b] of [["/*STYLE*/", `\n${style}\n`], ["/*ENTREE*/", (await transform(lis("application/entree.js").replace("window.__ATTENTE", JSON.stringify(ATTENTE)), { minify: true, target: "es2019" })).code.trim()], ["/*CODE*/", code], ...Object.entries(plus)]) { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); }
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
  await ecrire("coran", "coran.html", "__CORAN", sourates(), await compiler("coran.ts", { CORAN: "window.__CORAN" }), [lis("application/coran.css"), styles(...PAGE_CORAN), lis("application/attente.css"), lis("application/langues.css")].join("\n"));
  langues("coran");
}

/**
 * Les leçons jouées. `paroles` : celles que la leçon apprend ; chacune a sa voix, mot par mot ; `aLire` : celles qui attendent encore la leur, la carte le dit.
 * `avant` : ce qui vient avant, la phrase du livre, mot pour mot ; `portee` : ce que la leçon ne fait pas, quand le livre en dit plus.
 * `moments` : chaque chapitre du livre, tel qu'il l'écrit, et l'étape de la leçon où « Jouer » l'ouvre (un essai de l'application relit les livres). L'annonce d'une partie et sa révision
 * l'ouvrent à son premier geste ; un chapitre que la leçon ne fait pas (le tachahhoud…) n'est pas ici, il est dans `sansJeu` de l'application (livre_classe.dart).
 * `ecrit` : ici, leurs phrases se lisent ; elles disent les gestes et le sens des paroles avec les mots du texte relu par le directeur (CONTENU-PRIERE-ET-ABLUTIONS.md).
 * `coran` : les sourates qu'on y récite. `lettres` : une leçon de lettres ; ses sons sont ceux des lettres (voix/lettres_entieres.py) et du verset où l'on retrouve son mot.
 */
/** Les paroles en arabe, du texte relu (moteur/paroles.ts) : elles s'écrivent dans la bulle, le récitateur les dit ; une voix fabriquée, jamais. */
const TEXTES = Object.fromEntries([...lis("moteur/paroles.ts").matchAll(/^ {2}(\w+): \{ ar: "([^"]+)"/gm)].map(([, n, ar]) => [n, ar]));
const LECONS = {
  ablutions: { titre: "Les ablutions", avant: "Avant, on enlève ce qui empêche l'eau de toucher la peau, comme le vernis à ongles ou la colle.", paroles: ["bismillah", "attestation", "tawwabin"],
    moments: { "Le livre": 0, "Partie 1\u00a0: Du début au visage": 0, "Au début": 0, "Les mains": 1, "La bouche et le nez": 2, "Le visage": 3, "Révision 1": 0, "Partie 2\u00a0: Des bras aux pieds": 4, "Les bras": 4, "La tête": 5, "Les oreilles": 5, "Les pieds": 6, "Révision 2": 4,
      "Partie 3\u00a0: Quand on a fini": 7, "À la fin": 7, "Révision 3": 7, "La pratique complète": 0, "Dans l'ordre": 8 },
    // Rien qui ne soit pas dans le texte relu (pilote, 26/12/2026) : ni l'eau qu'on ne gaspille pas, ni « toujours la droite en premier », ni le verset et la sunna.
    ecrit: { we08: { texte: "Ensuite, on dit cette parole. En arabe, comme le lecteur.", ar: TEXTES.bismillah }, wa05: { texte: "Et on commence par cette parole. En arabe, avec le lecteur.", ar: TEXTES.bismillah }, wd05: { texte: "Puis cette parole. En arabe, avec le lecteur.", ar: TEXTES.bismillah },
      we15: "Bilal, ferme un peu le robinet, s'il te plaît.", we16: "Oups. Voilà.", we22: "Puis le nez. On aspire l'eau avec la main droite, et on la rejette avec la main gauche.", we44: "Le bras droit est fait. Au tour du gauche !",
      wa01: "Les ablutions ? Je les fais tous les jours. Je n'oublie jamais rien.", wa10: "Les mains. C'est toi qui comptes : trois fois.", wa11: "Stop ! On a dit trois. Tu vas vider le robinet.",
      wd01: "Les ablutions, on les refait chaque jour. Autant bien les apprendre, une bonne fois.", wd02: "On garde l'ordre, et on enchaîne sans longue pause.",
      we50: "La tête, maintenant : une seule fois ! On part du front, on va jusqu'au bas des cheveux… et on revient.", we60: "Et pour finir, les pieds. Le droit, puis le gauche, chevilles comprises.", we83: "Et les pieds, chevilles comprises !", wd16: "La tête : un seul passage, du front au bas des cheveux, et retour. Puis les oreilles." } },
  priere: { titre: "La prière", avant: "On fait l'intention dans son cœur, sans la dire.", portee: "Ici, une unité (rak'a) et le salut\u00a0; le reste est dans le livre.", paroles: ["takbir", "ruku", "leve", "louange", "sujud", "pardon", "salut"], aLire: ["salut"], coran: [1],
    moments: {"Le livre": 0, "Partie 2\u00a0: Debout": 0, "Debout": 0, "Révision 2": 0, "Partie 3\u00a0: S'incliner, se prosterner": 1, "L'inclinaison": 1, "Le redressement": 2, "La prosternation": 3, "L'assise": 4, "La deuxième unité": 0, "Révision 3": 1, "S'il reste des unités": 0, "La pratique complète": 0, "Partie 5\u00a0: La fin de la prière": 5, "Le salut": 5},
    // Rien de religieux qui ne soit pas dans le texte relu, même juste (pilote, 26/12/2026) : ni le silence, ni la tranquillité, ni « au plus près d'Allah ».
    ecrit: {
      pe02: "Je suis prêt. Je te suis !", pe03: "Sans rien oublier ?", pe04: "Rien du tout ! Enfin… aide-moi quand même.",
      pe10: { texte: "On redit la même parole en levant les mains, et on s'incline. Le dos bien droit, les mains sur les genoux.", ar: TEXTES.takbir }, pe11: "Une fois incliné, on dit cette parole trois fois.", pe12: "Encore un peu. Son dos doit être bien droit.",
      pe05: { texte: "Debout, face à la qibla. On lève les mains, et on dit cette parole.", ar: TEXTES.takbir }, pa03: "Debout, face à la qibla. Les mains se lèvent, puis se posent sur la poitrine, la droite sur la gauche.", pd03: "Debout, face à la qibla. Les mains se lèvent, puis la droite se pose sur la gauche, sur la poitrine.",
      pe13: "On se relève, en levant les mains comme au début.", pe14: "Une fois debout, on dit encore une parole.", pe15: "Pas encore. Relève-le jusqu'en haut.",
      pe20: { texte: "On redit la même parole, sans lever les mains, et on se prosterne. Sept parties du corps touchent le sol. Tu les trouves ?", ar: TEXTES.takbir }, pe22: "Le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds.", pe23: "Le front au sol, on dit cette parole trois fois.",
      pe24: { texte: "On redit la même parole, et on s'assoit. Assis, on en dit une autre.", ar: TEXTES.takbir }, pe25: { texte: "On redit la même parole, et on se prosterne encore une fois, pareil.", ar: TEXTES.takbir }, pe30: "Tout à la fin de la prière, on tourne la tête à droite, puis à gauche. C'est le salut.",
      pe32: "Très bien ! Chaque geste à sa place.", pe33: "C'est grâce à mon guide !", pe39: "Et moi, je m'entraîne encore !",
      pa02: "Et moi, je te suis, geste après geste.", pa04: { texte: "On redit la même parole en levant les mains, et on s'incline : le dos droit, les mains sur les genoux.", ar: TEXTES.takbir }, pa05: "On se redresse, en levant les mains comme au début.",
      pa06: { texte: "On redit la même parole, sans lever les mains, et on se prosterne. Sept appuis. Trouve-les tous.", ar: TEXTES.takbir }, pa07: { texte: "On redit la même parole, et on s'assoit. Puis on se prosterne une seconde fois.", ar: TEXTES.takbir }, pa08: "Et tout à la fin de la prière, le salut : à droite, puis à gauche.", pa11: "Propre. Chaque geste à sa place.", pa12: "Avec un bon guide, c'est plus facile.", pa13: "Maintenant, l'ordre des gestes. De mémoire.", pa15: "Dans l'ordre. Tu peux l'apprendre à quelqu'un.",
      pd02: "Et je vous suis, geste après geste.", pd04: { texte: "On redit la même parole en levant les mains, et on s'incline : le dos droit, les mains sur les genoux.", ar: TEXTES.takbir }, pd05: "On se redresse, en levant les mains comme au début.",
      pd06: { texte: "On redit la même parole, sans lever les mains, et on se prosterne, sur sept appuis. Touchez-les.", ar: TEXTES.takbir }, pd07: { texte: "On redit la même parole, on s'assoit, on dit celle de l'assise, et l'on se prosterne une seconde fois.", ar: TEXTES.takbir }, pd08: "Et tout à la fin de la prière, le salut : à droite, puis à gauche.",
      pd11: "On apprend une parole à la fois. Les autres sont dans le livre.", pd12: "Et le livre s'ouvre quand on veut.", pd13: "C'est cela, Bilal.", pd14: "Remettez les gestes dans l'ordre.", pd16: "C'est exact. La suite est dans le livre, jusqu'à la dernière assise.",
    } },
  lettres: { titre: "Une forme, trois lettres", portee: "Ici, ces trois lettres\u00a0; les autres sont dans le livre.", paroles: [], lettres: true, moments: {},
    // Rien de religieux qui ne soit pas dans un texte relu : le sens du mot du Coran et la traduction du verset n'y sont pas, la leçon ne les dit plus. Et rien qui ne soit pas vrai ici : ni leçon d'avant, ni « la
    // prochaine fois » ; un mot qu'aucune voix ne dit se lit ; un enseignant qui n'a rien reçu ne promet rien.
    // Dans un jeu, aucune invocation ni le nom d'Allah sans les mots datés du directeur (pilote, 24/12/2026, pour « Les points ») : Bilal éternue, et la suite se dit comme dans le jeu.
    ecrit: {
      e06: null, e07: { texte: "Mais, Bilal… les points\u00a0! Ils se sont envolés\u00a0!", ar: undefined },
      e200: "Te voilà, capitaine\u00a0! Vite\u00a0: le phare est éteint.", e02: "Une de ces trois lettres fait b. Tu la retrouves\u00a0?", e18: "Dis bien ce mot\u00a0: il commence par le son de cette lettre\u00a0!",
      e84: "Toutes les trois, dans un seul mot du Coran\u00a0!", e87: "Dans ton livre, il y a une lettre… qui a avalé son point\u00a0!", e89: "Avalé\u00a0! Cherche-la, tu verras bien.",
      a58: "Les trois d'un coup\u00a0!", a59: "Dans un seul mot du Coran.", a60: "Dans ton livre, une lettre a avalé son point.",
      d01: "Bienvenue. Une question, pour commencer\u00a0: laquelle se lit b\u00a0?", d56: "Voilà\u00a0: toutes les trois, dans un seul mot.", d58: "Dans votre livre, une lettre a avalé son point.", d225: "Celle-ci, revoyez-la avec votre enseignant.", d226: "Celles-ci, revoyez-les avec votre enseignant.",
    } },
};
/** Une phrase dite autrement dans l'application : son texte seul, ou aussi ce qui l'accompagne ; `null` : elle ne s'y dit pas. */
const autrement = (x) => (typeof x === "string" ? { texte: x } : x ?? {});
const P = JSON.parse(lis("lecons/paroles-entieres.json")), textes = TEXTES, { bruits } = JSON.parse(lis("lecons/e1-l02/mesures.json")), illustres = JSON.parse(lis("../supports-classe/illustres.json"));
/** Qui dit les sons de la leçon, et la seule adresse de leurs fichiers : on la change là, dans la page. */
/** Les mots d'une phrase, comme la page les compte (moteur/base.ts). */
const jetons = (t) => t.replace(/ ([?!:;»…])/g, "\u00a0$1").replace(/« /g, "«\u00a0").split(" ");
const DITES = {
  paroles: ["les paroles en arabe sont dites par un vrai lecteur", `<!-- Les paroles en arabe, dites par Hamad ad-Durayhim (Hisn al-Muslim, archive.org/details/mp3-smart-muzakir, domaine public) : la seule adresse. Pour les
     deplacer, changer cette ligne : les memes fichiers, au meme poids, servis avec Access-Control-Allow-Origin. -->`],
  lettres: ["les lettres et le verset sont dits par de vraies voix", `<!-- Les lettres, dites par Rima Bitar, professeure d'arabe (The Arabic Alphabet, archive.org/details/TheArabicAlphabet2, CC0) : la seule adresse. Pour les
     deplacer, changer cette ligne : le meme fichier, au meme poids, servi avec Access-Control-Allow-Origin et les demandes partielles (206). -->`],
}, recitation = lis("application/coran.html").match(/<!-- La recitation[^]*?<meta name="recitation"[^>]*>/)[0], unVerset = (ou) => `<!-- Le verset, recite par le cheikh al-Minshawi (mp3quran.net) : la seule adresse. Pour la deplacer, changer cette ligne : le meme fichier (014.mp3), au
     meme poids, servi comme celui des lettres. -->\n<meta name="recitation" content="${ou}">`;
for (const [id, L] of Object.entries(LECONS)) if (veut(id)) {
  const paroles = {}; for (const n of L.paroles) { const x = P.paroles[`p-${n}`]; if (!x && L.aLire?.includes(n)) continue; if (!x || x.mots.length !== textes[n]?.split(" ").length) throw new Error(`${id} : la parole « ${n} » n'a pas sa voix, mot par mot`); paroles[`p-${n}`] = x; }
  // Les phrases de Bilal et de Khadija, sans ce qui ne sert qu'à fabriquer une voix.
  const dites = Object.fromEntries(Object.keys(repliques(DOSSIERS[id]).tons).map((ton) => [ton, Object.fromEntries(lignes(id, ton).filter((l) => L.ecrit?.[l.id] !== null).map(({ de, scene, dit, son, ...l }) => [l.id, { ...l, ...autrement(L.ecrit?.[l.id]) }]))])), sources = { [P.source]: JSON.parse(lis("lecons/lecteur.json")).sources[P.source] };
  // Les consignes (« À toi ») : Khadija les dit à celui qui ne lit pas encore. Le robot (essais/robot.js) nomme celle qui manquerait à cette liste.
  const C0 = JSON.parse(lis("lecons/consignes.json"))[id]; for (const ton of Object.keys(dites)) (ton === "adulte" ? C0.vous : C0.tu).forEach((texte, i) => { const n = `${id[0]}c${ton === "adulte" ? "v" : "t"}${i}`; dites[ton][n] = { id: n, qui: "k", texte }; });
  for (const [n, y] of Object.entries(L.ecrit ?? {})) { const x = Object.values(dites).map((d) => d[n]).find(Boolean); if (y === null ? x : !x || x.texte !== autrement(y).texte) throw new Error(`${id} : la phrase « ${n} » n'existe pas`); }
  if (L.avant && !illustres.livres[id].pages.some((p) => p.note === L.avant || p.geste.includes(L.avant))) throw new Error(`${id} : « ${L.avant} » n'est plus la phrase du livre`);
  const petits = { ...bruits, fichier: `data:audio/mp4;base64,${readFileSync(join(ici, "bruits.m4a")).toString("base64")}`, poids: 0 }, V = L.lettres && JSON.parse(lis("lecons/lettres-entieres.json"));
  // Les voix de Bilal et de Khadija (voix/dites.py) : un fichier par âge, servi à côté de la page ; chaque phrase dite doit être, mot pour mot, celle qui s'écrit.
  const VOIX = process.env.SANS_VOIX ? {} : JSON.parse(lis("application/voix.json"))[id] ?? {}; for (const [ton, { piste }] of Object.entries(VOIX)) for (const [n, m] of Object.entries(piste.repliques)) { const x = dites[ton]?.[n]; if (!x || (/^[^|]*$/.test(x.texte) && jetons(x.texte).length !== m.m.length)) throw new Error(`${id}, ${ton} : la voix de « ${n} » ne dit plus ce qui s'écrit (relancer voix/dites.py)`); }
  const C = L.coran && sourates(L.coran), donnees = { fatiha: L.lettres ? fatiha : C?.sourates[0].v ?? [], mot: L.lettres ? mot : "", verset: { fr: "", ref: L.lettres ? verset.ref : "" }, mots: {}, coran: C?.sourates ?? [] }, sons = V ? V.lettres : { source: P.source, paroles };
  const voisins = V ? Object.fromEntries([V.lettres, V.verset].map(({ source }) => [source, JSON.parse(lis("lecons/lecteur.json")).sources[source]])) : sources, [phrase, note] = DITES[V ? "lettres" : "paroles"], adresse = V ? V.lettres.ou : P.ou;
  await ecrire(id, "lecon.html", "__LECON", { id, titre: L.titre, avant: [L.avant, L.portee].filter(Boolean).join(" "), moments: L.moments, textes: Object.fromEntries(L.paroles.map((n) => [n, textes[n]])), repliques: dites, ...(Object.keys(VOIX).length ? { voix: VOIX } : {}), paroles: { source: sons.source, paroles: sons.paroles }, sources: voisins, bruits: petits, donnees, ...(C ? { recitation: C.voix } : {}), ...(V ? { verset: { source: V.verset.source, paroles: V.verset.paroles } } : {}) }, await compiler("lecon.ts", { LECON_DONNEES: "window.__LECON" }, { lecon: join(ici, `lecons/${id}.ts`) }), lis("application/lecon.css") + [styles("/* La leçon ouverte */", "/* Le Coran aux grands mots */"), styles("/* Dans la scène */", "/* Les pages pour la classe */"), ...(C ? [styles(...PAGE_CORAN)] : []), lis("application/lecon-ecrans.css"), ...(L.lettres ? [lis("application/lettres.css")] : []), lis("application/attente.css"), lis("application/langues.css")].join("\n"), { "/*DITES*/": phrase, "<!--PAROLES-->": `${note}\n<meta name="paroles" content="${adresse}">`, "<!--RECITATION-->": V ? unVerset(V.verset.ou) : C ? recitation : "" });
  langues(id, [L.titre, [L.avant, L.portee].filter(Boolean), ...new Set(Object.values(dites).flatMap((d) => Object.values(d).map((x) => x.texte)))], Object.fromEntries(LANGUES.filter((l) => !process.env.SANS_VOIX && existsSync(join(racine, `application/voix-${l}.json`))).map((l) => {
    // Leurs voix dans cette langue (voix/langues.py) : chaque phrase dite est, mot pour mot, celle qui s'écrit.
    const X = JSON.parse(lis(`application/voix-${l}.json`))[id]; for (const [ton, { piste }] of Object.entries(X)) for (const [n, m] of Object.entries(piste.repliques)) { const t = PHRASES[l].dites[dites[ton]?.[n]?.texte]; if (!t || jetons(t).length !== m.m.length) throw new Error(`${id}, ${ton}, ${l} : la voix de « ${n} » ne dit plus ce qui s'écrit (relancer voix/langues.py)`); } return [l, X];
  })));
}
