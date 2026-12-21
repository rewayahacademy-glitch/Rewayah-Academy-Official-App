/**
 * « Comment s'inscrire », quatrième version : publicité verticale (Reels, TikTok, Facebook, Shorts), 35 à 45 s,
 * entièrement dessinée en code, sur le fond sombre de la marque.
 *
 * Consigne du directeur, 20/12/2026 (soir) : la mission « refonte créative » (accroche concrète pour les parents et
 * les adultes, jamais « c'est un signe » ; un personnage expressif qui réagit et joue avec l'information ; humour
 * léger et respectueux, jamais sur le Coran, la récitation, les enseignants ou la religion ; fond sombre violet et
 * lavande, texte blanc ; la diversité des langues et des pays ; inscription courte ; aucune musique ; sous-titres
 * synchronisés ; zones sûres). « Pour le personnage il doit toujours être africain. »
 * Directeur, même soir : « la grande majorité de ces candidats sont déjà acceptés » : les chiffres sont ceux des
 * candidats acceptés, lus en production le 20/12/2026 (395 acceptés, 28 pays de résidence, 17 langues déclarées
 * pour expliquer) ; une mention à l'écran dit leur portée. Aucun prix (« le prix reste sur le site »).
 *
 * Le dossier complet (audit, personnage, texte, découpage, chiffres) : docs/current/marque/VIDEO-INSCRIRE-V4-2026-12-20.md.
 * Zones libres (ZONE) : rien d'écrit au-dessus de 270 px ni au-dessous de 1 250 px.
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { Grain } from "../composants/Grain";
import { Icone } from "../composants/ecrans/Icone";
import { Main, melanger, NomExpression, Ustadh, Visage } from "../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../marque/jetons";
import { s, Son } from "./commun";
import { Avatar, courbe } from "./QueVoitUnParent";
import { ArcheBilal, FinSerie, THEME } from "./serie/moteur";

// ---------- Le texte : ce qui est montré (`texte`) et ce qui est dit (`dit`, chiffres en toutes lettres) ----------
type Ligne = { id: string; texte: string; dit?: string; apres?: number; sansSousTitre?: boolean };
export const LIGNES: Ligne[] = [
  { id: "a1", texte: "Votre enfant veut apprendre le Coran ? Et vous aussi ?", sansSousTitre: true },
  { id: "a2", texte: "Mais trouver le bon enseignant, à la bonne heure, près de chez vous… pas simple.", dit: "Mais trouver le bon enseignant, à la bonne heure, près de chez vous... pas simple.", sansSousTitre: true, apres: 0.25 },
  { id: "a3", texte: "Rewayah Academy : le Coran en ligne, en petite classe.", sansSousTitre: true },
  { id: "a4", texte: "3 séances par semaine, toujours avec le même enseignant.", dit: "Trois séances par semaine, toujours avec le même enseignant." },
  { id: "a5", texte: "Et chaque semaine, vous voyez où en est chacun.", apres: 0.1 },
  { id: "a6", texte: "Près de 400 enseignants déjà acceptés, dans 28 pays.", dit: "Près de quatre cents enseignants déjà acceptés, dans vingt-huit pays.", sansSousTitre: true },
  { id: "a7", texte: "Entre eux, ils parlent 17 langues.", dit: "Entre eux, ils parlent dix-sept langues.", sansSousTitre: true, apres: 0.1 },
  { id: "a8", texte: "Et vous, vous choisissez la langue des explications.", apres: 0.2 },
  { id: "a9", texte: "Pour vous inscrire : rewayahacademy.com, puis « S'inscrire ».", dit: "Pour vous inscrire : Rewayah academy point com, puis : S'inscrire.", apres: 0.3 },
  { id: "a10", texte: "Quelques questions, et la direction vous répond.", apres: 0.3 },
  { id: "a11", texte: "Rewayah Academy. Pour vos enfants, et pour vous.", sansSousTitre: true },
];
/**
 * Chaque fichier de voix (public/audio/inscrire3/<id>.wav) : sa durée, et où la parole commence et finit dedans
 * (mesurés sur les fichiers, en secondes). Les mots sont placés en proportion, entre ces deux instants.
 */
export const VOIX: Record<string, { duree: number; de: number; a: number; reperes?: [string, number][] }> = {
  a1: { duree: 3.94, de: 0.02, a: 3.84, reperes: [["Coran", 2.08], ["Et vous", 2.66], ["aussi", 3.2]] },
  a2: { duree: 4.8, de: 0.05, a: 4.7, reperes: [["enseignant", 0.8], ["à la", 1.34], ["bonne heure", 1.85], ["près", 2.48], ["pas simple", 3.76]] },
  a3: { duree: 4.39, de: 0.02, a: 3.6, reperes: [["Academy", 0.58], ["le Coran", 1.52], ["en ligne", 2.42], ["en petite", 2.9], ["classe", 3.2]] },
  a4: { duree: 3.2, de: 0.05, a: 3.1, reperes: [["toujours", 1.5], ["même enseignant", 2.34]] },
  a5: { duree: 2.35, de: 0.05, a: 2.28, reperes: [["vous voyez", 1.0], ["chacun", 1.78]] },
  a6: { duree: 4.4, de: 0.05, a: 4.3, reperes: [["quatre cents", 0.34], ["enseignants", 0.76], ["déjà", 1.9], ["dans", 3.3], ["vingt-huit", 3.42], ["pays", 3.78]] },
  a7: { duree: 2.15, de: 0.05, a: 2.08, reperes: [["ils parlent", 0.88], ["dix-sept", 1.2], ["langues", 1.56]] },
  a8: { duree: 2.8, de: 0.05, a: 2.72, reperes: [["vous choisissez", 0.66], ["la langue", 1.34], ["explications", 1.84]] },
  a9: { duree: 5.41, de: 0.02, a: 4.5, reperes: [["Rewayah", 1.4], ["point com", 2.42], ["puis", 3.46], ["S'inscrire", 3.8]] },
  a10: { duree: 2.58, de: 0.05, a: 2.5, reperes: [["et la", 0.7], ["direction", 1.4]] },
  a11: { duree: 3.08, de: 0.05, a: 3.0, reperes: [["Pour vos", 1.04], ["pour vous", 2.48]] },
};
const ECART = 0.22;
const DEBUT: Record<string, number> = {};
let curseur = 0.1;
for (const l of LIGNES) {
  DEBUT[l.id] = curseur;
  curseur += VOIX[l.id].duree + ECART + (l.apres ?? 0);
}
const T_TOTAL = curseur + 1.4;
export const DUREE_COMMENT_S_INSCRIRE = s(T_TOTAL);

