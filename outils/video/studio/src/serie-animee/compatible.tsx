/**
 * Notre moteur d'images, pour les vidéos courtes : les noms qu'elles emploient déjà, écrits par nous d'après leur mode d'emploi public.
 * `outils/courte.mjs` met ce fichier à la place de « remotion » quand il assemble la page : aucun fichier des vidéos courtes ne change.
 */
import React from "react";
import { flushSync } from "react-dom";
import { createRoot } from "react-dom/client";
import { AbsoluteFill, Numero, useCurrentFrame } from "./moteur";
export { AbsoluteFill, Img, staticFile, useCurrentFrame } from "./moteur";

type Config = { id: string; width: number; height: number; fps: number; durationInFrames: number };
type Son = { src: string; f: number; v: number; boucle: boolean; depart: number; vitesse: number };
type Compo = Config & { component: React.ComponentType<any>; defaultProps?: Record<string, unknown> };
declare global { interface Window { __fichiers?: string[] } }

// ─────────── Le temps ───────────
const Cadre = React.createContext<Config>({ id: "", width: 1080, height: 1920, fps: 30, durationInFrames: 1 });
export const useVideoConfig = () => React.useContext(Cadre);
/** Ce qui commence plus tard, et compte ses images à partir de zéro. Une durée finie devient celle que lisent les enfants. */
export const Sequence: React.FC<{ from?: number; durationInFrames?: number; layout?: "none" | "absolute-fill"; name?: string; style?: React.CSSProperties; children?: React.ReactNode }> = ({ from = 0, durationInFrames = Infinity, layout, style, children }) => {
  const f = useCurrentFrame() - from, c = useVideoConfig(), dedans = React.useMemo(() => (Number.isFinite(durationInFrames) ? { ...c, durationInFrames } : c), [c, durationInFrames]);
  if (f < 0 || f >= durationInFrames) return null;
  const s = <Cadre.Provider value={dedans}><Numero.Provider value={f}>{children}</Numero.Provider></Cadre.Provider>;
  return layout === "none" ? s : <AbsoluteFill style={style}>{s}</AbsoluteFill>;
};

// ─────────── Les nombres ───────────
type Bord = "extend" | "clamp" | "identity";
/** D'une suite de repères à une suite de valeurs, en ligne droite entre deux repères. */
export const interpolate = (x: number, de: readonly number[], vers: readonly number[], o: { extrapolateLeft?: Bord; extrapolateRight?: Bord; easing?: (u: number) => number } = {}): number => {
  const n = de.length, bord = x < de[0] ? o.extrapolateLeft : x > de[n - 1] ? o.extrapolateRight : undefined;
  if (bord === "identity") return x;
  const y = bord === "clamp" ? Math.min(Math.max(x, de[0]), de[n - 1]) : x; let i = 1; while (i < n - 1 && y >= de[i]) i++;
  const u = (y - de[i - 1]) / (de[i] - de[i - 1]); return vers[i - 1] + (vers[i] - vers[i - 1]) * (o.easing ? o.easing(u) : u);
};
/** Un ressort parti du repos : masse, raideur, amortissement. Très amorti, il suit la courbe la plus rapide qui ne dépasse pas. */
export const spring = ({ frame, fps, from = 0, to = 1, config: { damping: c = 10, mass: m = 1, stiffness: k = 100, overshootClamping = false } = {} }: { frame: number; fps: number; from?: number; to?: number; config?: { damping?: number; mass?: number; stiffness?: number; overshootClamping?: boolean } }) => {
  const t = Math.max(0, frame) / fps, w = Math.sqrt(k / m), z = c / (2 * Math.sqrt(k * m)), d = w * Math.sqrt(Math.max(0, 1 - z * z));
  const y = z < 1 ? 1 - Math.exp(-z * w * t) * (Math.cos(d * t) + ((z * w) / d) * Math.sin(d * t)) : 1 - Math.exp(-w * t) * (1 + w * t);
  return from + (to - from) * (overshootClamping ? Math.min(1, y) : y);
};
/** Un hasard qui rend toujours le même nombre pour le même mot (pas les mêmes nombres que l'ancien outil : un grain tombe ailleurs). */
export const random = (graine: string | number | null) => {
  if (graine === null) return Math.random();
  let h = 2166136261; for (const q of String(graine)) h = Math.imul(h ^ q.codePointAt(0)!, 16777619);
  h = Math.imul(h ^ (h >>> 15), 2246822507); h = Math.imul(h ^ (h >>> 13), 3266489909); return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
};

