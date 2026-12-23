/**
 * La page « À relire par le directeur » : chaque texte arabe des trois livres illustrés, dans l'ordre, avec son dessin, sa source, et la question quand il y en a une ; puis, pour les livres de lecture,
 * trois questions, et tous les groupes de mots pris dans un verset, avec le verset autour (pilote, 23/12/2026).
 *   node page/a-relire.mjs <dossier de sortie>
 * Aucun texte arabe n'est écrit ici : tout vient de `outils/supports-classe/illustres.json` (qui copie les documents), de CONTENU-PRIERE-ET-ABLUTIONS.md, des livres de lecture et du Mushaf de l'application ;
 * un texte introuvable arrête la construction.
 */
import { build } from "esbuild";
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { mushaf, sourates } from "./donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [sortie = join(racine, "sortie-relire")] = process.argv.slice(2);
const { paroles: R, livres } = JSON.parse(readFileSync(join(depot, "outils/supports-classe/illustres.json"), "utf8")), contenu = readFileSync(join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), "utf8"), liste = readFileSync(join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md"), "utf8"), references = readFileSync(join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/REFERENCES-LECONS-VIVANTES.md"), "utf8");

// ───────── Les dessins, tels qu'ils sont dans les livres ─────────
const js = await build({ stdin: { contents: 'export { imageDe } from "./moteur/illustre";', resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "esm", platform: "neutral", mainFields: ["module", "main"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) });
const { imageDe } = await import("data:text/javascript;base64," + Buffer.from(js.outputFiles[0].text).toString("base64")), dessin = (n, femme = false) => `<div class="dessin">${imageDe(n, { femme, enfant: true })}</div>`;

// ───────── Les sources ─────────
/** L'adresse entière d'une réponse du cheikh Ibn Baz, telle qu'elle est dans les références, relue à la source. */
const reponse = (n, mots = `réponse ${n}`) => { const m = references.match(new RegExp(`https://binbaz\\.org\\.sa/fatwas/${n}/[^)\\s]+`)); if (!m) throw new Error("adresse absente des références : " + n); return `<a href="${m[0]}">${mots}</a>`; };
const LIVRET = "https://risala.prh.gov.sa/az/contents/106", livret = (p) => `${/[,e]/.test(p) ? "Points" : "Point"} ${p}.`;
const h = (t) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"), fr = (t) => h(t).replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0").replace(/ﷺ/g, '<span class="salla" lang="ar">ﷺ</span>');
/** La virgule n'est pas de la parole : un blanc. */
const arabe = (t) => `<p class="ar" lang="ar">${h(t).replace(/،\s*/g, " <i></i>")}</p>`;
const bloc = (debut) => { const l = contenu.split("\n").find((x) => x.startsWith("> ") && x.replace(/[\u064b-\u0652\u0670]/g, "").startsWith("> " + debut)); if (!l) throw new Error("introuvable dans le document : " + debut); return l.slice(2).trim(); };
const entier = (...noms) => noms.map((n) => R[n].ar).join("، ");