const IDS = LIGNES.map((l) => l.id);
const debutPlan = (id: string) => (id === "a1" ? -1 : DEBUT[id] - 0.12);
const finPlan = (id: string) => {
  const i = IDS.indexOf(id);
  return i + 1 < IDS.length ? debutPlan(IDS[i + 1]) : T_TOTAL + 1;
};
/** L'instant (dans la ligne) d'une position du texte dit, entre les repères mesurés sur le fichier de voix. */
const tempsA = (id: string, frac: number) => {
  const l = LIGNES.find((x) => x.id === id)!;
  const dit = l.dit ?? l.texte;
  const v = VOIX[id];
  const pts: [number, number][] = [[0, v.de], ...(v.reperes ?? []).map(([m, s]) => [dit.indexOf(m) / dit.length, s] as [number, number]), [1, v.a]];
  for (let i = 1; i < pts.length; i++) {
    if (frac <= pts[i][0]) {
      const [f0, s0] = pts[i - 1], [f1, s1] = pts[i];
      return s0 + ((s1 - s0) * (frac - f0)) / Math.max(1e-6, f1 - f0);
    }
  }
  return v.a;
};
/** L'instant où la voix dit `mot` (cherché dans ce qui est dit). */
const quand = (id: string, mot: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  const dit = l.dit ?? l.texte;
  const i = dit.indexOf(mot);
  if (i < 0) throw new Error(`« ${mot} » absent de ${id}`);
  return DEBUT[id] + tempsA(id, i / dit.length);
};
/** Les mots du texte montré, chacun avec l'instant où il est dit. */
const motsDe = (id: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  const mots = l.texte.split(" ");
  return mots.map((m, i) => ({ m, a: DEBUT[id] + tempsA(id, mots.slice(0, i).join(" ").length / l.texte.length) }));
};

// ---------- Mouvement ----------
const MARGE = 70;
const mix = (a: number, b: number, k: number) => a + (b - a) * k;
type De = "bas" | "droite" | "gauche" | "loin" | "haut";
const vient = (t: number, a: number, i = 0, fin = Infinity, de: De = "bas") => {
  const e = courbe((t - a - i * 0.07) / 0.45);
  const so = courbe((t - fin) / 0.22);
  const r = 1 - e;
  const tr = de === "bas" ? `translateY(${r * 70}px)` : de === "haut" ? `translateY(${-r * 70}px)` : de === "droite" ? `translateX(${r * 160}px)` : de === "gauche" ? `translateX(${-r * 160}px)` : `scale(${1 + r * 0.4})`;
  return { opacity: e * (1 - so), transform: `${tr} scale(${(0.96 + 0.04 * e) * (1 - so * 0.06)})` } as React.CSSProperties;
};

/** Le titre qui s'écrit au rythme de la voix : chaque mot monte quand il est dit ; les mots forts en lavande. */
const TitreVoix: React.FC<{ t: number; id: string; de?: number; a?: number; taille: number; style?: React.CSSProperties; accent?: string[] }> = ({ t, id, de = 0, a, taille, style, accent = [] }) => {
  const mots = motsDe(id).slice(de, a);
  return (
    <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.02, letterSpacing: -taille * 0.025, color: C.texteSombre, ...style }}>
      {mots.map((w, i) => {
        const e = courbe((t - w.a + 0.08) / 0.22);
        const fort = accent.some((x) => w.m.startsWith(x));
        return (
          <span key={i} style={{ display: "inline-block", marginRight: "0.24em", opacity: e, transform: `translateY(${(1 - e) * 26}px) scale(${0.9 + 0.1 * e})`, color: fort ? C.lilas : undefined }}>
            {w.m}
          </span>
        );
      })}
    </div>
  );
};

/** L'appui d'un doigt ou d'une baguette, à l'instant `a`, au point (x, y). */
const Appui: React.FC<{ t: number; a: number; x: number; y: number }> = ({ t, a, x, y }) => {
  const u = t - a;
  if (u < -0.2 || u > 0.6) return null;
  const v = u < 0 ? 1 + u / 0.2 : 1 - borne(u / 0.4);
  return <div style={{ position: "absolute", left: x - 46, top: y - 46, width: 92, height: 92, borderRadius: 99, backgroundColor: rgba(C.lilas, 0.25 * v), border: `4px solid ${rgba(C.lilas, 0.8 * v)}`, transform: `scale(${1 + borne(u / 0.6) * 0.8})` }} />;
};

