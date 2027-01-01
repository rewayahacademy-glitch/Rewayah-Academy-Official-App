/**
 * Ce que la page emporte : les répliques et les mesures des voix de chaque support, le Coran, et les contrôles qui empêchent une faute.
 * Le Coran ne se retape jamais : il se lit dans le Mushaf de Médine de l'application (texte KFGQPC, qui va avec sa police, et seulement elle).
 */
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const racine = join(dirname(fileURLToPath(import.meta.url)), ".."), depot = join(racine, "../.."), lis = (f) => JSON.parse(readFileSync(f, "utf8"));
/** Le support et le dossier de ses répliques. */
export const LECONS = { lettres: "e1-l02", ablutions: "ablutions", priere: "priere", coran: "coran-petits" };
/** Les reparties quand l'élève agit avant la fin : dites une fois pour toutes dans les lettres. */
export const EMPRUNTS = { enfant: ["e110", "e111", "e112", "e113", "e114"], adolescent: ["a110", "a111", "a112", "a113"], adulte: ["d110", "d111", "d112"] };
export const repliques = (nom) => lis(join(racine, "lecons", nom, "repliques.json"));

/** Toutes les répliques d'un support dans un ton : les siennes, les communes, les empruntées. */
export const lignes = (support, ton) => {
  const R = repliques(LECONS[support]), X = repliques("commun"), E = repliques("e1-l02"), L = [];
  for (const s of R.tons[ton] ?? []) for (const l of R.scenes[s]) L.push({ ...l, de: LECONS[support], scene: s });
  if (support === "lettres" && ton !== "enfant") { const l = R.scenes.e6.find((x) => x.id === "e72"); L.push({ ...l, de: "e1-l02", scene: "e6" }); }
  for (const s of X.tons[ton] ?? []) for (const l of X.scenes[s]) L.push({ ...l, de: "commun", scene: s });
  if (support !== "lettres") for (const [s, M] of Object.entries(E.scenes)) for (const l of M) if (EMPRUNTS[ton].includes(l.id)) L.push({ ...l, de: "e1-l02", scene: s });
  return L;
};

/** Le Mushaf de l'application, verset par verset : { "2:44": "…" }. Et le sommaire : [numéro, nom arabe, nom latin, lieu, nombre de versets]. */
export const mushaf = () => {
  const V = {}; for (const f of readdirSync(join(depot, "web/livres")).filter((x) => x.startsWith("madina15-p")).sort()) for (const page of lis(join(depot, "web/livres", f)).donnees) for (const l of page.split("\n")) if (l.startsWith("T;")) for (const seg of l.split(";").slice(2).join(";").split("¦")) { const [s, v, , ...t] = seg.split(":"), k = `${s}:${v}`; V[k] = V[k] ? `${V[k]} ${t.join(":")}` : t.join(":"); }
  return V;
};
export const sourates = () => lis(join(depot, "web/livres", readdirSync(join(depot, "web/livres")).find((x) => x.startsWith("tanzil-sommaire")))).sourates;
/** Le nom de chaque sourate en lettres latines, comme nos pages l'écrivent : « Ar-Rahmân ». */
const NOMS = { 1: "Al-Fatiha", 3: "Âl 'Imrân", 4: "An-Nisâ'", 5: "Al-Mâ'ida", 10: "Yûnus", 11: "Hûd", 12: "Yûsuf", 14: "Ibrâhîm", 17: "Al-Isrâ'", 21: "Al-Anbiyâ'", 23: "Al-Mu'minûn", 26: "Ash-Shu'arâ'", 29: "Al-'Ankabût", 31: "Luqmân", 34: "Saba'", 36: "Yâ-Sîn", 40: "Ghâfir", 42: "Ash-Shûrâ", 46: "Al-Ahqâf", 51: "Adh-Dhâriyât", 52: "At-Tûr", 56: "Al-Wâqi'a", 57: "Al-Hadîd", 66: "At-Tahrîm", 78: "An-Naba'", 80: "'Abasa", 81: "At-Takwîr", 83: "Al-Mutaffifîn", 92: "Al-Layl", 93: "Ad-Duhâ", 95: "At-Tîn", 96: "Al-'Alaq", 99: "Az-Zalzalah", 100: "Al-'Âdiyât", 103: "Al-'Asr", 105: "Al-Fîl", 106: "Quraysh", 107: "Al-Mâ'ûn" };
export const nomsLatins = () => Object.fromEntries(sourates().map(([n, , nom]) => [n, NOMS[n] ?? nom.replace(/Aa/g, "Â").replace(/aa/g, "â").replace(/ee|ii/g, "î").replace(/oo|uu/g, "û")]));

