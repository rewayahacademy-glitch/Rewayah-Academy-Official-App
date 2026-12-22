/**
 * Vidéo 6, « Qui vous écoute ? », à deux. Deuxième version (22/12/2026), après l'avis du directeur : « il faut juste que ça
 * soit plus chaleureux entre les deux, avec une voix moins monotone, et plus naturelle ».
 * Ils se tutoient, comme un frère et une sœur ; ils disent « vous » à la personne qui regarde.
 */
import React from "react";
import type { Ligne, Mesure } from "./types";
import { Bruit, creerMoteur, Jeu, Plan, Video2 } from "./moteur2";
import { Envoi, Nuits, Onde, PAS_ERREUR, Sourates } from "./scenes/v06";
import mesures from "./mesures/v06d.json";
import textes from "./textes/v06d.json";

const LIGNES = textes.lignes as Ligne[];
export const M06D = creerMoteur(LIGNES, mesures as unknown as Record<string, Mesure>, { fin: 1.9 });
const M = M06D, q = M.quand;

// Les instants des illustrations : toujours un mot, jamais une seconde écrite à la main.
const R_ONDE = { debut: M.debutPlan("d5"), erreur: q("d5", "erreur"), repete: q("d5", "répète"), plus: q("d5", "cent") + 0.34, fin: M.finPlan("d5") };
const R_NUITS = {
  debut: M.debutPlan("d8"), question: q("d8", "qui") + 0.1, livre: q("d8", "Coran") - 0.1, prophete: q("d8", "Prophète") - 0.08, jibril: q("d9", "Jibril") - 0.08,
  nuits: q("d9", "Chaque"), nuitsFin: q("d9", "Ramadan") + 0.5, arabe: M.finVoix("d9") - 0.25, ferme: q("d10", "Et") - 0.3,
};
const R_SOURATES = {
  cartes: q("d12", "prenez"), choix: q("d12", "mieux") - 0.1, recite: q("d12", "récitez-la") - 0.1, sait: q("d12", "quelqu'un"), sortie1: M.finPlan("d12") - 0.12,
  retour: M.debutPlan("d14"), couvercle: q("d14", "là") + 0.05, trouve: q("d14", "erreurs"), fin: M.finPlan("d14"),
};
const R_ENVOI = { depart: q("d17", "Envoyez-lui") + 0.2 };
const PlanOnde: Plan = (p) => <Onde {...p} r={R_ONDE} />;
const PlanNuits: Plan = (p) => <Nuits {...p} r={R_NUITS} />;
const PlanSourates: Plan = (p) => <Sourates {...p} r={R_SOURATES} />;
const PlanEnvoi: Plan = (p) => <Envoi {...p} r={R_ENVOI} />;