const Tape: React.FC<{ t: number; a: number; texte: string; vitesse?: number; style: React.CSSProperties }> = ({ t, a, texte, vitesse = 16, style }) => {
  const n = Math.max(0, Math.min(texte.length, Math.floor((t - a) * vitesse)));
  const cur = Math.floor(t * 2.4) % 2 === 0;
  return (
    <span style={style}>
      {texte.slice(0, n)}
      <span style={{ display: "inline-block", width: 4, height: "1em", marginLeft: 3, verticalAlign: "-0.12em", backgroundColor: C.violet, opacity: cur ? 1 : 0 }} />
    </span>
  );
};

const libelle: React.CSSProperties = { fontFamily: P.texte, fontSize: 26, fontWeight: 600, color: C.doux };
const valeur: React.CSSProperties = { fontFamily: P.titre, fontSize: 40, fontWeight: 700, color: C.encre, letterSpacing: -0.6 };
/**
 * Tout écran est montré dans un appareil (directeur, 20/12/2026 : « tout ce qui est écran doit être dans un Phone ou
 * ordinateur ») : l'application dans un téléphone, le site dans un ordinateur portable.
 */
const TEL = { x: 320, y: 118, l: 440, h: 930 };
const ZOOM = 0.86;
const NOIR = "#1B1530";
const Mobile: React.FC<{ style?: React.CSSProperties; children: React.ReactNode; dessus?: React.ReactNode }> = ({ style, children, dessus }) => (
  <div style={{ position: "absolute", left: TEL.x, top: TEL.y, width: TEL.l, height: TEL.h, borderRadius: 66, backgroundColor: NOIR, padding: 12, boxSizing: "border-box", boxShadow: `0 0 0 3px ${rgba(C.lilas, 0.35)}, 0 50px 110px ${rgba("#000000", 0.55)}`, ...style }}>
    <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: 54, backgroundColor: C.carte, overflow: "hidden" }}>
      <div style={{ height: 50, display: "flex", alignItems: "center", justifyContent: "center" }}>
        <div style={{ width: 120, height: 32, borderRadius: 99, backgroundColor: NOIR }} />
      </div>
      <div style={{ zoom: ZOOM, padding: "60px 30px 18px" }}>{children}</div>
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: 96, display: "flex", alignItems: "center", justifyContent: "space-around", padding: "0 20px 12px", boxShadow: `inset 0 2px 0 ${C.creux}` }}>
        {(["maison", "calendrier", "livres", "personne"] as const).map((n, i) => <Icone key={n} nom={n} taille={36} couleur={i === 0 ? C.violet : C.doux} />)}
      </div>
      {dessus}
    </div>
  </div>
);
const PC = { x: 70, y: 250, l: 940, h: 590, bord: 16, barre: 92 };
const Ordinateur: React.FC<{ style?: React.CSSProperties; adresse: React.ReactNode; children: React.ReactNode }> = ({ style, adresse, children }) => (
  <div style={{ position: "absolute", left: PC.x, top: PC.y, width: PC.l, ...style }}>
    <div style={{ height: PC.h, borderRadius: "34px 34px 12px 12px", backgroundColor: NOIR, padding: PC.bord, boxSizing: "border-box", boxShadow: `0 0 0 3px ${rgba(C.lilas, 0.35)}, 0 50px 110px ${rgba("#000000", 0.55)}` }}>
      <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: 20, backgroundColor: C.carte, overflow: "hidden" }}>
        <div style={{ height: PC.barre, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 12, padding: "0 22px" }}>
          {[0, 1, 2].map((i) => <div key={i} style={{ width: 16, height: 16, borderRadius: 99, backgroundColor: rgba(C.doux, 0.45) }} />)}
          <div style={{ marginLeft: 14, flex: 1 }}>{adresse}</div>
        </div>
        {children}
      </div>
    </div>
    <div style={{ margin: "0 -60px", height: 34, borderRadius: "0 0 30px 30px", background: `linear-gradient(#2A2342, #120E1C)` }} />
  </div>
);
const pastille: React.CSSProperties = { fontFamily: P.texte, fontWeight: 600, fontSize: 21, color: C.douxSombre, padding: "6px 16px", borderRadius: 99, backgroundColor: rgba(C.encre, 0.8) };

