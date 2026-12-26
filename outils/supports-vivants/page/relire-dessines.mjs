/**
 * Les trois livres dessinés, à relire par le directeur (pilote, 24/12/2026, 20 h 52 : « Mets ces points sur sa page, avec l'image de la page à côté de chacun […] ces trois PR n'entrent pas avant sa relecture »).
 *
 * Les six points viennent de `ajout-<livre>/AJOUT.md`. Ils étaient onze : le 26/12/2026, avec #1210, cinq phrases ont été retirées du livre (pilote). L'image est la page même que l'application sert ; la phrase est cherchée sur
 * la page, mot pour mot, et encadrée. Une phrase qui n'y est plus arrête la construction.
 */
import { livreServi, pages } from "./page-servie.mjs";

const LIVRES = [
  { k: "abl", livre: "ablutions", nom: "Les ablutions", nombre: 22, combien: "Deux points",
    intro: "Huit pages s'ajoutent au livre : l'ouverture, l'annonce de chaque partie, une révision par partie, et la pratique complète. Aucune parole, aucun geste, aucune source de plus.",
    rappel: ["Un rappel : le livre des ablutions est ouvert aux élèves depuis le 24 décembre, et vous ne l'avez pas encore marqué comme relu.", "ablutions", "Relire les ablutions"],
    points: [
      { id: "s-abl-1", page: 22, a: "À l'enseignant", phrase: "Au lavabo, jamais de caméra.", savoir: "C'est nous qui l'avons ajoutée. C'est une règle de pudeur, pas une règle des ablutions. La garder, ou l'enlever ?" },
      { id: "s-abl-2", page: 22, a: "À l'enseignant", phrase: "L'élève sait ses ablutions quand il les fait en entier, dans l'ordre, sans aide.", savoir: "Aucun texte de l'académie ne disait encore à quoi l'on voit qu'un élève les sait." },
    ] },
  { k: "pri", livre: "priere", nom: "La prière", nombre: 37, combien: "Un point",
    intro: "Dix pages s'ajoutent au livre, de la même façon. Elles redisent ce que vous avez relu le 23 décembre, avec d'autres mots. Aucune parole, aucun geste, aucune source de plus.",
    points: [
      { id: "s-pri-1", page: 37, dessins: 18, a: "À l'élève", phrase: "Une prière de deux unités, comme à l'aube. Fais l'intention dans ton cœur, sans la dire. Puis fais chaque geste, et dis sa parole.", savoir: "Dix-huit dessins, du début au salut : 1 à 8, la première unité ; 9 à 15, la deuxième ; 16 à 18, la fin. L'ordre est-il juste ? Corrigé le 26 décembre : il manquait les mains levées avant de s'incliner. Un geste n'a pas son dessin ici : une fois redressé, les mains de nouveau sur la poitrine." },
    ] },
  { k: "inv", livre: "invocations", nom: "Les invocations", nombre: 29, combien: "Trois points",
    intro: "Dix pages s'ajoutent au livre, de la même façon. Aucune invocation, aucune source de plus. Les deux paroles qui sont des versets ne sont écrites que sur leur page.",
    points: [
      { id: "s-inv-1", page: 29, dessins: 19, a: "À l'élève", phrase: "Une journée entière, du réveil au coucher. À chaque dessin, dis la parole.", savoir: "Dix-neuf dessins. L'ordre de cette journée est de nous : une mise en scène, pas une règle." },
      { id: "s-inv-2", page: 1, a: "Les quatre parties", phrase: ["À table", "Avec les autres", "À la maison", "À la mosquée et dans le cœur"], savoir: "Votre liste avait six moments ; le livre a quatre parties. « Au lever et au coucher » est maintenant dans « À la maison », et « Dans le cœur » avec « À la mosquée »." },
      { id: "s-inv-5", page: 13, a: "À l'élève", phrase: "Quelqu'un éternue. Une réponse est cachée : dis les trois paroles.", savoir: "La réponse cachée est celle de la page 10. En bas de cette page 10, la forme dite à une femme attend encore votre relecture.", lien: ["nouveau", "La relire"], aussi: [10, "À une femme, on dit :"] },
    ] },
];

