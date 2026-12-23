#!/usr/bin/env node
/**
 * Les livres de classe, pour l'application : un petit fichier par partie de livre et par taille, que le moteur des livres (`lib/core/livres/`) sert et garde sur l'appareil.
 * L'application redessine chaque page à l'identique (`lib/features/supports_classe/`). Le texte est celui des pages contrôlées ; aucun calcul de mise en page n'est refait.
 *
 *   NODE_PATH=/opt/node22/lib/node_modules node livres-application.js <adresse de la page> <web/livres> [--catalogue <catalogue_classe.g.dart>] [--livre coran] [--fermees voyelles] [--langues fr] [--verifier <dossier des différences>] [--pas 6]
 *
 * `--fermees` : les parties pas encore ouvertes (`voyelles`, tant que le directeur ne l'a pas relue). Leurs pages comptent dans la numérotation du livre, mais aucun fichier n'est écrit : personne ne peut les lire, même en connaissant l'adresse.
 * `--langues` : `fr` seulement, tant que l'anglais n'est pas relu (pilote, 23/12/2026) ; puis `fr,en`.
 * `--catalogue` : écrit le catalogue de l'application (empreinte, taille, nombre de pages de chaque fichier).
 * `--verifier` : redessine chaque page depuis le fichier écrit, dans une toile du navigateur, et la compare à la page d'origine.
 */
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), crypto = require("crypto");
const [, , adresse, dossier, ...reste] = process.argv, option = (o) => (reste.includes(o) ? reste[reste.indexOf(o) + 1] : null), seul = option("--livre"), verif = option("--verifier"), catalogue = option("--catalogue"), FERMEES = (option("--fermees") ?? "").split(",").filter(Boolean);
const LARGE = 1000, HAUT = 1700, AGES = ["enfants", "adolescents", "adultes"], LECTURE = ["coran", "lettres", "voyelles", "lecture"], DESSINES = ["ablutions", "priere", "invocations"];
/** Un fichier par livre et par taille ; pour un livre dessiné, un par taille et par personne (`h` : garçon, homme ; `f` : fille, femme), avec ses versions du texte : sans et avec la lecture et le sens, dans chaque langue. */
const LANGUES = (option("--langues") ?? "fr").split(","), FICHIERS = [...LECTURE.flatMap((l) => AGES.map((a) => ({ livre: l, age: a, nom: `${l}-${a}`, versions: [["", {}]] }))),
  ...DESSINES.flatMap((l) => AGES.flatMap((a) => ["h", "f"].map((q) => ({ livre: l, age: a, femme: q === "f", nom: `${l}-${a}-${q}`, versions: LANGUES.flatMap((langue) => [[langue, { langue }], [`${langue}-lecture`, { langue, lecture: true }]]) }))))].filter((f) => !seul || f.livre === seul || f.nom === seul);