// ---------- L'ustadh : une pose par plan, ses expressions au fil des mots, ce qu'il montre ----------
type Pt = { x: number; y: number };
type Pose = {
  x: number; y: number; taille: number; sens: 1 | -1; penche?: number; regard?: number; face?: number;
  visages: [string | 0, NomExpression][]; main?: Main; geste?: [string | 0, number][]; montre?: [string, Pt, number?][];
};
const ADRESSE: Pt = { x: 560, y: 312 };
const BOUTON_INSCRIRE: Pt = { x: 540, y: 690 };
const FRANCAIS: Pt = { x: 437, y: 362 };
const POSES: Record<string, Pose> = {
  // L'accroche : de face, les yeux dans la caméra dès la première image (directeur, 20/12/2026 : « l'accroche actuelle est
  // trop timide. Il regarde ailleurs au lieu de faire face à la caméra »).
  a1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["Et vous", "complice"]] },
  a2: { x: 540, y: 2080, taille: 1080, sens: 1, visages: [[0, "etonne"], ["bonne heure", "surpris"], ["pas simple", "gene"]], main: "haussement", geste: [[0, 0], ["pas simple", 1]] },
  a3: { x: 250, y: 2060, taille: 900, sens: 1, regard: 0.4, visages: [[0, "enthousiaste"], ["en petite", "sourire"]], main: "salut", geste: [[0, 1]] },
  a4: { x: 870, y: 2060, taille: 920, sens: -1, visages: [[0, "sourire"]], montre: [["séances", { x: 540, y: 463 }, 0.95], ["même enseignant", { x: 408, y: 332 }, 1]] },
  a5: { x: 210, y: 2060, taille: 880, sens: 1, visages: [[0, "neutre"], ["chacun", "sourire"]], main: "presente", geste: [[0, 1]] },
  a6: { x: 860, y: 2070, taille: 960, sens: -1, regard: 0.3, visages: [[0, "neutre"], ["quatre cents", "surpris"], ["vingt-huit", "etonne"]] },
  a7: { x: 230, y: 2060, taille: 900, sens: 1, visages: [[0, "enthousiaste"], ["langues", "rire"]], main: "salut", geste: [[0, 0], ["parlent", 1]] },
  a8: { x: 870, y: 2060, taille: 920, sens: -1, visages: [[0, "neutre"], ["explications", "complice"]], montre: [["choisissez", FRANCAIS, 1]] },
  a9: { x: 220, y: 2060, taille: 900, sens: 1, visages: [[0, "sourire"]], montre: [["Rewayah", ADRESSE, 0.9], ["S'inscrire", BOUTON_INSCRIRE, 1]] },
  a10: { x: 870, y: 2060, taille: 920, sens: -1, visages: [[0, "neutre"], ["direction", "sourire"]], main: "presente", geste: [[0, 0], ["direction", 1]] },
  a11: { x: 540, y: 2140, taille: 1020, sens: 1, face: 1, visages: [[0, "sourire"], ["pour vous", "complice"]], main: "salut", geste: [[0, 1]] },
};
const instant = (id: string, m: string | 0) => (m === 0 ? debutPlan(id) : quand(id, m) - 0.15);

const poseA = (t: number) => {
  const i = Math.max(0, IDS.findIndex((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) - 0.15 : Infinity)));
  const id = IDS[i];
  const p = POSES[id];
  const q = i > 0 ? POSES[IDS[i - 1]] : p;
  const k = courbe((t - (debutPlan(id) - 0.15)) / 0.5);
  // L'expression : de la précédente à la suivante, au mot dit.
  const vs = p.visages;
  const j = Math.max(0, vs.reduce((acc, [m], n) => (t >= instant(id, m) ? n : acc), -1));
  const avant: Visage | NomExpression = j > 0 ? vs[j - 1][1] : q.visages[q.visages.length - 1][1];
  const visage = melanger(avant, vs[j][1], (t - instant(id, vs[j][0])) / 0.3);
  // Le geste de la main libre.
  let geste = 0;
  if (p.geste) {
    const gs = p.geste;
    const n = Math.max(0, gs.reduce((acc, [m], r) => (t >= instant(id, m) ? r : acc), -1));
    const g0 = n > 0 ? gs[n - 1][1] : 0;
    geste = mix(g0, gs[n][1], courbe((t - instant(id, gs[n][0])) / 0.4));
  }
  let cible: Pt | undefined;
  let doigt = 0;
  if (p.montre) {
    const m = p.montre;
    const jj = Math.max(0, m.reduce((acc, [mot], n) => (t >= quand(id, mot) - 0.35 ? n : acc), -1));
    const a = m[jj], b = jj > 0 ? m[jj - 1] : a;
    const kk = courbe((t - (quand(id, a[0]) - 0.35)) / 0.35);
    cible = { x: mix(b[1].x, a[1].x, kk), y: mix(b[1].y, a[1].y, kk) };
    doigt = courbe((t - debutPlan(id) - 0.15) / 0.4) * mix(b[2] ?? 1, a[2] ?? 1, kk) * (1 - courbe((t - finPlan(id) + 0.25) / 0.2));
  }
  // L'accroche : il arrive d'un coup tout près, puis se penche vers nous sur « Et vous ».
  const accroche = id === "a1" ? 1 + 0.16 * (1 - courbe(t / 0.32)) + 0.07 * courbe((t - quand("a1", "Et vous") + 0.2) / 0.3) : 1;
  return {
    face: mix(q.face ?? 0, p.face ?? 0, courbe((t - (debutPlan(id) - 0.15)) / 0.25)),
    x: mix(q.x, p.x, k), y: mix(q.y, p.y, k) + (accroche - 1) * 260, taille: mix(q.taille, p.taille, k) * accroche, sens: k < 0.5 ? q.sens : p.sens,
    penche: mix(q.penche ?? 0, p.penche ?? 0, k), regard: mix(q.regard ?? 0, p.regard ?? 0, k), cible, doigt, visage, main: p.main, geste,
  };
};

// ---------- La caméra : chaque plan bouge, un coup de zoom marque la coupe ----------
type Cam = { s: [number, number]; x?: [number, number]; y?: [number, number]; r?: [number, number] };
const CAMS: Record<string, Cam> = {
  a1: { s: [1.0, 1.06] },
  a2: { s: [1.06, 1] },
  a3: { s: [1.08, 1], y: [20, 0] },
  a4: { s: [1, 1.04], r: [-0.6, 0.4] },
  a5: { s: [1.04, 1], x: [-14, 10] },
  a6: { s: [1.12, 1] },
  a7: { s: [1, 1.05] },
  a8: { s: [1.04, 1], r: [0.5, -0.3] },
  a9: { s: [1, 1.04], y: [20, 0] },
  a10: { s: [1.03, 1] },
  a11: { s: [1.06, 1] },
};
const planDe = (t: number) => IDS.find((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) : Infinity)) ?? "a11";
const camera = (t: number) => {
  const id = planDe(t);
  const c = CAMS[id];
  const a = Math.max(0, debutPlan(id));
  const k = borne((t - a) / Math.max(0.5, finPlan(id) - a));
  const coup = id === "a1" ? 1 + 0.12 * (1 - courbe(t / 0.32)) : 1 + 0.05 * Math.max(0, 1 - (t - a) / 0.28);
  const v = (p?: [number, number]) => (p ? mix(p[0], p[1], k) : 0);
  return `translate(${v(c.x)}px, ${v(c.y)}px) rotate(${v(c.r)}deg) scale(${mix(c.s[0], c.s[1], k) * coup})`;
};

