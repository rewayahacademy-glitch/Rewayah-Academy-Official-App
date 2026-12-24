/**
 * Les vignettes des vidéos : ce qui est commun à toutes. Une image debout de 1080 sur 1920.
 * Tout ce qui se lit tient entre y = 240 et y = 1680 : TikTok montre le milieu (3 sur 4) dans la page du compte.
 * Le coin en bas à gauche reste vide : TikTok et Facebook y écrivent le nombre de vues.
 */
import React from "react";
import { EXPRESSIONS, Presentateur } from "../studio/src/composants/Presentateur";
import type { Visage } from "../studio/src/composants/Ustadh";
import type { Bouche, Etat, NomGeste, Qui } from "../studio/src/pubs/serie2/types";

export const K = { violet: "#8652E6", vif: "#6538E4", lilas: "#DCCAFD", lavande: "#C9AEFF", profond: "#4E2983", nuit: "#25113F", encre: "#110E20", blanc: "#FFFFFF" };
export const L = 1080, H = 1920;
const REPOS: Bouche = { ouvre: 0, large: 1, ferme: 0 };

/** Un visage de la bibliothèque, puis ce qu'on pousse plus loin pour qu'il se lise à la taille d'un timbre. */
export const visage = (nom: string, plus: Partial<Visage> = {}): Visage => ({ ...EXPRESSIONS[nom], ...plus });

/** Le personnage. `yeux` : l'endroit exact où tombent ses yeux ; `large` : la largeur de son visage, en points de l'image. */
export const Tete: React.FC<{ qui: Qui; yeux: [number, number]; large: number; v: Visage; bouche?: Partial<Bouche>; lacet?: number; tangage?: number; roulis?: number; regard?: { x: number; y: number }; geste?: NomGeste; paupieres?: number; t?: number }> =
  ({ qui, yeux, large, v, bouche, lacet = 0, tangage = 0, roulis = 0, regard = { x: 0, y: 0 }, geste, paupieres, t = 0.2 }) => {
    const taille = (large / 224) * 760, k = taille / 760;
    const etat: Etat = { qui, x: yeux[0], y: yeux[1] + (760 - 295) * k, taille, t, lacet, tangage, roulis, regard, visage: v, bouche: { ...REPOS, ...bouche }, force: 0, ecoute: 0, relief: true, paupieres, ...(geste ? { geste: { nom: geste, k: 1 } } : {}) };
    return <Presentateur {...etat} />;
  };

/** L'arche de la maison, derrière le personnage. */
export const Arche: React.FC<{ x: number; haut: number; large: number; couleur: string }> = ({ x, haut, large, couleur }) => (
  <div style={{ position: "absolute", left: x - large / 2, top: haut, width: large, height: H - haut + 40, borderRadius: `${large / 2}px ${large / 2}px 0 0`, background: couleur }} />
);

/** Des mots posés sur une bande pleine, un peu penchée : lisibles sur n'importe quel fond. */
export const Bande: React.FC<{ x: number; y: number; taille: number; fond: string; encre: string; tourne?: number; marge?: [number, number]; rayon?: number; children: React.ReactNode }> =
  ({ x, y, taille, fond, encre, tourne = 0, marge = [0.1, 0.26], rayon = 0.2, children }) => (
    <div style={{ position: "absolute", left: x, top: y, transform: `translate(-50%, -50%) rotate(${tourne}deg)`, background: fond, color: encre, borderRadius: taille * rayon, padding: `${taille * marge[0]}px ${taille * marge[1]}px ${taille * (marge[0] + 0.05)}px`,
      font: `900 ${taille}px/1 'DM Sans'`, letterSpacing: "-0.045em", whiteSpace: "nowrap", fontVariationSettings: "'opsz' 40" }}>{children}</div>
  );
/** Des mots nus, très gros. */
export const Mots: React.FC<{ x: number; y: number; taille: number; encre: string; tourne?: number; children: React.ReactNode; style?: React.CSSProperties }> = ({ x, y, taille, encre, tourne = 0, children, style }) => (
  <div style={{ position: "absolute", left: x, top: y, transform: `translate(-50%, -50%) rotate(${tourne}deg)`, color: encre, font: `900 ${taille}px/0.9 'DM Sans'`, letterSpacing: "-0.05em", whiteSpace: "nowrap", textAlign: "center", fontVariationSettings: "'opsz' 40", ...style }}>{children}</div>
);

/** Le logo officiel dans sa pastille, toujours au même endroit : en haut à droite, dans ce que TikTok garde. */
export const Pastille: React.FC<{ fond: string; blanc: string; violet: string; clair?: boolean }> = ({ fond, blanc, violet, clair }) => (
  <div style={{ position: "absolute", left: 896, top: 310, width: 124, height: 124, borderRadius: 62, background: fond, display: "flex", alignItems: "center", justifyContent: "center" }}>
    <img src={clair ? violet : blanc} style={{ width: 82, height: 82 }} />
  </div>
);

/** Un trait clair autour du personnage, comme un autocollant : il se détache même en tout petit. */
export const Decoupe: React.FC<{ couleur?: string; trait?: number; children: React.ReactNode }> = ({ couleur = K.blanc, trait = 9, children }) => {
  const o = [[1, 0], [-1, 0], [0, 1], [0, -1], [0.7, 0.7], [-0.7, 0.7], [0.7, -0.7], [-0.7, -0.7]].map(([x, y]) => `drop-shadow(${x * trait}px ${y * trait}px 0 ${couleur})`).slice(0, 4).join(" ");
  return <div style={{ position: "absolute", inset: 0, filter: o }}>{children}</div>;
};
/** Une bulle : une bande avec sa petite queue. `queue` : où elle sort, en part de la largeur ; `vers` : de quel côté elle penche. */
export const Bulle: React.FC<{ x: number; y: number; taille: number; fond: string; encre: string; tourne?: number; queue?: number; vers?: 1 | -1; children: React.ReactNode }> = ({ x, y, taille, fond, encre, tourne = 0, queue, vers = 1, children }) => (
  <div style={{ position: "absolute", left: x, top: y, transform: `translate(-50%, -50%) rotate(${tourne}deg)`, background: fond, color: encre, borderRadius: Math.max(34, taille * 0.24), padding: `${taille * 0.13}px ${taille * 0.3}px ${taille * 0.19}px`, font: `900 ${taille}px/1 'DM Sans'`, letterSpacing: "-0.045em", whiteSpace: "nowrap", fontVariationSettings: "'opsz' 40" }}>
    {queue !== undefined && <svg width={90} height={84} viewBox="0 0 90 84" style={{ position: "absolute", left: `${queue * 100}%`, bottom: -66, transform: `scaleX(${vers})` }}><path d="M0 0 L 74 0 C 66 34, 50 62, 8 82 C 24 56, 20 28, 0 0 Z" fill={fond} /></svg>}
    {children}
  </div>
);
