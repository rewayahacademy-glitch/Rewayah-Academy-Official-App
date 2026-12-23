/**
 * La page de garde d'un livre de classe : son nom, un dessin, l'âge, et en une phrase ce qu'aucun enseignant n'a encore relu (pilote, 23/12/2026).
 * Elle ne porte pas de numéro : les pages du livre gardent le leur. Quand un enseignant a relu, on change la phrase ici, et nulle part ailleurs.
 */
import { el } from "./base";

type Age = "enfants" | "adolescents" | "adultes";
/** Pour chaque livre : ce qu'il y a dedans, et ce qui attend la relecture. */
export const GARDES: Record<string, { titre: string; sous: string; relire: (a: Age) => string }> = {
  coran: { titre: "Le Coran", sous: "Al-Fatiha et la partie 'Amma", relire: (a) => (a === "enfants" ? "la fin des lignes, et quatre versets coupés" : "la fin des lignes") },
  lettres: { titre: "Les lettres", sous: "Seize leçons et huit révisions", relire: () => "le choix et l'ordre des lignes" },
  voyelles: { titre: "Les voyelles", sous: "Vingt-huit leçons et quatorze révisions", relire: () => "l'ordre des leçons, le choix des lignes et des mots" },
  ablutions: { titre: "Les ablutions", sous: "Un geste par page, dans l'ordre", relire: () => "les gestes, les phrases et les paroles" },
  priere: { titre: "La prière", sous: "Du début jusqu'au salut", relire: () => "les gestes, les phrases et les paroles" },
  invocations: { titre: "Les invocations", sous: "Dix-neuf paroles de tous les jours", relire: () => "les paroles, leur lecture et leur sens" },
};

/** La page, large de `W` points, dans les mêmes proportions que les pages illustrées. `dedans` : ce que porte l'arche. */
export const pageDeGarde = (livre: string, age: Age, nomAge: string, dedans: Node, marque: string, W: number): HTMLElement => {
  const G = GARDES[livre], z = el("article", "garde-i"), a = el("div", "arche-i"), m = el("div", "marque-i"); z.style.setProperty("--x", `${W / 1000}px`); z.lang = "fr"; z.dir = "ltr";
  a.append(dedans); m.innerHTML = marque; m.append(el("span", "", "Rewayah Academy"));
  z.append(m, el("p", "nom-i", G.titre), el("p", "sous-i", G.sous), a, el("p", "age-i", nomAge), el("p", "relire-i", `Pas encore relu par un enseignant\u00a0: ${G.relire(age)}.`)); return z;
};
