/** Illustrations de la vidéo 6, « Qui vous écoute ? » (première ébauche, reprise par l'agent « scènes »). */
import React from "react";
import type { Moteur } from "../temps";

/** Les instants dont les scènes ont besoin ; les deux versions (dialogue, seul) donnent les leurs. */
export type Reperes = Record<string, number>;
export const Onde: React.FC<{ t: number; m: Moteur; r: Reperes }> = () => null;
export const Nuits: React.FC<{ t: number; m: Moteur; r: Reperes }> = () => null;
export const Sourates: React.FC<{ t: number; m: Moteur; r: Reperes }> = () => null;
export const Envoi: React.FC<{ t: number; m: Moteur; r: Reperes }> = () => null;
