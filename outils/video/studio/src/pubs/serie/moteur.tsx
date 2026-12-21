/**
 * Le moteur commun des dix vidéos de la série (masterplan du 20/12/2026, docs/current/marque/masterplan-videos/).
 *
 * Tiré de « Comment s'inscrire », quatrième version : la voix calée mot par mot (`caler.py` mesure chaque mot), le
 * présentateur Sayyid et ses poses, la caméra qui bouge à chaque plan, les sous-titres mot par mot, les appareils
 * (directeur, 20/12/2026 : « tout ce qui est écran doit être dans un Phone ou ordinateur »), les icônes, la fin commune.
 *
 * Une vidéo de la série donne ses lignes, sa voix mesurée, ses plans, ses poses et ses caméras ; le moteur fait le reste.
 * Zones libres : rien d'écrit au-dessus de 270 px ni au-dessous de 1 250 px (sous-titres compris).
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { Grain } from "../../composants/Grain";
import { Icone } from "../../composants/ecrans/Icone";
import { Main, melanger, NomExpression, Ustadh, Visage } from "../../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../../marque/jetons";
import { s, Son } from "../commun";
import { courbe } from "../QueVoitUnParent";

export { courbe };
export type Ligne = { id: string; texte: string; dit?: string; apres?: number; sansSousTitre?: boolean };
/** Pour chaque ligne : durée du fichier, début et fin de la parole, et [fraction du texte dit, seconde] de chaque mot. */
export type Voix = Record<string, { duree: number; de: number; a: number; reperes?: [number, number][] }>;
export type Pt = { x: number; y: number };
export type Pose = {
  x: number; y: number; taille: number; sens: 1 | -1; penche?: number; regard?: number; face?: number;
  visages: [string | 0, NomExpression][]; main?: Main; geste?: [string | 0, number][]; montre?: [string, Pt, number?][];
  /** Caché pendant ce plan (le présentateur sort du cadre par le bas). */
  absent?: boolean;
};
export type Cam = { s: [number, number]; x?: [number, number]; y?: [number, number]; r?: [number, number] };
export type Plan = React.FC<{ t: number; m: Moteur }>;

export const mix = (a: number, b: number, k: number) => a + (b - a) * k;
export const MARGE = 70;
const ECART = 0.22;

export type Moteur = ReturnType<typeof creerMoteur>;

export const creerMoteur = (lignes: Ligne[], voix: Voix, fin = 3.4) => {
  const DEBUT: Record<string, number> = {};
  let curseur = 0.1;
  for (const l of lignes) {
    DEBUT[l.id] = curseur;
    curseur += voix[l.id].duree + ECART + (l.apres ?? 0);
  }
  const total = curseur + fin;
  const IDS = lignes.map((l) => l.id);
  const ligne = (id: string) => lignes.find((x) => x.id === id)!;
  const dit = (id: string) => ligne(id).dit ?? ligne(id).texte;
  const debutPlan = (id: string) => (id === IDS[0] ? -1 : DEBUT[id] - 0.12);
  const finPlan = (id: string) => {
    const i = IDS.indexOf(id);
    return i + 1 < IDS.length ? debutPlan(IDS[i + 1]) : total + 1;
  };
  const tempsA = (id: string, frac: number) => {
    const v = voix[id];
    const pts: [number, number][] = [[0, v.de], ...(v.reperes ?? []), [1, v.a]];
    for (let i = 1; i < pts.length; i++) {
      if (frac <= pts[i][0]) {
        const [f0, s0] = pts[i - 1], [f1, s1] = pts[i];
        return s0 + ((s1 - s0) * (frac - f0)) / Math.max(1e-6, f1 - f0);
      }
    }
    return v.a;
  };
  /** L'instant où la voix dit `mot` (sa n-ième occurrence, à partir de 0). */
  const quand = (id: string, mot: string, n = 0) => {
    const d = dit(id);
    let i = -1;
    for (let k = 0; k <= n; k++) i = d.indexOf(mot, i + 1);
    if (i < 0) throw new Error(`« ${mot} » absent de ${id}`);
    return DEBUT[id] + tempsA(id, i / d.length);
  };
  const motsDe = (id: string) => {
    const l = ligne(id);
    const mots = l.texte.split(" ");
    return mots.map((m, i) => ({ m, a: DEBUT[id] + tempsA(id, mots.slice(0, i).join(" ").length / l.texte.length) }));
  };
  const planDe = (t: number) => IDS.find((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) : Infinity)) ?? IDS[IDS.length - 1];
  const parle = (t: number) => (lignes.some((l) => t >= DEBUT[l.id] + voix[l.id].de && t < DEBUT[l.id] + voix[l.id].a) ? 1 : 0);
  return { lignes, voix, DEBUT, total, IDS, debutPlan, finPlan, quand, motsDe, planDe, parle, images: s(total) };
};