(async () => {
  const b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: LARGE, height: HAUT } })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
  await p.goto(adresse); await p.waitForFunction(() => window.__classe);
  await p.evaluate(async () => { const F = [["40px UthmanicHafs", "ب"], ["40px Taha", "\uFDFA"], ...[700, 800].map((g) => [`${g} 40px 'DM Sans'`, "a"]), ...[400, 500, 600, 700].map((g) => [`${g} 40px 'Plus Jakarta Sans'`, "a"])]; for (const [f, x] of F) { await document.fonts.load(f, x); if (!document.fonts.check(f, x)) throw new Error("police absente : " + f); } });
  await p.addScriptTag({ path: path.join(__dirname, "decrire.js") });
  await p.evaluate(() => { const s = document.createElement("style"); s.textContent = "#sortie{position:fixed;inset:0;z-index:99999;background:#fff}#sortie>*{border-radius:0!important;box-shadow:none!important;margin:0!important}"; const z = document.createElement("div"); z.id = "sortie"; document.head.append(s); document.body.append(z); });
  fs.mkdirSync(dossier, { recursive: true }); let total = 0; const bilan = [];
  for (const F of FICHIERS) {
    const suite = await p.evaluate(([l, a]) => { const L = window.__classe; L.genre = l; L.age = a; return [L.premier, L.total]; }, [F.livre, F.age]);
    if (FERMEES.includes(F.livre)) { for (const x of fs.readdirSync(dossier)) if (x.startsWith(`classe-${F.nom}-`)) fs.rmSync(path.join(dossier, x)); bilan.push({ nom: F.nom, premier: suite[0], pages: suite[1], livre: F.livre, age: F.age }); console.log(`${F.nom} : fermée, ${suite[1]} pages comptées, aucun fichier`); continue; }
    const D = await p.evaluate(([F, W, H]) => {
      const L = window.__classe, z = document.querySelector("#sortie"), X = window.__decrire; X.vide(); L.genre = F.livre; L.age = F.age; L.femme = !!F.femme; const versions = {};
      const lieu = () => { const i = L.i; if (L.illustre) return [L.moments.filter(([k]) => k <= i).length - 1]; if (L.genre === "coran") { const [s, l] = L.T.P[i]; return [s, l[0][0], l.at(-1).at(-3)]; } return L.PL.P[i]; };
      const refs = () => { if (L.illustre || L.genre === "coran") return []; const [q, a, b] = L.PL.P[L.i], P = L.unites[q - 1].phrases ?? {}, G = []; for (let i = a; i <= b; i++) if (P[i]) { const [s, v] = P[i].split(":").map(Number), d = G.at(-1); if (d && d[0] === s && d[2] === v - 1) d[2] = v; else G.push([s, v, v]); } return G; };
      for (const [nom, o] of F.versions) {
        L.langue = o.langue ?? "fr"; L.lecture[F.age] = !!o.lecture; const pages = [];
        for (L.i = 0; L.i < L.total; L.i++) { z.textContent = ""; const f = L.dessiner(W, H); z.append(f); const r = refs(); pages.push({ l: lieu(), ...(r.length ? { v: r } : {}), o: X.page(f) }); }
        versions[nom] = { pages, ...(L.illustre ? { chapitres: L.moments.map(([i, m]) => [m, i + 1]) } : {}) };
      }
      const chapitres = L.illustre ? undefined : L.genre === "coran" ? Object.entries(L.T.debuts).map(([s, d]) => { const S = L.coran.find((x) => x.s === Number(s)); return [Number(s), d, S.nom, S.titre]; }).sort((a, b) => b[0] === 1 ? 1 : a[0] === 1 ? -1 : a[1] - b[1]) : L.unites.map((u) => [u.code, u.titre ?? "", u.lettres ?? "", L.PL.debuts[u.s]]);
      return { format: 1, livre: F.livre, age: F.age, ...(F.livre in L.C.illustres.livres ? { personne: F.femme ? "f" : "h" } : {}), l: W, h: H, ...X.resultat(), ...(chapitres ? { chapitres } : {}), versions };
    }, [F, LARGE, HAUT]);
    const texte = JSON.stringify(D), emp = crypto.createHash("sha256").update(texte).digest("hex"), nom = `classe-${F.nom}-${emp.slice(0, 8)}.json`;
    for (const x of fs.readdirSync(dossier)) if (x.startsWith(`classe-${F.nom}-`) && /^[0-9a-f]{8}\.json$/.test(x.slice(`classe-${F.nom}-`.length)) && x !== nom) fs.rmSync(path.join(dossier, x));
    fs.writeFileSync(path.join(dossier, nom), texte); const pages = Object.values(D.versions)[0].pages.length; total += texte.length; bilan.push({ nom: F.nom, fichier: nom, empreinte: emp, taille: Buffer.byteLength(texte), premier: suite[0], pages, livre: F.livre, age: F.age, ...(D.personne ? { personne: D.personne } : {}) });
    let ecart = ""; if (verif) ecart = await verifier(p, D, F, verif); console.log(`${F.nom} : ${pages} pages, ${Math.round(texte.length / 1024)} Ko, ${D.formes.length} dessins partagés${ecart}`);
  }
  if (catalogue) fs.writeFileSync(catalogue, dart(bilan)); console.log(`EN TOUT ${bilan.length} fichiers, ${Math.round(total / 1024)} Ko`); await b.close();
})().catch((e) => { console.log("ECHEC", e.stack.slice(0, 900)); process.exit(1); });

