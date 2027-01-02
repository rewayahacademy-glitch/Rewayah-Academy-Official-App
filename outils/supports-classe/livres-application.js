#!/usr/bin/env node
/**
 * Les livres de classe, pour l'application : un petit fichier par partie de livre et par taille, que le moteur des livres (`lib/core/livres/`) sert et garde sur l'appareil.
 * L'application redessine chaque page à l'identique (`lib/features/supports_classe/`). Le texte est celui des pages contrôlées ; aucun calcul de mise en page n'est refait.
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node livres-application.js <adresse de la page> <web/livres> [--catalogue <catalogue_classe.g.dart>] [--livre lettres,voyelles] [--fermees voyelles] [--langues fr,en,ar,es,pt] [--verifier <dossier des différences>] [--pas 6]
 *
 * `--livre` : seulement ces parties, ou ces fichiers (`lettres-enfants`). Le catalogue garde alors, mot pour mot, ce qu'il dit des autres.
 * `--fermees` : les parties pas encore ouvertes. Leurs pages comptent dans la numérotation du livre, mais aucun fichier n'est écrit : personne ne peut les lire, même en connaissant l'adresse.
 * `--langues` : toutes, sans le dire (directeur, 01/01/2027 : « la traduction effective des supports »). Un fichier par langue (`lettres-enfants`, `lettres-enfants-en`, `lettres-enfants-ar`…) : un appareil ne télécharge que celle de sa personne.
 *   Les pages sont les mêmes, au même numéro, avec les mêmes versions (« fr », « fr-lecture » : sans et avec la lecture ; c'est leur nom, pas leur langue). En arabe, la lecture en lettres latines et le sens laissent leur place vide. Une phrase qui
 *   manque, ou qui ne tient pas à la place de la française, arrête tout (moteur/langue.ts).
 * `--catalogue` : écrit le catalogue de l'application (empreinte, taille, nombre de pages de chaque fichier), et où se lit maintenant une place gardée avant que le plan du livre change (`places.json`). Puis `dart format` sur ce fichier.
 * `--verifier` : redessine chaque page depuis le fichier écrit, dans une toile du navigateur, et la compare à la page d'origine.
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), crypto = require("crypto");
const [, , adresse, dossier, ...reste] = process.argv, option = (o) => (reste.includes(o) ? reste[reste.indexOf(o) + 1] : null), seul = option("--livre")?.split(","), verif = option("--verifier"), catalogue = option("--catalogue"), FERMEES = (option("--fermees") ?? "").split(",").filter(Boolean);
/** Les fichiers d'avant, que l'application restée ouverte lit encore : on ne les efface pas (`anciens.json`). */
const ANCIENS = JSON.parse(fs.readFileSync(path.join(__dirname, "anciens.json"), "utf8")).fichiers;
const LARGE = 1000, HAUT = 1700, AGES = ["enfants", "adolescents", "adultes"], LECTURE = ["coran", "lettres", "voyelles", "lecture"], DESSINES = ["ablutions", "priere", "invocations"];
/** Un fichier par livre et par taille ; pour un livre dessiné, un par taille et par personne (`h` : garçon, homme ; `f` : fille, femme), avec ses versions du texte : sans et avec la lecture et le sens. */
const LANGUES = (option("--langues") ?? "fr,en,ar,es,pt").split(","), TOUS = [...LECTURE.flatMap((l) => AGES.map((a) => ({ livre: l, age: a, nom: `${l}-${a}`, versions: [["", {}]] }))),
  ...DESSINES.flatMap((l) => AGES.flatMap((a) => ["h", "f"].map((q) => ({ livre: l, age: a, femme: q === "f", nom: `${l}-${a}-${q}`, versions: [["fr", {}], ["fr-lecture", { lecture: true }]] }))))], VOULUS = TOUS.filter((f) => !seul || seul.includes(f.livre) || seul.includes(f.nom));
/** Le nom d'un fichier dans une langue : le français garde le sien, c'est celui que l'application retient partout (une place gardée, la page d'une classe). */
const enLangue = (nom, langue) => (langue === "fr" ? nom : `${nom}-${langue}`), FICHIERS = VOULUS.flatMap((f) => LANGUES.map((langue) => ({ ...f, base: f.nom, nom: enLangue(f.nom, langue), langue })));
/** Les fichiers d'avant de celui-ci : son nom, puis une empreinte. */
const dAvant = (x, nom) => x.startsWith(`classe-${nom}-`) && /^[0-9a-f]{8}\.json$/.test(x.slice(`classe-${nom}-`.length));