// ---------- Mouvement ----------
type De = "bas" | "droite" | "gauche" | "loin" | "haut";
export const vient = (t: number, a: number, i = 0, fin = Infinity, de: De = "bas") => {
  const e = courbe((t - a - i * 0.07) / 0.45);
  const so = courbe((t - fin) / 0.22);
  const r = 1 - e;
  const tr = de === "bas" ? `translateY(${r * 70}px)` : de === "haut" ? `translateY(${-r * 70}px)` : de === "droite" ? `translateX(${r * 160}px)` : de === "gauche" ? `translateX(${-r * 160}px)` : `scale(${1 + r * 0.4})`;
  return { opacity: e * (1 - so), transform: `${tr} scale(${(0.96 + 0.04 * e) * (1 - so * 0.06)})` } as React.CSSProperties;
};

/** Le titre qui s'écrit au rythme de la voix ; les mots forts sur une puce lilas (thème « Hier »). */
export const TitreVoix: React.FC<{ t: number; m: Moteur; id: string; de?: number; a?: number; taille: number; style?: React.CSSProperties; accent?: string[] }> = ({ t, m, id, de = 0, a, taille, style, accent = [] }) => (
  <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.16, letterSpacing: -taille * 0.025, color: C.texteSombre, ...style }}>
    {m.motsDe(id).slice(de, a).map((w, i) => {
      const e = courbe((t - w.a + 0.08) / 0.22);
      const fort = accent.some((x) => w.m.startsWith(x));
      return (
        <span key={i} style={{ display: "inline-block", marginRight: "0.24em", opacity: e, transform: `translateY(${(1 - e) * 26}px) scale(${0.9 + 0.1 * e})`, color: fort ? C.encre : undefined, ...(fort ? { backgroundColor: THEME.puce, padding: "0 0.18em", borderRadius: 12 } : {}) }}>
          {w.m}
        </span>
      );
    })}
  </div>
);

/** Un mot ou deux, énorme, qui tombe sur l'instant `a` (le « coup » d'une idée). */
export const Gros: React.FC<{ t: number; a: number; fin?: number; children: React.ReactNode; taille?: number; top?: number; couleur?: string }> = ({ t, a, fin = Infinity, children, taille = 200, top = 330, couleur = C.texteSombre }) => {
  const e = courbe((t - a) / 0.3);
  const so = courbe((t - fin) / 0.2);
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top, textAlign: "center", fontFamily: P.titre, fontWeight: 800, fontSize: taille, letterSpacing: -taille * 0.035, lineHeight: 0.95, color: couleur, opacity: e * (1 - so), transform: `scale(${1.35 - 0.35 * e})` }}>
      {children}
    </div>
  );
};

