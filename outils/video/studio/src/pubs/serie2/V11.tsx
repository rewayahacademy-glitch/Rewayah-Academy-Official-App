/**
 * Vidéo 11, « Comment s'inscrire », à deux, avec les vrais écrans de l'application. Deuxième version (22/12/2026) : le ton et
 * les voix demandés par le directeur (« plus chaleureux entre les deux, avec une voix moins monotone, et plus naturelle »).
 */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { Bruit, creerMoteur, Jeu, Video2 } from "./moteur2";
import mesures from "./mesures/v11.json";
import { PlanBouton, PlanTelephone } from "./scenes/v11";
import textes from "./textes/v11.json";

const LIGNES = textes.lignes as Ligne[];
export const M11 = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>, { fin: 1.9 });

const JEUX: Record<string, Jeu> = {
  k1: { cadre: "bas", k: { visages: [[0, "tendre"], ["Mais", "invite"]], lacet: [[0, 0], ["d'accord", 0.4], ["comment", 0]], roulis: [[0, 0], ["Mais", 3]] }, b: { visages: [[0, "sourire"]], lacet: [[0, -0.4], ["Mais", -0.55]] } },
  k2: {
    cadre: "duo",
    k: { visages: [[0, "amuse"]], lacet: [[0, 0.62]], roulis: [[0, 0], ["montres", 4]], elan: [[0, 0.4], ["montres", 1]] },
    b: { visages: [[0, "tendre"], ["montres", "sourire"]], lacet: [[0, -0.6]], elan: [[0, 0.4]] },
  },
  k3: {
    cadre: "bas",
    b: { visages: [[0, "sourire"], ["qui", "tendre"], ["ou", "sourire"]], geste: [[0, "coeur"], ["D'abord", null]], lacet: [[0, -0.5], ["D'abord", 0], ["qui", -0.4], ["ou", 0]], tangage: [[0, -0.2], ["D'abord", 0], ["qui", 0.4], ["ou", 0]] },
    k: { visages: [[0, "sourire"], ["qui", "tendre"]], lacet: [[0, 0.55], ["qui", 0.4]], tangage: [[0, 0], ["qui", 0.4]] },
  },
  k4: { cadre: "bas", k: { visages: [[0, "invite"]], lacet: [[0, 0.5]], roulis: [[0, 3]] }, b: { visages: [[0, "sourire"]], lacet: [[0, -0.5]] } },
  k5: { cadre: "bas", b: { visages: [[0, "tendre"], ["répond", "sourire"]], lacet: [[0, 0], ["et", -0.35]], tangage: [[0, 0], ["et", 0.3]] }, k: { visages: [[0, "tendre"], ["répond", "surpris"]], lacet: [[0, 0.5], ["et", 0.3]], tangage: [[0, 0], ["et", 0.4]] } },
  // Elle est rassurée, et cela se voit : la main sur le cœur.
  k6: { cadre: "bas", k: { visages: [[0, "sourire"], ["Et", "invite"]], geste: [[0, "coeur"], ["Et", null]], lacet: [[0, 0.55]], roulis: [[0, 4], ["Et", 0]] }, b: { visages: [[0, "tendre"]], lacet: [[0, -0.55]], tangage: [[0, 0], ["rassure", -0.25], ["Et", 0]] } },
  k7: { cadre: "bas", b: { visages: [[0, "sourire"], ["trois", "tendre"], ["heure", "sourire"]], lacet: [[0, 0], ["trois", -0.35], ["heure", 0]], tangage: [[0, 0], ["trois", 0.4], ["heure", 0]] }, k: { visages: [[0, "tendre"], ["heure", "sourire"]], lacet: [[0, 0.3]], tangage: [[0, 0.45]] } },
  k8: { cadre: "duo", k: { visages: [[0, "invite"]], geste: [[0, "ouvertes"]], lacet: [[0, 0.6]], roulis: [[0, 3]], elan: [[0, 0.6]] }, b: { visages: [[0, "tendre"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["quand", -0.25]], elan: [[0, 0.7]] } },
  k9: { cadre: "bas", b: { visages: [[0, "tendre"], ["rend", "sourire"]], lacet: [[0, 0], ["Et", -0.35], ["rend", 0]], geste: [[0, null], ["rend", "ouvertes"]] }, k: { visages: [[0, "tendre"], ["rend", "surpris"]], lacet: [[0, 0.35], ["rend", 0.55]], tangage: [[0, 0.4], ["rend", 0]] } },
  k10: { cadre: "duo", k: { visages: [[0, "surpris"]], lacet: [[0, 0.62]], elan: [[0, 1]] }, b: { visages: [[0, "tendre"], ["Tout", "amuse"]], lacet: [[0, -0.6]], elan: [[0, 0.5]] } },
  k11: { cadre: "duo", b: { visages: [[0, "sourire"]], geste: [[0, "ouvertes"]], lacet: [[0, -0.55]], tangage: [[0, 0], ["Tout", -0.35]], elan: [[0, 0.8]] }, k: { visages: [[0, "surpris"], ["Tout", "sourire"]], lacet: [[0, 0.62]], elan: [[0, 0.7]] } },
  k12: { cadre: "bas", k: { visages: [[0, "invite"]], lacet: [[0, 0.5]] }, b: { visages: [[0, "sourire"]], lacet: [[0, -0.5]] } },
  k13: { cadre: "bas", b: { visages: [[0, "sourire"], ["prévient", "tendre"], ["étape", "sourire"]], lacet: [[0, 0], ["et", -0.35], ["étape", 0]] }, k: { visages: [[0, "tendre"], ["étape", "sourire"]], lacet: [[0, 0.35], ["étape", 0.5]], tangage: [[0, 0.4], ["étape", 0]] } },
  k14: { cadre: "duo", k: { visages: [[0, "sourire"], ["simple", "amuse"]], lacet: [[0, 0.55]], roulis: [[0, 0], ["simple", 4]], elan: [[0, 0.5]] }, b: { visages: [[0, "tendre"], ["simple", "amuse"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["simple", -0.3]], elan: [[0, 0.7]] } },
  // Il ouvre les mains, elle pose la sienne sur le cœur : « on vous attend ».
  k15: {
    cadre: "duo",
    b: { visages: [[0, "sourire"]], geste: [[0, null], ["on", "ouvertes"]], lacet: [[0, -0.2], ["on", 0]], elan: [[0, 0.5]] },
    k: { visages: [[0, "tendre"], ["attend", "sourire"]], geste: [[0, null], ["vous", "coeur"]], lacet: [[0, 0.3], ["on", 0]], elan: [[0, 0.6]] },
  },
};

const PLANS = [{ de: "k1", plan: PlanBouton }, { de: "k3", a: "k13", plan: PlanTelephone }];
const q = M11.quand;
const sons = () => (
  <>
    <Bruit nom="appui-1" a={q("k1", "d'accord") + 0.08} />
    <Bruit nom="porte" a={q("k1", "Mais") - 0.1} plus={-2} duree={0.9} />
    <Bruit nom="appui-2" a={q("k3", "enfant") - 0.03} />
    <Bruit nom="envoi" a={M11.DEBUT.k4 + 0.4} />
    <Bruit nom="bulle-3" a={q("k5", "répond") - 0.1} />
    {["choisissez", "trois", "jours"].map((x, i) => <Bruit key={x} nom={(["tic-1", "tic-2", "tic-3"] as const)[i]} a={q("k7", x) + 0.05} />)}
    <Bruit nom="appui-1" a={q("k7", "heure") + 0.04} />
    <Bruit nom="page-2" a={q("k9", "rend") - 0.1} plus={-2} />
    {["le", "pour", "et", "chaque"].map((x, i) => <Bruit key={x} nom={(["tic-4", "tic-2", "tic-1", "tic-3"] as const)[i]} a={q("k13", x) + (i === 3 ? 0.15 : 0.05)} />)}
  </>
);

const SANS_ECRAN = new Set(["k1", "k2", "k8", "k10", "k11", "k14", "k15"]);
/** La fin officielle commence quand il dit l'adresse. */
const FIN_APRES = q("k15", "rewayahacademy.com") - 0.12 - (M11.DEBUT.k15 - 0.1);
export const V11: React.FC = () => (
  <Video2 m={M11} dossier="v11" jeux={JEUX} plans={PLANS} sons={sons} finApres={FIN_APRES} promo
    mention={(id) => (SANS_ECRAN.has(id) ? "Personnages dessinés · voix de synthèse" : "Écrans de démonstration · prénom fictif · voix de synthèse")} />
);
