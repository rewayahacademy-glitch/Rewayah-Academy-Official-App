/** Vidéo 6, « Qui vous écoute ? », version à deux (essai demandé par le directeur le 22/12/2026). */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { Bruit, creerMoteur, Jeu, Plan, Video2 } from "./moteur2";
import { Envoi, Nuits, Onde, PAS_ERREUR, Sourates } from "./scenes/v06";
import mesures from "./mesures/v06d.json";
import textes from "./textes/v06d.json";

const LIGNES = textes.lignes as Ligne[];
export const M06D = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>);
const M = M06D, q = M.quand;

// Les instants des illustrations : toujours un mot, jamais une seconde écrite à la main.
const R_ONDE = { debut: M.debutPlan("d4"), erreur: q("d4", "erreur"), repete: q("d4", "répétée"), plus: q("d4", "s'entend") + 0.12, fin: M.finPlan("d4") };
const R_NUITS = {
  debut: M.debutPlan("d7"), question: q("d7", "qui") + 0.1, livre: q("d7", "Coran") - 0.1, prophete: q("d7", "Prophète") - 0.08, jibril: q("d8", "Jibril") - 0.08,
  nuits: q("d8", "Chaque"), nuitsFin: q("d8", "Ramadan") + 0.5, arabe: M.finVoix("d8") - 0.25, ferme: q("d9", "Et") - 0.3,
};
const R_SOURATES = {
  cartes: q("d10", "prenez"), choix: q("d10", "mieux") - 0.1, recite: q("d10", "récitez-la") - 0.1, sait: q("d10", "quelqu'un"), sortie1: M.finPlan("d10") - 0.12,
  retour: M.debutPlan("d12"), couvercle: q("d12", "là") + 0.05, trouve: q("d12", "erreurs"), fin: M.finPlan("d12"),
};
const R_ENVOI = { depart: q("d13", "Envoyez") + 0.2 };
const PlanOnde: Plan = (p) => <Onde {...p} r={R_ONDE} />;
const PlanNuits: Plan = (p) => <Nuits {...p} r={R_NUITS} />;
const PlanSourates: Plan = (p) => <Sourates {...p} r={R_SOURATES} />;
const PlanEnvoi: Plan = (p) => <Envoi {...p} r={R_ENVOI} />;