/** Après l'annonce des « Sourates courtes » : les dix-sept sourates des bases, dans l'ordre où on les apprend. */
const DIX_SEPT = [1, 114, 113, 112, 111, 110, 109, 108, 107, 106, 105, 104, 103, 102, 101, 100, 99];
/** `pages: false` : les livres sans leurs pages, pour les composer (page/composer.mjs). */
export const donnees = ({ pages: avecPages = true } = {}) => {
  const V = mushaf(), noms = sourates(), verset = (s, v) => { const t = V[`${s}:${v}`]; if (!t) throw new Error(`verset ${s}:${v} introuvable`); return t; }, basmala = verset(1, 1);
  const voix = lis(join(racine, "lecons/lecteur-mesures.json")) ?? { paroles: null, coran: {} };
  const imprimes = lis(join(depot, "web/livres", readdirSync(join(depot, "web/livres")).find((x) => x.startsWith("madina15-sommaire")))).sourates; const coran = noms.filter(([n]) => n === 1 || n >= 78).map(([n, nom, , , nb]) => ({ s: n, nom, titre: imprimes[n - 1], basmala: n === 1 ? "" : basmala, v: Array.from({ length: nb }, (_, i) => verset(n, i + 1)), ...(voix.coran[n]?.p ? { pauses: voix.coran[n].p } : {}) }));
  if (coran.length !== 38 || coran.reduce((a, s) => a + s.v.length, 0) !== 571) throw new Error("le Coran aux grands mots n'est pas entier");
  const fatiha = coran[0].v, mot = verset(14, 27).split(" ")[0]; if ([...fatiha.join("")].includes("ث")) throw new Error("la Fatiha contient ث ?");
  // Chaque parole de la prière et des ablutions doit se trouver, au signe près, dans le document validé.
  const doc = readFileSync(join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), "utf8"); let n = 0; for (const [, ar] of readFileSync(join(racine, "moteur/paroles.ts"), "utf8").matchAll(/ar: "([^"]+)"/g)) { n++; if (!doc.includes(ar)) throw new Error("parole absente du document : " + ar); } if (n < 9) throw new Error("paroles manquantes");
  const supports = {}; let muettes = 0;
  for (const [id, nom] of Object.entries(LECONS)) {
    const f = join(racine, "lecons", nom, "mesures.json"), M = existsSync(f) && readFileSync(f, "utf8").trim() ? lis(f) : { tons: {} }; supports[id] = {};
    for (const ton of Object.keys(repliques(nom).tons)) { const L = lignes(id, ton), P = M.tons[ton]?.piste ?? { fichier: "", repliques: {} }; muettes += L.filter((l) => !P.repliques[l.id]).length; supports[id][ton] = { repliques: Object.fromEntries(L.map(({ de, scene, dit, son, ...l }) => [l.id, l])), piste: P, poids: M.tons[ton]?.poids ?? 0 }; }
  }
  const mb = join(racine, "lecons/e1-l02/mesures.json"), bruits = existsSync(mb) ? lis(mb).bruits : null; if (muettes) console.log(`  ${muettes} répliques attendent encore leur voix (elles s'écrivent, en silence)`);
  // Les pages pour la classe : composées par outils/supports-classe/grands_mots.py. Ici, seulement où finissent les lignes ; les mots viennent du Coran ci-dessus.
  const dc = join(racine, "../supports-classe"), par = Object.fromEntries(coran.map((x) => [x.s, x.v.map((v) => v.split(" "))])), tailles = {};
  if (avecPages) for (const age of ["enfants", "adolescents", "adultes"]) {
    const L = lis(join(dc, `livres/grands-mots-${age}.json`)), ou = {};
    for (const [s, , lignes] of L.donnees) for (const l of lignes) for (let k = 0; k < l.length; k += 3) { const [v, a, b] = l.slice(k, k + 3), c = `${s}:${v}`; if (a !== (ou[c] ?? 0) || b <= a || b > par[s][v - 1].length) throw new Error(`page de classe, ${age} : un mot manque ou revient en ${c}`); ou[c] = b; }
    if (coran.some((x) => x.v.some((v, i) => ou[`${x.s}:${i + 1}`] !== v.split(" ").length))) throw new Error(`page de classe, ${age} : il manque un mot`);
    tailles[age] = { debuts: L.debuts, P: L.donnees };
  }
  // Les livres de lecture (outils/supports-classe/lettres.py, voyelles.py, lecture.py et sourates.py) : les lignes, les pages de chaque taille, la place des points et des mots.
  const duMushaf = new Set(Object.values(V).flatMap((t) => t.split(" "))), formes = lis(join(dc, "points.json"));
  // Un verset entier, ou une phrase entière (d'un signe d'arrêt à l'autre) : versets.py l'a noté, on le vérifie ici une seconde fois, autrement. Le reste, ce sont des mots.
  const ARRETS = /[\u06d6\u06d7\u06d8\u06da]/, premier = new Map(); for (const [k, t] of Object.entries(V)) { const M = t.split(" ").filter((m) => m !== "\u06de"); M.forEach((m, i) => premier.set(m, [...(premier.get(m) ?? []), [k, M, i]])); }
  const entiere = (L) => (premier.get(L[0]) ?? []).find(([, M, i]) => L.every((m, k) => M[i + k] === m) && (!i || ARRETS.test(M[i - 1])) && (i + L.length === M.length || ARRETS.test(L.at(-1))))?.[0], notes = lis(join(dc, "livres/morceaux.json")).morceaux, V1 = new Set(Object.values(V).filter((t) => !t.includes(" "))); // V1 : les versets d'un seul mot
  const latins = nomsLatins(), dixSept = DIX_SEPT.map((n) => { const x = coran.find((y) => y.s === n); return [n, x.titre, latins[n], x.v.length]; }), SOURATES = { seance: 0, code: "S", titre: "Les dix-sept sourates", noms: dixSept, lignes: dixSept.map((x) => x[1]) };
  // Une seule écriture des noms, celle du vocabulaire de l'académie : il dit les dix-sept sourates une par une, avec leurs versets. Si notre table s'en écarte, on ne compose pas.
  const vocabulaire = readFileSync(join(depot, ".claude/skills/programme-rewayah/SKILL.md"), "utf8").split("\n").find((l) => l.startsWith("**Les 17 sourates des bases")) ?? ""; for (const [n, , nom, nb] of dixSept) if (!vocabulaire.includes(` ${nom}${n > 1 ? ` (${n})` : ""} ${nb}`)) throw new Error(`« ${nom} » : le vocabulaire de l'académie l'écrit autrement`);
  const lecture = (nom) => {
    const livre = lis(join(dc, `${nom}.json`)), unites = [...(livre.annonce ? [{ seance: -1, lignes: [], ...livre.annonce }, SOURATES] : []), ...livre.unites].map(({ seance, code, titre, court, regle, lettres, colonnes, entete, passages, groupes, sourate, versets, consigne, noms, page, lignes }) => ({ s: seance, code, titre, court, regle, lettres, colonnes, entete, passages, groupes: groupes?.map((g) => [g.de, g.titre, ...(g.regle ? [g.regle] : [])]), sourate, versets, consigne, noms, page, lignes })), pages = {};
    // Une page d'ouverture, d'annonce ou de fin est faite de phrases qui vont à la ligne : jamais devant « : » ou « ? », ni juste après un guillemet.
    const collees = (x) => (typeof x === "string" ? x.replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0") : Array.isArray(x) ? x.map(collees) : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, collees(v)])) : x); for (const u of unites) if (u.page) u.page = collees(u.page);
    // Chaque leçon sait dans quel chapitre elle est : celui de la dernière annonce (`C2`) avant elle.
    let chapitre; for (const u of unites) { if (/^C\d$/.test(u.code)) chapitre = [Number(u.code[1]), u.page.court, u.titre]; if (chapitre) u.chapitre = chapitre; }
    if (avecPages) for (const age of ["enfants", "adolescents", "adultes"]) { const L = lis(join(dc, `livres/${nom}-${age}.json`)); pages[age] = { debuts: L.debuts, P: L.donnees, rangees: L.rangees ?? {}, tailles: L.tailles ?? {}, ...(L.coran ? { coran: L.coran } : {}) }; const lues = L.donnees.flatMap(([s, a, b]) => unites.find((u) => u.s === s).lignes.slice(a - 1, b)); if (L.donnees.some(([s]) => !unites.some((u) => u.s === s)) || unites.some((u) => !L.debuts[u.s]) || lues.join("/") !== unites.flatMap((u) => u.lignes).join("/")) throw new Error(`${nom}, ${age} : une ligne manque, ou n'est pas à sa place`); }
    for (const u of unites) { const P = {}; u.lignes.forEach((l, i) => { const X = l.split(" "); if (X.some((x) => x[0] !== "=")) return; const ref = X.length > 1 || V1.has(X[0].slice(1)) ? entiere(X.map((x) => x.slice(1))) : undefined, note = notes.find((n) => n.livre === nom && n.code === u.code && n.ligne === i + 1); if (Boolean(ref) !== Boolean(note && note.sorte !== "mots")) throw new Error(`${nom}, ${u.code} ligne ${i + 1} : relancer versets.py`); if (ref) P[i + 1] = note.verset; if (ref && note.sorte === "phrase") { if (note.a !== note.sur) throw new Error(`${nom}, ${u.code} ligne ${i + 1} : une phrase qui ne finit pas son verset, la page ne sait pas le dire`); (u.fins ??= []).push(i + 1); } }); if (Object.keys(P).length) u.phrases = P; }
    for (const x of unites.flatMap((u) => [u.page?.signe ?? "", ...u.lignes].flatMap((l) => l.split(" ")))) { if (x[0] === "=" && !duMushaf.has(x.slice(1))) throw new Error(`${nom} : un mot n'est plus dans le Mushaf, ${x}`); }
    return { unites, pages };
  };
  const lettres = lecture("lettres"), voyelles = lecture("voyelles"), suite = lecture("lecture"), courtes = lecture("sourates"), noms3 = Object.fromEntries([...new Set([voyelles, suite, courtes].flatMap((L) => L.unites.flatMap((u) => Object.values(u.phrases ?? {}).map((r) => r.split(":")[0]))))].map((s) => [s, latins[s]]));
  // Où une règle s'entend (outils/supports-classe/regles.py) : [du mot, après tant de lettres, au mot, après tant de lettres]. Dans un verset, le numéro de la règle est devant.
  const ou = lis(join(dc, "livres/marques.json")); courtes.marques = ou.lignes; courtes.duCoran = ou.coran;
  // Le yâ final du Mushaf n'a pas de points, le nôtre en a deux : une phrase le dit (pilote, 24/12/2026) dans chaque partie, là où l'élève voit le premier mot du Mushaf qui finit ainsi. [leçon, ligne]
  const premiere = (L, oui) => { for (const u of L.unites) { const i = u.lignes.findIndex((l, k) => oui(l, u, k + 1)); if (i >= 0 && u.code[0] !== "T") return [u.s, i + 1]; } };
  for (const L of [lettres, voyelles, suite]) L.sansPoints = premiere(L, (l) => l.split(" ").some((x) => x[0] === "=" && /ي\p{M}*$/u.test(x)));
  // Les pages illustrées (outils/supports-classe/illustres.py) : chaque parole doit encore se trouver, au signe près, dans les documents.
  const illustres = lis(join(dc, "illustres.json")), lignesParoles = avecPages ? lis(join(dc, "livres/paroles.json")) : {}, liste = readFileSync(join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md"), "utf8"); for (const [nom, p] of Object.entries(illustres.paroles)) { if (!(nom.startsWith("inv-") ? liste : doc).includes(p.ar)) throw new Error("page illustrée : la parole a changé, " + nom); if (avecPages) p.lignes = lignesParoles[nom]; for (const [age, [, L]] of Object.entries(p.lignes)) if (L.join(" ").replace(/\s+/g, " ") !== p.ar.replaceAll("،", "")) throw new Error(`page illustrée, ${age} : il manque un mot à ${nom}`); }
  const classe = { tailles, illustres: { paroles: illustres.paroles, livres: illustres.livres, unites: illustres.unites }, lettres, voyelles, lecture: suite, sourates: courtes, noms: { ...Object.fromEntries(coran.map((x) => [x.s, latins[x.s]])), ...noms3 }, formes: { points: formes.points, descend: formes.descend, boites: Object.fromEntries(["بَ", "بِ", "بُ", "بًا"].map((x) => [x, formes.boites[x]])) }, ouvertures: lis(join(dc, "ouvertures.json")), ...(lis(join(dc, "passages.json")).rappel ? { rappels: lis(join(dc, "livres/rappels.json")) } : {}) };
  // La structure d'un livre illustré (son ouverture, ses parties, leurs révisions, la pratique) : un fichier par livre, à côté d'illustres.json. Un livre sans fichier est ce qu'il était. Jamais de fin de ligne devant « : » ou « ? », ni juste après un guillemet.
  const insecables = (x) => (typeof x === "string" ? x.replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0") : Array.isArray(x) ? x.map(insecables) : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, insecables(v)])) : x);
  // Les autres langues (moteur/langue.ts) : chaque phrase est rangée sous la française qui tient la même place. L'anglais des livres dessinés est écrit avec eux (anglais.py, les structures) ; le reste, dans mots-en.json et mots-ar.json.
  const nette = (x) => x.replace(/\u00a0/g, " ").trim(), mots = { en: {}, ar: {} }, selon = (x) => x && typeof x === "object" && "tu" in x;
  const anglais = (livre, a, b) => { if (a === undefined || a === null) return; if (selon(a) || selon(b)) { for (const q of ["tu", "vous"]) anglais(livre, selon(a) ? a[q] : a, selon(b) ? b[q] : b); return; } if (typeof a === "string") { if (typeof b !== "string") throw new Error(`${livre} : pas d'anglais pour « ${a} »`); const M = (mots.en[livre] ??= {}), k = nette(a); if (M[k] !== undefined && M[k] !== b) throw new Error(`${livre} : deux anglais pour « ${k} » : « ${M[k]} », « ${b} »`); M[k] = b; return; } for (const k of Object.keys(a)) anglais(livre, a[k], b?.[k]); };
  for (const [n, L] of Object.entries(illustres.livres)) { const E = illustres.en.livres[n]; anglais(n, L.titre, E.titre); L.pages.forEach((p, i) => { const e = { ...p, ...E.pages[i] }; for (const k of ["moment", "geste", "passage", "note"]) if (p[k]) anglais(n, p[k], e[k]); if (p.noteLit) anglais(n, `${p.note} ${p.noteLit}`, `${e.note} ${p.noteLit}`); if (p.parole) { const P = illustres.paroles[p.parole]; anglais(n, P.lit, P.lit); anglais(n, P.fr, illustres.en.paroles[p.parole].sens); } }); }
  illustres.unites.forEach(([nom, latin], i) => { anglais("priere", nom, illustres.en.unites[i]); anglais("priere", latin, latin); });
  classe.illustres.structures = Object.fromEntries(Object.keys(illustres.livres).map((n) => [n, join(dc, `structure-${n}.json`)]).filter(([, f]) => existsSync(f)).map(([n, f]) => { const { quoi, avant, en, ...S } = lis(f); if (en) anglais(n, S.fr, en); return [n, insecables(S)]; }));
  for (const l of ["en", "ar"]) { const { quoi, ...M } = lis(join(dc, `mots-${l}.json`)); for (const [L, P] of Object.entries(M)) for (const [f, x] of Object.entries(P)) { const k = nette(f); if (mots[l][L]?.[k] !== undefined) throw new Error(`mots-${l}.json : « ${k} » est déjà écrit`); (mots[l][L] ??= {})[k] = x; } }
  classe.mots = mots;
  // Le nom de chaque sourate, celui que l'application écrit partout dans cette langue.
  classe.nomsEn = Object.fromEntries(["en", "ar"].map((l) => { const N = lis(join(depot, `assets/i18n/${l}.i18n.json`)).tc.coran.nomsSourates; return [l, Object.fromEntries(Object.entries(latins).map(([n, nom]) => [nom, N[n - 1]]))]; }));
  // Traduction publiée (King Fahd / Montada, quranenc.com, lue le 22/12/2026) : seulement le début du verset.
  const lecteur = { ...voix, sources: lis(join(racine, "lecons/lecteur.json")).sources };
  return { supports, bruits, lecteur, fatiha, mot, verset: { fr: "Allah affermit les croyants par la parole ferme…", ref: "Coran, sourate Ibrâhîm (14), verset 27" }, mots: {}, coran, classe };
};
