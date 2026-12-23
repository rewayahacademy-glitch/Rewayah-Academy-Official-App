/**
 * La page « À relire par le directeur ». En tête, ce qui attend encore : l'adhân, l'iqâma et la prosternation de récitation, qu'il a demandés ; les groupes de mots du livre des voyelles, par paquets de vingt (pilote, 23/12/2026), et les textes ajoutés depuis sa relecture.
 * Puis ce qui est décidé : ses réponses du 23/12/2026, mot pour mot, et celles du pilote, à sa demande (« le reste tu arbitres pour le bien des élèves »). Puis, repliés, tous les textes des trois livres illustrés, chacun avec
 * son dessin et sa source, et le sens en anglais, qui reste fermé dans l'application.
 *   node page/a-relire.mjs <dossier de sortie>
 * Aucun texte arabe n'est écrit ici : tout vient de `outils/supports-classe/illustres.json` (qui copie les documents), de CONTENU-PRIERE-ET-ABLUTIONS.md, des livres de lecture et du Mushaf de l'application ;
 * un texte introuvable arrête la construction.
 */
import { build } from "esbuild";
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { mushaf, nomsLatins } from "./donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [sortie = join(racine, "sortie-relire")] = process.argv.slice(2);
const { paroles: R, livres, attente: AT, en: EN } = JSON.parse(readFileSync(join(depot, "outils/supports-classe/illustres.json"), "utf8")), contenu = readFileSync(join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), "utf8"), liste = readFileSync(join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md"), "utf8"), references = ["REFERENCES-LECONS-VIVANTES", "APPEL-ET-PROSTERNATION"].map((x) => readFileSync(join(depot, `docs/current/SUPPORTS-BIBLIOTHEQUE/${x}.md`), "utf8")).join("\n");

// ───────── Les dessins, tels qu'ils sont dans les livres ─────────
const js = await build({ stdin: { contents: 'export { imageDe } from "./moteur/illustre";', resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "esm", platform: "neutral", mainFields: ["module", "main"], jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) });
const { imageDe } = await import("data:text/javascript;base64," + Buffer.from(js.outputFiles[0].text).toString("base64")), dessin = (n, femme = false) => `<div class="dessin">${imageDe(n, { femme, enfant: true })}</div>`;

// ───────── Les sources ─────────
/** L'adresse entière d'une réponse du cheikh Ibn Baz, telle qu'elle est dans les références, relue à la source. */
const reponse = (n, mots = `réponse ${n}`) => { const m = references.match(new RegExp(`https://binbaz\\.org\\.sa/fatwas/${n}/[^)\\s]+`)); if (!m) throw new Error("adresse absente des références : " + n); return `<a href="${m[0]}">${mots}</a>`; };
const leconAudio = (n, mots = `leçon ${n}`) => { const m = references.match(new RegExp(`https://binbaz\\.org\\.sa/audios/${n}/[^)\\s]+`)); if (!m) throw new Error("leçon absente des références : " + n); return `<a href="${m[0]}">${mots}</a>`; };
const LIVRET = "https://risala.prh.gov.sa/az/contents/106", livret = (p) => `${/[,e]/.test(p) ? "Points" : "Point"} ${p}.`;
const h = (t) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"), fr = (t) => h(t).replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0").replace(/[^\s\u00a0«».,;:()]*[^\s\u00a0«».,;:()]-[^\s\u00a0«».,;:()]+/g, '<span class="uni">$&</span>').replace(/ﷺ/g, '<span class="salla" lang="ar">ﷺ</span>');
/** La virgule n'est pas de la parole : un blanc. */
const arabe = (t) => `<p class="ar" lang="ar">${h(t).replace(/،\s*/g, " <i></i>")}</p>`;
const bloc = (debut) => { const l = contenu.split("\n").find((x) => x.startsWith("> ") && x.replace(/[\u064b-\u0652\u0670]/g, "").startsWith("> " + debut)); if (!l) throw new Error("introuvable dans le document : " + debut); return l.slice(2).trim(); };
const entier = (...noms) => noms.map((n) => R[n].ar).join("، ");

