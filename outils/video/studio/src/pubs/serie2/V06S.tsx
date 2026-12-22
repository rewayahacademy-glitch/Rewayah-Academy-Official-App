/** Vidéo 6, « Qui vous écoute ? », version à un seul présentateur (à comparer avec V06D). */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { creerMoteur, Jeu, Video2 } from "./moteur2";
import mesures from "./mesures/v06s.json";
import textes from "./textes/v06s.json";

const LIGNES = textes.lignes as Ligne[];
export const M06S = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>, { ecart: 0.18 });

const JEUX: Record<string, Jeu> = {
  s1: { cadre: "gros", accent: ["qui", "vous", "écoute"], b: { visages: [[0, "interroge"]] } },
  s2: { cadre: "moyen", b: { visages: [[0, "neutre"], ["quelqu'un", "sourire"]], geste: [[0, "coeur"]] } },
  s3: { cadre: "bas", cote: "d", b: { visages: [[0, "neutre"]], geste: [[0, null], ["erreur", "index"]] } },
  s4: { cadre: "gros", b: { visages: [[0, "gene"], ["sans", "neutre"]] } },
  s5: { cadre: "bas", cote: "g", b: { visages: [[0, "neutre"]] } },
  s6: { cadre: "gros", b: { visages: [[0, "neutre"], ["nous", "interroge"]] } },
  s7: { cadre: "bas", cote: "d", b: { visages: [[0, "neutre"], ["récitez-la", "sourire"]], geste: [[0, "presente"]] } },
  s8: { cadre: "bas", cote: "d", b: { visages: [[0, "interroge"], ["là", "neutre"]] } },
  s9: { cadre: "gros", b: { visages: [[0, "sourire"]] } },
  s10: { cadre: "sortis", texte: "aucun" },
};

export const V06S: React.FC = () => <Video2 m={M06S} dossier="v06s" jeux={JEUX} />;
