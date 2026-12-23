/**
 * Mini-série animée : un plan de cinéma. Une caméra, un décor, une scène dessinée image par image, et une seule lumière pour tout le monde.
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "./moteur";
import { CUISINE } from "./decors";
import { piste } from "./jeu";
import { Heure, voileClair, voileOmbre } from "./lumiere";
import { Dyn, n1 } from "./maths";

export type CleCam = { t: number; x: number; y: number; z: number; r?: number; vif?: number };
export type PlanDef = {
  id: string;
  /** Durée en secondes. */ d: number;
  cam: CleCam[]; camDyn?: Dyn;
  /** La caméra tenue à la main (0 : fixe, 1 : vivante). */ main?: number;
  heure?: Heure; lampe?: number; /** Centre et rayon de la lumière, si elle ne vient pas de la lampe. */ foyer?: { x: number; y: number; r: number };
  /** Le décor peint : net, flou (gros plans), ou aucun (`scene` dessine tout). */
  fond: "cuisine" | "cuisine-flou" | null; couleur?: string;
  scene: (f: number, t: number) => string;
  /** Après la lumière : un reflet, une poussière, un éclat. */ dessus?: (f: number, t: number) => string;
  /** Un objet flou tout près de l'objectif, dans le repère de l'écran. */ devant?: (f: number, t: number) => { svg: string; flou: number } | null;
};
export const ECH_DECOR = 1.25;
const D_CAM: Dyn = { f: 0.75, z: 1, r: 0 };

const preparees = new Map<PlanDef, Record<"x" | "y" | "z" | "r", Float32Array>>();
const camera = (p: PlanDef) => {
  let c = preparees.get(p);
  if (!c) { const f = (k: "x" | "y" | "z" | "r") => piste(p.cam.map((q) => [q.t, k === "z" ? Math.log(q.z) : q[k] ?? 0, q.vif ?? 1]), p.d, p.camDyn ?? D_CAM); c = { x: f("x"), y: f("y"), z: f("z"), r: f("r") }; preparees.set(p, c); }
  return c;
};
/** `cadre` : la fenêtre où l'on voit le plan (l'image entière par défaut) ; la caméra vise toujours son milieu. */
export const Plan: React.FC<{ plan: PlanDef; debut?: number; cadre?: { l: number; h: number } }> = ({ plan: p, debut = 0, cadre = { l: 1080, h: 1920 } }) => {
  const f = useCurrentFrame() - debut, t = f / 30, c = camera(p), i = Math.max(0, Math.min(c.x.length - 1, f)), m = p.main ?? 0.6, T = t + p.id.length * 1.7;
  const z = Math.exp(c.z[i]), x = c.x[i] + (m * (Math.sin(T * 0.62) * 4.5 + Math.sin(T * 1.13 + 1) * 2)) / z, y = c.y[i] + (m * (Math.sin(T * 0.51 + 2) * 4 + Math.sin(T * 1.27) * 1.8)) / z, r = c.r[i] + m * Math.sin(T * 0.43) * 0.18;
  const { l: L, h: H } = cadre, tr = `translate(${L / 2} ${H / 2}) rotate(${n1(r * 100) / 100}) scale(${Math.round(z * 10000) / 10000}) translate(${n1(-x)} ${n1(-y)})`;
  const g = (s: string) => ({ __html: `<g transform="${tr}">${s}</g>` });
  const svg: React.CSSProperties = { position: "absolute", left: 0, top: 0, overflow: "hidden" };
  const heure = p.heure ?? "soir", dv = p.devant?.(f, t);
  return (
    <AbsoluteFill style={{ isolation: "isolate", backgroundColor: p.couleur ?? "#2A1650", overflow: "hidden" }}>
      {p.fond && (
        <Img src={staticFile(`serie-animee/decors/${p.fond}.png`)} style={{ position: "absolute", left: 0, top: 0, width: CUISINE.l * ECH_DECOR, height: CUISINE.h * ECH_DECOR, maxWidth: "none", transformOrigin: "0 0", transform: `translate(${L / 2}px, ${H / 2}px) rotate(${r}deg) scale(${z}) translate(${CUISINE.x - x}px, ${CUISINE.y - y}px) scale(${1 / ECH_DECOR})` }} />
      )}
      <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={svg} dangerouslySetInnerHTML={g(p.scene(f, t))} />
      <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ ...svg, mixBlendMode: "multiply" }} dangerouslySetInnerHTML={g(voileOmbre(heure, `ombre-${p.id}`, p.foyer, p.foyer?.r))} />
      {heure === "soir" && <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ ...svg, mixBlendMode: "screen" }} dangerouslySetInnerHTML={g(voileClair(heure, `clair-${p.id}`, p.lampe ?? 1))} />}
      {p.dessus && <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={svg} dangerouslySetInnerHTML={g(p.dessus(f, t))} />}
      {dv && <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ ...svg, filter: `blur(${dv.flou}px)` }} dangerouslySetInnerHTML={{ __html: dv.svg }} />}
    </AbsoluteFill>
  );
};
