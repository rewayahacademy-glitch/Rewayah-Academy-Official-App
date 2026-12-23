/**
 * Mini-série animée : notre moteur d'images, à nous (React et un navigateur, rien de payant, rien à déclarer).
 * Une image est un numéro : les composants lisent `useCurrentFrame()`, `outils/moteur.mjs` les photographie une par une et ffmpeg en fait un film.
 */
import React from "react";
import { flushSync } from "react-dom";
import { createRoot } from "react-dom/client";

export type Episode = { id: string; duree: number; Vue: React.FC };
export const Numero = React.createContext(0);
const PLEIN: React.CSSProperties = { position: "absolute", top: 0, left: 0, right: 0, bottom: 0, width: "100%", height: "100%", display: "flex", flexDirection: "column" };
export const useCurrentFrame = () => React.useContext(Numero);
export const AbsoluteFill: React.FC<React.HTMLAttributes<HTMLDivElement>> = ({ style, ...r }) => <div {...r} style={{ ...PLEIN, ...style }} />;
export const Img: React.FC<React.ImgHTMLAttributes<HTMLImageElement>> = (p) => <img {...p} />;
/** Un fichier de `public/`. */
export const staticFile = (f: string) => `/public/${f}`;
/** Ce qui commence plus tard, et compte ses images à partir de zéro. */
export const Sequence: React.FC<{ from: number; durationInFrames?: number; children?: React.ReactNode }> = ({ from, durationInFrames = Infinity, children }) => { const f = useCurrentFrame() - from; return f < 0 || f >= durationInFrames ? null : <Numero.Provider value={f}><AbsoluteFill>{children}</AbsoluteFill></Numero.Provider>; };

const POLICES: [string, string, string][] = [["DM Sans", "polices/DMSans-Variable.ttf", "100 1000"], ["Plus Jakarta Sans", "polices/PlusJakartaSans-Variable.ttf", "200 800"], ["Uthman Taha Naskh", "polices/UthmanTahaNaskh-Regular.otf", "400"]];
declare global { interface Window { __liste?: { id: string; images: number; l?: number; h?: number }[]; __image?: (id: string, f: number) => Promise<unknown> } }
/** Appelé une fois par la page que fabrique `outils/moteur.mjs`, avec tous les épisodes du dossier privé. */
export const monter = async (tous: Episode[]) => {
  await Promise.all(POLICES.map(async ([famille, fichier, graisse]) => document.fonts.add(await new FontFace(famille, `url(${staticFile(fichier)})`, { weight: graisse }).load())));
  const racine = createRoot(document.getElementById("image")!);
  window.__image = async (id, f) => {
    const e = tous.find((x) => x.id === id); if (!e) throw new Error(`épisode inconnu : ${id}`);
    flushSync(() => racine.render(<Numero.Provider value={f}><AbsoluteFill key={id}><e.Vue /></AbsoluteFill></Numero.Provider>));
    await Promise.all([...document.images].map((i) => (i.complete ? null : i.decode().catch(() => null)))); await new Promise((r) => requestAnimationFrame(() => r(null)));
  };
  window.__liste = tous.map((e) => ({ id: e.id, images: Math.round(e.duree * 30) }));
};