// ---------- Les sous-titres : blancs, mot par mot, le mot dit en lavande ----------
const SousTitre: React.FC<{ t: number }> = ({ t }) => {
  const l = [...LIGNES].reverse().find((x) => t >= DEBUT[x.id] - 0.05);
  if (!l || l.sansSousTitre) return null;
  if (t > DEBUT[l.id] + VOIX[l.id].duree + 0.2) return null;
  const mots = motsDe(l.id);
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

// ---------- Les plans ----------
/** a1 : l'accroche, lisible dès la première image ; « Et vous aussi ? » tombe, et il fait un clin d'œil. */
const PlanA1: React.FC<{ t: number }> = ({ t }) => {
  const fin = finPlan("a1");
  const so = courbe((t - fin) / 0.2);
  const punch = quand("a1", "Et vous");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: 1 - so }}>
      <TitreVoix t={Math.max(t, quand("a1", "Coran") + 0.4)} id="a1" a={7} taille={84} />
      <div style={{ marginTop: 26, transform: `scale(${1 + 0.12 * Math.max(0, 1 - Math.abs(t - punch - 0.1) / 0.25)})`, transformOrigin: "0% 50%" }}>
        <TitreVoix t={t} id="a1" de={7} taille={128} accent={["vous", "aussi"]} />
      </div>
    </div>
  );
};

