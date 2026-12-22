/** Vidéo 11, « Après le bouton » : comment s'inscrire, à deux, avec les vrais écrans de l'application. */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { Bruit, creerMoteur, Jeu, Video2 } from "./moteur2";
import mesures from "./mesures/v11.json";
import { PlanBouton, PlanTelephone } from "./scenes/v11";
import textes from "./textes/v11.json";

const LIGNES = textes.lignes as Ligne[];
export const M11 = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>);

const JEUX: Record<string, Jeu> = {
  k1: { cadre: "bas", k: { visages: [[0, "neutre"], ["Mais", "interroge"]], lacet: [[0, 0], ["d'accord", 0.4], ["quand", 0]], roulis: [[0, 0], ["Mais", 3]] }, b: { visages: [[0, "sourire"]], lacet: [[0, -0.4], ["Mais", -0.55]] } },
  k2: { cadre: "bas", b: { visages: [[0, "sourire"], ["qui", "neutre"], ["ou", "sourire"]], lacet: [[0, 0], ["qui", -0.4], ["ou", 0]], tangage: [[0, 0], ["qui", 0.4], ["ou", 0]] }, k: { visages: [[0, "neutre"]], lacet: [[0, 0.4]], tangage: [[0, 0.4]] } },
  k3: { cadre: "bas", k: { visages: [[0, "interroge"]], lacet: [[0, 0.45]] }, b: { visages: [[0, "sourire"]] } },
  k4: { cadre: "bas", b: { visages: [[0, "neutre"], ["répond", "sourire"]], geste: [[0, "coeur"], ["et", null]], lacet: [[0, 0], ["et", -0.35]] }, k: { visages: [[0, "neutre"], ["répond", "sourire"]], lacet: [[0, 0.5], ["et", 0.3]], tangage: [[0, 0], ["et", 0.4]] } },
  k5: { cadre: "bas", k: { visages: [[0, "interroge"]], lacet: [[0, 0.45]] }, b: { visages: [[0, "neutre"]] } },
  k6: { cadre: "bas", b: { visages: [[0, "neutre"], ["heure", "sourire"]], lacet: [[0, -0.35], ["heure", 0]], tangage: [[0, 0.4], ["heure", 0]] }, k: { visages: [[0, "neutre"], ["heure", "sourire"]], lacet: [[0, 0.3]], tangage: [[0, 0.45]] } },
  k7: { cadre: "duo", k: { visages: [[0, "interroge"]], geste: [[0, "ouvertes"]], roulis: [[0, 3]] }, b: { visages: [[0, "sourire"]] } },
  k8: { cadre: "bas", b: { visages: [[0, "neutre"], ["rendu", "sourire"]], lacet: [[0, 0], ["Si", -0.35], ["rendu", 0]], geste: [[0, null], ["rendu", "ouvertes"]] }, k: { visages: [[0, "neutre"], ["rendu", "sourire"]], lacet: [[0, 0.35]], tangage: [[0, 0.4]] } },
  k9: { cadre: "bas", k: { visages: [[0, "interroge"]], lacet: [[0, 0.45]] }, b: { visages: [[0, "sourire"]] } },
  k10: { cadre: "bas", b: { visages: [[0, "sourire"], ["prévient", "neutre"], ["étape", "sourire"]], lacet: [[0, 0], ["et", -0.35], ["étape", 0]] }, k: { visages: [[0, "neutre"], ["étape", "sourire"]], lacet: [[0, 0.35]], tangage: [[0, 0.4]] } },
  k11: { cadre: "sortis", texte: "aucun" },
};

const PLANS = [{ de: "k1", plan: PlanBouton }, { de: "k2", a: "k10", plan: PlanTelephone }];
const q = M11.quand;
const sons = () => (
  <>
    <Bruit nom="appui-1" a={q("k1", "d'accord") + 0.08} />
    <Bruit nom="porte" a={q("k1", "Mais") - 0.1} plus={-2} duree={0.9} />
    <Bruit nom="appui-2" a={q("k2", "enfant") - 0.03} />
    <Bruit nom="envoi" a={M11.DEBUT.k3 + 0.45} />
    <Bruit nom="bulle-3" a={q("k4", "répond") - 0.1} />
    {["vos", "trois", "jours"].map((x, i) => <Bruit key={x} nom={(["tic-1", "tic-2", "tic-3"] as const)[i]} a={q("k6", x) + 0.05} />)}
    <Bruit nom="appui-1" a={q("k6", "heure") + 0.04} />
    <Bruit nom="page-2" a={q("k8", "rendu") - 0.1} plus={-2} />
    {["le", "pour", "et", "chaque"].map((x, i) => <Bruit key={x} nom={(["tic-4", "tic-2", "tic-1", "tic-3"] as const)[i]} a={q("k10", x) + (i === 3 ? 0.15 : 0.05)} />)}
  </>
);

export const V11: React.FC = () => (
  <Video2 m={M11} dossier="v11" jeux={JEUX} plans={PLANS} sons={sons}
    mention={(id) => (id === "k1" || id === "k7" ? "Personnages dessinés · voix de synthèse" : "Écrans de démonstration · prénom fictif · voix de synthèse")} />
);
