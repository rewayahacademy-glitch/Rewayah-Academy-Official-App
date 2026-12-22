/** Mini-série animée : les visages. Un nom, un réglage ; on passe de l'un à l'autre par des ressorts (`jeu.ts`). */
import { NEUTRE } from "./gens";
import type { Visage } from "./tete";

const V = (p: Partial<Visage>): Visage => ({ ...NEUTRE, ...p });
export const HUMEURS = {
  neutre: V({}),
  doux: V({ c: 0.7, rieur: 0.35, lourd: 0.18, sg: 0.1, sd: 0.1, inquiet: 0.15, l: 1.05 }),
  content: V({ c: 0.95, rieur: 0.5, oeil: 0.95, dents: 1, o: 0.22, l: 1.18, sg: 0.25, sd: 0.25, rouge: 0.2 }),
  /** Le grand rire : la bouche mange le visage, les yeux se ferment en arc. */
  rire: V({ c: 1, rieur: 1, oeil: 0.02, dents: 1, o: 1.15, l: 1.32, sg: 0.7, sd: 0.7, rouge: 0.4 }),
  rireFou: V({ c: 1, rieur: 1, oeil: 0.02, dents: 1, dentsB: 0.8, o: 1.4, l: 1.42, sg: 1, sd: 1, inquiet: 0.7, rouge: 0.55, larme: 0.8 }),
  /** Le rire qu'on avale : joues gonflées, lèvres serrées, larmes aux yeux. */
  avale: V({ c: 0.35, rieur: 0.75, oeil: 0.34, o: 0, l: 0.52, joue: 1, sg: 0.75, sd: 0.75, inquiet: 0.9, rouge: 0.8, larme: 0.35, sueur: 0.0 }),
  fier: V({ c: 0.8, rieur: 0.3, lourd: 0.62, sg: 0.55, sd: 0.55, l: 1.1, ry: 0.15 }),
  malin: V({ c: 0.75, dec: 0.7, lourd: 0.42, sg: -0.1, sd: 0.65, l: 1.02, rieur: 0.3 }),
  /** Le regard noir de maman : rien ne bouge, sauf un sourcil. */
  noir: V({ c: -0.35, lourd: 0.5, coin: -0.7, fronce: 0.85, sg: -0.35, sd: -0.35, l: 0.82, iris: 0.92 }),
  gronde: V({ c: -0.55, coin: -1, fronce: 1, sg: -0.2, sd: -0.2, o: 0.55, dents: 1, dentsB: 0.8, l: 1.12, oeil: 1.1, iris: 0.86 }),
  soupcon: V({ c: -0.2, dec: -0.5, lourd: 0.5, oeilD: -0.25, sg: 0.85, sd: -0.35, fronce: 0.3, l: 0.85 }),
  surpris: V({ c: 0, oeil: 1.32, lourd: 0, iris: 0.82, sg: 1.1, sd: 1.1, o: 0.55, l: 0.62 }),
  stupeur: V({ c: -0.1, oeil: 1.5, lourd: 0, iris: 0.62, sg: 1.35, sd: 1.35, o: 0.95, l: 0.72, inquiet: 0.35 }),
  panique: V({ c: -0.7, oeil: 1.42, lourd: 0, iris: 0.6, sg: 1, sd: 1, inquiet: 1, o: 0.45, dents: 1, dentsB: 1, l: 1.25, sueur: 1 }),
  innocent: V({ c: 0.5, oeil: 1.18, lourd: 0, iris: 1.12, sg: 0.8, sd: 0.8, inquiet: 0.5, l: 0.72, rx: 0.5, ry: -0.7 }),
  chut: V({ c: 0, oeil: 1.15, lourd: 0, sg: 0.6, sd: 0.6, o: 0.1, l: 0.45, inquiet: 0.2 }),
  concentre: V({ c: -0.1, lourd: 0.34, fronce: 0.55, sg: 0.05, sd: 0.05, l: 0.72, dec: 0.4, ry: 0.4 }),
  touche: V({ c: 0.2, inquiet: 0.95, sg: 0.45, sd: 0.45, coin: 0.5, oeil: 1.06, lourd: 0.05, l: 0.92, larme: 0.4 }),
  pleure: V({ c: 0.1, inquiet: 1, sg: 0.5, sd: 0.5, coin: 0.9, oeil: 0.72, lourd: 0.2, l: 0.95, larme: 1, rouge: 0.3 }),
  triste: V({ c: -0.45, inquiet: 0.9, sg: 0.15, sd: 0.15, coin: 0.8, lourd: 0.42, l: 0.88, ry: 0.55 }),
  grave: V({ c: -0.12, inquiet: 0.35, sg: 0.05, sd: 0.05, lourd: 0.24, l: 0.92 }),
  gene: V({ c: -0.3, inquiet: 0.9, sg: 0.5, sd: 0.5, o: 0.16, dents: 1, dentsB: 0.6, l: 1.05, oeil: 1.05, rx: 0.8, sueur: 0.7 }),
  blase: V({ c: -0.15, lourd: 0.82, sg: 0.25, sd: 0.25, l: 0.9 }),
  /** Le sourire qui tombe : les yeux ont vu, la bouche n'a pas encore compris. */
  tombe: V({ c: 0.12, oeil: 1.2, lourd: 0, iris: 0.78, sg: 0.45, sd: 0.45, inquiet: 0.55, o: 0.12, l: 0.86 }),
  dort: V({ oeil: 0.02, c: 0.2, o: 0.18, l: 0.7, lourd: 0.6 }),
} satisfies Record<string, Visage>;
export type Humeur = keyof typeof HUMEURS;