(async () => {
  const pleines = []; const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: LARGE, height: HAUT } })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
  await p.goto(adresse); await p.waitForFunction(() => window.__classe);
  await p.addScriptTag({ path: path.join(__dirname, "decrire.js") });
  await p.evaluate(() => { const s = document.createElement("style"); s.textContent = "#sortie{position:fixed;inset:0;z-index:99999;background:#fff}#sortie>*{border-radius:0!important;margin:0!important}#sortie>*::after{display:none!important}"; const z = document.createElement("div"); z.id = "sortie"; document.head.append(s); document.body.append(z); });
  fs.mkdirSync(dossier, { recursive: true }); let total = 0; const bilan = [];
  for (const F of FICHIERS) {
    const suite = await p.evaluate(([l, a]) => { const L = window.__classe; L.genre = l; L.age = a; return [L.premier, L.total]; }, [F.livre, F.age]);
    if (FERMEES.includes(F.livre)) { for (const x of fs.readdirSync(dossier)) if (dAvant(x, F.nom) && !ANCIENS.includes(x)) fs.rmSync(path.join(dossier, x)); bilan.push({ nom: F.nom, langue: F.langue, premier: suite[0], pages: suite[1], livre: F.livre, age: F.age }); console.log(`${F.nom} : fermée, ${suite[1]} pages comptées, aucun fichier`); continue; }
    const D = await p.evaluate(([F, W, H]) => {
      const L = window.__classe, z = document.querySelector("#sortie"), X = window.__decrire; X.vide(L.couleurs); L.genre = F.livre; L.age = F.age; L.femme = !!F.femme; L.langue = F.langue; const versions = {};
      const lieu = () => { const i = L.i; if (L.illustre) return [L.moments.filter(([k]) => k <= i).length - 1]; if (L.genre === "coran") { const [s, , l] = L.T.P[i]; return s ? [s, l[0][0], l.at(-1).at(-3)] : [0, 0, 0]; } /* la page qui ouvre le livre n'est dans aucune sourate */ const [q, a, b] = L.PL.P[i]; return [L.unites.findIndex((u) => u.s === q) + 1, a, b]; };
      const refs = () => { if (L.illustre || L.genre === "coran") return []; const [q, a, b] = L.PL.P[L.i], P = L.unite(q).phrases ?? {}, G = []; for (let i = a; i <= b; i++) if (P[i]) { const [s, v] = P[i].split(":").map(Number), d = G.at(-1); if (d && d[0] === s && d[2] === v - 1) d[2] = v; else G.push([s, v, v]); } return G; };
      for (const [nom, o] of F.versions) {
        L.lecture[F.age] = !!o.lecture; const pages = [];
        for (L.i = 0; L.i < L.total; L.i++) { z.textContent = ""; const f = L.dessiner(W, H); z.append(f); const r = refs(); pages.push({ l: lieu(), ...(r.length ? { v: r } : {}), o: X.page(f) }); }
        versions[nom] = { pages, ...(L.illustre ? { chapitres: L.moments.map(([i, m]) => [L.dire(m), i + 1]) } : {}) };
      }
      const chapitres = L.illustre ? undefined : L.genre === "coran" ? Object.entries(L.T.debuts).map(([s, d]) => { const S = L.coran.find((x) => x.s === Number(s)); return [Number(s), d, S.nom, S.titre]; }).sort((a, b) => b[0] === 1 ? 1 : a[0] === 1 ? -1 : a[1] - b[1]) : L.unites.map((u) => (L.nomDansLaTable(u) ? [L.dire(L.nomDansLaTable(u)), L.PL.debuts[u.s]] : u.sourate ? [u.code, L.dire(L.C.noms[u.sourate]), L.coran.find((x) => x.s === u.sourate).titre, L.PL.debuts[u.s], ...u.versets] : [u.code, "AS".includes(u.code) ? "" : L.dire(u.titre ?? ""), u.lettres ?? "", L.PL.debuts[u.s]]));
      const langue = F.langue; L.langue = "fr"; return { format: 1, livre: F.livre, age: F.age, ...(langue === "fr" ? {} : { langue }), ...(F.livre in L.C.illustres.livres ? { personne: F.femme ? "f" : "h" } : {}), l: W, h: H, ...X.resultat(), ...(chapitres ? { chapitres } : {}), versions };
    }, [F, LARGE, HAUT]);
    const texte = JSON.stringify(D), emp = crypto.createHash("sha256").update(texte).digest("hex"), nom = `classe-${F.nom}-${emp.slice(0, 8)}.json`;
    for (const x of fs.readdirSync(dossier)) if (dAvant(x, F.nom) && x !== nom && !ANCIENS.includes(x)) fs.rmSync(path.join(dossier, x));
    fs.writeFileSync(path.join(dossier, nom), texte); const pages = Object.values(D.versions)[0].pages.length; total += texte.length; bilan.push({ nom: F.nom, base: F.base, langue: F.langue, fichier: nom, empreinte: emp, taille: Buffer.byteLength(texte), premier: suite[0], pages, livre: F.livre, age: F.age, ...(D.personne ? { personne: D.personne } : {}) });
    let ecart = ""; if (verif) ecart = await verifier(p, D, F, verif); console.log(`${F.nom} : ${pages} pages, ${Math.round(texte.length / 1024)} Ko, ${D.formes.length} dessins partagés${ecart}`);
  }
  const [manquantes, serrees] = await p.evaluate(() => [window.__classe.manquantes, window.__classe.serrees]); for (const [quoi, X] of [["sans traduction", manquantes], ["trop longues pour leur place", serrees]]) if (X.length) { console.log(`${X.length} phrases ${quoi} :\n${X.join("\n")}`); process.exitCode = 1; }
  if (catalogue) for (const l of LANGUES) if (l !== "fr") fs.writeFileSync(path.join(path.dirname(catalogue), `catalogue_${l}.g.dart`), langueDuCatalogue(l, bilan.filter((f) => f.langue === l && f.fichier)));
  if (catalogue && LANGUES.includes("fr")) fs.writeFileSync(catalogue, dart(bilan.filter((f) => f.langue === "fr"), await p.evaluate(() => { const L = window.__classe; return Object.fromEntries(["lettres", "voyelles", "lecture"].map((p) => { L.genre = p; return [p, L.unites.map((u) => u.code)]; })); }))); console.log(`EN TOUT ${bilan.length} fichiers, ${Math.round(total / 1024)} Ko`); await b.close();
})().catch((e) => { console.log("ECHEC", e.stack.slice(0, 900)); process.exit(1); });