/** Une pastille ronde avec une icône : l'idée en image (« Ajoute des icônes », 20/12/2026). */
export const Pastille: React.FC<{ nom: React.ComponentProps<typeof Icone>["nom"]; taille?: number; fond?: string; couleur?: string; style?: React.CSSProperties }> = ({ nom, taille = 140, fond = C.carte, couleur = C.violet, style }) => (
  <div style={{ width: taille, height: taille, borderRadius: 999, backgroundColor: fond, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 24px 60px ${rgba("#000000", 0.4)}`, ...style }}>
    <Icone nom={nom} taille={taille * 0.52} couleur={couleur} />
  </div>
);

export const Appui: React.FC<{ t: number; a: number; x: number; y: number }> = ({ t, a, x, y }) => {
  const u = t - a;
  if (u < -0.2 || u > 0.6) return null;
  const v = u < 0 ? 1 + u / 0.2 : 1 - borne(u / 0.4);
  return <div style={{ position: "absolute", left: x - 46, top: y - 46, width: 92, height: 92, borderRadius: 99, backgroundColor: rgba(C.lilas, 0.25 * v), border: `4px solid ${rgba(C.lilas, 0.8 * v)}`, transform: `scale(${1 + borne(u / 0.6) * 0.8})` }} />;
};

export const Tape: React.FC<{ t: number; a: number; texte: string; vitesse?: number; style: React.CSSProperties }> = ({ t, a, texte, vitesse = 16, style }) => {
  const n = Math.max(0, Math.min(texte.length, Math.floor((t - a) * vitesse)));
  const cur = Math.floor(t * 2.4) % 2 === 0;
  return (
    <span style={style}>
      {texte.slice(0, n)}
      <span style={{ display: "inline-block", width: 4, height: "1em", marginLeft: 3, verticalAlign: "-0.12em", backgroundColor: C.violet, opacity: cur ? 1 : 0 }} />
    </span>
  );
};

// ---------- Les appareils ----------
export const libelle: React.CSSProperties = { fontFamily: P.texte, fontSize: 26, fontWeight: 600, color: C.doux };
export const valeur: React.CSSProperties = { fontFamily: P.titre, fontSize: 40, fontWeight: 700, color: C.encre, letterSpacing: -0.6 };
export const NOIR = "#1B1530";
/** Le téléphone : 440 × 930, son contenu commence en (358, 232) et est réduit de `ZOOM`. */
export const TEL = { x: 320, y: 118, l: 440, h: 930 };

/** Le thème « Hier » (épisode 1, 15/12/2026), dans le style Silhouette : aplat violet, sol violet profond, puces lavande, arche du logo. */
export const THEME = { fond: C.violet, sol: "#4E2983", solA: 1400, puce: C.lilas, arche: "#6538E4" };

/** L'arche du logo derrière Sayyid Bilal, comme la personne de « Hier » : arche pleine et trait lilas en haut à droite. */
export const ArcheBilal: React.FC<{ x: number; y: number; taille: number; sens: 1 | -1; couleur?: string }> = ({ x, y, taille, sens, couleur = THEME.arche }) => {
  const k = taille / 760;
  const l = 470 * k;
  const haut = y - 760 * k + 10 * k;
  const r = l / 2;
  const arc = r + 34 * k;
  return (
    <>
      <div style={{ position: "absolute", left: x - r, top: haut, width: l, height: Math.max(0, 1920 - haut + 40), borderRadius: `${r}px ${r}px 0 0`, backgroundColor: couleur }} />
      <svg style={{ position: "absolute", left: x - arc, top: haut - 34 * k, overflow: "visible" }} width={arc * 2} height={arc * 2}>
        <path d={sens > 0 ? `M ${arc + arc * Math.cos(-1.35)} ${arc + arc * Math.sin(-1.35)} A ${arc} ${arc} 0 0 1 ${arc + arc * Math.cos(-0.35)} ${arc + arc * Math.sin(-0.35)}`
          : `M ${arc + arc * Math.cos(-2.79)} ${arc + arc * Math.sin(-2.79)} A ${arc} ${arc} 0 0 1 ${arc + arc * Math.cos(-1.79)} ${arc + arc * Math.sin(-1.79)}`}
          fill="none" stroke={C.lilas} strokeWidth={Math.max(6, 12 * k)} strokeLinecap="round" />
      </svg>
    </>
  );
};
export const ZOOM = 0.86;
export const Mobile: React.FC<{ style?: React.CSSProperties; children: React.ReactNode; dessus?: React.ReactNode; onglet?: number; x?: number; y?: number }> = ({ style, children, dessus, onglet = 0, x = TEL.x, y = TEL.y }) => (
  <div style={{ position: "absolute", left: x, top: y, width: TEL.l, height: TEL.h, borderRadius: 66, backgroundColor: NOIR, padding: 12, boxSizing: "border-box", boxShadow: `0 0 0 3px ${rgba(C.lilas, 0.35)}, 0 50px 110px ${rgba("#000000", 0.55)}`, ...style }}>
    <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: 54, backgroundColor: C.carte, overflow: "hidden" }}>
      <div style={{ height: 50, display: "flex", alignItems: "center", justifyContent: "center" }}>
        <div style={{ width: 120, height: 32, borderRadius: 99, backgroundColor: NOIR }} />
      </div>
      <div style={{ zoom: ZOOM, padding: "60px 30px 18px" }}>{children}</div>
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: 96, display: "flex", alignItems: "center", justifyContent: "space-around", padding: "0 20px 12px", boxShadow: `inset 0 2px 0 ${C.creux}` }}>
        {(["maison", "calendrier", "livres", "personne"] as const).map((n, i) => <Icone key={n} nom={n} taille={36} couleur={i === onglet ? C.violet : C.doux} />)}
      </div>
      {dessus}
    </div>
  </div>
);
/** L'ordinateur portable : écran 940 × 590 posé en (70, 250), barre du navigateur de 92 px. */
export const PC = { x: 70, y: 250, l: 940, h: 590, bord: 16, barre: 92 };
export const Ordinateur: React.FC<{ style?: React.CSSProperties; adresse?: React.ReactNode; children: React.ReactNode; navigateur?: boolean }> = ({ style, adresse, children, navigateur = true }) => (
  <div style={{ position: "absolute", left: PC.x, top: PC.y, width: PC.l, ...style }}>
    <div style={{ height: PC.h, borderRadius: "34px 34px 12px 12px", backgroundColor: NOIR, padding: PC.bord, boxSizing: "border-box", boxShadow: `0 0 0 3px ${rgba(C.lilas, 0.35)}, 0 50px 110px ${rgba("#000000", 0.55)}` }}>
      <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: 20, backgroundColor: navigateur ? C.carte : "#0E0B18", overflow: "hidden" }}>
        {navigateur && (
          <div style={{ height: PC.barre, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 12, padding: "0 22px" }}>
            {[0, 1, 2].map((i) => <div key={i} style={{ width: 16, height: 16, borderRadius: 99, backgroundColor: rgba(C.doux, 0.45) }} />)}
            <div style={{ marginLeft: 14, flex: 1 }}>{adresse}</div>
          </div>
        )}
        {children}
      </div>
    </div>
    <div style={{ margin: "0 -60px", height: 34, borderRadius: "0 0 30px 30px", background: `linear-gradient(#2A2342, #120E1C)` }} />
  </div>
);

/** Une vignette de visio : un élève de la classe (initiale, couleur), le micro, son nom. */
export const Vignette: React.FC<{ lettre: string; nom: string; teinte: string; parle?: boolean; style?: React.CSSProperties }> = ({ lettre, nom, teinte, parle, style }) => (
  <div style={{ position: "relative", borderRadius: 22, backgroundColor: "#2A1F45", display: "flex", alignItems: "center", justifyContent: "center", boxShadow: parle ? `inset 0 0 0 5px ${C.lilas}` : "none", ...style }}>
    <div style={{ width: 110, height: 110, borderRadius: 99, backgroundColor: teinte, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 52, color: C.encre }}>{lettre}</div>
    <div style={{ position: "absolute", left: 14, bottom: 12, fontFamily: P.texte, fontWeight: 700, fontSize: 22, color: C.texteSombre }}>{nom}</div>
  </div>
);

// ---------- Le présentateur ----------
const instant = (m: Moteur, id: string, w: string | 0) => (w === 0 ? m.debutPlan(id) : m.quand(id, w) - 0.15);
export const poseA = (m: Moteur, POSES: Record<string, Pose>, t: number) => {
  const { IDS, debutPlan, finPlan, quand } = m;
  const i = Math.max(0, IDS.findIndex((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) - 0.15 : Infinity)));
  const id = IDS[i];
  const p = POSES[id];
  const q = i > 0 ? POSES[IDS[i - 1]] : p;
  const k = courbe((t - (debutPlan(id) - 0.15)) / 0.5);
  const vs = p.visages;
  const j = Math.max(0, vs.reduce((acc, [w], n) => (t >= instant(m, id, w) ? n : acc), -1));
  const avant: Visage | NomExpression = j > 0 ? vs[j - 1][1] : q.visages[q.visages.length - 1][1];
  const visage = melanger(avant, vs[j][1], (t - instant(m, id, vs[j][0])) / 0.3);
  let geste = 0;
  if (p.geste) {
    const gs = p.geste;
    const n = Math.max(0, gs.reduce((acc, [w], r) => (t >= instant(m, id, w) ? r : acc), -1));
    geste = mix(n > 0 ? gs[n - 1][1] : 0, gs[n][1], courbe((t - instant(m, id, gs[n][0])) / 0.4));
  }
  let cible: Pt | undefined;
  let doigt = 0;
  if (p.montre) {
    const mm = p.montre;
    const jj = Math.max(0, mm.reduce((acc, [mot], n) => (t >= quand(id, mot) - 0.35 ? n : acc), -1));
    const a = mm[jj], b = jj > 0 ? mm[jj - 1] : a;
    const kk = courbe((t - (quand(id, a[0]) - 0.35)) / 0.35);
    cible = { x: mix(b[1].x, a[1].x, kk), y: mix(b[1].y, a[1].y, kk) };
    doigt = courbe((t - debutPlan(id) - 0.15) / 0.4) * mix(b[2] ?? 1, a[2] ?? 1, kk) * (1 - courbe((t - finPlan(id) + 0.25) / 0.2));
  }
  // Sortir du cadre ou y revenir : il descend.
  const cache = mix(q.absent ? 1 : 0, p.absent ? 1 : 0, k);
  // La première ligne : il arrive d'un coup tout près (l'accroche, regard caméra).
  const accroche = i === 0 ? 1 + 0.16 * (1 - courbe(t / 0.32)) : 1;
  return {
    face: mix(q.face ?? 0, p.face ?? 0, courbe((t - (debutPlan(id) - 0.15)) / 0.25)),
    x: mix(q.x, p.x, k), y: mix(q.y, p.y, k) + (accroche - 1) * 260 + cache * 1100, taille: mix(q.taille, p.taille, k) * accroche,
    sens: k < 0.5 ? q.sens : p.sens, penche: mix(q.penche ?? 0, p.penche ?? 0, k), regard: mix(q.regard ?? 0, p.regard ?? 0, k),
    cible, doigt, visage, main: p.main, geste,
  };
};

export const camera = (m: Moteur, CAMS: Record<string, Cam>, t: number) => {
  const id = m.planDe(t);
  const c = CAMS[id] ?? { s: [1, 1.04] };
  const a = Math.max(0, m.debutPlan(id));
  const k = borne((t - a) / Math.max(0.5, m.finPlan(id) - a));
  const coup = id === m.IDS[0] ? 1 + 0.12 * (1 - courbe(t / 0.32)) : 1 + 0.05 * Math.max(0, 1 - (t - a) / 0.28);
  const v = (p?: [number, number]) => (p ? mix(p[0], p[1], k) : 0);
  return `translate(${v(c.x)}px, ${v(c.y)}px) rotate(${v(c.r)}deg) scale(${mix(c.s[0], c.s[1], k) * coup})`;
};

export const SousTitre: React.FC<{ t: number; m: Moteur }> = ({ t, m }) => {
  const l = [...m.lignes].reverse().find((x) => t >= m.DEBUT[x.id] - 0.05);
  if (!l || l.sansSousTitre) return null;
  if (t > m.DEBUT[l.id] + m.voix[l.id].duree + 0.2) return null;
  const mots = m.motsDe(l.id);
  const groupes: number[][] = [];
  mots.forEach((w, i) => {
    const g = groupes[groupes.length - 1];
    if (!g || g.length >= 4 || /[.:?,]$/.test(mots[g[g.length - 1]].m)) groupes.push([i]);
    else g.push(i);
  });
  const gi = groupes.findIndex((g, k) => t < (groupes[k + 1] ? mots[groupes[k + 1][0]].a : Infinity));
  const g = groupes[Math.max(0, gi)];
  const e = courbe((t - mots[g[0]].a) / 0.16);
  return (
    <div style={{ position: "absolute", left: 50, right: 50, top: 1060, height: 170, display: "flex", alignItems: "center", justifyContent: "center", textAlign: "center" }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 66, lineHeight: 1.12, letterSpacing: -1.5, transform: `scale(${0.92 + 0.08 * e})`, opacity: e, padding: "6px 10px", textShadow: `0 4px 18px ${rgba(C.nuitViolette, 0.55)}` }}>
        {g.map((i) => {
          const dit = t >= mots[i].a - 0.05;
          const actuel = dit && (i + 1 >= mots.length || t < mots[i + 1].a);
          return (
            <span key={i} style={{ marginRight: "0.18em", padding: "0 0.14em", borderRadius: 12, color: actuel ? C.encre : C.blanc, backgroundColor: actuel ? THEME.puce : "transparent", textShadow: actuel ? "none" : undefined, opacity: dit ? 1 : 0.5, display: "inline-block" }}>
              {mots[i].m}
            </span>
          );
        })}
      </div>
    </div>
  );
};

/** L'arche pleine (primitive « arch_path » du style Silhouette), base en (0, 0). */
const arcPath = (w: number, h: number) => {
  const r = w / 2, t = -(h - r);
  return `M${-r} 0 C${-r * 1.04} ${t * 0.45} ${-r} ${t * 0.8} ${-r} ${t} A${r} ${r} 0 0 1 ${r} ${t} C${r} ${t * 0.8} ${r * 1.04} ${t * 0.45} ${r} 0 Z`;
};

/** Bab (باب), la petite arche à l'encre percée d'une fente blanche ; proportion 4 × 7. */
export const Bab: React.FC<{ x: number; y: number; w: number; rot?: number; ecrase?: number }> = ({ x, y, w, rot = 0, ecrase = 1 }) => {
  const h = (w * 7) / 4;
  const x0 = w * 0.04, lf = w * 0.17, bas = -h * 0.07, haut = -(h - w / 2) * 0.92, inc = w * 0.07;
  return (
    <svg style={{ position: "absolute", left: x - w, top: y - h * 1.2, overflow: "visible" }} width={w * 2} height={h * 1.2}>
      <g transform={`translate(${w} ${h * 1.2}) rotate(${rot}) scale(${1 / Math.sqrt(ecrase)} ${ecrase})`}>
        <path d={arcPath(w, h)} fill={C.encre} />
        <polygon points={`${x0},${bas} ${x0 + lf},${bas} ${x0 + lf + inc},${haut} ${x0 + inc},${haut}`} fill={C.blanc} />
      </g>
    </svg>
  );
};

/** La fin commune (style Silhouette §E) : Bab arrive en sautant, la porte s'ouvre, la lumière blanche remplit l'image,
 *  puis le logo, fixe, avec « بوّابتك نحو القرآن », « Découvrez les classes » et l'adresse. */
export const FinSerie: React.FC<{ t: number; a: number }> = ({ t, a }) => {
  const u = t - a;
  if (u < -0.3) return null;
  const PH = 560, PL = (PH * 457) / 744, PX = 540 - PL / 2, PY = THEME.solA - PH;
  // Bab saute de la gauche vers le seuil de la porte, en deux bonds.
  const s = borne(u / 0.8);
  const bond = s < 0.5 ? s / 0.5 : (s - 0.5) / 0.5;
  const bx = 120 + (PX - 75 - 120) * s;
  const by = THEME.solA - Math.sin(Math.PI * bond) * (s < 0.5 ? 170 : 110);
  const lumiere = courbe((u - 0.75) / 0.3);
  const blanc = courbe((u - 1.05) / 0.35);
  const ecrase = by > THEME.solA - 6 && u > 0.05 && u < 0.8 ? 0.82 : 1;
  return (
    <AbsoluteFill style={{ opacity: courbe((u + 0.3) / 0.3) }}>
      <AbsoluteFill style={{ backgroundColor: THEME.fond }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: THEME.solA, bottom: 0, backgroundColor: THEME.sol }} />
      {/* La grande porte : l'ornement officiel, son ouverture qui s'éclaire, le trapèze de lumière au sol. */}
      <div style={{ position: "absolute", left: PX, top: PY, width: PL, height: PH }}>
        <svg viewBox="0 0 457 744" width={PL} height={PH} style={{ position: "absolute", inset: 0 }}>
          <polygon points="301.62,237.916 38.3203,192.029 220.509,296.623 220.509,744 301.62,744" fill={C.blanc} opacity={lumiere} />
        </svg>
        <Img src={staticFile("logo/ornement-encre.svg")} style={{ position: "absolute", inset: 0, width: PL, height: PH }} />
      </div>
      <svg style={{ position: "absolute", left: 0, top: THEME.solA, overflow: "visible" }} width={1080} height={300}>
        <polygon points={`${PX + PL * 0.48},0 ${PX + PL * 0.66},0 ${PX + PL * 0.66 + 120},260 ${PX + PL * 0.48 - 120},260`} fill={C.blanc} opacity={lumiere * 0.9} />
      </svg>
      {u < 1.1 && (
        <svg style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }} width={1080} height={1920}>
          <path d={`M120 ${THEME.solA} Q ${(120 + bx) / 2} ${THEME.solA - 220} ${bx} ${by}`} fill="none" stroke={C.encre} strokeWidth={5} strokeDasharray="4 16" strokeLinecap="round" opacity={0.6 * (1 - lumiere)} />
        </svg>
      )}
      {u < 1.1 && <Bab x={bx} y={by} w={70} rot={(1 - s) * -8} ecrase={ecrase} />}
      {/* La lumière remplit l'image, puis le logo, fixe. */}
      <AbsoluteFill style={{ backgroundColor: C.blanc, opacity: blanc }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 430, display: "flex", justifyContent: "center", opacity: courbe((u - 1.3) / 0.25) }}>
        <Img src={staticFile("logo/logo-vertical-violet-officiel.svg")} style={{ width: 640, height: 460 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 930, textAlign: "center", fontFamily: P.arabe, fontSize: 62, color: C.violet, direction: "rtl", opacity: courbe((u - 1.45) / 0.25) }}>بوّابتك نحو القرآن</div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 1070, display: "flex", flexDirection: "column", alignItems: "center", gap: 26, opacity: courbe((u - 1.6) / 0.25) }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.encre, letterSpacing: -1 }}>Découvrez les classes</div>
        <div style={{ display: "flex", alignItems: "center", gap: 14, padding: "18px 34px", borderRadius: 999, backgroundColor: C.violet }}>
          <Icone nom="loupe" taille={36} couleur={C.blanc} />
          <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 40, color: C.blanc }}>rewayahacademy.com</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 230, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 24, color: C.encre, opacity: courbe((u - 1.75) / 0.25) }}>
        Facebook et Instagram @rewayahacademy · TikTok @rewayah.academy
      </div>
    </AbsoluteFill>
  );
};

