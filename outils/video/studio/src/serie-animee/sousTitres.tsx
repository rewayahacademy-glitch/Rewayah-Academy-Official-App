/** Mini-série animée : les sous-titres. Français en grand, anglais dessous ; le mot qu'on entend prend la couleur de celui qui parle. */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { C, P } from "../marque/jetons";
import type { Qui, Temps } from "./episode";
import { lisse, rgba } from "./maths";

export const TEINTE: Record<Qui, string> = { khadija: "#D9BFFF", bilal: "#FFFFFF", maman: "#FFDFA8", yahya: "#FFC47A", nafi: "#FFB45E", maitre: "#E6D7C0", demba: "#F7F1FC", tata: "#FFB3C7" };
const OMBRE = "#160B33";
const contour = (e: number) => ({ WebkitTextStroke: `${e}px ${OMBRE}`, paintOrder: "stroke fill" as const });
const ASSEZ = 25;
/** Coupe une phrase en morceaux de deux lignes au plus, au plus près d'une ponctuation. */
const morceaux = <M extends { mot: string }>(mots: M[]): M[][] => {
  const r: M[][] = []; let c: M[] = [], n = 0;
  mots.forEach((m, i) => { c.push(m); n += m.mot.length + 1; const reste = mots.slice(i + 1).reduce((q, x) => q + x.mot.length + 1, 0); if ((/[.!?…]$/.test(m.mot) && n > 14 && reste > 10) || (n > ASSEZ * 1.72 && reste > 8)) { r.push(c); c = []; n = 0; } });
  if (c.length) r.push(c);
  return r;
};
export const SousTitres: React.FC<{ T: Temps }> = ({ T }) => {
  const t = useCurrentFrame() / 30, dits = T.L.filter((l) => !l.muet);
  // Une phrase s'efface à la fin de son plan, ou dès que la suivante commence : jamais deux textes pour une seule voix.
  const sortie = (l: (typeof dits)[number]) => { const p = T.F.plans.find((q) => q.id === l.plan), bout = p ? T.debut(p.id) + p.d : Infinity, s = dits.find((q) => q.a > l.a); return Math.max(l.b, Math.min(l.b + 0.34, bout, s && s.a >= l.b - 0.05 ? s.a - 0.06 : Infinity)); };
  const vis = dits.filter((l) => t >= l.a - 0.06 && t < sortie(l));
  // Deux personnes en même temps : la plus récente en bas, l'autre au-dessus.
  return (
    <AbsoluteFill>
      {vis.slice(-2).map((l, i, tout) => {
        const mc = morceaux(l.mots), k = Math.max(0, mc.findIndex((m, j) => j === mc.length - 1 || t < mc[j + 1][0].a - 0.05)), m = mc[k], frais = lisse((t - Math.max(l.a - 0.06, m[0].a - 0.1)) / 0.12), sort = 1 - lisse((t - sortie(l) + 0.1) / 0.1);
        const en = mc.length > 1 ? decoupeAnglais(l.en, mc.length)[k] : l.en, total = m.reduce((q, x) => q + x.mot.length + 1, 0), taille = total <= 12 ? 78 : total <= 26 ? 66 : 58;
        return (
          <div key={l.id} style={{ position: "absolute", ...(l.x ? { left: Math.max(24, l.x - (l.l ?? 460) / 2), width: Math.min(l.l ?? 460, 1056 - Math.max(24, l.x - (l.l ?? 460) / 2)) } : { left: 60, right: 60 }), top: (l.y ?? 1392) - (l.x ? 0 : (tout.length - 1 - i) * 176), display: "flex", flexDirection: "column", alignItems: "center", gap: 8, opacity: frais * sort, transform: `translateY(${(1 - frais) * 12}px)` }}>
            <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.12, letterSpacing: -1, textAlign: "center", textWrap: "balance", maxWidth: 900 }}>
              {m.map((x, j) => { const actif = t >= x.a - 0.04 && t < Math.max(x.b, x.a + 0.16) + 0.04, dit = t >= x.a - 0.04; return <React.Fragment key={j}>{j > 0 && " "}<span style={{ color: actif ? TEINTE[l.qui] : dit ? C.blanc : "#E4D9F7", opacity: dit ? 1 : 0.92, ...contour(15) }}>{x.mot}</span></React.Fragment>; })}
            </div>
            <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 33, lineHeight: 1.18, color: "#D8C8F6", textAlign: "center", textWrap: "balance", maxWidth: 860, ...contour(10) }}>{en}</div>
          </div>
        );
      })}
    </AbsoluteFill>
  );
};
/** L'anglais suit les mêmes morceaux que le français : coupé à la ponctuation si possible. */
const decoupeAnglais = (s: string, n: number): string[] => {
  const ph = s.match(/[^.!?…]+[.!?…]+["”]?\s*/g) ?? [s];
  if (ph.length >= n) { const r: string[] = []; const par = ph.length / n; for (let i = 0; i < n; i++) r.push(ph.slice(Math.round(i * par), Math.round((i + 1) * par)).join("").trim()); return r; }
  const m = s.split(" "), r: string[] = []; for (let i = 0; i < n; i++) r.push(m.slice(Math.round((i * m.length) / n), Math.round(((i + 1) * m.length) / n)).join(" ")); return r;
};
/** En haut : le symbole, le nom de la série, et la mention obligatoire. Discret : c'est un film, pas une affiche. */
export const Entete: React.FC<{ numero: number; a?: number; titre?: string }> = ({ numero, a = 1, titre }) => (
  <AbsoluteFill style={{ opacity: a }}>
  <div style={{ position: "absolute", left: 0, right: 0, top: 0, height: 250, background: `linear-gradient(${rgba("#3A1F78", 0.66)}, ${rgba("#3A1F78", 0.3)} 48%, ${rgba("#3A1F78", 0)})` }} />
  <div style={{ position: "absolute", left: 40, right: 40, top: 40, height: 74, display: "flex", alignItems: "center", gap: 18 }}>
    <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 66, height: 66 }} />
    <div style={{ display: "flex", flexDirection: "column", gap: 1 }}>
      <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 35, color: C.blanc, letterSpacing: -0.3, textShadow: `0 2px 10px ${rgba("#160B33", 0.75)}` }}>{titre ? `${titre} · Soir ${numero}` : `Un mot par soir · ${numero}`}</span>
      <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 29, color: "#F1E9FE", textShadow: `0 1px 8px ${rgba("#160B33", 0.85)}` }}>Personnages dessinés · voix de synthèse</span>
    </div>
  </div>
  </AbsoluteFill>
);
/** La fin : l'académie signe, deux secondes. Le logo n'est ni animé ni redessiné. */
export const Signature: React.FC<{ t: number; suite: string }> = ({ t, suite }) => (
  <AbsoluteFill style={{ backgroundColor: C.blanc, alignItems: "center" }}>
    <div style={{ position: "absolute", top: 330, left: 0, right: 0, display: "flex", justifyContent: "center" }}><Img src={staticFile("logo/logo-vertical-violet-officiel.svg")} style={{ width: 560, height: 402 }} /></div>
    <div style={{ position: "absolute", top: 760, left: 0, right: 0, textAlign: "center", fontFamily: P.arabe, fontSize: 58, color: C.violet, direction: "rtl" }}>بوّابتك نحو القرآن</div>
    <div style={{ position: "absolute", top: 960, left: 90, right: 90, textAlign: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 66, lineHeight: 1.14, letterSpacing: -1.2, color: C.encre, opacity: lisse(t / 0.18), textWrap: "balance" }}>{suite}</div>
    <div style={{ position: "absolute", top: 1230, left: 0, right: 0, textAlign: "center", fontFamily: P.texte, fontWeight: 800, fontSize: 42, color: C.violet }}>rewayahacademy.com</div>
    <div style={{ position: "absolute", top: 1300, left: 0, right: 0, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: "#655E70" }}>Personnages dessinés · voix de synthèse</div>
  </AbsoluteFill>
);
