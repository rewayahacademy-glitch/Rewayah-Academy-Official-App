/**
 * Cinq choix pour le directeur (pilote, 24/12/2026, 21 h 24 : « Cinq choix à lui présenter, courts, chacun avec « oui / non / autrement » »). Rien de ceci n'est dans un livre.
 *
 * Aucun texte religieux n'est écrit ici : tout est lu dans les deux documents de la demande #1135 (INVOCATIONS-MATIN-ET-SOIR.md, CE-QUI-MANQUE-AU-FOND-2026-12-24.md) et dans CONTENU-PRIERE-ET-ABLUTIONS.md.
 * Un document qui change de forme arrête la construction. En haut, la question en peu de mots ; le détail se déplie.
 */
import { readFileSync } from "node:fs";
import { join } from "node:path";

/** @param {string} dossier où sont les deux documents : `docs/current/SUPPORTS-BIBLIOTHEQUE`, ou un dossier à part tant que #1135 n'est pas entrée. */
export function relireChoix({ dossier, contenu, M, fr, h, clef, crayon, texte, fin }) {
  const refuse = (t) => { throw new Error(`les cinq choix : ${t}`); }, lis = (n) => readFileSync(join(dossier, `${n}.md`), "utf8").split("\n"), MS = lis("INVOCATIONS-MATIN-ET-SOIR"), CM = lis("CE-QUI-MANQUE-AU-FOND-2026-12-24"), q = (t) => h(t).replace(/"/g, "&quot;");
  const partie = (D, titre) => { const i = D.findIndex((l) => l.startsWith(titre)), j = D.findIndex((l, k) => k > i && l.startsWith("## ")); if (i < 0) refuse(`« ${titre} » n'est plus dans le document`); return D.slice(i + 1, j < 0 ? undefined : j); };
  const cases = (L) => L.filter((l) => /^\| \d+ \|/.test(l)).map((l) => l.split("|").slice(1, -1).map((x) => x.trim())), majuscule = (t) => t[0].toUpperCase() + t.slice(1);
  /** Le document met un titre de livre en italique (ici, entre guillemets) et un mot fort en gras. Un numéro reste avec son « n° » ou son « p. ». */
  const md = (t) => t.split(/(\*\*.+?\*\*|\*.+?\*)/).map((x) => (/^\*\*.+\*\*$/.test(x) ? `<b>${fr(x.slice(2, -2))}</b>` : /^\*.+\*$/.test(x) ? fr(`« ${x.slice(1, -1)} »`) : fr(x))).join("").replace(/(n°|p\.|leçon|réponse) (?=\d)/g, "$1\u00a0"), dit = (t) => t.replace(/\*/g, "").replace(/\u00a0/g, " ").trim();
  /** Une ligne du détail, avec son crayon. */
  const ligne = (id, nom, source, mots = dit(nom)) => `<li><p class="nom">${md(nom)}</p><button type="button" class="signal" aria-pressed="false" data-id="${id}" data-mots="${q(mots)}" data-ou="les cinq choix" aria-label="À corriger : ${q(mots)}">${crayon}</button><p class="source">${source}</p></li>`, liste = (L) => `<ul class="mots lignes">${L.join("\n")}</ul>`;
  const plie = (titre, combien, corps, id = "") => `<details class="plie"${id ? ` id="${id}"` : ""}><summary><b>${fr(titre)}</b><span>${fr(combien)}<em></em></span></summary>${corps}</details>`, sonCrayon = (t) => `<p>${fr(`${t} Touchez son crayon`)} ${crayon}${fr(".")}</p>`;

  // ───────── 1. Le matin et le soir ─────────
  const petits = cases(partie(MS, "## 1.")), table = cases(partie(MS, "## 2.")), parmi = (f) => table.filter((x) => f.test(x.at(-1))), [debut, tard, cote] = [parmi(/Pour commencer/), parmi(/Plus tard/), parmi(/Laisser de côté/)];
  if (petits.length !== 5 || table.length !== 24 || debut.length !== 7 || tard.length !== 11 || cote.length !== 6) refuse(`${petits.length} petits choix ; ${table.length} paroles : ${debut.length}, ${tard.length} et ${cote.length}`);
  const troisSourates = ["112:1", "113:1", "114:1"].map((k) => M[k]), sept = []; let un = null;
  for (const l of partie(MS, "## 3.")) { const m = l.match(/^### (\d)\. (.+)$/); if (m) sept.push((un = { n: +m[1], nom: m[2], L: [] })); else if (un) un.L.push(l); }
  const paroles = sept.flatMap((s) => {
    const champ = (nom) => s.L.find((l) => l.startsWith(`- **${nom} :**`))?.replace(/^- \*\*.+? :\*\* /, ""), quand = s.L.find((l) => /^Le (matin|soir)/.test(l)), dou = champ("D'où ça vient") ?? refuse(`${s.nom} n'a pas sa source`), numero = dou.match(/n° (\d+)/)?.[1], degre = champ("Degré") ?? refuse(`${s.nom} n'a pas son degré`);
    const ajoute = s.L.find((l) => l.startsWith("- **Le texte ci-dessus**"))?.slice(2).replace(/\*\*/g, ""), source = [dou, degre, champ("À savoir"), ajoute].filter(Boolean).map(md).join(" "); if (!debut.some(([n]) => n === numero)) refuse(`${s.nom} n'est pas dans les sept`);
    const blocs = []; let moment = ""; s.L.forEach((l, i) => { if (/^Le (matin|soir) :$/.test(l)) moment = l.replace(" :", ""); if (l.startsWith("> ") && !s.L[i - 1].startsWith("> ")) blocs.push([moment, ...s.L.slice(i, i + 3).map((x) => x.replace(/^> /, ""))]); });
    if (!blocs.length) { if (numero !== "76") refuse(`${s.nom} n'a pas son texte`); return [texte({ id: clef("matin-76", troisSourates), quand: `${quand.replace(/\.$/, "")} : Al-Ikhlâs, Al-Falaq, An-Nâs, en entier.`, ar: troisSourates, sens: "Les élèves apprennent déjà ces trois sourates.", source })]; }
    return blocs.map(([mo, ar, lit, sens], i) => { if (!/[\u0620-\u064a]/.test(ar) || !/^\*.+\*$/.test(lit) || !sens) refuse(`${s.nom} n'a pas ses trois lignes`); return texte({ id: clef(`matin-${numero}`, ar, lit, sens), quand: mo ? `${mo}, une fois.` : quand, ar, lettres: lit.slice(1, -1), sens, source: i === blocs.length - 1 ? source : "Sa source est sous la forme du soir." }); });
  });
  if (sept.length !== 7 || paroles.length !== 8) refuse(`${sept.length} paroles, ${paroles.length} textes`);
  /** Les six où les savants ne sont pas d'accord : qui dit quoi, tel que le document l'écrit. */
  const avis = new Map(); { let k = ""; for (const l of partie(MS, "## 5.")) { const m = l.match(/^### N° (\d+)\./); if (m) k = m[1]; if (l.startsWith("- **Degré :**")) avis.set(k, majuscule(l.replace(/^- \*\*Degré :\*\* \*\*Partagés\.?\*\*[ ,]*/, ""))); } } if (cote.some(([n]) => !/faible|rejette/i.test(avis.get(n) ?? ""))) refuse("une des six paroles n'a plus ses avis");
  const autre = ([n, nom, quand, combien, dou, degre]) => ligne(clef(`parole-${n}`, nom), nom, md(`${majuscule(quand)}, ${combien}. ${dou}. ${avis.get(n) ?? `${degre}.`}`));
  const petit = ([n, choix, notre, pourquoi]) => ligne(clef(`matin-choix-${n}`, choix, notre), `**${majuscule(dit(choix))}.** ${n === "1" ? "Les sept paroles écrites ici." : /[.»)]$/.test(notre) ? notre : `${notre}.`}`, md(n === "1" ? "Sûres, courtes, liées au matin ou au soir ; la dernière, plus longue, pour les plus grands." : `${pourquoi}.`), dit(choix));
  const matin = [
    plie("Les sept paroles", "à relire", `<p>${fr("L'arabe est copié, signe pour signe, de « Hisn al-Muslim ». Les lettres latines et le sens sont de nous : ils se relisent aussi. Dans le livre, « ilâha » aura son petit alif, comme vous l'avez décidé.")}</p>${paroles.join("\n")}${fin("relu-matin", "J'ai relu ces sept paroles")}`, "matin"),
    plie("Cinq petits choix", "un seul « oui » suffit", `${sonCrayon("Votre « oui », plus haut, vaut pour les cinq. Un point ne vous va pas ?")}${liste(petits.map(petit))}`),
    plie("Les dix-sept autres", "onze plus tard, six de côté", `${sonCrayon("Leurs textes sont prêts. Vous en voulez une tout de suite ?")}<h4>Pour plus tard</h4>${liste(tard.map(autre))}<h4>${fr("Hors du livre : les savants ne sont pas d'accord")}</h4>${liste(cote.map(autre))}`),
  ].join("\n");

  // ───────── 2. Quand refaire ses ablutions ─────────
  const refaire = partie(CM, "## 2."), pageAbl = refaire.filter((l) => l.startsWith("> ")).map((l) => l.slice(2)), annule = cases(refaire), utiles = refaire.filter((l) => /^- pour /.test(l)).map((l) => l.slice(2)), ecran = refaire.find((l) => l.startsWith("**Une question que nos élèves poseront"))?.replace(/ Nous proposons de le mettre dans la feuille de l'enseignant, pas sur la page\.$/, "");
  if (pageAbl.length !== 2 || annule.length !== 6 || annule.filter((x) => /^Oui/.test(x[3])).length !== 2 || utiles.length !== 3 || !ecran) refuse("« quand refaire ses ablutions » a changé");
  if (!refaire.some((l) => l.includes("leçon 14, p. 20") && l.includes("p. 21 et 22")) || !refaire.some((l) => l.includes("p. 22 et 23")) || !refaire.some((l) => l.includes("al-Bukhârî 137 et Muslim 361"))) refuse("les sources de « quand refaire ses ablutions » ont changé");
  const ablutions = plie("Ce que lirait l'enseignant", "six choses, et les sources", `<p>${fr("Ce qui annule les ablutions. L'élève ne lit que deux cas simples : les toilettes ou un gaz, et le sommeil profond.")}</p>${liste(annule.map(([n, nom, preuve]) => ligne(clef(`annule-${n}`, nom), `${nom}.`, md(`${preuve}.`))))}<p>${md(`**Elles sont nécessaires** ${utiles.join(" ")}`)}</p><p>${md(ecran)}</p><p class="source">${fr("Sources : cheikh Ibn Baz, « Les leçons importantes pour tous », leçon 14, page 20 ; « Al-Fiqh al-Muyassar », pages 21 à 23. La seconde phrase de la page : al-Bukhârî 137 et Muslim 361.")}</p>`);

  // ───────── 3. Pourquoi on prie ─────────
  const raisons = cases(partie(CM, "## 3.")); if (raisons.length !== 3) refuse("« pourquoi on prie » a changé");
  const pourquoi = plie("D'où vient chaque phrase", "trois sources", liste(raisons.map(([n, phrase, dou]) => ligne(clef(`raison-${n}`, phrase), phrase, md(`${dou}.`)))));

  // ───────── 4. La demande de protection ─────────
  const C = contenu.split("\n"), iC = C.findIndex((l) => l.startsWith("Complément, non exigé à l'examen, que le cheikh Ibn Baz recommande avant le salut")), [arP, litP, sensP] = C.slice(iC + 2, iC + 5).map((l) => l.replace(/^> /, "")), doc4 = partie(CM, "## 4.").join(" ");
  if (iC < 0 || !/[\u0620-\u064a]/.test(arP) || !/^\*Allâhumma innî a'ûdhu/.test(litP) || !/^Ô Allah, je cherche Ta protection/.test(sensP)) refuse("la demande de protection n'est plus dans le document");
  if (!/Muslim 588/.test(doc4) || !/leçon 9, p\. 15/.test(doc4) || !/« Un complément : on l'apprend quand on sait tout le reste\. »/.test(doc4)) refuse("la page de la demande de protection a changé");

  // ───────── 5. L'adab ─────────
  const adab = cases(partie(CM, "## 5.")); if (adab.length !== 13 || adab.filter((x) => x[4] === "oui").length !== 8 || adab.filter((x) => x[5] === "oui").length !== 10) refuse("le plan de l'adab a changé");
  const pourQui = ([, , , , e, g]) => (e && g ? "Pour tous" : e ? "Pour les enfants" : "Pour les plus grands"), plan = plie("Les treize chapitres", "et leurs sources", `${sonCrayon("Un chapitre à enlever, à ajouter, à changer ?")}${liste(adab.map((x) => ligne(clef(`adab-${x[0]}`, x[1], x[2]), `**${x[0]}. ${x[1]}.** ${x[2]}.`, md(`${pourQui(x)}. ${x[3]}.`), x[1])))}`);

  // ───────── La question en peu de mots, trois réponses, puis le détail ─────────
  const phrases = (L) => `<div class="projet">${L.map((x) => `<p>${md(x)}</p>`).join("")}</div>`, CHOIX = [
    ["matin", "Les invocations du matin et du soir", "« Hisn al-Muslim » en donne vingt-quatre. Nous proposons d'en apprendre sept pour commencer, courtes et sûres. Onze pourront venir plus tard. Six restent hors du livre, parce que les savants ne sont pas d'accord sur elles.", "", matin],
    ["ablutions", "Les ablutions : quand les refaire", "Une page de plus, à la fin du livre. Vous aviez demandé « sans fiqh détaillé » : elle s'en éloigne un peu. L'élève lirait seulement ceci :", phrases(pageAbl), ablutions],
    ["pourquoi", "La prière : pourquoi on prie", "Le livre montre comment on prie. Il ne dit nulle part pourquoi. Une page de plus, au début, avec trois phrases :", phrases(raisons.map((x) => x[1])), pourquoi],
    ["protection", "La prière : une demande de protection, avant le salut", "Vous avez déjà relu ce texte, le 23 décembre, mais il n'est sur aucune page du livre. Une page de plus, avec cette phrase : « Un complément : on l'apprend quand on sait tout le reste. »", `<div class="projet"><p class="ar courant" lang="ar">${h(arP).replace(/،\s*/g, " <i></i>")}</p><p>${fr(sensP)}</p><p class="source">${fr("Muslim 588. Cheikh Ibn Baz, « Les leçons importantes pour tous », leçon 9, page 15.")}</p></div>`, ""],
    ["adab", "L'adab : le plan du livre", "Treize chapitres, une page chacun : une situation dessinée, une phrase, et la parole quand il y en a une. Huit pour les enfants, dix pour les plus grands. Aucune page n'est encore écrite.", "", plan],
  ];
  const bouton = (v, t) => `<button type="button" aria-pressed="false" data-v="${v}">${t}</button>`, choix = ([k, titre, propose, corps, plus]) => `<li data-id="choix-${k}" data-mots="${q(titre)}" data-ou="les cinq choix"><h3>${fr(titre)}</h3><p class="savoir">${fr(propose)}</p>${corps}<div class="deux trois-r" role="group" aria-label="${q(titre)}">${bouton("oui", "Oui")}${bouton("non", "Non")}${bouton("autre", "Autrement")}</div>${plus}</li>`;
  return {
    nombre: CHOIX.length, html: `<details class="lot" id="choix"><summary><b>${fr("Cinq choix, pour ce qui leur manque")}</b><span><em></em></span></summary><p>${fr("Rien de ceci n'est dans un livre. Un « oui », et nous l'écrivons. Quatre recueils cités n'ont pas été ouverts : al-Hâkim, at-Tabarânî, Ibn as-Sunnî et Mâlik (1/199). Nous n'avons lu que les notes des livres qui les citent.")}</p><ol class="choisir cinq">${CHOIX.map(choix).join("\n")}</ol><button type="button" class="suite">Ouvrir la suite</button></details>`,
  };
}
