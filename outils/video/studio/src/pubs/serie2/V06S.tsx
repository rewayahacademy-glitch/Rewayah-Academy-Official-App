/** Vidéo 6, « Qui vous écoute ? », version à un seul présentateur (à comparer avec V06D). */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { Bruit, creerMoteur, Jeu, Plan, Video2 } from "./moteur2";
import { Envoi, Nuits, Onde, PAS_ERREUR, Sourates } from "./scenes/v06";
import mesures from "./mesures/v06s.json";
import textes from "./textes/v06s.json";

const LIGNES = textes.lignes as Ligne[];
export const M06S = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>, { ecart: textes.ecart });
const M = M06S, q = M.quand;

// Les instants des illustrations : toujours un mot, jamais une seconde écrite à la main.
const R_ONDE = { debut: M.debutPlan("s3"), erreur: q("s3", "erreur"), repete: q("s3", "répétée"), plus: q("s3", "s'entend") + 0.12, fin: M.finPlan("s3") };
// Ici la phrase commence par les nuits : elles s'allument d'abord, puis les deux noms.
const R_NUITS = {
  debut: M.debutPlan("s5"), livre: M.debutPlan("s5") + 0.3, nuits: q("s5", "Chaque") + 0.25, nuitsFin: q("s5", "Ramadan") + 0.5, jibril: q("s5", "Jibril") - 0.08,
  prophete: q("s5", "Prophète") - 0.08, arabe: q("s5", "Prophète") + 0.5, ferme: q("s6", "Et") - 0.3,
};
const R_SOURATES = {
  cartes: q("s7", "prenez"), choix: q("s7", "mieux") - 0.1, recite: q("s7", "récitez-la") - 0.1, sait: q("s7", "quelqu'un"),
  retour: M.debutPlan("s8"), couvercle: q("s8", "là", 1) + 0.05, trouve: q("s8", "erreurs"), fin: M.finPlan("s8"),
};
const R_ENVOI = { depart: q("s9", "Envoyez") + 0.2 };
const PlanOnde: Plan = (p) => <Onde {...p} r={R_ONDE} />;
const PlanNuits: Plan = (p) => <Nuits {...p} r={R_NUITS} />;
const PlanSourates: Plan = (p) => <Sourates {...p} r={R_SOURATES} />;
const PlanEnvoi: Plan = (p) => <Envoi {...p} r={R_ENVOI} />;

const JEUX: Record<string, Jeu> = {
  s1: { cadre: "gros", accent: ["qui", "vous", "écoute"], b: { visages: [[0, "neutre"], ["qui", "interroge"]], roulis: [[0, 0], ["qui", 3]], tangage: [[0, 0], ["Coran", -0.12], ["qui", 0.1]] } },
  s2: { cadre: "moyen", b: { visages: [[0, "neutre"], ["quelqu'un", "sourire"]], geste: [[0, "coeur"], ["Et", null]], tangage: [[0, 0], ["enseignant", -0.2], ["Et", 0]], roulis: [[0, 0], ["quelqu'un", -2]] } },
  s3: { cadre: "bas", cote: "d", b: { visages: [[0, "neutre"], ["s'entend", "reflexion"]], lacet: [[0, -0.2], ["erreur", -0.45], ["plus", -0.1]], tangage: [[0, 0.2], ["erreur", 0.45], ["plus", 0]] } },
  s4: { cadre: "gros", b: { visages: [[0, "gene"], ["sans", "neutre"], ["savoir", "reflexion"]], roulis: [[0, 2], ["sans", 0]], tangage: [[0, 0], ["jamais", -0.15], ["savoir", 0]] } },
  // La nuit : visage calme, tourné vers l'image.
  s5: { cadre: "bas", cote: "g", b: { visages: [[0, "grave"]], lacet: [[0, 0.2], ["nuit", 0.45]], tangage: [[0, 0.2], ["nuit", 0.5]] } },
  s6: { cadre: "bas", cote: "g", b: { visages: [[0, "grave"], ["nous", "interroge"]], lacet: [[0, 0.4], ["Et", 0]], tangage: [[0, 0.45], ["Et", 0]], roulis: [[0, 0], ["nous", 3]] } },
  s7: { cadre: "bas", cote: "d", b: { visages: [[0, "neutre"], ["mieux", "sourire"]], geste: [[0, "presente"], ["récitez-la", null]], lacet: [[0, 0], ["prenez", -0.45], ["sait", -0.1]], tangage: [[0, 0], ["prenez", 0.45], ["sait", 0]] } },
  s8: { cadre: "bas", cote: "d", b: { visages: [[0, "interroge"], ["C'est", "neutre"], ["cachent", "sourire"]], lacet: [[0, 0], ["C'est", -0.45], ["cachent", 0]], tangage: [[0, 0], ["C'est", 0.45], ["cachent", 0]], roulis: [[0, 3], ["C'est", 0]] } },
  s9: { cadre: "gros", accent: ["Envoyez"], b: { visages: [[0, "sourire"], ["personne", "enthousiaste"]], tangage: [[0, 0], ["Envoyez", 0.15], ["personne", 0]], roulis: [[0, 0], ["écouter", 2]] } },
  s10: { cadre: "sortis", texte: "aucun" },
};

const PLANS = [{ de: "s3", plan: PlanOnde }, { de: "s5", a: "s6", plan: PlanNuits }, { de: "s7", a: "s8", plan: PlanSourates }, { de: "s9", plan: PlanEnvoi }];

/** Sept sons, chacun sur son image ; jamais deux dans la même demi-seconde. */
const sons = () => (
  <>
    <Bruit nom="compteur" a={R_ONDE.plus - 1.3} plus={-2} />
    <Bruit nom="nuit" a={R_NUITS.debut + 0.2} boucle={R_NUITS.ferme - R_NUITS.debut} />
    <Bruit nom="lumiere" a={R_NUITS.nuits - 0.1} plus={-3} />
    <Bruit nom="page-1" a={R_NUITS.arabe - 0.05} plus={-2} />
    <Bruit nom="pose-1" a={R_SOURATES.cartes + 0.02} />
    <Bruit nom="tic-1" a={R_SOURATES.trouve + 2 * PAS_ERREUR} />
    <Bruit nom="envoi" a={R_ENVOI.depart - 0.02} />
  </>
);

export const V06S: React.FC = () => <Video2 m={M06S} dossier="v06s" jeux={JEUX} plans={PLANS} sons={sons} />;
