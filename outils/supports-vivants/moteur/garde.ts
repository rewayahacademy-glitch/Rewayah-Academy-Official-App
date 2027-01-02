/**
 * La page de garde d'un livre de classe : son nom, un dessin, l'âge, et en une phrase ce qui est relu et ce qu'aucun enseignant n'a encore relu (pilote, 23/12/2026).
 * Elle ne porte pas de numéro : les pages du livre gardent le leur. Quand un enseignant a relu, on change la phrase ici, et nulle part ailleurs.
 */
import { el } from "./base";
import type { Livre3 } from "./illustre";
import type { Parle } from "./langue";

type Age = "enfants" | "adolescents" | "adultes";
/** Pour chaque livre : ce qu'il y a dedans, ce qui attend la relecture (`relire`) ou ce que le directeur a relu (`relu`), et la clé de lecture s'il en faut une (elle s'écrit sur le fond dont elle parle). */
export const GARDES: Record<string, { titre: string; sous: string; cle?: string } & ({ relire: () => string; relu?: undefined } | { relu: string; relire?: undefined })> = {
  coran: { titre: "Juz 'Amma en grands mots", sous: "Al-Fatiha, puis d'An-Naba' à An-Nâs", relire: () => "la fin des lignes et des pages" },
  lettres: { titre: "Apprendre à lire", sous: "1. Les lettres et les voyelles brèves : chapitre 1", relire: () => "le choix des mots et des phrases" },
  voyelles: { titre: "Apprendre à lire", sous: "2. De l'allongement à la chadda : chapitres 2 à 5", relire: () => "le choix des mots, des phrases et des textes", cle: "Sur ce fond : un verset entier. Sans fond : des mots, ou une phrase écrite pour la lecture." },
  lecture: { titre: "Apprendre à lire", sous: "3. Les règles de récitation et l'écriture du Mushaf : chapitres 6 et 7", relire: () => "le choix des versets, des mots et des phrases", cle: "Sur un fond de couleur : du texte du Coran. Sur un fond blanc : des mots, ou une phrase écrite pour la lecture." },
  ablutions: { titre: "Les ablutions", sous: "Un geste par page, dans l'ordre", relire: () => "les gestes, les phrases et les paroles" },
  priere: { titre: "La prière", sous: "De l'appel au dernier salut", relire: () => "l'appel, ce qu'on dit après la prière, la prosternation de récitation, le qunût et l'istikhâra" },
  invocations: { titre: "Les invocations quotidiennes", sous: "Pour chaque moment de la journée", relire: () => "les paroles ajoutées le 2 janvier 2027" },
};

/** Les trois livres illustrés, en anglais. */
const EN: Record<Livre3, { titre: string; sous: string; relire: string }> = {
  ablutions: { titre: "Ablutions", sous: "Wudu, one action per page, in order", relire: "the instructions and the words to say" },
  priere: { titre: "Prayer", sous: "From the call to the last salam", relire: "the instructions and the words to say" },
  invocations: { titre: "Supplications", sous: "For every moment of the day", relire: "the words, their pronunciation and their meaning" },
};
const AGES_EN: Record<Age, string> = { enfants: "Ages 6 to 13", adolescents: "Ages 14 to 17", adultes: "Adults" };

/** La page, large de `W` points, dans les mêmes proportions que les pages illustrées. `dedans` : ce que porte l'arche. */
export const pageDeGarde = (livre: string, age: Age, nomAge: string, dedans: Node, marque: string, W: number, langue: Parle = "fr"): HTMLElement => {
  const G = GARDES[livre], E = langue === "en" ? EN[livre as Livre3] : null, titre = E?.titre ?? G.titre, z = el("article", "garde-i"), a = el("div", "arche-i"), m = el("div", "marque-i"); z.style.setProperty("--x", `${W / 1000}px`); z.lang = langue; z.dir = "ltr";
  a.append(dedans); m.innerHTML = marque; m.append(el("span", "", "Rewayah Academy"));
  const nom = el("p", "nom-i", titre); if (titre.length > 16) nom.classList.add("long-i"); // un nom long tient sur sa ligne, un peu plus petit
  z.append(m, nom, el("p", "sous-i", (E?.sous ?? G.sous).replaceAll(" :", "\u00a0:")), a, el("p", "age-i", E ? AGES_EN[age] : nomAge), ...(G.cle ? [el("p", "cle-i", G.cle.replaceAll(" :", "\u00a0:"))] : []), el("p", "relire-i", E ? `Not yet checked by a teacher: ${E.relire}.` : G.relu ? `Relu par le directeur ${G.relu}.` : `Pas encore relu par un enseignant\u00a0: ${G.relire!()}.`)); return z;
};