/** Celui qui écoute réagit sur le dernier mot de l'autre, une demi-seconde avant de répondre. */
const JEUX: Record<string, Jeu> = {
  d1: { cadre: "gros", accent: ["qui", "vous", "écoute"], k: { visages: [[0, "neutre"], ["qui", "interroge"]], roulis: [[0, 0], ["qui", 3]], tangage: [[0, 0], ["Coran", -0.12], ["qui", 0.1]] } },
  d2: { cadre: "duo", b: { visages: [[0, "sourire"]], tangage: [[0, 0], ["Encore", -0.25], ["aujourd'hui", 0]] }, k: { visages: [[0, "neutre"], ["Encore", "etonne"], ["aujourd'hui", "surpris"]], roulis: [[0, 0], ["Encore", -3]] } },
  d3: { cadre: "duo", k: { visages: [[0, "surpris"]], geste: [[0, "ouvertes"]], roulis: [[0, -3], ["vous-même", 2]] }, b: { visages: [[0, "sourire"], ["vous-même", "complice"]], tangage: [[0, 0], ["vous-même", -0.3]] } },
  d4: {
    cadre: "bas",
    b: { visages: [[0, "sourire"], ["Une", "neutre"], ["s'entend", "reflexion"]], lacet: [[0, -0.2], ["erreur", -0.4], ["s'entend", 0]], tangage: [[0, 0], ["erreur", 0.45], ["s'entend", 0]] },
    k: { visages: [[0, "neutre"], ["erreur", "reflexion"], ["plus", "gene"]], lacet: [[0, 0.5], ["erreur", 0.35]], tangage: [[0, 0], ["erreur", 0.5]] },
  },
  d5: { cadre: "duo", k: { visages: [[0, "gene"], ["années", "interroge"]], roulis: [[0, 0], ["années", 3]] }, b: { visages: [[0, "neutre"]], tangage: [[0, 0], ["années", -0.3]] } },
  d6: { cadre: "duo", b: { visages: [[0, "grave"]], lacet: [[0, -0.4], ["savoir", 0]], tangage: [[0, -0.2], ["savoir", 0]] }, k: { visages: [[0, "gene"], ["savoir", "reflexion"]] } },
  // La nuit : visages calmes, tournés vers l'image.
  d7: { cadre: "bas", k: { visages: [[0, "grave"]], lacet: [[0, 0.5], ["Coran", 0.3]], tangage: [[0, 0], ["Coran", 0.45]] }, b: { visages: [[0, "grave"]], tangage: [[0, 0], ["Prophète", 0.45]] } },
  d8: { cadre: "bas", b: { visages: [[0, "grave"]], lacet: [[0, -0.15], ["Chaque", -0.35]], tangage: [[0, 0.1], ["Chaque", 0.5]] }, k: { visages: [[0, "grave"]], lacet: [[0, 0.3]], tangage: [[0, 0.5]] } },
  d9: { cadre: "bas", k: { visages: [[0, "grave"], ["nous", "interroge"]], lacet: [[0, 0.3], ["Et", 0]], tangage: [[0, 0.45], ["Et", 0]], roulis: [[0, 0], ["nous", 3]] }, b: { visages: [[0, "grave"], ["nous", "reflexion"]], lacet: [[0, -0.35], ["Et", -0.5], ["nous", 0]], tangage: [[0, 0.5], ["Et", 0]] } },
  d10: {
    cadre: "bas",
    b: { visages: [[0, "neutre"], ["mieux", "sourire"]], geste: [[0, "presente"], ["récitez-la", null]], lacet: [[0, 0], ["prenez", -0.35], ["sait", 0]], tangage: [[0, 0], ["prenez", 0.45], ["sait", 0]] },
    k: { visages: [[0, "neutre"], ["mieux", "sourire"], ["sait", "interroge"]], lacet: [[0, 0.5], ["prenez", 0.3]], tangage: [[0, 0], ["prenez", 0.5]] },
  },
  d11: { cadre: "duo", k: { visages: [[0, "interroge"], ["Pourquoi", "etonne"]], roulis: [[0, 3], ["Pourquoi", -2]] }, b: { visages: [[0, "sourire"]], tangage: [[0, 0], ["Pourquoi", -0.3]] } },
  d12: { cadre: "bas", b: { visages: [[0, "neutre"], ["cachent", "sourire"]], lacet: [[0, -0.35], ["cachent", 0]], tangage: [[0, 0.45], ["cachent", 0]] }, k: { visages: [[0, "interroge"], ["erreurs", "etonne"]], lacet: [[0, 0.3]], tangage: [[0, 0.5]] } },
  d13: { cadre: "gros", accent: ["Envoyez"], k: { visages: [[0, "sourire"], ["personne", "enthousiaste"]], tangage: [[0, 0], ["Envoyez", 0.15], ["personne", 0]], roulis: [[0, 0], ["écouter", 2]] } },
  d14: { cadre: "sortis", texte: "aucun" },
};

const PLANS = [{ de: "d4", plan: PlanOnde }, { de: "d7", a: "d9", plan: PlanNuits }, { de: "d10", a: "d12", plan: PlanSourates }, { de: "d13", plan: PlanEnvoi }];

/** Huit sons, chacun sur son image ; jamais deux dans la même demi-seconde. */
const sons = () => (
  <>
    <Bruit nom="compteur" a={R_ONDE.plus - 1.3} plus={-2} />
    <Bruit nom="nuit" a={R_NUITS.debut + 0.2} boucle={R_NUITS.ferme - R_NUITS.debut} />
    <Bruit nom="lumiere" a={R_NUITS.nuits - 0.1} plus={-3} />
    <Bruit nom="page-1" a={R_NUITS.arabe - 0.05} plus={-2} />
    <Bruit nom="pose-1" a={R_SOURATES.cartes + 0.02} />
    <Bruit nom="pose-2" a={R_SOURATES.retour + 0.12} />
    <Bruit nom="tic-1" a={R_SOURATES.trouve + 2 * PAS_ERREUR} />
    <Bruit nom="envoi" a={R_ENVOI.depart - 0.02} />
  </>
);

export const V06D: React.FC = () => <Video2 m={M06D} dossier="v06d" jeux={JEUX} plans={PLANS} sons={sons} />;