/** Redessine depuis le fichier, compare à la page d'origine : la part des points qui diffèrent nettement. */
async function verifier(p, D, F, sortie) {
  fs.mkdirSync(sortie, { recursive: true }); await p.addScriptTag({ path: path.join(__dirname, "redessiner.js") }); let pire = [0, ""], n = 0;
  for (const [nom, o] of F.versions) {
    const P = D.versions[nom].pages, pas = Number(option("--pas") ?? 1);
    for (let i = 0; i < P.length; i += pas) {
      await p.evaluate(([F, o, i, W, H]) => { const L = window.__classe, z = document.querySelector("#sortie"); L.genre = F.livre; L.age = F.age; L.femme = !!F.femme; L.langue = o.langue ?? "fr"; L.lecture[F.age] = !!o.lecture; L.i = i; z.textContent = ""; z.append(L.dessiner(W, H)); }, [F, o, i, LARGE, HAUT]); const vrai = await p.screenshot();
      await p.evaluate(([D, nom, i]) => { const z = document.querySelector("#sortie"); z.textContent = ""; z.append(window.__redessiner(D, nom, i)); }, [i || nom !== F.versions[0][0] ? { ...D, versions: { [nom]: { pages: { [i]: P[i] } } } } : D, nom, i]); const copie = await p.screenshot();
      const e = await p.evaluate(async ([a, b]) => { const lire = async (s) => { const m = new Image(); m.src = "data:image/png;base64," + s; await m.decode(); const c = document.createElement("canvas"); c.width = m.width; c.height = m.height; const x = c.getContext("2d", { willReadFrequently: true }); x.drawImage(m, 0, 0); return x.getImageData(0, 0, c.width, c.height).data; }; const [A, B] = [await lire(a), await lire(b)]; let d = 0; for (let i = 0; i < A.length; i += 4) if (Math.abs(A[i] - B[i]) + Math.abs(A[i + 1] - B[i + 1]) + Math.abs(A[i + 2] - B[i + 2]) > 200) d++; return d / (A.length / 4); }, [vrai.toString("base64"), copie.toString("base64")]);
      n++; if (e > pire[0]) { pire = [e, `${nom} page ${i + 1}`]; fs.writeFileSync(path.join(sortie, `${F.nom}-vrai.png`), vrai); fs.writeFileSync(path.join(sortie, `${F.nom}-copie.png`), copie); }
    }
  }
  return ` ; ${n} pages comparées, le plus grand écart : ${(pire[0] * 100).toFixed(3)} % des points (${pire[1] || "aucun"})`;
}

/** Le catalogue de l'application : une ligne par fichier. */
function dart(B) {
  return `// GENERE par outils/supports-classe/livres-application.js : ne pas modifier a la main.
// Fichiers : web/livres/classe-*.json. Empreintes, tailles et nombres de pages
// relus sur les fichiers par test/core/livres_classe/catalogue_classe_test.dart.

import '../livres/ressource_livre.dart';
import 'livre_classe.dart' show FichierLivre;

/// Les fichiers des livres de classe : un par partie et par taille ; pour un
/// livre dessine, un par taille et par personne.
const Map<String, FichierLivre> fichiersLivresClasse = <String, FichierLivre>{
${B.map((f) => f.fichier ? `  '${f.nom}': FichierLivre(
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
  ),` : `  '${f.nom}': FichierLivre(premier: ${f.premier}, pages: ${f.pages}),`).join("\n")}
};
`;
}
