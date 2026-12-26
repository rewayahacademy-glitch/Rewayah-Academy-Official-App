#!/usr/bin/env node
/**
 * Les repères de nos livres : où commence et où finit un passage donné à un élève (le cahier par élève, validé par le directeur le 25/12/2026).
 * Un repère est un `ou` (le code de la leçon, du geste ou de la parole) et un `rang` (la ligne ; 1 quand le tout se prend entier). Jamais une page : elle change avec la taille des lettres.
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node reperes.js <adresse de la page> <racine de l'application> [--nouvelle-edition "ce qui a changé"]
 *
 * Écrit `lib/core/passage/reperes_livres.g.dart` (puis `dart format`) et `tool/reperes_des_livres.csv`, que la base recopie dans une migration.
 * `reperes.json` garde chaque édition : un cahier d'il y a un an reste lisible. Une leçon ou une ligne qui bouge sans nouvelle édition : ce programme s'arrête et le dit.
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path");
const [, , adresse, racine, ...reste] = process.argv, neuve = reste.includes("--nouvelle-edition") ? reste[reste.indexOf("--nouvelle-edition") + 1] : null, GARDE = path.join(__dirname, "reperes.json");
/** La famille de repères de chaque livre, telle que la base la nomme (accord avec la session de l'application, 25/12/2026). « Juz 'Amma en grands mots » est de la famille du Coran : la base en a déjà les versets. */
const FAMILLES = { apprendre: "lire", ablutions: "ablutions", priere: "priere", invocations: "invocations" }, PARTIES = ["lettres", "voyelles", "lecture", "sourates"], AGES = ["enfants", "adolescents", "adultes"];
/** Un livre dessiné : un geste, une page, un code. La parole du geste le nomme, sinon son dessin ; ici, ceux que ni l'un ni l'autre ne suffit à reconnaître. Les pages sans geste (l'ouverture, l'annonce d'une partie, une révision, la pratique) ne se
 * donnent pas : elles ne sont pas des repères, mais elles comptent parmi les pages. En ajouter ou en ôter une ne demande donc pas de nouvelle édition. */
const NOMMEES = { priere: { "Debout|poitrine|amin": "fatiha", "Debout|poitrine|": "sourate", "La prosternation|prosterne|sujud": "sujud-2", "La deuxième unité|unite|": "deuxieme-unite", "S'il reste des unités|leve|takbir": "unites-suivantes", "Le salut|droite|salut": "salut-droite", "Le salut|gauche|salut": "salut-gauche", "Les cinq prières|unites|": "cinq-prieres" } };
const nommee = (livre, p) => NOMMEES[livre]?.[`${p.moment}|${p.dessin}|${p.parole ?? ""}`], codeDe = (livre, p) => nommee(livre, p) ?? (livre === "invocations" ? p.dessin : p.parole || p.dessin);
/** Huit pages de suite s'appellent « Debout » : ce qui distingue une page des autres du même moment. Sa parole, en lettres latines, ou sa phrase, telles que le livre les écrit ; sans « on dit : », qui annonce la parole. */
const phraseDe = (geste) => !/:$/.test(geste) ? geste : /[.] /.test(geste) ? geste.replace(/(?<=[.]) [^.]*:$/, "") : geste.replace(/(, (et )?on dit( encore)?)?\s*:$/, "");
const detailDe = (livre, p) => (p.lit && livre !== "invocations" && !nommee(livre, p) ? p.lit : phraseDe(p.geste));
const stop = (t) => { console.log("ARRÊT : " + t); process.exit(1); };

