/**
 * Mini-série animée : deux personnes racontent, la scène se joue au-dessus d'elles.
 * Toute l'attention est sur les deux narrateurs (voix, visages, mains) ; la fenêtre du haut montre ce qu'ils disent, et s'en va quand il ne faut plus regarder qu'eux.
 */
import React from "react";
import { useCurrentFrame } from "remotion";
import { P } from "../marque/jetons";
import type { Temps } from "./episode";
import { piste } from "./jeu";
import { lisse, mix, rgba } from "./maths";
import { Plan, PlanDef } from "./plan";

/** Hauteur de la fenêtre du haut. */
export const HAUT = 690;
/** Le cadre des deux narrateurs : sous la scène, à deux, un seul en gros, ou vus du dehors (on ne voit que leurs ombres). */
export type Cadre = "scene" | "duo" | "g" | "d" | "dehors";
export type CleCadre = { t: number; c: Cadre; vif?: number; /** Un peu plus près que le cadre normal. */ z?: number };

/** Une couleur de bulle par narrateur : la même que dans les vidéos courtes (lilas pour elle, violet de nuit pour lui). */
const BULLE = {
  g: { fond: "#E8DBFD", texte: "#1E0E3E", actif: "#7A45DE", sur: "#FFFFFF", en: "#4B3676" },
  d: { fond: "#3A1C78", texte: "#FFFFFF", actif: "#DCCBFB", sur: "#1E0E3E", en: "#DDD0F8" },
};
const ASSEZ = 44;
/** Coupe une phrase en morceaux de deux lignes au plus, au plus près d'une ponctuation. */
const morceaux = <M extends { mot: string }>(mots: M[]): M[][] => {
  const r: M[][] = []; let c: M[] = [], n = 0;
  mots.forEach((m, i) => { c.push(m); n += m.mot.length + 1; const reste = mots.slice(i + 1).reduce((q, x) => q + x.mot.length + 1, 0); if ((/[.!?…:]$/.test(m.mot) && n > 11 && reste > 9) || (n > ASSEZ && reste > 9)) { r.push(c); c = []; n = 0; } });
  if (c.length) r.push(c);
  return r;
};
const phrases = (s: string, n: number): string[] => {
  const ph = s.match(/[^.!?…:]+[.!?…:]+["”]?\s*/g) ?? [s];
  if (ph.length >= n) return Array.from({ length: n }, (_, i) => ph.slice(Math.round((i * ph.length) / n), Math.round(((i + 1) * ph.length) / n)).join("").trim());
  const m = s.split(" "); return Array.from({ length: n }, (_, i) => m.slice(Math.round((i * m.length) / n), Math.round(((i + 1) * m.length) / n)).join(" "));
};

/** Ce qui se dit : une bulle au-dessus de celui qui parle, le mot entendu s'allume. `sans` : les répliques qui n'ont pas de bulle ; `hors` : celles qu'on entend de loin, hors de l'image. */
export const Bulles: React.FC<{ T: Temps; gauche: string; cadres: CleCadre[]; sans?: string[]; hors?: string[] }> = ({ T, gauche, cadres, sans = [], hors = [] }) => {
  const t = useCurrentFrame() / 30, dits = T.L.filter((l) => !l.muet && !sans.includes(l.id));
  const cadreA = (x: number) => [...cadres].reverse().find((q) => q.t <= x)?.c ?? "scene";
  // La bulle suit la coupe : si l'image change pendant que la phrase se dit, elle change de place avec elle.
  const quel = (l: (typeof dits)[number], x: number) => cadreA(Math.min(Math.max(x, l.a + 0.1), l.b));
  // Une bulle s'efface dès que la suivante arrive, ou dès que l'image change de cadre.
  const fin = (l: (typeof dits)[number]) => { const s = dits.find((q) => q.a > l.a), c = cadreA(l.b), coupe = cadres.find((q) => q.t > l.b && q.c !== c)?.t ?? Infinity; return Math.min(l.b + 0.5, s ? s.a - 0.03 : Infinity, Math.max(l.b + 0.06, coupe + 0.04)); };
  const l = dits.find((q) => t >= q.a - 0.07 && t < fin(q));
  if (!l) return null;
  const c = quel(l, t), cote = l.qui === gauche ? "g" : "d", s = BULLE[cote], loin = hors.includes(l.id), gros = (c === "g" || c === "d") && !loin;
  const mc = morceaux(l.mots), k = Math.max(0, mc.findIndex((_, j) => j === mc.length - 1 || t < mc[j + 1][0].a - 0.04)), m = mc[k], long = m.reduce((q, x) => q + x.mot.length + 1, 0), en = mc.length > 1 ? phrases(l.en, mc.length)[k] : l.en;
  const ne = lisse((t - Math.max(l.a - 0.07, k ? m[0].a - 0.04 : 0)) / 0.13), mort = 1 - lisse((t - fin(l) + 0.09) / 0.09);
  const bas = loin ? 512 : c === "scene" ? 846 : c === "duo" || c === "dehors" ? 520 : 470, x = gros ? 540 : cote === "g" ? 292 : 788, taille = (long <= 9 ? 84 : long <= 24 ? 68 : 58) + (gros ? 6 : 0);
  return (
    <div style={{ position: "absolute", left: loin ? 0 : 40, right: 40, bottom: 1920 - bas, display: "flex", justifyContent: gros ? "center" : cote === "g" ? "flex-start" : "flex-end", opacity: mort, transform: `translateY(${k ? 0 : (1 - ne) * 16}px) scale(${k ? 1 : mix(0.93, 1, ne)})`, transformOrigin: `${x - 40}px 100%` }}>
      <div style={{ position: "relative", maxWidth: 940, padding: "20px 32px 22px", borderRadius: loin ? "38px 38px 38px 8px" : 38, backgroundColor: s.fond, boxShadow: `0 10px 34px ${rgba("#160B33", 0.38)}` }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.16, letterSpacing: -1.2, color: s.texte, textWrap: "balance", textAlign: gros ? "center" : "left" }}>
          {m.map((w, j) => { const actif = t >= w.a - 0.04 && t < Math.max(w.b, w.a + 0.18) + 0.03, dit = t >= w.a - 0.04; return <React.Fragment key={j}>{j > 0 && " "}<span style={{ color: actif ? s.sur : s.texte, opacity: dit ? 1 : 0.42, backgroundColor: actif ? s.actif : "transparent", borderRadius: 14, padding: "0 9px", margin: "0 -9px", boxDecorationBreak: "clone", WebkitBoxDecorationBreak: "clone" }}>{w.mot}</span></React.Fragment>; })}
        </div>
        {en.replace(/[^A-Za-z]/g, "").toLowerCase() !== m.map((w) => w.mot).join("").replace(/[^A-Za-z]/g, "").toLowerCase() && <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 38, lineHeight: 1.2, marginTop: 5, color: s.en, textAlign: gros ? "center" : "left", textWrap: "balance" }}>{en}</div>}
        <svg width={64} height={34} viewBox="0 0 64 34" style={{ display: loin ? "none" : undefined, position: "absolute", bottom: -30, left: gros ? "50%" : cote === "g" ? "min(210px, calc(50% - 32px))" : undefined, right: gros ? undefined : cote === "d" ? "min(210px, calc(50% - 32px))" : undefined, marginLeft: gros ? -32 : 0, overflow: "visible" }}><path d="M4 0H60C44 6 38 16 34 32C26 18 18 6 4 0Z" fill={s.fond} /></svg>
      </div>
    </div>
  );
};

