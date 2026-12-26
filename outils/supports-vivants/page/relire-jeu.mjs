/**
 * Le premier jeu, « Les points », montré au directeur (pilote, 25/12/2026, 10 h 45 : « Mets ses images sur la page de relecture dès que sa suite est verte » ; le directeur veut le filmer avant le mercredi 30).
 *
 * Les images viennent d'une vraie partie, jouée au doigt dans un navigateur, sur la version de la demande #1101 réunie avec le nouveau livre. Elles ne sont pas dans le dépôt : JEU dit où elles sont.
 * Sans JEU, la page n'en parle pas : on ne montre un jeu que lorsque son essai complet est passé.
 * JEU_LIEN est l'adresse de la page privée où l'on joue pour de vrai (pilote, 26/12/2026 : « Mets aussi ce lien sur sa page de relecture, au-dessus des huit images, avec « Jouer » »).
 */
import { copyFileSync, existsSync, mkdirSync } from "node:fs";
import { join } from "node:path";

const ENFANT = [
  ["1-regarder", "Trois lettres de la leçon. On regarde leurs points."],
  ["2-envol", "Bilal éternue : les points s'envolent."],
  ["3-pareilles", "Sans leurs points, les lettres sont pareilles."],
  ["4-guide", "Une main montre. L'enfant remet les points, une lettre à la fois."],
  ["5-seul", "Puis il recommence, sans aide."],
  ["6-phare", "Une fenêtre du phare s'allume pour chaque lettre réussie du premier coup."],
], AUTRES = [["7-adolescent", "Un adolescent les remet de mémoire."], ["8-adulte", "Un adulte aussi ; le jeu lui dit « vous »."]];

/** @param {string} dossier où sont les huit images. @param {string} lien la page privée où l'on joue. @param {string} sortie le dossier de la page. */
export function relireJeu({ dossier, lien, sortie, fr, h }) {
  if (!dossier) return { html: "", nombre: 0 };
  mkdirSync(join(sortie, "jeu"), { recursive: true }); const q = (t) => h(t).replace(/"/g, "&quot;");
  const vue = ([nom, dit], i) => { const f = `jeu-${nom}.webp`; if (!existsSync(join(dossier, f))) throw new Error(`l'image du jeu ${f} manque`); copyFileSync(join(dossier, f), join(sortie, "jeu", f)); return `<li><img src="jeu/${f}" width="540" height="1169" loading="lazy" decoding="async" alt="${q(dit)}"><p>${i === null ? "" : `<b>${i + 1}.</b> `}${fr(dit)}</p></li>`; };
  if (lien && !/^https:\/\/claude\.ai\/artifact\/[\w-]+$/.test(lien)) throw new Error(`JEU_LIEN n'est pas l'adresse d'une page privée : ${lien}`);
  const essayer = lien ? `<p>${fr("Il n'est pas encore dans l'application. Jouez-y d'abord ici, sur votre téléphone : une page privée, un essai, rien n'est gardé. Elle met quelques secondes à s'ouvrir la première fois.")}</p><p><a class="jouer" href="${lien}">Jouer</a></p><p>${fr("Voici aussi la partie d'un enfant, du début à la fin. Dans l'application, le jeu s'ouvrira depuis « Apprendre à lire », avec un bouton « Jouer », sous la page du livre.")}</p>`
    : `<p>${fr("Il n'est pas encore dans l'application. Voici la partie d'un enfant, du début à la fin, sur un téléphone. Le jeu s'ouvre dans « Apprendre à lire », avec le bouton « Jouer », en bas de la page.")}</p>`;
  const bouton = (v, t) => `<button type="button" aria-pressed="false" data-v="${v}">${t}</button>`, question = "Ce jeu peut-il entrer dans l'application ?";
  return {
    nombre: 1, lien, html: `<section id="jeu"><h2>${fr("Le premier jeu : « Les points »")}</h2>${essayer}<ol class="partie">${ENFANT.map(vue).join("")}</ol><ul class="partie">${AUTRES.map((x) => vue(x, null)).join("")}</ul><ul class="choisir cinq"><li data-id="jeu-points" data-mots="${q("Le jeu « Les points »")}" data-ou="le premier jeu"><h3>${fr(question)}</h3><p class="savoir">${fr("Ni musique, ni points gagnés, ni classement. Une erreur se corrige, et la partie n'est pas gardée. Il n'a pas encore de son : la voix des lettres sera la vôtre. Personne ne l'a encore essayé sur un vrai téléphone.")}</p><div class="deux trois-r" role="group" aria-label="${q(question)}">${bouton("oui", "Oui")}${bouton("non", "Non")}${bouton("autre", "Autrement")}</div></li></ul></section>`,
  };
}
