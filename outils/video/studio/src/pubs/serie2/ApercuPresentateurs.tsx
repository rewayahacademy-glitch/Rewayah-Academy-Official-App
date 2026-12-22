/** Planche et film d'essai des deux présentateurs (`Presentateur.tsx`). Ébauche : l'agent « personnages » la remplit. */
import React from "react";
import { AbsoluteFill } from "remotion";
import { THEME } from "../serie/moteur";

export const PlanchePresentateurs: React.FC = () => <AbsoluteFill style={{ backgroundColor: THEME.fond }} />;
export const FilmPresentateurs: React.FC = () => <AbsoluteFill style={{ backgroundColor: THEME.fond }} />;