/** a2 : il jongle avec les trois difficultés, qui tombent toutes sur « pas simple ». */
const DIFFICULTES: { mot: string; icone: "personne" | "horloge" | "maison"; texte: string }[] = [
  { mot: "bon enseignant", icone: "personne", texte: "Le bon enseignant" },
  { mot: "bonne heure", icone: "horloge", texte: "La bonne heure" },
  { mot: "près de chez", icone: "maison", texte: "Près de chez vous" },
];
const PlanA2: React.FC<{ t: number }> = ({ t }) => {
  const fin = finPlan("a2");
  const chute = quand("a2", "pas simple") - 0.1;
  return (
    <>
      {DIFFICULTES.map((d, i) => {
        const a = quand("a2", d.mot) - 0.2;
        const e = courbe((t - a) / 0.35);
        if (e <= 0) return null;
        // Il jongle : chaque bulle suit un arc au-dessus de sa tête, décalée des autres.
        const ph = t * 2.2 + (i * 2 * Math.PI) / 3;
        const jx = 540 + Math.sin(ph) * 300;
        const jy = 880 - Math.abs(Math.cos(ph)) * 330;
        const c = Math.max(0, t - chute - i * 0.06);
        const y = jy + 900 * c * c * 2.2;
        const rot = c * 260 * (i % 2 ? -1 : 1);
        return (
          <div key={d.mot} style={{ position: "absolute", left: jx - 150, top: y - 80, width: 300, display: "flex", flexDirection: "column", alignItems: "center", opacity: e * (1 - courbe((t - fin) / 0.2)), transform: `scale(${0.6 + 0.4 * e}) rotate(${rot}deg)` }}>
            <div style={{ width: 120, height: 120, borderRadius: 99, backgroundColor: C.carte, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 20px 50px ${rgba("#000000", 0.4)}` }}>
              <Icone nom={d.icone} taille={64} couleur={C.violet} />
            </div>
            <div style={{ marginTop: 12, fontFamily: P.texte, fontWeight: 700, fontSize: 32, color: C.texteSombre, whiteSpace: "nowrap" }}>{d.texte}</div>
          </div>
        );
      })}
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, ...vient(t, chute, 0, fin, "loin") }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 150, letterSpacing: -4, color: C.texteSombre, lineHeight: 1 }}>Pas<br /><span style={{ color: C.lilas }}>simple.</span></div>
      </div>
    </>
  );
};

/** a3 : le logo, puis ce qu'est l'école. */
const PlanA3: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a3");
  const fin = finPlan("a3");
  return (
    <>
      <div style={{ position: "absolute", left: 140, right: 140, top: 330, ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 800, height: 223 }} />
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 660 }}>
        <TitreVoix t={t} id="a3" de={3} taille={88} accent={["Coran", "petite", "classe."]} style={{ opacity: 1 - courbe((t - fin) / 0.2) }} />
      </div>
    </>
  );
};

/** a4 : la classe, ses trois séances, son enseignant. */
const PlanA4: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a4");
  const fin = finPlan("a4");
  const jours = ["Lun.", "Mer.", "Ven."];
  const prof = quand("a4", "même enseignant");
  const lp = courbe((t - prof + 0.1) / 0.3);
  return (
    <Mobile style={vient(t, a, 0, fin, "droite")}>
      <div style={libelle}>Votre classe</div>
      <div style={{ display: "flex", alignItems: "center", gap: 22, marginTop: 24, padding: 16, borderRadius: 28, backgroundColor: rgba(C.lilasPale, lp), boxShadow: `inset 0 0 0 ${3 * lp}px ${rgba(C.lilas, lp)}` }}>
        <Avatar lettre="I" teinte="#CDB6FA" taille={84} />
        <div>
          <div style={valeur}>Sayyid Ibrahima</div>
          <div style={{ ...libelle, marginTop: 4 }}>Toujours le même enseignant</div>
        </div>
      </div>
      <div style={{ display: "flex", gap: 18, marginTop: 34 }}>
        {jours.map((j, i) => {
          const on = t > quand("a4", "séances") - 0.3 + i * 0.12;
          return (
            <div key={j} style={{ flex: 1, padding: "22px 0", borderRadius: 26, textAlign: "center", backgroundColor: on ? C.violet : C.creux }}>
              <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 40, color: on ? C.blanc : C.encre }}>{j}</div>
              <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: on ? C.lilas : C.doux, marginTop: 4 }}>18 h</div>
            </div>
          );
        })}
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 12, marginTop: 30 }}>
        <Icone nom="calendrier" taille={38} couleur={C.violet} />
        <div style={{ ...valeur, fontSize: 34 }}>3 séances par semaine</div>
      </div>
    </Mobile>
  );
};

/** a5 : où en est chacun ; les barres se remplissent. */
const PlanA5: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a5");
  const fin = finPlan("a5");
  const rangs = [{ n: "Aïcha", l: "A", p: 0.72, e: "Étape 3" }, { n: "Moussa", l: "M", p: 0.45, e: "Étape 2" }, { n: "Vous", l: "V", p: 0.3, e: "Étape 1" }];
  const go = quand("a5", "vous voyez");
  return (
    <Mobile style={vient(t, a, 0, fin, "gauche")}>
      <div style={libelle}>Cette semaine</div>
      <div style={{ ...valeur, marginTop: 8, marginBottom: 18 }}>Où en est chacun</div>
      {rangs.map((r, i) => {
        const k = courbe((t - go - i * 0.25) / 0.7);
        return (
          <div key={r.n} style={{ display: "flex", alignItems: "center", gap: 20, padding: "16px 0" }}>
            <Avatar lettre={r.l} teinte={["#CDB6FA", "#E6D8FD", "#B79BF0"][i]} taille={64} />
            <div style={{ flex: 1 }}>
              <div style={{ display: "flex", justifyContent: "space-between", fontFamily: P.texte, fontWeight: 700, fontSize: 30, color: C.encre }}>
                <span>{r.n}</span><span style={{ color: C.doux, fontWeight: 600 }}>{r.e}</span>
              </div>
              <div style={{ height: 16, borderRadius: 8, backgroundColor: C.creux, marginTop: 10, overflow: "hidden" }}>
                <div style={{ width: `${r.p * k * 100}%`, height: "100%", borderRadius: 8, backgroundColor: C.violet }} />
              </div>
            </div>
          </div>
        );
      })}
    </Mobile>
  );
};

/** a6 : le chiffre plein cadre, puis les pays qui s'allument. */
const PlanA6: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a6");
  const fin = finPlan("a6");
  const n0 = quand("a6", "quatre cents") - 0.1;
  const compte = Math.round(395 * courbe((t - n0) / 0.9));
  const pays = quand("a6", "vingt-huit") - 0.1;
  const so = 1 - courbe((t - fin + 0.12) / 0.12);
  return (
    <>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: so }}>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 44, color: C.douxSombre, ...vient(t, a) }}>Près de</div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 250, letterSpacing: -10, lineHeight: 0.95, color: C.texteSombre, ...vient(t, n0, 0, Infinity, "loin") }}>{compte}</div>
        <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 56, letterSpacing: -1.2, color: C.texteSombre, ...vient(t, quand("a6", "enseignants") - 0.1) }}>enseignants <span style={{ color: C.lilas }}>déjà acceptés</span></div>
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 760, display: "flex", alignItems: "center", gap: 36, opacity: so }}>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 26px)", gap: 14 }}>
          {Array.from({ length: 28 }).map((_, i) => {
            const e = courbe((t - pays - i * 0.03) / 0.25);
            return <div key={i} style={{ width: 26, height: 26, borderRadius: 99, backgroundColor: e > 0.5 ? C.lilas : rgba(C.lilas, 0.15), transform: `scale(${0.6 + 0.4 * e})` }} />;
          })}
        </div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 96, letterSpacing: -3, color: C.texteSombre, ...vient(t, pays) }}>28 <span style={{ fontSize: 60, color: C.lilas }}>pays</span></div>
      </div>
    </>
  );
};

/** a7 : dix-sept langues, qui arrivent de partout (celles que les enseignants acceptés déclarent pour expliquer). */
const LANGUES = ["Français", "English", "Poular", "Wolof", "Hausa", "Malinké", "Soninké", "Português", "Türkçe", "Deutsch", "Bahasa", "Urdu", "Hindi", "Farsi", "Русский", "O'zbek", "Arabe"];
const PlanA7: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a7");
  const fin = finPlan("a7");
  const n = quand("a7", "dix-sept") - 0.1;
  const so = 1 - courbe((t - fin) / 0.2);
  return (
    <>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: so }}>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 44, color: C.douxSombre, ...vient(t, a) }}>Entre eux, ils parlent</div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 200, letterSpacing: -8, lineHeight: 1, color: C.texteSombre, ...vient(t, n, 0, Infinity, "loin") }}>17 <span style={{ fontSize: 110, color: C.lilas }}>langues</span></div>
      </div>
      <div style={{ position: "absolute", left: 50, right: 50, top: 640, display: "flex", flexWrap: "wrap", gap: 14, justifyContent: "center", opacity: so }}>
        {LANGUES.map((l, i) => {
          const e = courbe((t - n - 0.15 - i * 0.05) / 0.3);
          const ang = (i * 137 * Math.PI) / 180;
          return (
            <div key={l} style={{ padding: "12px 24px", borderRadius: 999, backgroundColor: rgba(C.lilas, 0.12), boxShadow: `inset 0 0 0 2px ${rgba(C.lilas, 0.45)}`, fontFamily: P.texte, fontWeight: 700, fontSize: 30, color: C.texteSombre, opacity: e, transform: `translate(${Math.cos(ang) * (1 - e) * 300}px, ${Math.sin(ang) * (1 - e) * 300}px) scale(${0.7 + 0.3 * e})` }}>{l}</div>
          );
        })}
      </div>
    </>
  );
};

/** a8 : la famille choisit la langue des explications ; il touche « Français ». */
const CHOIX = ["Français", "English", "Poular", "Malinké", "Português"];
const PlanA8: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a8");
  const fin = finPlan("a8");
  const appui = quand("a8", "choisissez") + 0.25;
  return (
    <>
      <Mobile style={vient(t, a, 0, fin, "loin")}>
        <div style={libelle}>Votre demande</div>
        <div style={{ ...valeur, marginTop: 8, marginBottom: 24, display: "flex", alignItems: "center", gap: 12 }}><Icone nom="globe" taille={40} couleur={C.violet} />Langue des explications</div>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 16 }}>
          {CHOIX.map((c, i) => {
            const pris = i === 0 && t > appui;
            return (
              <div key={c} style={{ padding: "18px 30px", borderRadius: 999, fontFamily: P.texte, fontWeight: 700, fontSize: 32, display: "flex", alignItems: "center", gap: 10, backgroundColor: pris ? C.violet : C.creux, color: pris ? C.blanc : C.encre, transform: `scale(${i === 0 && t > appui - 0.1 && t < appui + 0.15 ? 0.94 : 1})` }}>
                {pris && <Icone nom="coche" taille={30} couleur={C.blanc} />}{c}
              </div>
            );
          })}
        </div>
      </Mobile>
      <Appui t={t} a={appui} x={FRANCAIS.x} y={FRANCAIS.y} />
    </>
  );
};

/** a9 : l'adresse se tape, la page s'ouvre, il touche « S'inscrire ». */
const PlanA9: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a9");
  const fin = finPlan("a9");
  const tape = quand("a9", "Rewayah") - 0.1;
  const page = quand("a9", "puis") - 0.1;
  const appui = quand("a9", "S'inscrire") + 0.25;
  const presse = t > appui - 0.1 && t < appui + 0.15;
  const vb = vient(t, page, 0, fin, "droite");
  return (
    <>
      <Ordinateur style={vient(t, a, 0, fin, "bas")} adresse={
        <div style={{ height: 62, borderRadius: 31, backgroundColor: C.carte, display: "flex", alignItems: "center", gap: 14, padding: "0 24px", boxShadow: `inset 0 0 0 3px ${C.violet}` }}>
          <Icone nom="loupe" taille={32} couleur={C.doux} />
          <Tape t={t} a={tape} texte="rewayahacademy.com" style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 36, color: C.encre }} />
        </div>
      }>
        <div style={{ height: 190, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center", opacity: vb.opacity }}>
          <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 440, height: 123 }} />
        </div>
      </Ordinateur>
      <div style={{ position: "absolute", left: BOUTON_INSCRIRE.x - 170, top: BOUTON_INSCRIRE.y - 50, width: 340, height: 100, borderRadius: 999, display: "flex", alignItems: "center", justifyContent: "center", backgroundColor: t > appui ? C.accent : C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 800, fontSize: 38, boxShadow: `0 20px 50px ${rgba(C.violet, 0.45)}`, opacity: vb.opacity, transform: `${vb.transform} scale(${presse ? 0.93 : 1})` }}>S'inscrire</div>
      <Appui t={t} a={appui} x={BOUTON_INSCRIRE.x} y={BOUTON_INSCRIRE.y} />
    </>
  );
};

/** a10 : quelques questions, la demande part, la direction répond. */
const PlanA10: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a10");
  const fin = finPlan("a10");
  const choix = ["Moi", "Mon enfant", "Plusieurs enfants"];
  const pris = quand("a10", "Quelques") + 0.5;
  const envoi = quand("a10", "et la") - 0.05;
  const rep = quand("a10", "direction");
  return (
    <>
      <Mobile style={vient(t, a, 0, fin, "droite")} dessus={
        <div style={{ position: "absolute", left: 14, right: 14, top: 14, display: "flex", alignItems: "center", gap: 14, padding: "16px 18px", borderRadius: 30, backgroundColor: NOIR, boxShadow: `0 20px 40px ${rgba("#000000", 0.35)}`, opacity: courbe((t - rep + 0.1) / 0.3), transform: `translateY(${(1 - courbe((t - rep + 0.1) / 0.35)) * -140}px)` }}>
          <div style={{ width: 56, height: 56, borderRadius: 99, flexShrink: 0, backgroundColor: C.lilas, display: "flex", alignItems: "center", justifyContent: "center" }}><Icone nom="cloche" taille={32} couleur={C.encre} /></div>
          <div>
            <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 20, color: C.douxSombre }}>Rewayah Academy</div>
            <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 28, color: C.texteSombre }}>La direction vous répond.</div>
          </div>
        </div>
      }>
        <div style={libelle}>Votre demande</div>
        <div style={{ ...valeur, marginTop: 8, marginBottom: 22 }}>Qui va apprendre ?</div>
        {choix.map((c, i) => {
          const on = i === 1 && t > pris;
          return (
            <div key={c} style={{ display: "flex", alignItems: "center", gap: 16, padding: "18px 24px", marginBottom: 12, borderRadius: 24, backgroundColor: on ? C.lilasPale : C.creux, boxShadow: on ? `inset 0 0 0 3px ${C.violet}` : "none", fontFamily: P.texte, fontWeight: 700, fontSize: 32, color: C.encre }}>
              <div style={{ width: 30, height: 30, borderRadius: 99, border: `3px solid ${on ? C.violet : C.doux}`, backgroundColor: on ? C.violet : "transparent" }} />{c}
            </div>
          );
        })}
        <div style={{ marginTop: 14, padding: "22px 0", borderRadius: 999, textAlign: "center", fontFamily: P.texte, fontWeight: 800, fontSize: 34, color: C.blanc, backgroundColor: t > envoi ? C.accent : C.violet }}>
          {t > envoi ? "Demande envoyée" : "Envoyer ma demande"}
        </div>
      </Mobile>
    </>
  );
};

/** a11 : la signature, l'adresse ; il salue et fait un clin d'œil. */
const PlanA11: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("a11");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 300, display: "flex", justifyContent: "center", ...vient(t, a, 0, Infinity, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 720, height: 201 }} />
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 580, textAlign: "center" }}>
        <TitreVoix t={t} id="a11" de={2} taille={72} accent={["vous."]} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 800, display: "flex", justifyContent: "center", ...vient(t, quand("a11", "Pour vos") + 0.4) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 16, padding: "22px 40px", borderRadius: 999, backgroundColor: C.carte }}>
          <Icone nom="loupe" taille={40} couleur={C.violet} />
          <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 46, color: C.encre }}>rewayahacademy.com</span>
        </div>
      </div>
    </>
  );
};

const PLANS: Record<string, React.FC<{ t: number }>> = { a1: PlanA1, a2: PlanA2, a3: PlanA3, a4: PlanA4, a5: PlanA5, a6: PlanA6, a7: PlanA7, a8: PlanA8, a9: PlanA9, a10: PlanA10, a11: PlanA11 };

/** Les mentions, sous le chiffre ou l'écran qu'elles précisent. */
const mention = (t: number) => {
  const id = planDe(t);
  if (id === "a6") return "Enseignants acceptés · pays où ils vivent";
  if (id === "a7") return "Langues que les enseignants acceptés déclarent pour expliquer";
  if (["a4", "a5", "a8", "a9", "a10", "a11"].includes(id)) return "Écrans de démonstration · prénoms fictifs · voix de synthèse";
  return null;
};

// ---------- La vidéo ----------
export const CommentSInscrire: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  const parle = LIGNES.some((l) => t >= DEBUT[l.id] + VOIX[l.id].de && t < DEBUT[l.id] + VOIX[l.id].a) ? 1 : 0;
  const montre = (id: string) => t > debutPlan(id) - 0.3 && t < finPlan(id) + 0.35;
  const u = poseA(t);
  const m = mention(t);
  const appuis = [quand("a8", "choisissez") + 0.25, quand("a9", "S'inscrire") + 0.25, quand("a10", "Quelques") + 0.5, quand("a10", "et la") - 0.05];
  return (
    <AbsoluteFill style={{ backgroundColor: THEME.fond, overflow: "hidden" }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: THEME.solA, bottom: 0, backgroundColor: THEME.sol }} />
      <div style={{ position: "absolute", inset: 0, transform: camera(t) }}>
        {IDS.filter(montre).map((id) => {
          const Plan = PLANS[id];
          return <Plan key={id} t={t} />;
        })}
      </div>
      <ArcheBilal x={u.x} y={u.y} taille={u.taille} sens={u.sens} />
      <Ustadh x={u.x} y={u.y} taille={u.taille} temps={t} parle={parle} sens={u.sens} penche={u.penche} regard={u.regard} cible={u.cible} doigt={u.doigt}
        expression={u.visage} main={u.main} geste={u.geste} tenue="blanc" face={u.face} />
      <SousTitre t={t} />
      {m && (
        <div style={{ position: "absolute", left: 0, right: 0, top: 1236, textAlign: "center" }}>
          <span style={pastille}>{m}</span>
        </div>
      )}
      <FinSerie t={t} a={DEBUT.a11 + 0.4} />
      <div style={{ position: "absolute", left: 40, top: 40, width: 64, height: 64 }}>
        <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 64, height: 63 }} />
      </div>
      <Grain force={0.05} />
      {LIGNES.map((l) => <Son key={l.id} fichier={`inscrire3/${l.id}.wav`} a={DEBUT[l.id]} />)}
      <Son fichier="inscrire/passage.wav" a={0} volume={0.6} />
      {IDS.slice(1).map((id) => <Son key={id} fichier="inscrire/passage.wav" a={debutPlan(id) - 0.1} volume={0.45} />)}
      <Son fichier="inscrire/frappe.wav" a={quand("a9", "Rewayah") - 0.1} duree={18 / 16} volume={0.5} />
      {appuis.map((a, i) => <Son key={`a${i}`} fichier="inscrire/appui.wav" a={a} volume={0.8} />)}
      <Son fichier="inscrire/toc.wav" a={quand("a2", "pas simple") - 0.05} volume={0.6} />
    </AbsoluteFill>
  );
};