// ───────── Les questions : la première réponse est celle que nous proposons ─────────
const six = bloc("اللهم اغفر لي").split("،").map((x) => x.trim()), sansAlif = [R["tachahhoud-4"].ar.split(" ").find((m) => /^إِلَه/.test(m)), R.basmala.ar.split(" ")[2]], avecAlif = (m) => m.replace("لَه", "لَ\u0670ه").replace("مَن", "مَ\u0670ن"), rabbi = R["inv-19"].ar.split(" ")[0], khubth = liste.match(/<br>ou : ([^|]+?) \|/)[1];
if (six.length !== 6 || sansAlif.some((m) => !m || avecAlif(m) === m) || !/^ر\u0651/.test(rabbi)) throw new Error("un mot des questions a changé");
// Les livres de lecture : les règles qui ont leur nom arabe, et un ya de fin de mot tel que le livre l'écrit.
const dc = join(depot, "outils/supports-classe"), U = ["lettres", "voyelles"].flatMap((l) => JSON.parse(readFileSync(join(dc, `${l}.json`), "utf8")).unites), regles = U.filter((u) => u.regle), finYa = U.find((u) => u.titre?.startsWith("Le ya")).lignes.find((l) => l.startsWith("=")).split(" ").map((x) => x.slice(1));
if (regles.length !== 5 || finYa.some((m) => !/ي$/.test(m))) throw new Error("une règle nommée, ou la ligne du ya, a changé");
const fleche = (a, b) => `<p class="ar" lang="ar">${a}<i></i><span style="font:600 .6em/1 var(--texte)">←</span><i></i>${b}</p>`;
const Q = {
  tawwabin: { q: "Après l'attestation, faut-il enseigner aussi cette parole ?", ar: arabe(bloc("اللهم اجعلني من التوابين")), p: `Le cheikh Ibn Baz conseille de l'ajouter (${reponse(13505)}). Elle n'est pas dans le livre : pour débuter, une seule parole.`, c: ["Plus tard, pour les plus avancés", "Oui, dès le début"] },
  alif: { q: "Ajouter le petit alif sur ces deux mots ?", ar: sansAlif.map((m) => fleche(m, avecAlif(m))).join(""), p: "Notre document les écrit sans ce signe. Il dit au débutant d'allonger la voyelle.", c: ["Oui, l'ajouter", "Non, laisser comme c'est"] },
  six: { q: "Plus tard, l'élève apprend ici six demandes. Dans quel ordre ?", ar: arabe([R.pardon.ar, six[1], six[2], six[5], six[4], six[3]].join("، ")), p: "C'est l'ordre du livret (point 10) : le pardon, la miséricorde, la guidée, la subsistance, la santé, puis « répare ce qui est brisé en moi ». Notre document met ces trois dernières à l'envers.", c: ["L'ordre du livret", "Garder l'ordre de notre document"] },
  precisions: { q: "Écrire deux précisions dans notre document ?", p: "Il oublie de dire « Allâhu akbar », sans lever les mains, avant de s'asseoir pour le tachahhoud. Et il ne dit pas clairement qu'à la dernière assise on dit d'abord le tachahhoud en entier. Les pages du livre le disent déjà.", c: ["Oui, les écrire", "Non"] },
  prie: { q: "« Prie sur Muhammad » : garder cette traduction ?", p: "C'est la plus courante. Certains écrivent « fais l'éloge de Muhammad ».", c: ["Garder « prie sur »", "Écrire « fais l'éloge de »"] },
  salut: { q: "Pour les plus petits : le salut entier, ou seulement « As-salâmu 'alaykum » ?", p: "Les deux sont dans le même hadith (Abû Dâwûd 5195) : dix pour le court, trente pour le salut entier.", c: ["Le salut entier, pour tous", "Le salut court pour les petits"] },
  khubuth: { q: "Deux lectures sont connues. Laquelle enseigner ?", ar: arabe(R["inv-11"].ar.split(" ").slice(-3).join(" ")) + arabe(khubth), p: "La première est chez al-Bukhârî (142), la seconde chez Muslim (375). An-Nawawî dit que les deux sont connues.", c: ["« khubuth », comme sur la page", "« khubth »"] },
  rabbi: { q: "Enlever ce petit signe sur les deux pages « Rabbi » ?", ar: fleche(rabbi, rabbi.replace("\u0651", "")), p: "Dans le Mushaf, il vient du mot d'avant (« wa qur-rabbi »). Quand on dit la parole seule, on ne le prononce pas. Le texte du Mushaf n'est pas touché ailleurs.", c: ["Oui, l'enlever sur ces deux pages", "Non, laisser comme dans le Mushaf"] },
  ordre: { q: "L'ordre des voyelles : garder celui de notre programme ?", p: `D'abord a, i, ou ; puis les voyelles longues ; le soukoun ; les doubles voyelles (an, in, oun) ; la lettre doublée. Dans <a href="https://alkottab.org/ar/noorani-qaida">la Qâ'ida Nûrâniyya</a>, les doubles voyelles viennent juste après a, i, ou.`, c: ["Garder l'ordre du programme", "Faire comme la Nûrâniyya"] },
  ya: { q: "À la fin d'un mot, le ya n'a pas de points, comme dans le Mushaf. C'est bien ainsi ?", ar: arabe(finYa.join("، ")), p: "Seul, dans le livre des lettres, il garde ses deux points. À la fin d'un mot, il les perd.", c: ["Oui, comme dans le Mushaf", "Non, lui mettre ses points dans nos syllabes"] },
  noms: { q: "Cinq règles portent leur nom arabe sur leur page. Ces noms sont-ils justes ?", ar: `<dl class="noms">${regles.map((u) => `<div><dt>${fr(u.titre)}</dt><dd class="ar" lang="ar">${h(u.regle)}</dd></div>`).join("")}</dl>`, p: "Pour la dernière, « chadda » est le nom du signe ; « tachdîd » est le nom de ce qu'on fait : doubler la lettre.", c: ["Oui, tous les cinq", "Écrire « at-tachdîd » pour la dernière"] },
};
const question = (n) => { const { q, ar = "", p, c } = Q[n]; return `<div class="question" id="q-${n}"><p class="q">${fr(q)}</p>${ar}<p class="p">${p.includes("<a") ? p.replace(/ (?=[»?!:;])/g, "\u00a0") : fr(p)}</p><div class="choix">${c.map((t, i) => `<button type="button" aria-pressed="false" data-v="${i ? "autre" : "proposee"}" data-t="${h(t).replace(/"/g, "&quot;")}">${i ? "" : "<small>Nous proposons</small>"}${fr(t)}</button>`).join("")}</div><div class="apres" hidden><button type="button">Question suivante</button></div></div>`; };

