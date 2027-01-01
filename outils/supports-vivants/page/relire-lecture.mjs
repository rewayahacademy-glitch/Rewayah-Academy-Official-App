/**
 * « Apprendre à lire », à relire par le directeur (pilote, 24/12/2026, 16 h : « en tête : les quatre titres arabes, les dix petits textes, puis les lignes où figure le Nom d'Allah et les mots seuls dont Allah est
 * le sujet, chaque ligne avec sa page, l'arabe et le sens en français, et pour chacune « Je garde » ou « À changer ». Courte en haut, le détail se déplie »).
 * Le soir même, les neuf noms arabes des règles sont revenus dans le livre : un cinquième titre, le seul que l'élève ne sait pas encore lire.
 *
 * Le 25/12/2026, « Avant la sortie », tout en haut de la page (pilote : « Une seule petite liste, dix minutes au plus au téléphone », puis « juste après les 10 petits textes, nos phrases de deux à quatre mots des
 * leçons, avec le français en face, en un seul bloc et une seule réponse « Tout est bon » (plus « À changer » par phrase) […] Commence par le plus court ») : les quatre titres, les dix textes du plus court au plus long,
 * nos phrases. Les mots seuls et les versets copiés restent plus bas, dans « le reste du livre ». Le livre est sorti le 26/12/2026 avant sa lecture, sur son ordre (« Passe les pages prêtes ») : la page le dit.
 *
 * La liste est A-RELIRE-APPRENDRE-A-LIRE-2026-12-24.md, écrite par `outils/supports-classe/a_relire.py`. Aucun mot arabe n'est écrit ici : chaque ligne de la liste est cherchée dans le livre, à sa page, et dans le
 * Mushaf quand c'est un verset. Une ligne qui n'y est plus arrête la construction.
 */
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const PARTIES = ["lettres", "voyelles", "lecture", "sourates"];
/** Le sens des mots de la leçon 43 (le Nom, avec une petite lettre devant) et de ceux qui étaient déjà dans l'ancien livre : la liste ne le dit pas. */
const NOMS = { "L43:8": "Allah · à Allah", "L43:9": "ô Allah · en Allah, par Allah", "L43:10": "donc Allah · donc à Allah" };
const DEJA = { "L5:4": "il a ouvert", "L5:5": "il a créé", "L5:7": "il a écrit, il a prescrit", "L5:9": "il a promis", "L8:6": "il a entendu", "L8:9": "il a agréé, il est satisfait", "L23:5": "il l'a créé", "L25:9": "Tu as comblé de bienfaits (dit à Allah)", "L32:7": "il a fait descendre", "L35:3": "il aime" };

/**
 * La clé d'une réponse du directeur : ce qu'il lit, l'arabe et son sens ; jamais une place dans une liste, ni un numéro de leçon (pilote, 24/12/2026 : une ligne de plus, et ses remarques glissaient sur d'autres
 * lignes). Un texte qui change a une autre clé : il est de nouveau à relire. Le même texte à deux endroits : le second finit par « -2 ».
 */
export const clefs = () => { const vues = new Map(); return (debut, ...lu) => { const k = `${debut}-${createHash("sha256").update(lu.flat().join("|").replace(/\u0640/g, "").normalize("NFC")).digest("hex").slice(0, 8)}`, n = (vues.get(k) ?? 0) + 1; vues.set(k, n); return n > 1 ? `${k}-${n}` : k; }; };

