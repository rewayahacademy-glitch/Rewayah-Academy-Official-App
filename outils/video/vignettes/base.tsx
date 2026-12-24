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

/** Les mots, toujours au même endroit : à gauche, sous le logo. Le mot qui compte est dans un cadre penché, comme le mot allumé de nos sous-titres. */
export const Ligne: React.FC<{ y: number; taille: number; encre: string; children: React.ReactNode }> = ({ y, taille, encre, children }) => (
  <div style={{ position: "absolute", left: 62, top: y, color: encre, ...lettres(taille) }}>{children}</div>
);
const lettres = (taille: number): React.CSSProperties => ({ font: `800 ${taille}px/0.98 'DM Sans'`, letterSpacing: "-0.045em", whiteSpace: "nowrap" });
/** Le cadre. `queue` en fait une bulle : sa pointe sort de l'image, du côté de celui qui parle et qu'on ne voit pas. */
export const Cadre: React.FC<{ y: number; taille: number; fond: string; encre: string; queue?: boolean; children: React.ReactNode }> = ({ y, taille, fond, encre, queue, children }) => (
  <div style={{ position: "absolute", left: 56, top: y, transform: "rotate(-2deg)", transformOrigin: "0 50%", background: fond, color: encre, borderRadius: taille * 0.17, padding: `${taille * 0.02}px ${taille * 0.17}px ${taille * 0.17}px ${taille * 0.14}px`, ...lettres(taille) }}>
    {queue && <svg width={420} height={300} viewBox="-30 -170 420 300" style={{ position: "absolute", left: "calc(100% - 30px)", bottom: -130 }}><path d="M-30 -168 L 0 -150 C 96 -138, 214 -74, 352 74 C 214 40, 104 4, 0 -26 L -30 -20 Z" fill={fond} /></svg>}
    <span style={{ position: "relative" }}>{children}</span>
  </div>
);

/** Le logo officiel, seul, toujours au même endroit : en haut à gauche, dans ce que TikTok garde. */
export const Logo: React.FC<{ image: string }> = ({ image }) => <img src={image} style={{ position: "absolute", left: 66, top: 258, width: 104, height: 104 }} />;

/** Un trait clair autour du personnage, comme un autocollant : il se détache même en tout petit. */
export const Decoupe: React.FC<{ couleur?: string; trait?: number; children: React.ReactNode }> = ({ couleur = K.blanc, trait = 9, children }) => {
  const o = [[1, 0], [-1, 0], [0, 1], [0, -1], [0.7, 0.7], [-0.7, 0.7], [0.7, -0.7], [-0.7, -0.7]].map(([x, y]) => `drop-shadow(${x * trait}px ${y * trait}px 0 ${couleur})`).slice(0, 4).join(" ");
  return <div style={{ position: "absolute", inset: 0, filter: o }}>{children}</div>;
};