// ───────── Ce qui est décidé : ses mots à lui, puis les décisions du pilote ─────────
const dc = join(depot, "outils/supports-classe"), U = ["lettres", "voyelles", "lecture"].flatMap((l) => JSON.parse(readFileSync(join(dc, `${l}.json`), "utf8")).unites), regles = U.filter((u) => u.regle), finYa = U.find((u) => u.titre?.startsWith("Le ya")).lignes.find((l) => l.startsWith("=")).split(" ").map((x) => x.slice(1));
const allonges = U.find((u) => u.code === "N9").lignes.find((l) => l.startsWith("=")).split(" ").map((x) => x.slice(1)), alifs = [R["tachahhoud-4"].ar.split(" ").find((m) => /^إِلَ\u0670ه/.test(m)), R.basmala.ar.split(" ")[2]], six = contenu.split("\n").find((l) => l.startsWith("> " + R.pardon.ar + "،"))?.slice(2);
if (regles.length !== 9 || finYa.some((m) => !/ي$/.test(m)) || allonges?.length !== 2 || alifs.some((m) => !m?.includes("\u0670")) || six?.split("،").length !== 6 || R["inv-2"].ar.split(" ").length !== 5 || ["inv-18", "inv-19"].some((x) => R[x].ar[1] !== "\u064e" || R[x].ar[2] === "\u0651")) throw new Error("une réponse du directeur n'est plus dans les textes");
/** [le nom, le sujet, la réponse, ce qui est fait, l'arabe] */
const VOUS = [
  ["tawwabin", "Après l'attestation, l'autre parole", "Oui, dès le début", "C'est une page de plus aux ablutions.", R.tawwabin.ar],
  ["oubli", "« Bismillâh », quand on l'a oublié au début", "Votre correction", "La page est changée. C'est le texte d'at-Tirmidhî (1858).", R["inv-2"].ar],
  ["alif", "Le petit alif sur ces deux mots", "Oui, l'ajouter", "Il est partout dans la prière et les ablutions.", alifs.join("، ")],
  ["six", "Les six demandes, entre les deux prosternations", "L'ordre du livret", "Notre document suit cet ordre.", six],
  ["rabbi", "Le petit signe de « Rabbi »", "Oui, l'enlever sur ces deux pages", "Il est enlevé sur ces deux pages, et nulle part ailleurs.", R["inv-19"].ar],
  ["salut", "Le salut, pour les plus petits", "Le salut entier, pour tous", "La page le disait déjà.", R["inv-4"].ar],
  ["khubuth", "Avant d'entrer aux toilettes", "« khubuth », comme sur la page", "La page ne change pas.", R["inv-11"].ar.split(" ").slice(-3).join(" ")],
  ["prie", "« Prie sur Muhammad »", "Garder « prie sur »", "La phrase ne change pas."],
  ["noms", "Les noms arabes des neuf règles", "Oui, tous", "Les pages ne changent pas."],
], PILOTE = [
  ["revision", "La révision des 28 lettres, dès 10 ans", "À la fin de l'étape", "Avant, elle venait quand la classe n'avait pas encore appris toutes les lettres."],
  ["plage", "La page à ouvrir, séance par séance", "Plus tard", "Nous l'écrirons dans le programme quand le livre des voyelles sera relu."],
  ["precisions", "Deux précisions sur la prière", "Écrites", "« Allâhu akbar » avant de s'asseoir pour le tachahhoud ; et, à la dernière assise, le tachahhoud d'abord."],
  ["ordre", "L'ordre des voyelles", "Celui du programme", "Le livre est écrit dans cet ordre."],
  ["ya", "Le ya à la fin d'un mot", "Sans points, comme dans le Mushaf", "Seul, dans le livre des lettres, il garde ses deux points.", finYa.join("، ")],
  ["signes", "Trois ajouts dans « Lire dans le Coran »", "Gardés", "Commencer par un verbe, les dix chiffres arabes, la hamza posée sur une lettre."],
  ["hamza", "Devant une hamza, combien de temps ?", "Quatre", `Cinq est juste aussi ; quatre est la plus connue (<a href="https://turath.io/book/22869?page=241">Hidâyat al-qârî, tome 1, pages 281 et 284</a>).`, allonges.join("، ")],
  ["bayyina", "Al-Bayyina, verset 4", "Laissé entier", "Il tient sur une seule page. Seule une ligne finit avant la fin de la phrase.", mushaf()["98:4"]],
  ["maoun", "Al-Mâ'ûn, verset 7, dans la liste des règles", "Enlevé", "Le mot porte un mim, pas un noun : il était compté par erreur."],
  ["anglais", "Les classes en anglais", "Fermées pour l'instant", "Seul le français s'ouvre. L'anglais attend une relecture."],
];
// ───────── Un texte ─────────
let n = 0; const vues = new Set();
const CRAYON = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 20l1-4.4L16.2 4.4a1.9 1.9 0 0 1 2.7 0l.7.7a1.9 1.9 0 0 1 0 2.7L8.4 19 4 20zM14 6.6l3.4 3.4"/></svg>';
const texte = ({ id, image, quand, ar, sens, source, plus = "" }) => { if (vues.has(id)) throw new Error("deux fois " + id); vues.add(id); if (ar) n++; const q = fr(quand); return `<article class="texte${image ? "" : " nu"}${ar && ar.length > 130 ? " long" : ""}"${ar?.includes("\u06e9") ? " data-sajda" : ""}>${image ? dessin(image) : ""}<p class="quand">${q}</p><button type="button" class="signal" aria-pressed="false" data-id="${id}" aria-label="À corriger : ${quand.replace(/"/g, "&quot;")}">${CRAYON}</button>${ar ? arabe(ar) : ""}${sens ? `<p class="sens">${fr(sens)}</p>` : ""}<p class="source">${source}</p>${plus}</article>`; };
const fin = (id, t) => `<div class="fini"><button type="button" aria-pressed="false" data-id="${id}">${t}</button><span hidden>C'est noté.</span></div>`;