/** Celui qui écoute réagit sur le dernier mot de l'autre, une demi-seconde avant de répondre : c'est là que se voit l'affection. */
const JEUX: Record<string, Jeu> = {
  // Elle s'adresse à vous, avec le sourire…
  d1: { cadre: "gros", accent: ["qui", "vous", "écoute"], k: { visages: [[0, "tendre"], ["qui", "invite"]], roulis: [[0, 0], ["qui", 3]], tangage: [[0, 0], ["Coran", -0.1], ["qui", 0.08]] } },
  // …puis se tourne vers lui, taquine.
  d2: {
    cadre: "duo",
    k: { visages: [[0, "amuse"]], lacet: [[0, 0.62]], roulis: [[0, 0], ["frère", 3]], elan: [[0, 0.4], ["frère", 1]] },
    b: { visages: [[0, "neutre"], ["toi", "surpris"], ["frère", "sourire"]], lacet: [[0, 0], ["toi", -0.6]], elan: [[0, 0]] },
  },
  d3: {
    cadre: "duo",
    b: { visages: [[0, "surpris"], ["Mon", "tendre"], ["Encore", "sourire"]], geste: [[0, "coeur"]], lacet: [[0, -0.6], ["Mon", -0.35]], tangage: [[0, 0], ["enseignant", -0.3], ["Encore", 0.05]], elan: [[0, 0], ["Encore", 0.7]] },
    k: { visages: [[0, "amuse"], ["enseignant", "tendre"], ["aujourd'hui", "surpris"]], lacet: [[0, 0.6]], roulis: [[0, 3], ["aujourd'hui", -3]], elan: [[0, 0.8], ["aujourd'hui", 0.1]] },
  },
  d4: {
    cadre: "duo",
    k: { visages: [[0, "surpris"], ["Tu", "amuse"], ["encore", "amuse"]], geste: [["Tu", "ouvertes"], ["encore", null]], lacet: [[0, 0.62]], roulis: [[0, -3], ["Tu", 2], ["t'écoute", 5]], elan: [[0, 0.1], ["t'écoute", 1]] },
    b: { visages: [[0, "sourire"], ["Coran", "amuse"], ["encore", "rire"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["encore", -0.28]], elan: [[0, 0.5]] },
  },
  d5: {
    cadre: "bas",
    b: { visages: [[0, "amuse"], ["Une", "tendre"], ["l'entend", "reflexion"]], lacet: [[0, -0.35], ["erreur", -0.4], ["l'entend", 0]], tangage: [[0, -0.1], ["erreur", 0.45], ["l'entend", 0]] },
    k: { visages: [[0, "amuse"], ["erreur", "neutre"], ["plus", "touche"]], lacet: [[0, 0.5], ["erreur", 0.35]], tangage: [[0, 0], ["erreur", 0.5]] },
  },
  d6: {
    cadre: "duo",
    k: { visages: [[0, "touche"], ["années", "touche"]], lacet: [[0, 0.62]], roulis: [[0, 0], ["années", 4]], elan: [[0, 0.3], ["années", 0.9]] },
    b: { visages: [[0, "tendre"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["années", -0.3]], elan: [[0, 0.7]] },
  },
  // Il répond doucement, en secouant un peu la tête.
  d7: {
    cadre: "duo",
    b: { visages: [[0, "touche"]], lacet: [[0, -0.55], ["jamais", -0.3], ["savoir", -0.5]], tangage: [[0, -0.15]], elan: [[0, 0.6]] },
    k: { visages: [[0, "touche"], ["savoir", "reflexion"]], lacet: [[0, 0.6], ["savoir", 0.35]], tangage: [[0, 0], ["savoir", -0.15]] },
  },
  // La nuit : visages calmes, tournés vers l'image. Aucun sourire large, aucun rire.
  d8: { cadre: "bas", k: { visages: [[0, "tendre"], ["Coran", "grave"]], lacet: [[0, 0.6], ["Coran", 0.3]], tangage: [[0, 0], ["Coran", 0.45]] }, b: { visages: [[0, "grave"]], lacet: [[0, -0.5]], tangage: [[0, 0], ["Prophète", 0.45]] } },
  d9: { cadre: "bas", b: { visages: [[0, "grave"]], lacet: [[0, -0.4], ["Chaque", -0.35]], tangage: [[0, 0.1], ["Chaque", 0.5]] }, k: { visages: [[0, "grave"]], lacet: [[0, 0.3]], tangage: [[0, 0.5]] } },
  d10: {
    cadre: "bas",
    k: { visages: [[0, "grave"], ["Et", "touche"]], lacet: [[0, 0.3], ["Et", 0.6]], tangage: [[0, 0.45], ["Et", 0]], roulis: [[0, 0], ["nous", 4]] },
    b: { visages: [[0, "grave"], ["nous", "tendre"]], lacet: [[0, -0.35], ["Et", -0.6]], tangage: [[0, 0.5], ["Et", 0]] },
  },
  // La main sur le cœur : il est d'accord, et il le lui dit.
  d11: {
    cadre: "duo",
    b: { visages: [[0, "tendre"]], geste: [[0, "coeur"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["raison", -0.35], ["sœur", -0.05]], elan: [[0, 0.9]] },
    k: { visages: [[0, "touche"], ["raison", "tendre"]], lacet: [[0, 0.6]], roulis: [[0, 4]], elan: [[0, 0.8]] },
  },
  d12: {
    cadre: "bas",
    b: { visages: [[0, "tendre"], ["mieux", "sourire"]], geste: [[0, "presente"], ["récitez-la", null]], lacet: [[0, 0], ["prenez", -0.35], ["sait", 0]], tangage: [[0, 0], ["prenez", 0.45], ["sait", 0]] },
    k: { visages: [[0, "tendre"], ["mieux", "sourire"], ["sait", "invite"]], lacet: [[0, 0.5], ["prenez", 0.3], ["sait", 0.55]], tangage: [[0, 0], ["prenez", 0.5], ["sait", 0]] },
  },
  d13: {
    cadre: "duo",
    k: { visages: [[0, "surpris"], ["Mais", "amuse"]], lacet: [[0, 0.62]], roulis: [[0, 3], ["pourquoi", -3]], elan: [[0, 0.2], ["pourquoi", 0.9]] },
    b: { visages: [[0, "amuse"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["pourquoi", -0.25]], elan: [[0, 0.8]] },
  },
  // Comme un secret ; puis ils rient ensemble.
  d14: {
    cadre: "bas",
    b: { visages: [[0, "amuse"], ["erreurs", "sourire"], ["cachent", "rire"]], lacet: [[0, -0.6], ["erreurs", -0.35], ["cachent", -0.6]], tangage: [[0, 0.1], ["erreurs", 0.4], ["cachent", -0.05]] },
    k: { visages: [[0, "invite"], ["erreurs", "surpris"], ["cachent", "rire"]], lacet: [[0, 0.5], ["erreurs", 0.3], ["cachent", 0.6]], tangage: [[0, 0], ["erreurs", 0.5], ["cachent", 0]] },
  },
  // Ils finissent la phrase l'un de l'autre : elle, lui, elle.
  d15: {
    cadre: "duo",
    k: { visages: [[0, "rire"], ["Moi", "amuse"], ["appeler", "sourire"]], geste: [["Moi", "coeur"]], lacet: [[0, 0.62], ["appeler", 0.45]], roulis: [[0, 3], ["appeler", -2]], elan: [[0, 0.5]] },
    b: { visages: [[0, "rire"], ["sais", "sourire"]], lacet: [[0, -0.6]], tangage: [[0, 0], ["appeler", -0.2]], elan: [[0, 0.7]] },
  },
  d16: {
    cadre: "duo",
    b: { visages: [[0, "invite"]], geste: [[0, "presente"]], lacet: [[0, 0]], roulis: [[0, -3]], elan: [[0, 0.3]] },
    k: { visages: [[0, "sourire"]], lacet: [[0, 0.5]], elan: [[0, 0.4]] },
  },
  d17: {
    cadre: "duo",
    k: { visages: [[0, "sourire"], ["vidéo", "enthousiaste"]], geste: [[0, "ouvertes"]], lacet: [[0, 0]], roulis: [[0, 2]], elan: [[0, 0.3]] },
    b: { visages: [[0, "sourire"]], lacet: [[0, -0.5], ["vidéo", -0.1]], elan: [[0, 0.4]] },
  },
  // Ils vous parlent tous les deux ; la fin officielle ne vient qu'avec l'adresse.
  d18: {
    cadre: "duo",
    b: { visages: [[0, "tendre"], ["est", "sourire"]], geste: [[0, null], ["on", "ouvertes"]], lacet: [[0, -0.1], ["on", 0]], tangage: [[0, 0], ["là", -0.2]], elan: [[0, 0.5]] },
    k: { visages: [[0, "tendre"], ["on", "sourire"]], geste: [[0, null], ["on", "coeur"]], lacet: [[0, 0.3], ["on", 0]], roulis: [[0, 2]], elan: [[0, 0.7]] },
  },
};

const PLANS = [{ de: "d5", plan: PlanOnde }, { de: "d8", a: "d10", plan: PlanNuits }, { de: "d12", a: "d14", plan: PlanSourates }, { de: "d17", plan: PlanEnvoi }];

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

/** La fin officielle commence quand il dit l'adresse. */
const FIN_APRES = q("d18", "rewayahacademy.com") - 0.12 - (M.DEBUT.d18 - 0.1);
/** Deux paires de voix sur la même parole, donc la même image : `v06d` (les voix du modèle) ou `v06d-timbre` (celles du 21/12). */
export const V06D: React.FC<{ dossier?: string }> = ({ dossier = "v06d" }) => <Video2 m={M06D} dossier={dossier} jeux={JEUX} plans={PLANS} sons={sons} finApres={FIN_APRES} />;
