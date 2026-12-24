#!/usr/bin/env node
/**
 * Un livre dessiné qui a reçu son ouverture, ses annonces et ses révisions (`structure-<livre>.json`) : ses pages d'avant ont gardé leur dessin et leurs mots, mais pas leur numéro. Ceci écrit, à la fin du catalogue de
 * l'application, où se lit maintenant chacune, pour que le lecteur retrouve une place gardée avant. Sans aucun de ces fichiers, la table est vide.
 *
 *   node pages-davant.js <catalogue_classe.g.dart>      après `livres-application.js --catalogue`, avant `dart format`
 *
 * `avant`, dans `structure-<livre>.json` : combien de pages le livre avait, et le début de l'empreinte de chacun de ses fichiers d'alors. Le jour où une page est ajoutée ou retirée dans `illustres.json`, le compte ne tombe
 * plus juste, et ceci s'arrête : la correspondance est alors à écrire autrement.
 */
const fs = require("fs"), path = require("path"), lis = (n) => JSON.parse(fs.readFileSync(path.join(__dirname, n), "utf8")), catalogue = process.argv[2], { livres } = lis("illustres.json");
/** La page d'aujourd'hui de chaque page d'avant : la même, avec les pages de structure en plus. */
const pages = (S) => { const P = []; let n = 1; for (const q of S.parties) { n++; for (let k = q.de; k <= q.a; k++) P[k - 1] = ++n; n++; } if (S.ensemble.de) for (let k = S.ensemble.de; k <= S.ensemble.a; k++) P[k - 1] = ++n; return P; };
const L = Object.keys(livres).filter((n) => fs.existsSync(path.join(__dirname, `structure-${n}.json`))).map((n) => {
  const S = lis(`structure-${n}.json`), P = pages(S), { avant } = S, vues = P.filter(Boolean).length;
  if (livres[n].pages.length !== avant.pages || P.length !== avant.pages || vues !== avant.pages) throw new Error(`${n} : ${avant.pages} pages avant, ${livres[n].pages.length} dans illustres.json, ${vues} retrouvées`);
  return { n, P, E: avant.empreintes };
});
let s = fs.readFileSync(catalogue, "utf8").replace(/\n\/\/\/ Un livre dessine dont le plan a change[^]*?};\n/, "");
if (!/show [^;]*\bPartieLivre\b/.test(s)) s = s.replace("import 'livre_classe.dart' show FichierLivre;", "import 'livre_classe.dart' show FichierLivre, PartieLivre;");
s = `${s.trimEnd()}

/// Un livre dessine dont le plan a change : ses pages ont garde leur dessin et
/// leurs mots, pas leur numero. Pour chaque partie : le debut de l'empreinte de
/// ses fichiers d'avant, comme une place la retient
/// (« ablutions-enfants-h@e358d53f »), et la page d'aujourd'hui de chacune de
/// ses pages d'avant ; \`pages[0]\` est celle de l'ancienne page 1.
const Map<PartieLivre, ({Set<String> empreintes, List<int> pages})> pagesDAvant = <PartieLivre, ({Set<String> empreintes, List<int> pages})>{${L.map(({ n, P, E }) => `
  PartieLivre.${n}: (
    empreintes: <String>{${E.map((e) => `'${e}'`).join(", ")}},
    pages: <int>[${P.join(", ")}],
  ),
`).join("")}};
`;
fs.writeFileSync(catalogue, s); for (const { n, P } of L) console.log(`${n} : ${P.map((p, i) => `${i + 1}→${p}`).join(" ")}`);
