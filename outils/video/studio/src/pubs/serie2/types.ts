/**
 * Les types communs de la deuxième série (22/12/2026) : qui parle, ce que la voix mesure, l'état d'un présentateur.
 * Le texte de chaque vidéo est dans `textes/<video>.json` (source unique : voix, sous-titres français, sous-titres anglais).
 */
import type { Main, Visage } from "../../composants/Ustadh";

/** b = Sayyid Bilal, k = Sayyida Khadija. */
export type Qui = "b" | "k";

/**
 * Une phrase. `dit` : ce que la voix lit, si ce n'est pas ce qui est écrit. `avant` / `apres` : silences ajoutés (s).
 * `muet` : la voix se tait, la traduction de cette parole de la banque se lit à l'écran (directeur, 24/12/2026 : « Le Coran, une invocation ou le nom
 * d'Allah ne sont jamais dits par une voix de synthèse »). Sa durée vient de `serie-voix/muet.py`. `muet: "nom"` : le Nom seul, que l'image montre.
 * `tait` : les derniers mots de la phrase sont écrits, et personne ne les dit (« qu'Allah l'agrée »).
 */
export type Ligne = { id: string; qui: Qui; texte: string; dit?: string; en: string; avant?: number; apres?: number; muet?: string; tait?: number };

/** Ce que la machine mesure sur le fichier de voix d'une phrase (écrit par serie-voix/caler2.py), à 30 images par seconde. */
export type Mesure = {
  duree: number;
  /** [début, fin] de chaque mot de ce que la voix dit, en secondes depuis le début du fichier. */
  mots: [number, number][];
  /** Une lettre par image : M fermée, F dents sur la lèvre, A grande ouverte, E moyenne, I étirée, O ronde, U petite et ronde, S étroite, X repos. */
  levres: string;
  /** La force de la voix, un chiffre de 0 à 9 par image. */
  force: string;
};

/** La bouche à un instant : tout est lissé entre les images. */
export type Bouche = {
  /** 0 fermée … 1 grande ouverte. */
  ouvre: number;
  /** 0.4 très ronde (« ou ») … 1 au repos … 1.25 étirée (« i »). */
  large: number;
  /** 0 … 1 : lèvres serrées (m, b, p) ou dents sur la lèvre (f, v). */
  ferme: number;
};

export type NomGeste = Main | "index" | "ouvertes" | "coeur" | "livre";

/** L'état complet d'un présentateur à un instant ; le moteur le calcule, `Presentateur` le dessine. */
export type Etat = {
  qui: Qui;
  /** Milieu du bas du buste, en pixels de la vidéo ; `taille` : hauteur du dessin, buste compris. */
  x: number; y: number; taille: number;
  /** Temps de la vidéo (s) : respiration, clignements, petits mouvements. */
  t: number;
  /** -1 tourné vers la gauche de l'image … 0 face à la caméra … 1 tourné vers la droite. */
  lacet: number;
  /** -1 la tête baissée … 1 levée. */
  tangage: number;
  /** Degrés : la tête penche sur le côté. */
  roulis: number;
  /** -1 … 1 : où regardent les pupilles, par rapport à la tête. */
  regard: { x: number; y: number };
  visage: Visage;
  bouche: Bouche;
  /** 0 … 1 : force de la voix, lissée (petits mouvements de tête, sourcils). */
  force: number;
  /** 0 … 1 : il écoute l'autre (hochements lents, clignements plus calmes). */
  ecoute: number;
  geste?: { nom: NomGeste; k: number; cible?: { x: number; y: number } };
  /** Degrés : le buste penche. */
  penche?: number;
  opacite?: number;
  /** Image fixe vue de très près (les vignettes) : joues, ombre de la coiffe, lumières. Absent dans les vidéos : rien n'y change. */
  relief?: boolean;
  /** Image fixe : 0 … 1, les paupières baissées (il lit). */
  paupieres?: number;
};