const A = livres.ablutions.pages, P = livres.priere.pages, page = (L, parole) => L.find((p) => p.parole === parole), sansFin = (t) => t.replace(/ (Tout bas, )?[Oo]n dit\u00a0?\s?:$/, "").replace(/, et on dit\u00a0?\s?:$/, ".").replace(/\u00a0/g, " ").trim();
const FOIS = { 1: "une fois", 3: "trois fois" }, gestes = A.filter((p) => p.fois).map((p) => `<figure>${dessin(p.dessin)}<figcaption>${{ mains: "Les mains", "bouche-nez": "La bouche et le nez", visage: "Le visage", "bras-droit": "Le bras droit", "bras-gauche": "Le bras gauche", tete: "La tête", oreilles: "Les oreilles", "pied-droit": "Le pied droit", "pied-gauche": "Le pied gauche" }[p.dessin]}<span>${FOIS[p.fois]}</span></figcaption></figure>`).join("");
const ablutions = [
  texte({ id: "a-bismillah", image: "coeur", quand: "Au début. On fait l'intention dans son cœur, sans la dire.", ar: R.bismillah.ar, sens: R.bismillah.fr + ".", source: `${reponse(2841, "Réponse 2841")} : des paroles seulement au début et à la fin.` }),
  texte({ id: "a-gestes", image: "mains", quand: "Puis les neuf gestes, dans cet ordre. Laver une fois suffit, si l'eau a touché toute la partie ; trois fois, c'est le plus complet.", source: `${reponse(13505, "Réponse 13505")}. Toutes les ablutions : ${reponse(4021)}. L'eau s'aspire avec la main droite et se rejette avec la gauche : ${reponse(24721)}.`, plus: `<div class="gestes">${gestes}</div>` }),
  texte({ id: "a-attestation", image: "fini", quand: "Quand on a fini.", ar: entier("attestation-1", "attestation-2"), sens: `${R["attestation-1"].fr}, ${R["attestation-2"].fr[0].toLowerCase()}${R["attestation-2"].fr.slice(1)}.`, source: `${reponse(2841, "Réponse 2841")}.` }),
  texte({ id: "a-tawwabin", image: "fini", quand: "Puis, dès le début (votre réponse du 23 décembre).", ar: R.tawwabin.ar, sens: R.tawwabin.fr + ".", source: `${reponse(13505, "Réponse 13505")} : le cheikh Ibn Baz conseille de l'ajouter. At-Tirmidhî 55, authentique (al-Albânî).` }),
];
const priere = [
  texte({ id: "p-debout", image: "debout", quand: P[0].geste, source: livret("2") }),
  texte({ id: "p-takbir", image: "leve", quand: "On lève les mains à la hauteur des épaules ou des oreilles. On les lève à quatre moments : au début, en s'inclinant, en se relevant, et en se levant pour la troisième unité.", ar: R.takbir.ar, sens: R.takbir.fr + ".", source: livret("3, 4, 7, 8 et 14") }),
  texte({ id: "p-ouverture", image: "poitrine", quand: "La main droite sur la main gauche, sur la poitrine. Tout bas :", ar: entier("ouverture-1", "ouverture-2"), sens: `${R["ouverture-1"].fr}, ${R["ouverture-2"].fr[0].toLowerCase()}${R["ouverture-2"].fr.slice(1)}.`, source: livret("5 et 6") + " Il en cite deux ; celle-ci est la plus courte." }),
  texte({ id: "p-refuge", image: "poitrine", quand: "Puis, tout bas :", ar: R.refuge.ar, sens: R.refuge.fr + ".", source: livret("6") }),
  texte({ id: "p-basmala", image: "poitrine", quand: "Puis, toujours tout bas :", ar: R.basmala.ar, sens: R.basmala.fr + ".", source: livret("6") }),
  texte({ id: "p-amin", image: "poitrine", quand: "On récite Al-Fatiha, dans chaque unité. Quand on l'a finie, à voix haute si l'on récite à voix haute, sinon tout bas :", ar: R.amin.ar, sens: R.amin.fr + ".", source: livret("6") }),
  texte({ id: "p-ruku", image: "incline", quand: "On s'incline : le dos droit, la tête au niveau du dos, les mains sur les genoux, doigts écartés. Trois fois :", ar: R.ruku.ar, sens: R.ruku.fr + ".", source: livret("7") }),
  texte({ id: "p-leve", image: "leve", quand: "On se relève en levant les mains. L'imam, et toute personne qui prie seule :", ar: R.leve.ar, sens: R.leve.fr + ".", source: livret("8") }),
  texte({ id: "p-louange", image: "poitrine", quand: "Debout, les mains de nouveau sur la poitrine, tous :", ar: R.louange.ar, sens: R.louange.fr + ".", source: livret("8") }),
  texte({ id: "p-sujud", image: "appuis", quand: "On se prosterne sur sept parties du corps : le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds. Trois fois :", ar: R.sujud.ar, sens: R.sujud.fr + ".", source: livret("9 et 11") }),
  texte({ id: "p-pardon", image: "assise", quand: "Entre les deux prosternations, on s'assoit sur le pied gauche, le pied droit dressé, les mains sur les cuisses.", ar: R.pardon.ar, sens: R.pardon.fr + ".", source: livret("10") }),
  texte({ id: "p-tachahhoud", image: "doigt", quand: "Après la deuxième unité, on s'assoit. La main droite se ferme, sauf l'index, qui montre qu'Allah est unique.", ar: entier("tachahhoud-1", "tachahhoud-2", "tachahhoud-3", "tachahhoud-4"), sens: ["tachahhoud-1", "tachahhoud-2", "tachahhoud-3", "tachahhoud-4"].map((x) => R[x].fr + ".").join(" "), source: livret("13") }),
  texte({ id: "p-salat", image: "doigt", quand: "À la dernière assise, après le tachahhoud :", ar: entier("salat-1", "salat-2", "salat-3", "salat-4"), sens: `${R["salat-1"].fr}, ${R["salat-2"].fr[0].toLowerCase()}${R["salat-2"].fr.slice(1)}. ${R["salat-3"].fr}, ${R["salat-4"].fr[0].toLowerCase()}${R["salat-4"].fr.slice(1)}.`, source: livret("13 et 14") }),
  texte({ id: "p-salut", image: "droite", quand: "On tourne la tête à droite, puis à gauche, en disant chaque fois :", ar: R.salut.ar, sens: R.salut.fr + ".", source: livret("13") }),
];
const sources = Object.fromEntries([...liste.matchAll(/^\| (\d+) \| (.+) \|$/gm)].map((m) => [m[1], m[2].split(" | ").at(-1).trim()]));
/** La référence seule : la citation qui la suit est dans la liste. */
const court = (s) => s.replace(/\*\*/g, "").replace(/\. À une femme : .*$/, "").replace(/ : «[^»]*»/, "").replace(/ : Allah est satisfait.*$/, "").replace(/\.$/, "");
const invocations = livres.invocations.pages.map((p) => { const k = p.parole.slice(4), s = sources[k]; if (!s) throw new Error("source absente : " + k); return texte({ id: p.parole, quand: p.geste.replace(/\u00a0/g, " ").replace(/, on dit :$/, "").replace(/ :$/, ""), ar: R[p.parole].ar, sens: R[p.parole].fr.replace(/\u00a0/g, " ") + ".", source: fr(court(s)) + "." }); });
// ───────── Les mots pris dans un verset : ni un verset entier, ni une phrase coupée à un signe d'arrêt (outils/supports-classe/versets.py) ─────────
const M = mushaf(), S = nomsLatins(), ARRET = /[\u06d6\u06d7\u06d8\u06da]/, { morceaux } = JSON.parse(readFileSync(join(dc, "livres/morceaux.json"), "utf8")), groupes = new Map(), compte = { voyelles: { verset: 0, phrase: 0 }, lecture: { verset: 0, phrase: 0 } };
const place = (m) => `${m.code[0] === "L" ? "leçon" : "révision"} ${m.code.slice(1)}, ligne ${m.ligne}`, grand = (t) => t[0].toUpperCase() + t.slice(1);
for (const m of morceaux) {
  if (m.sorte !== "mots") { compte[m.livre][m.sorte]++; continue; }
  if (m.livre !== "voyelles") throw new Error("un groupe de mots dans un autre livre : ranger les lots par livre");
  const X = M[m.verset].split(" ").filter((x) => x !== "\u06de"), i = m.de - 1, j = m.a, id = `v-${m.verset.replace(":", "-")}-${m.de}-${m.a}`; if (X.slice(i, j).join(" ") !== m.mots) throw new Error("relancer versets.py : " + m.mots);
  if (groupes.has(id)) { groupes.get(id).ou.push(place(m)); continue; }
  // Le verset autour : la phrase, d'un signe d'arrêt à l'autre ; sept mots de chaque côté suffisent, sauf quand un petit mot plus haut a demandé une relecture.
  let a = i, b = j; while (a > 0 && !ARRET.test(X[a - 1])) a--; while (b < X.length && !ARRET.test(X[b - 1])) b++; const A = m.porte ? a : Math.max(a, i - 7), B = m.porte ? b : Math.min(b, j + 7), n = +m.code.slice(1);
  groupes.set(id, { id, mots: m.mots, ou: [place(m)], avant: (A > a ? "… " : "") + X.slice(A, i).join(" "), apres: X.slice(j, B).join(" ") + (B < b ? " …" : ""), ref: `${S[+m.verset.split(":")[0]]}, ${m.verset}`, fin: j === X.length, porte: m.porte, lot: m.porte ? 0 : m.code[0] === "L" ? Math.ceil(n / 2) : n });
}
const noir = (t) => h(t).replace(/…/g, "<i>…</i>");
const groupe = (g) => `<li><p class="ar" lang="ar">${noir(g.avant)} <b>${h(g.mots)}</b> ${noir(g.apres)}</p><button type="button" class="signal" aria-pressed="false" data-id="${g.id}" data-mots="${h(g.mots)}" data-ou="${g.ou[0]}" aria-label="À corriger : ${g.ou[0]}">${CRAYON}</button>${g.porte ? `<p class="porte-m">${fr(grand(g.porte))}.</p>` : ""}<p class="source">${grand(g.ou.join(", et "))}. ${fr(g.ref)}${g.fin ? ", fin du verset" : ""}.</p></li>`;
/** Ce qu'il a déjà relu le 23/12/2026 : les groupes « à regarder d'abord » (lot 0), et ceux des leçons 9 et 10 et de la révision 5 (lot 5). Le reste, par paquets de vingt, dans l'ordre du livre. */
const RELUS = [0, 5], G = [...groupes.values()], relus = G.filter((g) => RELUS.includes(g.lot)), reste = G.filter((g) => !RELUS.includes(g.lot)), PAR = 20, paquets = Array.from({ length: Math.ceil(reste.length / PAR) }, (_, i) => reste.slice(i * PAR, (i + 1) * PAR));
const paquet = (X, i) => `<details class="lot" id="paquet-${i + 1}" data-n="${X.length}"${i ? "" : " open"}><summary><b>${i * PAR + 1} à ${i * PAR + X.length}</b><span>${X.length} groupes<em></em></span></summary><ul class="mots">${X.map(groupe).join("\n")}</ul><button type="button" class="suite" aria-pressed="false" data-id="paquet-${i + 1}">${i < paquets.length - 1 ? "C'est relu, ouvrir la suite" : "C'est relu"}</button></details>`;
const lecture = `<section id="mots"><h2>Les mots du livre des voyelles</h2><p>${fr(`${reste.length} groupes de deux ou trois mots, pris dans un verset. En noir, ce que l'élève lit ; en gris, le verset autour. Ces mots font dire autre chose au Coran ? Touchez le crayon`)} ${CRAYON} ${fr("et dites pourquoi. Sinon, ne touchez rien.")}</p><p>${fr("Le livre des voyelles s'ouvre aux élèves quand ils sont relus.")}</p>${paquets.map(paquet).join("\n")}<details class="plie"><summary><b>Déjà relus</b><span>${relus.length} groupes</span></summary><ul class="mots">${relus.map(groupe).join("\n")}</ul></details></section>`;
// ───────── Ce qui est nouveau depuis sa relecture ─────────
const COMITE = liste.match(/\[fatwa 15503\]\((\S+)\)/)[1], dite = (k) => livres.invocations.pages.find((p) => p.parole === `inv-${k}`).noteAr;
const nouveau = `<section id="nouveau"><h2>Deux paroles dites à une femme</h2><p>${fr("Vos pages les écrivaient seulement en lettres latines. Les voici en arabe, sous l'autre forme. Une seule voyelle change.")}</p>${[
  texte({ id: "femme-6", quand: "Une femme ou une fille éternue, et dit « Al-hamdu lillâh ». On lui répond", ar: dite(6), sens: "Qu'Allah te fasse miséricorde.", source: `On répond à la femme comme à l'homme : <a href="${COMITE}">Comité permanent présidé par le cheikh Ibn Baz, fatwa 15503</a>. La forme : Abû Dâwûd 317, authentique (al-Albânî).` }),
  texte({ id: "femme-8", quand: "Pour remercier une femme ou une fille", ar: dite(8), sens: "Qu'Allah te récompense en bien.", source: "Dit à 'Â'icha : al-Bukhârî 3773." }),
].join("\n")}${fin("relu-femme", "J'ai relu ces deux paroles")}</section>`;
/** Les ablutions, comparées à leurs sources par un second agent (pilote, 23/12/2026) : trois ajouts, et une question. */
const ajout = (k) => { const p = livres.ablutions.pages.find((x) => (k === "coeur" ? x.note : x.dessin === k)); return (k === "coeur" ? p.note : p.geste).replace(/\u00a0/g, " "); }, latin = R["attestation-1"].lit.split(" ").slice(0, 4).join(" "); if (!/ an lâ /.test(` ${latin} `) || !/ an lâ /.test(` ${R["tachahhoud-4"].lit} `)) throw new Error("l'attestation en lettres latines a changé : revoir la question");
const ablutionsPlus = `<section id="ablutions-plus"><h2>Les ablutions : trois ajouts</h2><p>${fr("Un second agent a comparé tout le livre aux réponses du cheikh Ibn Baz. L'arabe, les gestes, l'ordre et les nombres sont justes. Il manquait trois choses que le cheikh rend obligatoires. Elles sont maintenant dans le livre.")}</p>${[
  texte({ id: "ab-peau", image: "coeur", quand: ajout("coeur"), source: `C'est une condition des ablutions : <a href="https://turath.io/book/293?page=17">Les leçons importantes pour tous, page 19</a>. Le vernis : ${reponse(3611)}. La colle : ${reponse(8638)}.` }),
  texte({ id: "ab-talon", image: "pied-droit", quand: ajout("pied-droit") + " Et à la fin du livre : laver une fois suffit, si l'eau a touché toute la partie.", source: `Toute la partie : ${reponse(4021)}. Le talon : ${leconAudio(318)}.` }),
  texte({ id: "ab-tete", image: "tete", quand: ajout("tete"), source: `Toute la tête : ${reponse(16721)}. Pas le cou : ${reponse(7033)}.` }),
].join("\n")}${fin("relu-ajouts", "J'ai relu ces trois ajouts")}<div class="question" id="al-la"><h3>${fr("Une question : comment écrire ces mots en lettres latines ?")}</h3>${arabe(R["attestation-1"].ar.split(" ").slice(0, 4).join(" "))}<p>${fr("L'arabe ne change pas. Quand on parle, le « n » se fond dans le « l ». Nos lettres latines suivent l'oreille partout, sauf ici : dans Les ablutions, dans l'adhân, et dans La prière, que vous avez relue.")}</p><div class="choix-q" role="group" aria-label="Comment écrire ces mots">${[["al", "Comme on l'entend", latin.replace(" an lâ", " al-lâ")], ["an", "Comme aujourd'hui", latin]].map(([v, t, x]) => `<button type="button" aria-pressed="false" data-q="q-al-la" data-v="${v}"><b>${h(x)}</b><span>${fr(t)}</span></button>`).join("")}</div><p class="source">${`Le cheikh Ibn Baz dit le premier : ${reponse(2557, "réponses 2557")} et ${reponse(2329, "2329")} ; dans l'adhân, ${reponse(20400)}. C'est aussi ce que nous proposons. Rien ne change avant votre réponse.`}</p></div></section>`;
// ───────── L'adhân, l'iqâma, la prosternation de récitation : demandés par le directeur, écrits avec leurs sources (APPEL-ET-PROSTERNATION.md). Rien n'entre dans un livre avant sa relecture. ─────────
const RA = { ...R, ...AT.paroles }, NOMBRE = ["", "une fois", "deux fois", "trois fois", "quatre fois"], suite = (L) => `<ul class="phrases">${L.map(([n, k]) => `<li><span>${NOMBRE[k]}</span><b class="ar" lang="ar">${h(RA[n].ar)}</b></li>`).join("")}</ul>`, total = (L) => L.reduce((a, [, k]) => a + k, 0), S1 = nomsLatins();
if (total(AT.adhan) !== 15 || total(AT.iqama) !== 11 || AT.versets.length !== 15 || !mushaf()["96:19"].includes("\u06e9")) throw new Error("l'adhân, l'iqâma ou les quinze versets ont changé");
const attendue = (k) => AT.pages.find((p) => p.geste.replace(/\u00a0/g, " ").startsWith(k)) ?? (() => { throw new Error("page absente : " + k); })(), dit = (k) => attendue(k).geste.replace(/\u00a0/g, " "), versets15 = [...AT.versets.reduce((m, [s, a]) => m.set(s, [...(m.get(s) ?? []), a]), new Map())].map(([s, A]) => `${S1[s]} ${A.join(" et ")}`).join(", ");
/** Un point religieux que ses mots ne tranchent pas (pilote, 23/12/2026, 22 h 47) : rien n'est figé avant sa réponse. */
const femmeAdhan = `<div class="question" id="adhan-femme"><h3>${fr("Une question : que montrer aux filles et aux femmes ?")}</h3><p>${fr("Le cheikh Ibn Baz dit que ni l'adhân ni l'iqâma ne sont pour les femmes : elles prient sans l'un ni l'autre. Et elles répondent au muezzin, comme les hommes.")}</p><div class="choix-q images" role="group" aria-label="Que montrer aux filles et aux femmes">${[["mosquee", "minaret", "Une mosquée, et ce qu'elles répondent", "C'est ce que nous proposons. La page dit aussi : ce sont les hommes qui font l'adhân."], ["meme", "appel", "Les mêmes pages que les garçons et les hommes", "Les deux doigts dans les oreilles, la tête qui tourne."]].map(([v, d, x, s]) => `<button type="button" aria-pressed="false" data-q="q-adhan-femme" data-v="${v}">${dessin(d)}<b>${fr(x)}</b><span>${fr(s)}</span></button>`).join("")}</div><p class="source">Ni adhân ni iqâma : ${reponse(3933)}. Elles répondent : ${leconAudio(1872)}. Rien n'est figé avant votre réponse.</p></div>`;
const appel = `<section id="appel"><h2>${fr("L'adhân, l'iqâma, la prosternation")}</h2><p>${fr("Vous les avez demandés. Ils ne sont dans aucun livre avant votre relecture ; ils iront ensuite à la fin de « La prière ».")}</p><h3>L'adhân</h3>${[
  texte({ id: "ad-tout", image: "appel", quand: "Debout, face à la qibla, un doigt dans chaque oreille, à voix haute. On s'arrête après chaque phrase. Loin d'une mosquée, on le fait chez soi, même seul.", source: `Les quinze phrases : ${reponse(12155)}. Debout, les doigts dans les oreilles : ${leconAudio(1870)}. La qibla : ${reponse(11529)}. Chez soi : ${reponse(20399)}.`, plus: suite(AT.adhan) }),
  texte({ id: "ad-tete", image: "appel-droite", quand: "On tourne la tête à droite pour « Hayya 'ala-s-salâh », puis à gauche pour « Hayya 'ala-l-falâh ». Le corps ne bouge pas.", source: `${reponse(24785, "Réponse 24785")}, ${leconAudio(1870)}.` }),
  texte({ id: "ad-aube", image: "appel", quand: "À l'aube seulement, après ces deux phrases, on ajoute deux fois :", ar: RA.aube.ar, sens: RA.aube.fr + ".", source: `${reponse(3914, "Réponse 3914")}. Dans l'adhân fait après l'aube : ${reponse(7775)}.` }),
  texte({ id: "ad-repondre", image: "ecoute", quand: "Quand on l'entend, on répète chaque phrase. Mais après les deux « hayya », on dit :", ar: RA.hawla.ar, sens: RA.hawla.fr + ".", source: `${reponse(16682, "Réponse 16682")}.` }),
  texte({ id: "ad-apres", image: "ecoute", quand: "Quand il est fini, on prie sur le Prophète ﷺ, comme à la dernière assise de la prière. Puis on dit :", ar: `${RA["apres-1"].ar}، ${RA["apres-2"].ar}`, sens: `${RA["apres-1"].fr}, ${RA["apres-2"].fr[0].toLowerCase()}${RA["apres-2"].fr.slice(1)}. Al-wasîla et al-fadîla : un très haut degré, au Paradis.`, source: `Al-Bukhârî 614 ; ${reponse(12155, "réponses 12155")} et ${reponse(16682, "16682")}. Le degré : ${leconAudio(1872)}.` }),
].join("\n")}<h3>L'iqâma</h3>${[
  texte({ id: "iq-tout", image: "debout", quand: dit("L'iqâma annonce") + " Quand on l'entend, on répète.", source: `Les onze phrases : ${reponse(13687)}. Plus vite : ${leconAudio(1870)}. Debout : ${reponse(23717)}. Répéter : ${reponse(22499)}.`, plus: suite(AT.iqama) }),
].join("\n")}${femmeAdhan}<p class="a-savoir">${fr("Une chose que nous n'avons pas trouvée chez le cheikh Ibn Baz : un élève qui s'exerce à l'adhân en dehors de l'heure de la prière. La feuille de l'enseignant dit : on l'apprend phrase par phrase, à voix normale.")}</p>${fin("relu-adhan", "J'ai relu l'adhân et l'iqâma")}<h3>${fr("La prosternation de récitation")}</h3>${[
  texte({ id: "st-signe", image: "lecteur", quand: dit("Dans quinze versets"), ar: mushaf()["96:19"], source: `Al-'Alaq, 19. Les quinze versets : ${reponse(19855)}. Écouter : ${leconAudio(3840)}.`, plus: `<p class="versets">${fr(versets15)}.</p>` }),
  texte({ id: "st-sujud", image: "prosterne", quand: "Assis ou debout, là où l'on est, on dit « Allâhu akbar » et on se prosterne une seule fois. On dit trois fois, et une fois suffit :", ar: RA.sujud.ar, sens: RA.sujud.fr + ".", source: `${reponse(18573, "Réponses 18573")}, ${reponse(15006, "15006")}, ${reponse(16575, "16575")} et ${reponse(22616, "22616")}.` }),
  texte({ id: "st-releve", image: "lecteur", quand: `${dit("On se relève sans rien dire")} ${attendue("On se relève sans rien dire").note.replace(/\u00a0/g, " ")}`, source: `${reponse(15006, "Réponse 15006")}.` }),
  texte({ id: "st-sunna", image: "lecteur", quand: `${dit("C'est une sunna")} Pour une femme ou une fille : c'est mieux aussi avec son voile.`, source: `Une sunna : ${reponse(4644)}. Les ablutions, la qibla : ${reponse(10609)}. Le voile : ${reponse(12420, "réponses 12420")} et ${reponse(16954, "16954")}.` }),
].join("\n")}${fin("relu-tilawa", "J'ai relu la prosternation")}</section>`;
// ───────── Les classes en anglais : le sens de chaque parole (outils/supports-classe/anglais.py). Une même parole n'est relue qu'une fois ; une parole coupée en plusieurs pages se relit entière. ─────────
const sensEn = new Map(), entiers = { attestation: 2, ouverture: 2, tachahhoud: 4, salat: 4 };
for (const nom of Object.keys(R)) {
  const [base, k] = nom.split("-"), entiere = !nom.startsWith("inv-") && entiers[base]; if (entiere && k !== "1") continue;
  const noms = entiere ? Array.from({ length: entiers[base] }, (_, i) => `${base}-${i + 1}`) : [nom], ar = noms.map((x) => R[x].ar).join("، "), S = noms.map((x) => EN.paroles[x]), phrase = S.reduce((a, x, i) => (i ? a + (/^(And I|As|Exalted)\b/.test(x.sens) ? `, ${x.sens[0].toLowerCase()}${x.sens.slice(1)}` : `. ${x.sens}`) : x.sens), "") + ".";
  const cle = `${ar.normalize("NFC").replace(/[،\s]+/g, " ")}|${phrase}`, deja = sensEn.get(cle), sources = [...(deja?.sources ?? []), ...S.flatMap((x) => x.sources)]; // NFC : la même parole, ses voyelles tapées dans un autre ordre
  sensEn.set(cle, { id: `en-${entiere ? base : nom}`, ar, phrase, ecarts: S.map((x) => x.ecart).filter(Boolean), ...deja, sources: [...new Map(sources.map((x) => [x.join(" "), x])).values()] });
}
/** Les sources d'une phrase ; un même livre n'est cité qu'une fois, avec tous ses numéros. */
const citer = (S) => { const G = new Map(); for (const [n, u] of S) { const m = n.match(/^(.*) (chapitre|point) (\d+)$/), k = m ? m[1] : n; if (!G.has(k)) G.set(k, { u, m, N: [] }); if (m) G.get(k).N.push(+m[3]); } return [...G].map(([k, { u, m, N }]) => { N.sort((a, b) => a - b); return `<a href="${u}">${fr(m ? `${k} ${m[2]}${N.length > 1 ? "s" : ""} ${N.length > 1 ? `${N.slice(0, -1).join(", ")} et ${N.at(-1)}` : N[0]}` : k)}</a>`; }).join(" ; "); };
const attr = (x) => h(x).replace(/"/g, "&quot;"), ligneEn = ({ id, ar, phrase, sources: s, ecarts }) => `<li><p class="ar" lang="ar">${h(ar).replace(/،\s*/g, " <i></i>")}</p><button type="button" class="signal" aria-pressed="false" data-id="${id}" data-mots="${attr(phrase)}" data-ou="en anglais" aria-label="À corriger : ${attr(phrase)}">${CRAYON}</button><p class="en" lang="en">${h(phrase)}</p><p class="source">${citer(s)}.</p>${ecarts.map((e) => `<p class="porte-m">${fr(e)}</p>`).join("")}</li>`;
// ───────── Les décisions ─────────
const decision = (qui) => ([nom, sujet, rep, fait, ar]) => `<li>${ar ? `<p class="ar" lang="ar">${h(ar).replace(/،\s*/g, " <i></i>")}</p>` : ""}<p class="sujet">${fr(sujet)}</p><button type="button" class="signal" aria-pressed="false" data-id="d-${nom}" data-mots="${attr(sujet)}" data-ou="${qui}" aria-label="À changer : ${attr(sujet)}">${CRAYON}</button><p class="rep">${fr(rep)}</p><p class="source">${fait.includes("<a") ? fait.replace(/ (?=[»?!:;])/g, "\u00a0") : fr(fait)}</p></li>`;
const decisions = `<section id="decide"><h2>Ce qui est décidé</h2><p>${fr("C'est appliqué. Une décision ne vous va pas ? Touchez le crayon, et dites ce que vous voulez.")}</p><h3>Vos réponses du 23 décembre</h3><ul class="decisions">${VOUS.map(decision("sa réponse")).join("\n")}</ul><h3>Ce que le pilote a tranché, à votre demande</h3><ul class="decisions">${PILOTE.map(decision("décision du pilote")).join("\n")}</ul></section>`;
/** Un livre illustré, replié : tous ses textes, avec leurs sources. */
const livre = (titre, etat, phrase, X, id, bouton) => `<details class="plie livre" id="${id.replace("relu-", "")}"><summary><b>${titre}</b><span>${fr(etat)}</span></summary><p>${phrase.includes("<a") ? phrase.replace(/ (?=[»?!:;])/g, "\u00a0") : fr(phrase)}</p>${X.join("\n")}${fin(id, bouton)}</details>`;
const textes = `<section id="textes"><h2>Tous les textes, avec leurs sources</h2>${[
  livre("Les ablutions", "pas encore marquées relues", "Trois paroles et neuf gestes. Tout vient des réponses du cheikh Ibn Baz, comparé une seconde fois le 23 décembre.", ablutions, "relu-ablutions", "J'ai relu les ablutions"),
  livre("La prière", "relue le 23 décembre", `Tout vient du <a href="${LIVRET}">livret du cheikh Ibn Baz</a> sur la prière ; le numéro du point est sous chaque texte.`, priere, "relu-priere", "J'ai relu la prière"),
  livre("Les invocations", "relues le 23 décembre", "Dix-neuf paroles de tous les jours, une par page.", invocations, "relu-invocations", "J'ai relu les invocations"),
  livre("En anglais", "fermé dans l'application", "Le sens de chaque parole, écrit directement en anglais. Sous chaque phrase, la traduction publiée qui nous a servi de source. Rien ne presse.", [`<ul class="mots anglais">${[...sensEn.values()].map(ligneEn).join("\n")}</ul>`], "relu-anglais", "J'ai relu l'anglais"),
].join("\n")}</section>`;

let html = readFileSync(join(ici, "a-relire.html"), "utf8"); const met = (a, b) => { if (!html.includes(a)) throw new Error(a); html = html.replaceAll(a, () => b); };
met("<!--SECTIONS-->", [appel, lecture, ablutionsPlus, nouveau, decisions, textes].join("\n")); met("<!--RESTE-->", String(reste.length));
mkdirSync(join(sortie, "polices"), { recursive: true }); for (const f of ["UthmanicHafs-v-3.0.ttf", "UthmanTahaNaskh-Regular.otf"]) copyFileSync(join(depot, "assets/fonts", f), join(sortie, "polices", f)); writeFileSync(join(sortie, "index.html"), html);
console.log("À RELIRE", n, "textes,", VOUS.length + PILOTE.length, "décisions,", reste.length, "groupes de mots à relire sur", groupes.size + ",", sensEn.size, "sens en anglais,", Math.round(html.length / 1024), "Ko");
