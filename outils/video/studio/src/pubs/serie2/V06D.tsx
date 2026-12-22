/** Vidéo 6, « Qui vous écoute ? », version à deux (essai demandé par le directeur le 22/12/2026). */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { creerMoteur, Jeu, Video2 } from "./moteur2";
import mesures from "./mesures/v06d.json";
import textes from "./textes/v06d.json";

const LIGNES = textes.lignes as Ligne[];
export const M06D = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>);

const JEUX: Record<string, Jeu> = {
  d1: { cadre: "gros", accent: ["qui", "vous", "écoute"], k: { visages: [[0, "interroge"]], roulis: [[0, 2]] } },
  d2: { cadre: "duo", b: { visages: [[0, "sourire"]] }, k: { visages: [[0, "neutre"], ["Encore", "etonne"]] } },
  d3: { cadre: "duo", k: { visages: [[0, "surpris"]], geste: [[0, "ouvertes"]] }, b: { visages: [[0, "sourire"]] } },
  d4: { cadre: "bas", b: { visages: [[0, "neutre"]], geste: [[0, null], ["erreur", "index"]] }, k: { visages: [[0, "reflexion"]] } },
  d5: { cadre: "duo", k: { visages: [[0, "gene"]] }, b: { visages: [[0, "neutre"]] } },
  d6: { cadre: "duo", b: { visages: [[0, "neutre"]], lacet: [[0, 0]] }, k: { visages: [[0, "gene"]] } },
  d7: { cadre: "bas", k: { visages: [[0, "neutre"]] }, b: { visages: [[0, "neutre"]] } },
  d8: { cadre: "bas", b: { visages: [[0, "neutre"]] }, k: { visages: [[0, "neutre"]] } },
  d9: { cadre: "duo", k: { visages: [[0, "neutre"], ["nous", "interroge"]], lacet: [[0, 0.3], ["nous", 0]] }, b: { visages: [[0, "reflexion"]], lacet: [[0, -0.5], ["nous", 0]] } },
  d10: { cadre: "bas", b: { visages: [[0, "neutre"], ["récitez-la", "sourire"]], geste: [[0, "presente"]] }, k: { visages: [[0, "neutre"]] } },
  d11: { cadre: "duo", k: { visages: [[0, "interroge"]] }, b: { visages: [[0, "sourire"]] } },
  d12: { cadre: "bas", b: { visages: [[0, "neutre"]] }, k: { visages: [[0, "etonne"]] } },
  d13: { cadre: "gros", k: { visages: [[0, "sourire"]] } },
  d14: { cadre: "sortis", texte: "aucun" },
};

export const V06D: React.FC = () => <Video2 m={M06D} dossier="v06d" jeux={JEUX} />;