export type Scene = { id: string; t0: number; d: number; plan: PlanDef };
/** La fenêtre du haut : les scènes se suivent ; elle descend quand on raconte, elle s'en va quand on se regarde. */
export const Fenetre: React.FC<{ scenes: Scene[]; montre: [number, number, number?][]; duree: number; secousse?: (t: number) => number }> = ({ scenes, montre, duree, secousse }) => {
  const f = useCurrentFrame(), t = f / 30, p = React.useMemo(() => piste(montre, duree, { f: 1.9, z: 0.78, r: 0 }), [montre, duree]), v = p[Math.min(p.length - 1, f)], s = [...scenes].reverse().find((q) => f >= Math.round(q.t0 * 30)) ?? scenes[0], q = secousse?.(t) ?? 0;
  if (v < 0.004) return null;
  return (
    <div style={{ position: "absolute", left: 0, top: 0, width: 1080, height: HAUT, overflow: "hidden", borderRadius: "0 0 54px 54px", transform: `translate(${q * 9}px, ${-(1 - v) * (HAUT + 60) + Math.abs(q) * 5}px)`, boxShadow: `0 16px 50px ${rgba("#120827", 0.55)}` }}>
      <Plan plan={s.plan} debut={Math.round(s.t0 * 30)} cadre={{ l: 1080, h: HAUT }} />
    </div>
  );
};

/** Où regarde la caméra des narrateurs, selon le cadre. `g`, `d` : le milieu de leur visage. */
export const cameraDuo = (cadres: CleCadre[], g: { x: number; y: number }, d: { x: number; y: number }) => {
  const haut = (g.y + d.y) / 2, pose = (c: Cadre, z = 1) => { const [x, y, k, ou] = c === "scene" ? [0, haut, 1.64, 1176] : c === "duo" || c === "dehors" ? [0, haut, 2.0, 930] : c === "g" ? [g.x, g.y, 3.0, 960] : [d.x, d.y, 2.9, 960]; const q = k * z; return { x, y: y - (ou - 960) / q, z: q }; };
  return cadres.map((c) => ({ t: c.t, ...pose(c.c, c.z), ...(c.vif ? { vif: c.vif } : {}) }));
};