// ───────── Un texte ─────────
let n = 0; const vues = new Set();
const CRAYON = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 20l1-4.4L16.2 4.4a1.9 1.9 0 0 1 2.7 0l.7.7a1.9 1.9 0 0 1 0 2.7L8.4 19 4 20zM14 6.6l3.4 3.4"/></svg>';
const texte = ({ id, image, quand, ar, sens, source, questions = [], plus = "" }) => { if (vues.has(id)) throw new Error("deux fois " + id); vues.add(id); if (ar) n++; const q = fr(quand); return `<article class="texte${image ? "" : " nu"}${ar && ar.length > 130 ? " long" : ""}">${image ? dessin(image) : ""}<p class="quand">${q}</p><button type="button" class="signal" aria-pressed="false" data-id="${id}" aria-label="À corriger : ${quand.replace(/"/g, "&quot;")}">${CRAYON}</button>${ar ? arabe(ar) : ""}${sens ? `<p class="sens">${fr(sens)}</p>` : ""}<p class="source">${source}</p>${plus}${questions.map(question).join("")}</article>`; };
const fin = (id, t) => `<div class="fini"><button type="button" aria-pressed="false" data-id="${id}">${t}</button><span hidden>C'est noté.</span></div>`;

const A = livres.ablutions.pages, P = livres.priere.pages, page = (L, parole) => L.find((p) => p.parole === parole), sansFin = (t) => t.replace(/ (Tout bas, )?[Oo]n dit\u00a0?\s?:$/, "").replace(/, et on dit\u00a0?\s?:$/, ".").replace(/\u00a0/g, " ").trim();
const FOIS = { 1: "une fois", 3: "trois fois" }, gestes = A.filter((p) => p.fois).map((p) => `<figure>${dessin(p.dessin)}<figcaption>${{ mains: "Les mains", "bouche-nez": "La bouche et le nez", visage: "Le visage", "bras-droit": "Le bras droit", "bras-gauche": "Le bras gauche", tete: "La tête", oreilles: "Les oreilles", "pied-droit": "Le pied droit", "pied-gauche": "Le pied gauche" }[p.dessin]}<span>${FOIS[p.fois]}</span></figcaption></figure>`).join("");
const ablutions = [
  texte({ id: "a-bismillah", image: "coeur", quand: "Au début. L'intention est dans le cœur : on ne la dit pas.", ar: R.bismillah.ar, sens: R.bismillah.fr + ".", source: `${reponse(2841, "Réponse 2841")} : des paroles seulement au début et à la fin.` }),
  texte({ id: "a-gestes", image: "mains", quand: "Puis les neuf gestes, dans cet ordre. Laver une fois suffit ; trois fois, c'est le plus complet.", source: `${reponse(13505, "Réponse 13505")}. L'eau s'aspire avec la main droite et se rejette avec la gauche : ${reponse(24721)}.`, plus: `<div class="gestes">${gestes}</div>` }),
  texte({ id: "a-attestation", image: "fini", quand: "Quand on a fini.", ar: entier("attestation-1", "attestation-2"), sens: `${R["attestation-1"].fr}, ${R["attestation-2"].fr[0].toLowerCase()}${R["attestation-2"].fr.slice(1)}.`, source: `${reponse(2841, "Réponse 2841")}.`, questions: ["tawwabin"] }),
];
const priere = [
  texte({ id: "p-debout", image: "debout", quand: P[0].geste, source: livret("2") }),
  texte({ id: "p-takbir", image: "leve", quand: "On lève les mains à la hauteur des épaules ou des oreilles. On les lève à quatre moments : au début, en s'inclinant, en se relevant, et en se levant pour la troisième unité.", ar: R.takbir.ar, sens: R.takbir.fr + ".", source: livret("3, 4, 7, 8 et 14") }),
  texte({ id: "p-ouverture", image: "poitrine", quand: "La main droite sur la main gauche, sur la poitrine. Tout bas :", ar: entier("ouverture-1", "ouverture-2"), sens: `${R["ouverture-1"].fr}, ${R["ouverture-2"].fr[0].toLowerCase()}${R["ouverture-2"].fr.slice(1)}.`, source: livret("5 et 6") + " Il en cite deux ; celle-ci est la plus courte." }),
  texte({ id: "p-refuge", image: "poitrine", quand: "Puis, tout bas :", ar: R.refuge.ar, sens: R.refuge.fr + ".", source: livret("6") }),
  texte({ id: "p-basmala", image: "poitrine", quand: "Puis, toujours tout bas :", ar: R.basmala.ar, sens: R.basmala.fr + ".", source: livret("6"), questions: ["alif"] }),
  texte({ id: "p-amin", image: "poitrine", quand: "On récite Al-Fatiha, dans chaque unité. À la fin :", ar: R.amin.ar, sens: R.amin.fr + ".", source: livret("6") }),
  texte({ id: "p-ruku", image: "incline", quand: "On s'incline : le dos droit, la tête au niveau du dos, les mains sur les genoux, doigts écartés. Trois fois :", ar: R.ruku.ar, sens: R.ruku.fr + ".", source: livret("7") }),
  texte({ id: "p-leve", image: "leve", quand: "On se relève en levant les mains. L'imam, et toute personne qui prie seule :", ar: R.leve.ar, sens: R.leve.fr + ".", source: livret("8") }),
  texte({ id: "p-louange", image: "poitrine", quand: "Debout, les mains de nouveau sur la poitrine, tous :", ar: R.louange.ar, sens: R.louange.fr + ".", source: livret("8") }),
  texte({ id: "p-sujud", image: "appuis", quand: "On se prosterne sur sept parties du corps : le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds. Trois fois :", ar: R.sujud.ar, sens: R.sujud.fr + ".", source: livret("9 et 11") }),
  texte({ id: "p-pardon", image: "assise", quand: "Entre les deux prosternations, on s'assoit sur le pied gauche, le pied droit dressé, les mains sur les cuisses.", ar: R.pardon.ar, sens: R.pardon.fr + ".", source: livret("10"), questions: ["six"] }),
  texte({ id: "p-tachahhoud", image: "doigt", quand: "Après la deuxième unité, on s'assoit. La main droite se ferme, sauf l'index, qui montre qu'Allah est unique.", ar: entier("tachahhoud-1", "tachahhoud-2", "tachahhoud-3", "tachahhoud-4"), sens: ["tachahhoud-1", "tachahhoud-2", "tachahhoud-3", "tachahhoud-4"].map((x) => R[x].fr + ".").join(" "), source: livret("13"), questions: ["precisions"] }),
  texte({ id: "p-salat", image: "doigt", quand: "À la dernière assise, après le tachahhoud :", ar: entier("salat-1", "salat-2", "salat-3", "salat-4"), sens: `${R["salat-1"].fr}, ${R["salat-2"].fr[0].toLowerCase()}${R["salat-2"].fr.slice(1)}. ${R["salat-3"].fr}, ${R["salat-4"].fr[0].toLowerCase()}${R["salat-4"].fr.slice(1)}.`, source: livret("13 et 14"), questions: ["prie"] }),
  texte({ id: "p-salut", image: "droite", quand: "On tourne la tête à droite, puis à gauche, en disant chaque fois :", ar: R.salut.ar, sens: R.salut.fr + ".", source: livret("13") }),
];
const sources = Object.fromEntries([...liste.matchAll(/^\| (\d+) \| (.+) \|$/gm)].map((m) => [m[1], m[2].split(" | ").at(-1).trim()]));
/** La référence seule : la citation qui la suit est dans la liste. */
const court = (s) => s.replace(/\*\*/g, "").replace(/ : «[^»]*»/, "").replace(/ : Allah est satisfait.*$/, "").replace(/\.$/, "");
const invocations = livres.invocations.pages.map((p) => { const k = p.parole.slice(4), s = sources[k]; if (!s) throw new Error("source absente : " + k); return texte({ id: p.parole, quand: p.geste.replace(/\u00a0/g, " ").replace(/, on dit :$/, "").replace(/ (dit|lui répond) :$/, " $1"), ar: R[p.parole].ar, sens: R[p.parole].fr.replace(/\u00a0/g, " ") + ".", source: fr(court(s)) + ".", questions: { 4: ["salut"], 11: ["khubuth"], 19: ["rabbi"] }[k] ?? [] }); });
// ───────── Les mots pris dans un verset : ni un verset entier, ni une phrase coupée à un signe d'arrêt (outils/supports-classe/versets.py) ─────────
const M = mushaf(), S = Object.fromEntries(sourates().map(([n, , nom]) => [n, nom.replace(/Aa/g, "Â").replace(/aa/g, "â").replace(/ee|ii/g, "î").replace(/oo|uu/g, "û")])), ARRET = /[\u06d6\u06d7\u06d8\u06da]/, { morceaux } = JSON.parse(readFileSync(join(dc, "livres/morceaux.json"), "utf8")), groupes = new Map(), compte = { verset: 0, phrase: 0 };
const place = (m) => `${m.code[0] === "L" ? "leçon" : "révision"} ${m.code.slice(1)}, ligne ${m.ligne}`, grand = (t) => t[0].toUpperCase() + t.slice(1);
for (const m of morceaux) {
  if (m.sorte !== "mots") { compte[m.sorte]++; continue; }
  const X = M[m.verset].split(" ").filter((x) => x !== "\u06de"), i = m.de - 1, j = m.a, id = `v-${m.verset.replace(":", "-")}-${m.de}-${m.a}`; if (X.slice(i, j).join(" ") !== m.mots) throw new Error("relancer versets.py : " + m.mots);
  if (groupes.has(id)) { groupes.get(id).ou.push(place(m)); continue; }
  // Le verset autour : la phrase, d'un signe d'arrêt à l'autre ; sept mots de chaque côté suffisent, sauf quand un petit mot plus haut a demandé une relecture.
  let a = i, b = j; while (a > 0 && !ARRET.test(X[a - 1])) a--; while (b < X.length && !ARRET.test(X[b - 1])) b++; const A = m.porte ? a : Math.max(a, i - 7), B = m.porte ? b : Math.min(b, j + 7), n = +m.code.slice(1);
  groupes.set(id, { id, mots: m.mots, ou: [place(m)], avant: (A > a ? "… " : "") + X.slice(A, i).join(" "), apres: X.slice(j, B).join(" ") + (B < b ? " …" : ""), ref: `${S[+m.verset.split(":")[0]]}, ${m.verset}`, fin: j === X.length, porte: m.porte, lot: m.porte ? 0 : m.code[0] === "L" ? Math.ceil(n / 2) : n });
}
const lots = [...new Set([...groupes.values()].map((g) => g.lot))].sort((a, b) => a - b), noir = (t) => h(t).replace(/…/g, "<i>…</i>");
const groupe = (g) => `<li><p class="ar" lang="ar">${noir(g.avant)} <b>${h(g.mots)}</b> ${noir(g.apres)}</p><button type="button" class="signal" aria-pressed="false" data-id="${g.id}" data-mots="${h(g.mots)}" data-ou="${g.ou[0]}" aria-label="À corriger : ${g.ou[0]}">${CRAYON}</button>${g.porte ? `<p class="porte-m">${fr(grand(g.porte))}.</p>` : ""}<p class="source">${grand(g.ou.join(", et "))}. ${fr(g.ref)}${g.fin ? ", fin du verset" : ""}.</p></li>`;
const lot = (k, i) => { const G = [...groupes.values()].filter((g) => g.lot === k); return `<details class="lot" id="lot-${k}"${i ? "" : " open"}><summary><b>${k ? `Leçons ${2 * k - 1} et ${2 * k}, révision ${k}` : "À regarder d'abord"}</b><span>${G.length} groupes<em></em></span></summary>${k ? "" : `<p>Ici, un « ne … pas », un « sauf », un « si » ou une question est dans la phrase. Sous chaque groupe : pourquoi nous l'avons gardé.</p>`}<ul class="mots">${G.map(groupe).join("\n")}</ul><button type="button" class="suite" aria-pressed="false" data-id="lot-${k}">${i < lots.length - 1 ? "C'est relu, ouvrir la suite" : "C'est relu"}</button></details>`; };
const lecture = `<section id="mots"><h2>Les lettres et les voyelles</h2><p>Trois questions sur les deux livres de lecture, puis les mots du Coran qu'on y lit.</p>${["ordre", "ya", "noms"].map(question).join("")}<h3>Les mots pris dans un verset</h3><p>${fr(`Dans le livre des voyelles, une phrase entière du Coran est sur un fond violet : ${compte.verset} versets, et ${compte.phrase} phrases coupées à un signe d'arrêt du Mushaf. Le reste, ce sont des mots, écartés, à lire un par un.`)}</p><p>${fr(`Voici les ${groupes.size} groupes de mots pris dans un verset. En noir, ce que l'élève lit ; en gris, le verset autour. Si des mots font dire autre chose au Coran, touchez le crayon.`)}</p>${lots.map(lot).join("\n")}${fin("relu-mots", "J'ai relu les mots du Coran")}</section>`;
const posees = [...ablutions, ...priere, ...invocations, lecture].join("").match(/id="q-[a-z]+"/g).length; if (posees !== Object.keys(Q).length) throw new Error("une question n'est pas posée");

let html = readFileSync(join(ici, "a-relire.html"), "utf8"); const met = (a, b) => { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); };
met("<!--SECTIONS-->", [["Les ablutions", "Deux paroles et neuf gestes. Tout vient des réponses du cheikh Ibn Baz.", ablutions, "relu-ablutions", "J'ai relu les ablutions"], ["La prière",  `Tout vient du <a href="${LIVRET}">livret du cheikh Ibn Baz</a> sur la prière ; le numéro du point est sous chaque texte.`, priere, "relu-priere", "J'ai relu la prière"], ["Les invocations", "Dix-neuf paroles de tous les jours, une par page.", invocations, "relu-invocations", "J'ai relu les invocations"]].map(([t, s, X, id, b]) => `<section id="${id.replace("relu-", "")}"><h2>${t}</h2><p>${s.includes("<a") ? s.replace(/ (?=[»?!:;])/g, "\u00a0") : fr(s)}</p>${X.join("\n")}${fin(id, b)}</section>`).join("\n") + "\n" + lecture); met("<!--TEXTES-->", String(n)); met("<!--GROUPES-->", String(groupes.size)); met("<!--CRAYON-->", CRAYON);
mkdirSync(join(sortie, "polices"), { recursive: true }); for (const f of ["UthmanicHafs-v-3.0.ttf", "UthmanTahaNaskh-Regular.otf"]) copyFileSync(join(depot, "assets/fonts", f), join(sortie, "polices", f)); writeFileSync(join(sortie, "index.html"), html);
console.log("À RELIRE", n, "textes,", Object.keys(Q).length, "questions,", groupes.size, "groupes de mots,", Math.round(html.length / 1024), "Ko");