// ─────────── Les fichiers, l'attente ───────────
export const getStaticFiles = () => (window.__fichiers ?? []).map((name) => ({ name, src: `/public/${name}` }));
const attentes = new Set<number>(); let numero = 0, echec: unknown = null;
export const delayRender = (_raison?: string) => { attentes.add(++numero); return numero; };
export const continueRender = (n: number) => { attentes.delete(n); };
export const cancelRender = (e: unknown) => { echec = e; attentes.clear(); };
const pret = async () => { while (attentes.size) await new Promise((r) => setTimeout(r, 4)); if (echec) throw echec; };

// ─────────── Le son et les films dans l'image ───────────
const sons = new Map<string, Son>();
/** Ne joue rien : note, image par image, ce qu'on doit entendre. `outils/sons_courtes.py` en fait la piste. */
export const Audio: React.FC<{ src: string; volume?: number | ((f: number) => number); loop?: boolean; startFrom?: number; playbackRate?: number; muted?: boolean }> = ({ src, volume = 1, loop = false, startFrom = 0, playbackRate = 1, muted }) => {
  const f = useCurrentFrame(), cle = React.useId(); if (!muted) sons.set(cle, { src, f, v: typeof volume === "function" ? volume(f) : volume, boucle: loop, depart: startFrom, vitesse: playbackRate }); return null;
};
/** Une image prise dans un film de `public/`, à l'instant voulu : c'est ffmpeg qui la sort (`outils/moteur.mjs`). */
export const OffthreadVideo: React.FC<{ src: string; muted?: boolean; startFrom?: number; trimBefore?: number; playbackRate?: number; style?: React.CSSProperties; className?: string }> = ({ src, startFrom = 0, trimBefore = startFrom, playbackRate = 1, style, className }) => {
  const f = useCurrentFrame(), { fps } = useVideoConfig(); return <img alt="" className={className} style={style} src={`/image-de${src}?t=${((trimBefore + f * playbackRate) / fps).toFixed(4)}`} />;
};

// ─────────── La liste des vidéos ───────────
const compos: Compo[] = [];
export const Composition: React.FC<Compo> = (p) => { if (!compos.some((c) => c.id === p.id)) compos.push(p); return null; };
export const Folder: React.FC<{ name: string; children?: React.ReactNode }> = ({ children }) => <>{children}</>;
export const registerRoot = (_: React.FC) => undefined;
/** Appelé une fois par la page : lit la même liste de vidéos que l'ancien outil, puis attend les demandes. */
export const monterCourtes = async (Liste: React.FC) => {
  flushSync(() => createRoot(document.createElement("div")).render(<Liste />)); await pret();
  const racine = createRoot(document.getElementById("image")!);
  window.__image = async (id, f) => {
    const c = compos.find((x) => x.id === id); if (!c) throw new Error(`vidéo inconnue : ${id}`);
    sons.clear(); const Vue = c.component;
    flushSync(() => racine.render(<Cadre.Provider value={c}><Numero.Provider value={f}><AbsoluteFill key={id}><Vue {...c.defaultProps} /></AbsoluteFill></Numero.Provider></Cadre.Provider>));
    await pret(); await Promise.all([...document.images].map((i) => (i.complete ? null : i.decode().catch(() => null)))); await new Promise((r) => requestAnimationFrame(() => r(null)));
    return [...sons.values()];
  };
  window.__liste = compos.map((c) => ({ id: c.id, images: c.durationInFrames, l: c.width, h: c.height }));
};
