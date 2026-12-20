/**
 * Icône Phosphor (la seule famille d'icônes de l'application), par son point de code.
 * Les codes viennent de `lib/core/icons/app_icons.dart` et de la police `Phosphor-Regular.ttf`.
 *
 * Props : `nom` (clé de `ICONES`), `taille` (points), `couleur`, `pleine` (graisse pleine).
 */
import React from "react";
import { P } from "../../marque/jetons";

export const ICONES = {
  sablier: 0xe2b2,
  livres: 0xe758,
  son: 0xe44a,
  cible: 0xe47c,
  quitter: 0xe42a,
  cloche: 0xe0ce,
  maison: 0xe2c2,
  foyer: 0xe68e,
  historique: 0xe1a0,
  personne: 0xe4c2,
  horloge: 0xe19a,
  appareils: 0xeba4,
  livreOuvert: 0xe0e6,
  fleche: 0xe06c,
  plus: 0xe3d4,
  courbe: 0xe154,
  microCoupe: 0xe328,
  cameraCoupee: 0xe4dc,
  globe: 0xe288,
  calendrier: 0xe10a,
  coche: 0xe184,
  chemin: 0xe39c,
  signet: 0xe0ea,
  loupe: 0xe30c,
  oeil: 0xe220,
} as const;

export const Icone: React.FC<{ nom: keyof typeof ICONES; taille?: number; couleur?: string; pleine?: boolean }> = ({ nom, taille = 20, couleur, pleine }) => (
  <span style={{ fontFamily: pleine ? P.iconesPleines : P.icones, fontSize: taille, lineHeight: 1, color: couleur, display: "inline-block", width: taille, height: taille, flex: "none" }}>
    {String.fromCodePoint(ICONES[nom])}
  </span>
);
