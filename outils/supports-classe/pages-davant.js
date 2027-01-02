#!/usr/bin/env node
/**
 * Un livre dessiné qui a reçu son ouverture, ses annonces et ses révisions (`structure-<livre>.json`) : ses pages d'avant ont gardé leur dessin et leurs mots, mais pas leur numéro. Ceci écrit, à la fin du catalogue de
 * l'application, où se lit maintenant chacune, pour que le lecteur retrouve une place gardée avant. Sans aucun de ces fichiers, la table est vide.
 *
 *   node pages-davant.js <catalogue_classe.g.dart>      après `livres-application.js --catalogue`, avant `dart format`
 *
 * Deux éditions, du premier au dernier plan, dans `structure-<livre>.json` :
 *   `avant` : les pages sans structure (jusqu'au 24/12/2026). `devient` : le rang, dans `illustres.json`, de chacune d'elles ; sans lui, elles n'ont pas bougé.
 *   `avant.structure` : les mêmes, avec l'ouverture, les annonces et les révisions d'alors. Une annonce mène à celle de la partie où se lit maintenant sa première page ; une révision, à celle de la partie où se lit sa dernière ;
 *   la fin du livre, à sa fin. Un compte qui ne tombe plus juste arrête tout.
 */
const fs = require("fs"), path = require("path"), lis = (n) => JSON.parse(fs.readFileSync(path.join(__dirname, n), "utf8")), catalogue = process.argv[2], { livres } = lis("illustres.json");
/** Les pages d'un plan : `geste[k]`, le numéro de la page du geste k ; l'annonce et la révision de chaque partie ; les pages de l'ensemble, puis la dernière. */
const plan = (S) => { const geste = {}, annonce = [], revision = []; let n = 1; for (const q of S.parties) { annonce.push(++n); for (let k = q.de; k <= q.a; k++) geste[k] = ++n; revision.push(++n); } if (S.ensemble?.de) for (let k = S.ensemble.de; k <= S.ensemble.a; k++) geste[k] = ++n; return { geste, annonce, revision, fin: ++n }; };
const L = Object.keys(livres).filter((n) => fs.existsSync(path.join(__dirname, `structure-${n}.json`))).map((n) => {
  const S = lis(`structure-${n}.json`), { avant } = S, ici = plan(S), devient = avant.devient ?? Array.from({ length: avant.pages }, (_, i) => i + 1), stop = (t) => { throw new Error(`${n} : ${t}`); };
  if (Object.keys(ici.geste).length !== livres[n].pages.length) stop(`${livres[n].pages.length} pages dans illustres.json, ${Object.keys(ici.geste).length} dans la structure`);
  if (devient.length !== avant.pages || new Set(devient).size !== avant.pages || devient.some((k) => !ici.geste[k])) stop("`devient` ne dit pas où est passée chaque page");
  const P = devient.map((k) => ici.geste[k]), E = [{ P, E: avant.empreintes }];
  if (avant.structure) {
    const la = plan(avant.structure), Q = [1], partie = (k) => { const i = S.parties.findIndex((q) => k >= q.de && k <= q.a); if (i < 0) stop(`le geste ${k} n'est dans aucune partie`); return i; };
    for (const [k, p] of Object.entries(la.geste)) Q[p - 1] = P[k - 1]; avant.structure.parties.forEach((q, i) => { Q[la.annonce[i] - 1] = ici.annonce[partie(devient[q.de - 1])]; Q[la.revision[i] - 1] = ici.revision[partie(devient[q.a - 1])]; }); Q[la.fin - 1] = ici.fin;
    if (Q.length !== avant.structure.pages || Q.filter(Boolean).length !== Q.length) stop(`le plan d'avant a ${Q.length} pages, ses fichiers ${avant.structure.pages}`); E.push({ P: Q, E: avant.structure.empreintes });
  }
  return { n, E };
});
let s = fs.readFileSync(catalogue, "utf8").replace(/\n\/\/\/ Un livre dessine dont le plan a change[^]*?};\n/, "");
if (!/show [^;]*\bPartieLivre\b/.test(s)) s = s.replace("import 'livre_classe.dart' show FichierLivre;", "import 'livre_classe.dart' show FichierLivre, PartieLivre;");
s = `${s.trimEnd()}

/// Un livre dessine dont le plan a change : ses pages ont garde leur dessin et
/// leurs mots, pas leur numero. Pour chaque partie, ses editions d'avant, de la
/// premiere a la derniere : le debut de l'empreinte de ses fichiers, comme une
/// place la retient (« ablutions-enfants-h@e358d53f »), et la page d'aujourd'hui
/// de chacune de ses pages d'alors ; \`pages[0]\` est celle de la page 1.
const Map<PartieLivre, List<({Set<String> empreintes, List<int> pages})>> pagesDAvant = <PartieLivre, List<({Set<String> empreintes, List<int> pages})>>{${L.map(({ n, E }) => `
  PartieLivre.${n}: <({Set<String> empreintes, List<int> pages})>[${E.map(({ P, E }) => `
    (
      empreintes: <String>{${E.map((e) => `'${e}'`).join(", ")}},
      pages: <int>[${P.join(", ")}],
    ),`).join("")}
  ],
`).join("")}};
`;
fs.writeFileSync(catalogue, s); for (const { n, E } of L) for (const { P } of E) console.log(`${n} : ${P.map((p, i) => `${i + 1}→${p}`).join(" ")}`);