/** Redessine depuis le fichier, compare à la page d'origine : la part des points qui diffèrent nettement. */
async function verifier(p, D, F, sortie) {
  fs.mkdirSync(sortie, { recursive: true }); await p.addScriptTag({ path: path.join(__dirname, "redessiner.js") }); let pire = [0, ""], n = 0;
  for (const [nom, o] of F.versions) {
    const P = D.versions[nom].pages, pas = Number(option("--pas") ?? 1);
    for (let i = 0; i < P.length; i += pas) {
      await p.evaluate(([F, o, i, W, H]) => { const L = window.__classe, z = document.querySelector("#sortie"); L.genre = F.livre; L.age = F.age; L.femme = !!F.femme; L.langue = F.langue; L.lecture[F.age] = !!o.lecture; L.i = i; z.textContent = ""; z.append(L.dessiner(W, H)); }, [F, o, i, LARGE, HAUT]); const vrai = await p.screenshot();
      await p.evaluate(([D, nom, i]) => { const z = document.querySelector("#sortie"); z.textContent = ""; z.append(window.__redessiner(D, nom, i)); }, [i || nom !== F.versions[0][0] ? { ...D, versions: { [nom]: { pages: { [i]: P[i] } } } } : D, nom, i]); const copie = await p.screenshot();
      const e = await p.evaluate(async ([a, b]) => { const lire = async (s) => { const m = new Image(); m.src = "data:image/png;base64," + s; await m.decode(); const c = document.createElement("canvas"); c.width = m.width; c.height = m.height; const x = c.getContext("2d", { willReadFrequently: true }); x.drawImage(m, 0, 0); return x.getImageData(0, 0, c.width, c.height).data; }; const [A, B] = [await lire(a), await lire(b)]; let d = 0; for (let i = 0; i < A.length; i += 4) if (Math.abs(A[i] - B[i]) + Math.abs(A[i + 1] - B[i + 1]) + Math.abs(A[i + 2] - B[i + 2]) > 200) d++; return d / (A.length / 4); }, [vrai.toString("base64"), copie.toString("base64")]);
      n++; if (e > pire[0]) { pire = [e, `${nom} page ${i + 1}`]; fs.writeFileSync(path.join(sortie, `${F.nom}-vrai.png`), vrai); fs.writeFileSync(path.join(sortie, `${F.nom}-copie.png`), copie); }
    }
  }
  return ` ; ${n} pages comparées, le plus grand écart : ${(pire[0] * 100).toFixed(3)} % des points (${pire[1] || "aucun"})`;
}