/** La vidéo : fond, plans, présentateur, sous-titres, mention, voix et bruits. */
export const Video: React.FC<{
  m: Moteur; serie: string; plans: Record<string, Plan>; poses: Record<string, Pose>; cams: Record<string, Cam>;
  mention: (id: string) => string; sons?: (m: Moteur) => React.ReactNode; avant?: (t: number) => React.ReactNode;
  /** Un plan qui dure plusieurs lignes : son identifiant, et la dernière ligne qu'il couvre. */
  etend?: Record<string, string>;
  /** La présentatrice Sayyida au lieu de Sayyid (V04, V07, V10). */
  sayyida?: boolean;
}> = ({ m, serie, plans, poses, cams, mention, sons, avant, etend = {}, sayyida = false }) => {
  const t = useCurrentFrame() / FORMAT.ips;
  const montre = (id: string) => t > m.debutPlan(id) - 0.3 && t < m.finPlan(etend[id] ?? id) + 0.35;
  const u = poseA(m, poses, t);
  const derniere = m.IDS[m.IDS.length - 1];
  // La fin commune arrive avec la dernière phrase (l'appel), qui se dit sur elle.
  const finA = m.DEBUT[derniere] - 0.15;
  const texteMention = mention(m.planDe(t));
  return (
    <AbsoluteFill style={{ backgroundColor: THEME.fond, overflow: "hidden" }}>
            <div style={{ position: "absolute", left: 0, right: 0, top: THEME.solA, bottom: 0, backgroundColor: THEME.sol }} />
      {avant?.(t)}
      <div style={{ position: "absolute", inset: 0, transform: camera(m, cams, t) }}>
        {m.IDS.filter(montre).map((id) => {
          const P0 = plans[id];
          return P0 ? <P0 key={id} t={t} m={m} /> : null;
        })}
      </div>
      <ArcheBilal x={u.x} y={u.y} taille={u.taille} sens={u.sens} couleur={sayyida ? "#C9AEFF" : THEME.arche} />
      <Ustadh x={u.x} y={u.y} taille={u.taille} temps={t} parle={m.parle(t)} sens={u.sens} penche={u.penche} regard={u.regard} cible={u.cible} doigt={u.doigt}
        expression={u.visage} main={u.main} geste={u.geste} tenue={sayyida ? "lilas" : "blanc"} femme={sayyida} face={u.face} />
      <SousTitre t={t} m={m} />
      <FinSerie t={t} a={finA} />
      <div style={{ position: "absolute", left: 40, top: 40, width: 64, height: 64, opacity: 0.95 }}>
        <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 64, height: 63 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 232, textAlign: "center" }}>
        <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 21, color: rgba(C.blanc, 0.82), opacity: 1 - courbe((t - finA) / 0.3), textShadow: `0 2px 8px ${rgba(C.nuitViolette, 0.5)}` }}>{texteMention}</span>
      </div>
      <Grain force={0.05} />
      {m.lignes.map((l) => <Son key={l.id} fichier={`${serie}/${l.id}.wav`} a={m.DEBUT[l.id]} />)}
      <Son fichier="inscrire/passage.wav" a={0} volume={0.6} />
      {m.IDS.slice(1).map((id) => <Son key={id} fichier="inscrire/passage.wav" a={m.debutPlan(id) - 0.1} volume={0.45} />)}
      <Son fichier="inscrire/passage.wav" a={finA - 0.1} volume={0.5} />
      {sons?.(m)}
    </AbsoluteFill>
  );
};