(async () => {
  const b = await chromium.launch(), p = await b.newPage(); await p.goto(adresse); await p.waitForFunction(() => window.__classe);
  const { U, S, T, I, F } = await p.evaluate(([PARTIES, AGES]) => { const L = window.__classe, U = {}, S = {}, T = {}; for (const g of PARTIES) for (const a of AGES) { L.genre = g; L.age = a; U[`${g} ${a}`] = L.unites.map((u) => [u.code, u.lignes.length]); if (a === "enfants") for (const u of L.unites) { if (u.sourate) S[u.code] = [u.sourate, u.versets[0]]; if (/^T\d+$/.test(u.code)) T[u.code] = u.titre; } } return { U, S, T, I: Object.fromEntries(Object.entries(L.C.illustres.livres).map(([k, v]) => [k, v.pages.map(({ moment, dessin, parole, geste }) => ({ moment, dessin, parole, geste, lit: L.C.illustres.paroles[parole]?.lit }))])), F: Object.fromEntries(Object.keys(L.C.illustres.livres).map((k) => { L.genre = k; L.langue = "fr"; return [k, L.PI.map((f) => ({ moment: f.moment, geste: f.neuve ? null : f.k }))]; })) }; }, [PARTIES, AGES]); await b.close();
  for (const g of PARTIES) for (const a of AGES) if (JSON.stringify(U[`${g} ${a}`]) !== JSON.stringify(U[`${g} enfants`])) stop(`« ${g} » n'a pas les mêmes leçons ou les mêmes lignes en ${a}`);
  /** Une ouverture, une annonce, une fin de chapitre ne se donnent pas à lire. Un petit texte (T), le tableau des lettres (A) et celui des sourates (S) se prennent entiers. */
  const lecons = PARTIES.flatMap((g) => U[`${g} enfants`]).filter(([, n]) => n > 0).map(([c, n]) => [c, /^(T\d+|A|S)$/.test(c) ? 1 : n]);
  const jour = { apprendre: lecons, ...Object.fromEntries(Object.entries(I).map(([l, P]) => [l, P.map((x) => [codeDe(l, x), 1])])) };
  for (const [l, R] of Object.entries(jour)) { const C = R.map(([c]) => c); if (new Set(C).size !== C.length) stop(`« ${l} » : deux repères ont le même code (${C.filter((c, i) => C.indexOf(c) !== i)})`); for (const [c, n] of R) if (!/^[A-Za-z0-9-]{1,24}$/.test(c) || !(n >= 1)) stop(`« ${l} » : repère illisible, ${c} ${n}`); }
  for (const [l, P] of Object.entries(I)) { const D = P.map((x) => `${x.moment} : ${detailDe(l, x)}`), deux = D.filter((d, i) => D.indexOf(d) !== i); if (deux.length) stop(`« ${l} » : deux pages se disent de la même façon (${deux})`); }
  for (const [l, P] of Object.entries(I)) { const K = F[l].filter((f) => f.geste !== null); if (K.length !== P.length || K.some((f, i) => f.geste !== i || f.moment !== P[i].moment)) stop(`« ${l} » : les pages ne montrent pas ses gestes un à un, dans l'ordre`); }
  const garde = fs.existsSync(GARDE) ? JSON.parse(fs.readFileSync(GARDE, "utf8")) : {};
  for (const [l, R] of Object.entries(jour)) {
    const E = (garde[l] ??= []), d = E.at(-1); if (d && JSON.stringify(d.reperes) === JSON.stringify(R)) continue;
    if (d && !neuve) stop(`« ${l} » a changé depuis l'édition ${d.edition} : ${R.filter((r) => !d.reperes.some((x) => String(x) === String(r))).slice(0, 8).join(" · ")} (nouveau ou changé) ; ${d.reperes.filter((r) => !R.some((x) => String(x) === String(r))).slice(0, 8).join(" · ")} (parti). Les cahiers déjà envoyés parlent de l'ancienne : relancer avec --nouvelle-edition "ce qui a changé".`);
    E.push({ edition: (d?.edition ?? 0) + 1, pourquoi: d ? neuve : "première édition", reperes: R });
  }
  fs.writeFileSync(GARDE, `{\n${Object.entries(garde).map(([l, E]) => `  "${l}": [\n${E.map((e) => `    { "edition": ${e.edition}, "pourquoi": ${JSON.stringify(e.pourquoi)}, "reperes": ${JSON.stringify(e.reperes)} }`).join(",\n")}\n  ]`).join(",\n")}\n}\n`);
  const mot = (x) => (x.includes("'") ? `"${x}"` : `'${x}'`), ligne = ([c, n]) => `('${c}', ${n})`, liste = (X, f) => X.map(f).join(", ");
  fs.mkdirSync(path.join(racine, "lib/core/passage"), { recursive: true });
  fs.writeFileSync(path.join(racine, "lib/core/passage/reperes_livres.g.dart"), `// GENERE par outils/supports-classe/reperes.js : ne pas modifier a la main.
//
// Ou commence et ou finit un passage dans nos livres. Une edition ne change
// jamais : un cahier deja envoye reste lisible.

import '../livres_classe/livre_classe.dart';

/// Un endroit ou un passage peut commencer ou finir : son code, et combien de
/// rangs il compte (ses lignes ; 1 quand il se prend entier).
typedef Repere = (String ou, int rangs);

/// Les reperes de chaque livre, dans l'ordre, par edition ; la derniere est
/// celle du jour. « Juz 'Amma en grands mots » a ceux du Coran.
const Map<LivreClasse, Map<int, List<Repere>>> reperesDesLivres = <LivreClasse, Map<int, List<Repere>>>{
${Object.entries(garde).map(([l, E]) => `  LivreClasse.${l}: <int, List<Repere>>{\n${E.map((e) => `    ${e.edition}: <Repere>[${liste(e.reperes, ligne)}],\n`).join("")}  },\n`).join("")}};

/// Le code de chaque lecon d'« Apprendre a lire », dans l'ordre de sa partie,
/// celles qui ne se donnent pas comprises (une annonce, une fin de chapitre).
const Map<PartieLivre, List<String>> codesDesLecons = <PartieLivre, List<String>>{
${PARTIES.map((g) => `  PartieLivre.${g}: <String>[${liste(U[`${g} enfants`], ([c]) => `'${c}'`)}],\n`).join("")}};

/// Une page sans geste, dans [codesDesPages] : l'ouverture, l'annonce d'une
/// partie, une revision. Elle ne se donne pas.
const String sansGeste = '.';

/// Le code du geste de chaque page d'un livre dessine : les memes a tout age.
const Map<PartieLivre, List<String>> codesDesPages = <PartieLivre, List<String>>{
${Object.keys(I).map((l) => `  PartieLivre.${l}: <String>[${liste(F[l], (f) => (f.geste === null ? "sansGeste" : `'${jour[l][f.geste][0]}'`))}],\n`).join("")}};

/// Les lecons qui apprennent une sourate : son numero, et le verset de leur
/// premiere ligne.
const Map<String, (int sourate, int premier)> souratesDesLecons = <String, (int, int)>{
${Object.entries(S).map(([c, [s, v]]) => `  '${c}': (${s}, ${v}),\n`).join("")}};

/// Le titre des petits textes, tel que le livre l'ecrit.
const Map<String, String> titresDesTextes = <String, String>{
${Object.entries(T).map(([c, x]) => `  '${c}': ${mot(x)},\n`).join("")}};

/// Le moment de chaque page d'un livre dessine, tel que le livre l'ecrit.
const Map<PartieLivre, List<String>> momentsDesPages = <PartieLivre, List<String>>{
${Object.keys(I).map((l) => `  PartieLivre.${l}: <String>[${liste(F[l], (f) => mot(f.moment))}],\n`).join("")}};

/// Ce qui distingue une page des autres du meme moment : sa parole, en lettres
/// latines, ou le debut de sa phrase, tels que le livre les ecrit ; rien pour une
/// page sans geste.
const Map<PartieLivre, List<String>> detailsDesPages = <PartieLivre, List<String>>{
${Object.keys(I).map((l) => `  PartieLivre.${l}: <String>[${liste(F[l], (f) => (f.geste === null ? "''" : mot(detailDe(l, I[l][f.geste]))))}],\n`).join("")}};
`);
  fs.writeFileSync(path.join(racine, "tool/reperes_des_livres.csv"), "famille,edition,ordre,ou,rangs\n" + Object.entries(garde).flatMap(([l, E]) => E.flatMap((e) => e.reperes.map(([c, n], i) => `${FAMILLES[l]},${e.edition},${i + 1},${c},${n}\n`))).join(""));
  console.log(Object.entries(garde).map(([l, E]) => `${l} : édition ${E.at(-1).edition}, ${E.at(-1).reperes.length} repères, ${E.at(-1).reperes.reduce((s, [, n]) => s + n, 0)} rangs`).join(" ; "));
})().catch((e) => { console.log("ÉCHEC", e.stack.slice(0, 900)); process.exit(1); });