/** Où se lit maintenant une leçon d'un ancien plan : [partie, rang] vers [partie, rang], depuis `places.json`, qui les dit par leur code. */
function places(codes) {
  const P = JSON.parse(fs.readFileSync(path.join(__dirname, "places.json"), "utf8")), lieu = (code, L) => { const p = Object.keys(codes).filter((k) => codes[k].includes(code)); if (p.length !== 1) throw new Error(`places.json : ${code} est dans ${p.length} parties`); return `(PartieLivre.${p[0]}, ${codes[p[0]].indexOf(code) + 1}, ${L.includes(code)})`; };
  return `
/// Un ancien plan d'« Apprendre a lire » : le debut de l'empreinte de ses
/// fichiers, comme une place la retient (« lettres-enfants@2dbb948e »), et pour
/// chaque rang de ses tables, par le nom de la partie (une partie d'alors peut
/// ne plus exister), la partie et le rang d'aujourd'hui ; vrai quand la lecon
/// est la meme, ligne pour ligne.
typedef PlanDAvant = ({
  Set<String> empreintes,
  Map<String, Map<int, (PartieLivre, int, bool)>> places,
});

/// Les anciens plans, du premier au dernier. Une lecon changee rouvre la
/// premiere page de celle qui enseigne la meme chose, jamais plus loin que ce
/// que l'eleve a deja lu. Le premier est aussi celui des places qui ne disent
/// pas encore leur empreinte.
const List<PlanDAvant> plansDAvant = <PlanDAvant>[
${P.plans.map((x) => `  (
    empreintes: <String>{${x.empreintes.map((e) => `'${e}'`).join(", ")}},
    places: <String, Map<int, (PartieLivre, int, bool)>>{
${Object.entries(x.places).map(([p, L]) => `      '${p}': <int, (PartieLivre, int, bool)>{
${Object.values(L).map((c, i) => `        ${i + 1}: ${lieu(c, x.lignes)},`).join("\n")}
      },`).join("\n")}
    },
  ),`).join("\n")}
];
`;
}

/** Les fichiers d'une autre langue : l'empreinte et la taille, rien de plus. Le reste (les pages, leurs numéros) est celui du français. Un catalogue par langue : chacun ne télécharge que le sien. */
function langueDuCatalogue(l, B) {
  const f = path.join(path.dirname(catalogue), `catalogue_${l}.g.dart`), M = new Map(seul && fs.existsSync(f) ? [...fs.readFileSync(f, "utf8").matchAll(/^ {2}'([a-z-]+)': \(\s*'([0-9a-f]{64})',\s*(\d+),?\s*\),$/gm)].map((m) => [m[1], [m[2], m[3]]]) : []); for (const x of B) M.set(x.base, [x.empreinte, x.taille]);
  return `// GENERE par outils/supports-classe/livres-application.js : ne pas modifier a la main.
// Les memes pages que \`catalogue_classe.g.dart\`, au meme numero, dans cette
// langue : web/livres/classe-<nom>-${l}-<empreinte>.json. Lu a la demande
// (\`mots_des_livres.dart\`) : jamais par quelqu'un d'une autre langue.

/// L'empreinte et la taille de chaque fichier, sous le nom du fichier
/// francais.
const Map<String, (String, int)> fichiers = <String, (String, int)>{
${TOUS.map((t) => t.nom).filter((n) => M.has(n)).map((n) => `  '${n}': ('${M.get(n)[0]}', ${M.get(n)[1]}),`).join("\n")}
};
`;
}

/** Le catalogue de l'application : une ligne par fichier. Un fichier qu'on n'a pas refait garde la sienne, telle qu'elle est. */
function dart(B, codes) {
  const avant = seul && fs.existsSync(catalogue) ? Object.fromEntries([...fs.readFileSync(catalogue, "utf8").matchAll(/^  '([a-z-]+)': FichierLivre\((?:[^\n]*\)|\n[\s\S]*?\n  \)),$/gm)].map((m) => [m[1], m[0]])) : {}, faits = new Map(B.map((f) => [f.nom, f]));
  const ligne = ({ nom }) => { const f = faits.get(nom); if (!f) { if (!avant[nom]) throw new Error(`le catalogue ne dit rien de ${nom}`); return avant[nom]; } return f.fichier ? `  '${f.nom}': FichierLivre(
    premier: ${f.premier},
    pages: ${f.pages},
    ressource: RessourceLivre(
      id: 'classe/${f.nom}',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/${f.fichier}'),
      empreinte:
          '${f.empreinte}',
      taille: ${f.taille},
    ),
  ),` : `  '${f.nom}': FichierLivre(premier: ${f.premier}, pages: ${f.pages}),`; };
  return `// GENERE par outils/supports-classe/livres-application.js : ne pas modifier a la main.
// Fichiers : web/livres/classe-*.json. Empreintes, tailles et nombres de pages
// relus sur les fichiers par test/core/livres_classe/catalogue_classe_test.dart.

import '../livres/ressource_livre.dart';
import 'livre_classe.dart' show FichierLivre, PartieLivre;

/// Les fichiers des livres de classe : un par partie et par taille ; pour un
/// livre dessine, un par taille et par personne.
const Map<String, FichierLivre> fichiersLivresClasse = <String, FichierLivre>{
${TOUS.map(ligne).join("\n")}
};
${places(codes)}`;
}