/** @param {string} dossier où sont les pages servies : `web/livres`, ou le même dossier d'une copie à jour de l'application. */
export function relireDessines({ dossier, /** Un groupe de plus, à la suite des trois livres. */ suite, fr, h, clef }) {
  let nombre = 0; const q = (t) => t.replace(/"/g, "&quot;"), vues = LIVRES.map((L) => [L, pages(livreServi(dossier, `classe-${L.livre}-enfants-h-`), L.k)]);
  const figure = (P, L, n, phrase, legende, case_, classe = "vue") => `<figure class="${classe}" role="img" aria-label="${q(`L'image de la page ${n}, ${L.nom}`)}">${P.image(n, phrase, case_)}<figcaption>${fr(legende)}</figcaption></figure>`;
  const point = (L, P, x) => {
    const phrases = [x.phrase].flat(); phrases.forEach((t) => P.lignesDe(x.page, t)); if (x.dessins && P.dessinsDe(x.page) !== x.dessins) throw new Error(`${L.nom}, page ${x.page} : ${P.dessinsDe(x.page)} dessins au lieu de ${x.dessins}`); nombre++;
    const dit = phrases.length > 1 ? phrases.join(", ") : phrases[0], encadre = phrases.length > 1 || x.dessins ? undefined : dit;
    return `<li data-id="${clef(x.id, phrases)}" data-mots="${q(h(dit))}" data-ou="${q(h(`${L.nom}, page ${x.page}`))}"><p class="lieu">${fr(`Page ${x.page}. ${x.a} :`)}</p><p class="dit">${phrases.length > 1 ? phrases.map((t) => fr(`« ${t} »`)).join("<br>") : fr(`« ${dit} »`)}</p><p class="savoir">${fr(x.savoir)}${x.lien ? ` <a href="#${x.lien[0]}">${fr(x.lien[1])}</a>` : ""}</p>${figure(P, L, x.page, encadre, `Page ${x.page} du livre des enfants`)}${x.aussi ? figure(P, L, x.aussi[0], x.aussi[1], `Et la page ${x.aussi[0]}`, true, "vue aussi") : ""}<div class="deux" role="group" aria-label="${q(h(dit))}"><button type="button" aria-pressed="false" data-v="garde">Je garde</button><button type="button" aria-pressed="false" data-v="change">À changer</button></div></li>`;
  };
  const lots = vues.map(([L, P]) => { if (P.nombre !== L.nombre) throw new Error(`${L.nom} a ${P.nombre} pages, et non ${L.nombre}`); return `<details class="lot" id="dessine-${L.k}"><summary><b>${fr(`${L.nom} : ${L.combien.toLowerCase()}`)}</b><span><em></em></span></summary><p>${fr(L.intro)}</p>${L.rappel ? `<p class="rappel">${fr(L.rappel[0])} <a href="#${L.rappel[1]}">${fr(L.rappel[2])}</a></p>` : ""}<ul class="choisir vues">${L.points.map((x) => point(L, P, x)).join("\n")}</ul><button type="button" class="suite">Je garde tout</button></details>`; });
  if (nombre !== 6) throw new Error(`${nombre} points au lieu de six`);
  return {
    nombre, html: `<section id="dessines"><h2>Les trois livres dessinés</h2><p>${fr("Ces livres ont maintenant leurs parties, leurs révisions et une page de pratique complète. Les élèves les ont depuis le 26 décembre. Voici les six endroits où le livre dit une chose de plus que les textes que vous avez relus. La phrase est encadrée sur sa page. Nous avons retiré cinq autres phrases : elles touchaient à la religion, et n'étaient dans aucun texte relu. Le livre d'une fille ou d'une femme a les mêmes pages, avec d'autres dessins.")}</p>${lots.join("\n")}
${suite}${vues.map(([, P]) => P.dessins()).join("")}</section>`,
  };
}