export function relireLecture({ depot, M, S, fr, h, crayon, clef }) {
  const dc = join(depot, "outils/supports-classe"), lis = (f) => JSON.parse(readFileSync(join(dc, f), "utf8")), refuse = (t) => { throw new Error(`« Apprendre à lire », page de relecture : ${t}`); };
  const doc = readFileSync(join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/A-RELIRE-APPRENDRE-A-LIRE-2026-12-24.md"), "utf8").split("\n"), partie = (titre) => { const i = doc.findIndex((l) => l.startsWith(titre)), j = doc.findIndex((l, k) => k > i && l.startsWith("## ")); if (i < 0) refuse(`la liste n'a plus « ${titre} »`); return doc.slice(i + 1, j < 0 ? undefined : j); };

  // ───────── Le livre des enfants : chaque leçon, ses lignes, et la page de chacune ─────────
  const U = new Map(), DEBUT = {}; let avant = 0;
  for (const p of PARTIES) {
    const D = lis(`livres/${p}-enfants.json`).donnees; DEBUT[p] = avant + 1;
    if (p !== "sourates") lis(`${p}.json`).unites.sort((a, b) => a.seance - b.seance).forEach((u, i) => U.set(u.code, { u, P: D.flatMap(([r, de, a], k) => (r === i + 1 ? [[avant + k + 1, de, a]] : [])) }));
    avant += D.length;
  }
  const nu = (m) => m.normalize("NFD"), clair = (x) => x.replace(/^[=~]/, "").replace(/_/g, " "), unite = (c) => U.get(c) ?? refuse(`leçon absente : ${c}`);
  const mots = (c, i) => unite(c).u.lignes[i - 1]?.split(" ").map(clair) ?? refuse(`${c}, ligne ${i} n'existe plus`), pageDe = (c, i) => (unite(c).P.find(([, de, a]) => de <= i && i <= a) ?? unite(c).P[0])[0];
  const code = (nom, n) => (/^l/i.test(nom) ? "L" : "R") + n, ou = (c, i) => `${c[0] === "L" ? "Leçon" : "Révision"} ${c.slice(1)}, ligne ${i}, page ${pageDe(c, i)}`;
  const { sens } = lis("sens.json"), SENS = new Map(Object.entries(sens).map(([a, f]) => [nu(a), f])), VERSETS = lis("sens-versets.json"), verset = (s, v) => M[`${s}:${v}`].split(" ").filter((x) => x !== "\u06de").join(" ");

  /** De l'arabe, tel qu'il est dans le livre : du Coran dans l'écriture du Mushaf, nos mots dans l'écriture de tous les jours. Plusieurs mots d'une ligne sont séparés par un blanc ; une phrase garde sa virgule. */
  const arabe = (A, coran) => `<p class="ar${coran ? "" : " courant"}" lang="ar">${A.map(h).join(" <i></i>")}</p>`;
  /** Une chose à trancher, d'un toucher. `corps` : ce qu'on lit. */
  const choix = ({ id, dit, lieu, corps, source = "" }) => `<li data-id="${id}" data-mots="${h(dit).replace(/"/g, "&quot;")}" data-ou="${h(lieu)}">${corps}<p class="source">${fr(lieu)}.${source}</p><div class="deux" role="group" aria-label="${h(dit).replace(/"/g, "&quot;")}"><button type="button" aria-pressed="false" data-v="garde">Je garde</button><button type="button" aria-pressed="false" data-v="change">À changer</button></div></li>`;
  const mot = (A, f, coran = true) => `${arabe(A, coran)}<p class="dit">${fr(f)}</p>`, grand = (t) => t[0].toUpperCase() + t.slice(1);

  // 1. Les quatre titres
  const lettresDe = (L) => nu(L.join("")).replace(/[^\u0621-\u064a]/g, "").length, titres = partie("## 1.").map((l) => l.match(/^\| (\d) \| (.+?) \| (.+?) \|$/)).filter(Boolean).map(([, n, ar, f]) => choix({ id: clef("al-titre", ar, f), dit: f, lieu: `${["Première", "Deuxième", "Troisième", "Quatrième"][n - 1]} partie, à partir de la page ${DEBUT[PARTIES[n - 1]]}`, corps: mot([ar], f, false) }));

  /**
   * Les neuf noms arabes des règles, qu'il a validés le 23/12/2026 : chacun à sa place dans le livre, signe pour signe. Un seul arrive avant que l'élève sache le lire (progression.py, `TITRE_SEUL`) : la liste le
   * dit, et il le tranche avec les titres.
   */
  const REGLES = lis("noms-des-regles.json").noms.map(({ nom, francais, ici }) => ({ nom, francais, places: ici.filter(([p]) => p !== "sourates").map(([, c, i]) => { const { u } = unite(c); if ((i ? u.groupes.find((g) => g.de === i) : u)?.regle !== nom) refuse(`« ${francais} » n'est plus à ${c}, ligne ${i}`); return [c, i]; }) }));
  const [, nL, nI, nP, nA, nF] = partie("## 3.").join("\n").match(/^\*\*Un nom de règle, avant que l'élève sache le lire\.\*\* Leçon (\d+), au-dessus de la ligne (\d+) \(page (\d+)\) : ([^,]+), « (.+?) »\. Ce nom porte trois signes que l'élève n'a pas encore appris/m) ?? refuse("le nom que l'élève ne sait pas encore lire n'est plus dans la liste");
  if (REGLES.length !== 9 || !REGLES.some((r) => r.nom === nA && r.francais === nF && r.places.join() === `L${nL},${nI}`) || pageDe(`L${nL}`, +nI) !== +nP) refuse("le nom de la leçon 4 a changé");
  const regle = [choix({ id: clef("al-regle", nA, nF), dit: `Le nom d'une règle : ${nF}`, lieu: `Leçon ${nL}, au-dessus de la ligne ${nI}, page ${nP}`, corps: mot([nA], `Le nom d'une règle : « ${nF} ». Vous l'avez validé. Mais l'élève ne sait pas encore lire trois de ses signes : ici, c'est un titre pour l'enseignant.`, false) })];

  // 2. Les dix petits textes, entiers, phrase par phrase ; le plus court d'abord
  const suite = partie("## 2."), textes = [];
  suite.forEach((l, i) => {
    const m = l.match(/^\*\*Texte à lire : (.+?), « (.+?) »\*\* \(page (\d+)\)$/); if (!m) return;
    const [, ar, f, p] = m, T = [...U.values()].find(({ u }) => u.code[0] === "T" && u.titre === f) ?? refuse(`texte absent : ${f}`), L = []; for (let k = i + 4; /^\| /.test(suite[k] ?? ""); k++) L.push(suite[k].match(/^\| (.+?) \| (.+?) \|$/).slice(1));
    if (clair(T.u.page.arabe) !== ar || T.P[0][0] !== +p || L.length !== T.u.lignes.length || L.some(([a], k) => a !== clair(T.u.lignes[k]))) refuse(`le texte « ${f} » a changé`);
    textes.push([lettresDe(L.map(([a]) => a)), choix({ id: clef("al-texte", ar, f, L.flat()), dit: f, lieu: `Page ${p}`, corps: `<h4><span lang="ar">${h(ar)}</span>${fr(f)}</h4><ol class="recit">${L.map(([a, s]) => `<li>${arabe([a])}<p>${fr(s)}</p></li>`).join("")}</ol>` })]);
  });
  textes.sort(([a], [b]) => a - b);

  // 3. Les lignes où paraît le Nom d'Allah : des versets entiers, ou le Nom seul
  const nom = partie("## 3.").map((l) => l.match(/^- (Leçon|Révision) (\d+), ligne (\d+) \(page (\d+)\) : (?:verset (\d+) : (\d+), entier|le Nom)/)).filter(Boolean).map(([, q, n, i, p, s, v]) => {
    const c = code(q, n), ar = mots(c, +i); if (pageDe(c, +i) !== +p) refuse(`${c}, ligne ${i} n'est plus à la page ${p}`); if (s && ar.join(" ") !== verset(s, v)) refuse(`${c}, ligne ${i} n'est plus le verset ${s}:${v}`);
    const f = s ? VERSETS.versets[`${s}:${v}`] : NOMS[`${c}:${i}`]; if (!f) refuse(`${c}, ligne ${i} n'a pas son sens`);
    return choix({ id: clef("al-nom", ar, f), dit: s ? `${S[s]}, ${s}:${v}` : f, lieu: ou(c, +i), corps: mot(s ? [ar.join(" ")] : ar, s ? grand(f) : f), source: s ? ` ${fr(`${S[s]}, ${v}.`)}` : "" });
  });

  // 4. Les mots seuls dont Allah est le sujet dans le Coran
  const phrase = partie("## 3.").find((l) => l.startsWith("**Des mots seuls dont Allah est le sujet")) ?? refuse("les mots seuls ne sont plus dans la liste");
  const seuls = [...phrase.matchAll(/([^()]*?)\((leçon|révision) (\d+), ligne (\d+)\)/g)].flatMap(([, x, q, n, i]) => {
    const c = code(q, n), A = x.match(/[\u0620-\u06ed]+/g) ?? refuse(`aucun mot à ${c}, ligne ${i}`);
    return A.map((ar) => { if (!mots(c, +i).includes(ar)) refuse(`${ar} n'est plus à ${c}, ligne ${i}`); const f = SENS.get(nu(ar)) ?? DEJA[`${c}:${i}`] ?? refuse(`${ar} n'a pas son sens`); return choix({ id: clef("al-mot", ar, f), dit: f, lieu: ou(c, +i), corps: mot([ar], f) }); });
  });
  if (titres.length !== 4 || regle.length !== 1 || textes.length !== 10 || nom.length !== 10 || seuls.length !== 19) refuse(`${titres.length} titres, ${textes.length} textes, ${nom.length} lignes, ${seuls.length} mots`);

  // ───────── Tout ce que le livre ajoute, chapitre par chapitre : replié ─────────
  const lignes = (c, i, sorte, A, f, d = "") => `<li>${arabe(A, sorte !== "n")}<button type="button" class="signal" aria-pressed="false" data-id="${clef("al-" + sorte, A, f || d)}" data-mots="${h(f || d).replace(/"/g, "&quot;")}" data-ou="${ou(c, i)}" aria-label="À corriger : ${ou(c, i)}">${crayon}</button>${f ? `<p class="porte-m">${fr(f)}</p>` : ""}<p class="source">${fr(`${d ? `${d}. ` : ""}${ou(c, i)}.`)}</p></li>`;
  const chapitres = [], phrases = []; let k = null, genre = "";
  for (const l of suite) {
    const c = l.match(/^### Chapitre (\d) : (.+) \(page (\d+)\)$/); if (c) { chapitres.push((k = { n: +c[1], titre: c[2], page: +c[3], m: [], v: [], n_: [] })); if (pageDe(`C${c[1]}`, 1) !== k.page || unite(`C${c[1]}`).u.titre !== k.titre) refuse(`le chapitre ${c[1]} a changé`); continue; }
    if (l.startsWith("**Des mots du Coran**")) genre = "m"; else if (l.startsWith("**Nos mots et nos phrases**")) genre = "n_"; else if (l.startsWith("**Texte à lire")) genre = "";
    const V = l.match(/^\*\*Des versets entiers, nouveaux dans le livre\*\* : (.+)\.$/);
    if (V) for (const bloc of V[1].split(" ; ")) { const [, q, n] = bloc.match(/^(leçon|révision) (\d+)/); for (const [, i, s, v] of bloc.matchAll(/ligne (\d+) \((\d+) : (\d+)\)/g)) { const x = code(q, n); if (mots(x, +i).join(" ") !== verset(s, v)) refuse(`${x}, ligne ${i} n'est plus le verset ${s}:${v}`); k.v.push(lignes(x, +i, "v", [verset(s, v)], "", `${S[s]}, ${v}`)); } }
    const r = genre && l.match(/^\| (Leçon|Révision) (\d+), ligne (\d+) \| (.+?) \| (.+?) \|$/); if (!r) continue;
    const [, q, n, i, ar, f] = r, x = code(q, n), A = ar.split(" · "), dans = mots(x, +i); if (A.some((a) => !dans.includes(a) && dans.join(" ") !== a)) refuse(`${x}, ligne ${i} : ${ar}`);
    if (genre === "n_" && A.length === 1 && / /.test(A[0])) phrases.push({ c: x, i: +i, ar: A[0], f, id: clef("al-n", A, f) }); else k[genre].push(lignes(x, +i, genre[0], A, f));
  }
  if (chapitres.length !== 7) refuse(`${chapitres.length} chapitres`);
  // 5. Nos phrases, celles que les leçons font lire : un seul bloc, une seule réponse, et « À changer » à côté de chacune. Leçon par leçon, dans l'ordre du livre.
  if (phrases.length !== 44) refuse(`${phrases.length} phrases`);
  const parLecon = [...new Set(phrases.map((x) => x.c))].map((c) => { const L = phrases.filter((x) => x.c === c), P = [...new Set(L.map((x) => pageDe(c, x.i)))]; return `<h4>${fr(`${c[0] === "L" ? "Leçon" : "Révision"} ${c.slice(1)}, page${P.length > 1 ? "s" : ""} ${P.join(" et ")}`)}</h4><ul class="nos">${L.map((x) => `<li>${arabe([x.ar], false)}<p>${fr(x.f)}</p><button type="button" class="signal" aria-pressed="false" data-id="${x.id}" data-mots="${h(x.f).replace(/"/g, "&quot;")}" data-ou="${ou(c, x.i)}" data-nom="À changer" aria-label="À changer : ${h(x.f).replace(/"/g, "&quot;")}">À changer</button></li>`).join("\n")}</ul>`; }).join("\n");
  const bloc44 = `<li data-id="${clef("al-phrases", phrases.map((x) => [x.ar, x.f]))}" data-mots="Nos ${phrases.length} phrases" data-ou="${fr("« Apprendre à lire »")}">${parLecon}<div class="deux un" role="group" aria-label="Nos ${phrases.length} phrases"><button type="button" aria-pressed="false" data-v="garde">Tout est bon</button></div></li>`;
  const combien = (n, un, des) => (n ? [`${n} ${n > 1 ? des : un}`] : []), bloc = (titre, L) => (L.length ? `<h4>${fr(titre)}</h4><ul class="mots">${L.join("\n")}</ul>` : "");
  const chapitre = (c) => `<details class="plie"><summary><b>${fr(`${c.n}. ${c.titre}`)}</b><span>${combien(c.m.length + c.v.length + c.n_.length, "ligne", "lignes")}<em></em></span></summary>${bloc("Des mots du Coran", c.m)}${bloc("Des versets entiers", c.v)}${bloc("Nos mots", c.n_)}</details>`;
  /** Un paragraphe de la liste : son titre en gras, l'arabe dans son écriture. */
  const dire = (l) => { const [, t = "", x] = l.match(/^(?:\*\*(.+?)\*\* ?)?(.*)$/); return `<p>${t ? `<b>${fr(t)}</b> ` : ""}${fr(x).replace(/[\u0620-\u06ed]+(?: [\u0620-\u06ed]+)*/g, '<span class="dedans" lang="ar">$&</span>')}</p>`; };
  const savoir = [...partie("## 3.").filter((l) => /^\*\*(Plus aucun|Des noms ordinaires|Les prénoms|La feuille)/.test(l)), "**Laissé hors du livre.** " + partie("## 4.").filter(Boolean).join(" ")]; if (savoir.length !== 5) refuse("les remarques ont changé");
  const total = chapitres.reduce((a, c) => a + c.m.length + c.v.length + c.n_.length, 0);

  const groupe = (id, titre, phrase1, L) => `<details class="lot" id="${id}"${id === "lire-titres" ? " open" : ""}><summary><b>${fr(titre)}</b><span><em></em></span></summary><p>${fr(phrase1)}</p><ul class="choisir${{ "lire-titres": " deux-c", "lire-textes": " deux-c", "lire-mots": " mots-c", "lire-phrases": " seule" }[id] ?? ""}">${L.join("\n")}</ul><button type="button" class="suite">Je garde tout</button></details>`;
  return {
    regles: REGLES, avant: titres.length + textes.length + 1, phrases: phrases.length, nombre: regle.length + nom.length + seuls.length, total,
    sortie: `<section id="sortie"><h2>${fr("Notre arabe, dans « Apprendre à lire »")}</h2><p>${fr("Le nouveau livre est chez les élèves depuis le 26 décembre. Voici l'arabe que nous avons écrit nous-mêmes : vous ne l'avez pas encore relu. Dix minutes au plus ; chaque réponse est gardée tout de suite. Ce que vous marquez « À changer », nous le corrigeons dans le livre.")}</p>${[
      groupe("lire-titres", "Les quatre titres des parties", "Ils sont écrits en arabe, pas traduits du français. Sont-ils justes et naturels ? Les pages dites ici sont celles du livre des enfants.", titres),
      groupe("lire-textes", "Les dix petits textes", "Du plus court au plus long. Chaque page dit que ce n'est pas du Coran. L'arabe est-il juste et naturel ? Une phrase peut-elle être prise pour du Coran ?", textes.map(([, t]) => t)),
      groupe("lire-phrases", "Nos phrases dans les leçons", "Elles sont courtes, et une seule réponse suffit, tout en bas. Une phrase ne va pas ? Touchez « À\u00a0changer » à côté d'elle.", [bloc44]),
    ].join("\n")}<p class="a-savoir rappel" id="sortie-fin" role="status" hidden></p></section>`,
    html: `<section id="lire"><h2>${fr("« Apprendre à lire », le reste du livre")}</h2><p>${fr("Ce sont surtout des mots et des versets copiés du Mushaf, et comparés signe par signe. Le livre est refait dans l'ordre de Nour\u00a0al-Bayân : une page ne montre jamais un signe que l'élève n'a pas encore appris.")}</p>${[
      groupe("lire-regle", "Le nom d'une règle, un peu tôt", "Peut-il rester à cet endroit ?", regle),
      groupe("lire-nom", "Les dix lignes où paraît le Nom d'Allah", `Il ne paraît pas avant la leçon 43, qui apprend à le lire. Rien n'est ajouté par nous : ce sont des versets entiers, copiés du Mushaf, ou le Nom seul. Le sens des versets est celui de la traduction de ${VERSETS.traduction}.`, nom),
      groupe("lire-mots", "Dix-neuf mots seuls, dont Allah est le sujet dans le Coran", "La page montre le mot seul, à lire, sans dire qui. Aucun n'est un nom d'Allah. Trois reviennent dans une révision. Peut-on les laisser seuls ?", seuls),
    ].join("\n")}<details class="plie" id="lire-tout"><summary><b>Tout ce que le livre ajoute</b><span>${total} lignes, chapitre par chapitre</span></summary><p>${fr("Rien à faire si tout vous va. Un mot, un sens, une phrase vous gêne ? Touchez le crayon")} ${crayon}${fr(". « (de…) » : le mot attend sa suite.")}</p>${chapitres.map(chapitre).join("\n")}<details class="plie"><summary><b>Bon à savoir</b><span>Cinq remarques</span></summary><div class="remarques">${savoir.map(dire).join("")}</div></details></details></section>`,
  };
}
