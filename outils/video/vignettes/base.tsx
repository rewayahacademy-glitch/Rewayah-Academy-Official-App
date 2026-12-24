/**
 * Les vignettes des vidéos : ce qui est commun à toutes. Une image debout de 1080 sur 1920.
 * Tout ce qui se lit tient entre y = 240 et y = 1680 : TikTok montre le milieu (3 sur 4) dans la page du compte.
 * Le coin en bas à gauche reste vide : TikTok et Facebook y écrivent le nombre de vues.
 */
import React from "react";
import { EXPRESSIONS, Presentateur } from "../studio/src/composants/Presentateur";
import type { Visage } from "../studio/src/composants/Ustadh";
import type { Bouche, Etat, NomGeste, Qui } from "../studio/src/pubs/serie2/types";
import { ICONES } from "../studio/src/pubs/serie2/icones";

export const K = { violet: "#8652E6", vif: "#6538E4", lilas: "#DCCAFD", lavande: "#C9AEFF", profond: "#4E2983", nuit: "#25113F", encre: "#110E20", blanc: "#FFFFFF" };
export const L = 1080, H = 1920;
const REPOS: Bouche = { ouvre: 0, large: 1, ferme: 0 };

/** Un visage de la bibliothèque, puis ce qu'on pousse plus loin pour qu'il se lise à la taille d'un timbre. */
export const visage = (nom: string, plus: Partial<Visage> = {}): Visage => ({ ...EXPRESSIONS[nom], ...plus });

/** Le personnage. `yeux` : l'endroit exact où tombent ses yeux ; `large` : la largeur de son visage, en points de l'image.
 *  `regard` : x vers la droite, **y vers le haut** (à l'inverse de l'image). */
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
  <div data-mots="" style={{ position: "absolute", left: 62, top: y, color: encre, ...lettres(taille) }}>{children}</div>
);
/** Le trait d'union, court : à cette taille, celui de la police ressemble à un tiret long. */
export const Union: React.FC = () => <span style={{ display: "inline-block", transform: "scaleX(.6)", margin: "0 -0.085em" }}>-</span>;
const lettres = (taille: number): React.CSSProperties => ({ font: `800 ${taille}px/0.98 'DM Sans'`, letterSpacing: "-0.045em", whiteSpace: "nowrap" });
/** Le cadre. `queue` en fait une bulle : `cote`, sa pointe sort de l'image, vers celui qui parle et qu'on ne voit pas ; `bas`, elle descend vers l'objet qui parle. */
export const Cadre: React.FC<{ y: number; taille: number; fond: string; encre: string; queue?: "cote" | "bas"; children: React.ReactNode }> = ({ y, taille, fond, encre, queue, children }) => (
  <div data-mots="" style={{ position: "absolute", left: 56, top: y, transform: "rotate(-2deg)", transformOrigin: "0 50%", background: fond, color: encre, borderRadius: taille * 0.17, padding: `${taille * 0.02}px ${taille * 0.17}px ${taille * 0.17}px ${taille * 0.14}px`, ...lettres(taille) }}>
    {queue === "bas" && <svg width={230} height={190} viewBox="0 0 230 190" style={{ position: "absolute", right: -40, bottom: -164 }}><path d="M10 0 L 150 0 C 152 74, 176 128, 222 184 C 122 160, 44 96, 10 0 Z" fill={fond} /></svg>}
    {queue === "cote" && <svg width={420} height={300} viewBox="-30 -170 420 300" style={{ position: "absolute", left: "calc(100% - 30px)", bottom: -130 }}><path d="M-30 -168 L 0 -150 C 96 -138, 214 -74, 352 74 C 214 40, 104 4, 0 -26 L -30 -20 Z" fill={fond} /></svg>}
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

// ───────── Les objets : un seul par vignette ─────────
const PEAU = "#8A5A3F", OMBRE = "#643C28", CLAIR = "#A06C4E", ONGLE = "#C99D82", MANCHE = "#E2D5FC", BORD = "#A88BE6";
/** Une main posée sur la bouche : on se retient de parler. `x`, `y` : le milieu des doigts ; `k` : la taille. */
export const MainBouche: React.FC<{ x: number; y: number; k?: number; tourne?: number }> = ({ x, y, k = 1, tourne = 0 }) => {
  const doigts = [{ y: -104, a: -206, b: 96 }, { y: -36, a: -236, b: 104 }, { y: 32, a: -218, b: 104 }, { y: 94, a: -170, b: 92 }];
  return (
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
      <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
        <path d="M250 60 L 640 420 L 470 640 L 120 200 Z" fill={MANCHE} /><path d="M262 44 L 132 214 L 172 262 L 312 88 Z" fill={BORD} />
        <path d="M112 -96 C 140 -176, 190 -262, 242 -300 C 280 -324, 316 -290, 300 -248 C 280 -196, 252 -134, 240 -40 Z" fill={PEAU} stroke={OMBRE} strokeWidth={7} strokeLinejoin="round" />
        {doigts.map((d, n) => <g key={n}><path d={`M${d.b} ${d.y + 8} C 20 ${d.y - 8}, -120 ${d.y - 6}, ${d.a} ${d.y + 4}`} stroke={OMBRE} strokeWidth={76} strokeLinecap="round" fill="none" /><path d={`M${d.b} ${d.y + 8} C 20 ${d.y - 8}, -120 ${d.y - 6}, ${d.a} ${d.y + 4}`} stroke={n % 2 ? PEAU : "#8F5F43"} strokeWidth={63} strokeLinecap="round" fill="none" />
          <path d={`M${d.a - 10} ${d.y + 1} l 26 -1`} stroke={ONGLE} strokeWidth={30} strokeLinecap="round" /></g>)}
        <path d="M62 -136 C 150 -178, 246 -130, 276 -24 C 304 72, 256 176, 156 210 C 104 226, 62 190, 58 126 C 78 54, 80 -56, 62 -136 Z" fill={PEAU} />
        <path d="M90 -84 q 26 14 34 42 M98 -14 q 26 12 32 40 M92 54 q 24 12 28 38" stroke={OMBRE} strokeWidth={7} strokeLinecap="round" fill="none" opacity={0.6} />
      </g>
    </svg>
  );
};
/** Un téléphone, tenu ou posé. `ecran` : ce qu'il montre, dessiné dans 300 sur 620. */
export const Telephone: React.FC<{ x: number; y: number; k?: number; tourne?: number; fond?: string; children?: React.ReactNode }> = ({ x, y, k = 1, tourne = 0, fond = K.blanc, children }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
      <rect x={-172} y={-332} width={344} height={664} rx={58} fill={K.encre} /><rect x={-150} y={-310} width={300} height={620} rx={40} fill={fond} />
      <rect x={-34} y={-296} width={68} height={18} rx={9} fill={K.encre} />{children}
    </g>
  </svg>
);
/** Un poing sous la joue, le bras vers le bas : on n'y croit plus. `sens` : 1 à droite du visage, -1 à gauche. */
export const PoingJoue: React.FC<{ x: number; y: number; k?: number; sens?: 1 | -1; tourne?: number }> = ({ x, y, k = 1, sens = 1, tourne = 0 }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) scale(${k * sens} ${k}) rotate(${tourne})`}>
      <path d="M-96 150 L 110 150 L 170 760 L -190 760 Z" fill={MANCHE} /><path d="M-104 138 L 116 138 L 126 200 L -114 200 Z" fill={BORD} />
      <path d="M-118 -60 C -120 -118, -60 -138, 0 -136 C 74 -136, 128 -106, 130 -36 C 132 60, 112 130, 84 150 L -76 150 C -108 110, -116 20, -118 -60 Z" fill={PEAU} stroke={OMBRE} strokeWidth={8} strokeLinejoin="round" />
      {[-84, -30, 24, 72].map((a, n) => <path key={n} d={`M${a} -92 C ${a - 6} -40, ${a - 2} 0, ${a + 8} 26`} stroke={n % 2 ? "#8F5F43" : PEAU} strokeWidth={56} strokeLinecap="round" fill="none" />)}
      {[-60, -4, 51].map((a) => <path key={a} d={`M${a} -112 C ${a - 6} -50, ${a - 2} -6, ${a + 6} 34`} stroke={OMBRE} strokeWidth={7} strokeLinecap="round" fill="none" />)}
      <path d="M-96 64 C -40 40, 30 44, 74 74" stroke={OMBRE} strokeWidth={72} strokeLinecap="round" fill="none" /><path d="M-96 64 C -40 40, 30 44, 74 74" stroke={CLAIR} strokeWidth={59} strokeLinecap="round" fill="none" />
    </g>
  </svg>
);
/** Une carte blanche posée de travers : une lettre, un mot arabe, une petite image. `x`, `y` : son milieu. */
export const Carte: React.FC<{ x: number; y: number; large: number; haut: number; tourne?: number; fond?: string; children: React.ReactNode }> = ({ x, y, large, haut, tourne = 6, fond = K.blanc, children }) => (
  <div style={{ position: "absolute", left: x - large / 2, top: y - haut / 2, width: large, height: haut, borderRadius: 60, background: fond, transform: `rotate(${tourne}deg)`, boxShadow: fond === K.blanc ? `${tourne > 0 ? -12 : 12}px 18px 0 ${K.encre}` : undefined }}>{children}</div>
);
/** De l'arabe dans une carte. `haut` : la hauteur de la ligne. Toujours recopié du film, voyelles comprises. */
export const Arabe: React.FC<{ taille: number; haut: number; top?: number; encre?: string; children: string }> = ({ taille, haut, top = 0, encre = K.encre, children }) => (
  <div dir="rtl" lang="ar" style={{ position: "absolute", left: 0, right: 0, top, textAlign: "center", font: `${taille}px/${haut}px 'Uthman Taha Naskh'`, color: encre }}>{children}</div>
);
/** Une petite image de la bibliothèque des films (`icones.ts`). */
export const Icone: React.FC<{ nom: string; x: number; y: number; taille: number; couleur: string }> = ({ nom, x, y, taille, couleur }) => (
  <svg width={taille} height={taille} viewBox="0 0 256 256" style={{ position: "absolute", left: x, top: y }}>{ICONES[nom].map((d) => <path key={d} d={d} fill={couleur} />)}</svg>
);
/** Un téléphone tenu couché à deux mains : elle filme. On voit son dos et ses objectifs, jamais l'écran. */
export const Filme: React.FC<{ x: number; y: number; k?: number; tourne?: number }> = ({ x, y, k = 1, tourne = 0 }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
      {[1, -1].map((c) => <g key={c} transform={`scale(${c} 1)`}><path d="M330 40 L 700 330 L 640 620 L 250 190 Z" fill={MANCHE} /><path d="M330 26 L 246 186 L 296 240 L 386 74 Z" fill={BORD} /><path d="M196 -30 C 260 -70, 340 -50, 356 20 C 366 90, 320 170, 262 186 C 214 180, 190 90, 196 -30 Z" fill={PEAU} stroke={OMBRE} strokeWidth={7} /></g>)}
      <rect x={-300} y={-150} width={600} height={300} rx={48} fill={K.encre} /><rect x={-288} y={-138} width={576} height={276} rx={38} fill="#2C2740" />
      <rect x={-262} y={-112} width={150} height={150} rx={38} fill={K.encre} />{[[-222, -72], [-154, -72], [-222, -4]].map(([a, c]) => <g key={`${a}${c}`}><circle cx={a} cy={c} r={27} fill="#3B3458" /><circle cx={a} cy={c} r={14} fill="#0A0813" /><circle cx={a - 6} cy={c - 6} r={5} fill={K.lavande} /></g>)}<circle cx={-154} cy={-4} r={13} fill={K.lilas} />
      {[1, -1].map((c) => <g key={`d${c}`} transform={`scale(${c} 1)`}>{[-104, -44, 16, 74].map((a, n) => <g key={a}><path d={`M330 ${a + 18} C 300 ${a}, 262 ${a - 2}, ${222 + (n === 3 ? 14 : 0)} ${a}`} stroke={OMBRE} strokeWidth={62} strokeLinecap="round" fill="none" /><path d={`M330 ${a + 18} C 300 ${a}, 262 ${a - 2}, ${222 + (n === 3 ? 14 : 0)} ${a}`} stroke={n % 2 ? PEAU : "#8F5F43"} strokeWidth={49} strokeLinecap="round" fill="none" /><path d={`M${216 + (n === 3 ? 14 : 0)} ${a} l 18 0`} stroke={ONGLE} strokeWidth={24} strokeLinecap="round" /></g>)}</g>)}
    </g>
  </svg>
);
/** Un cadre au mur, avec trois points à la place du mot : on ne le montre pas. */
export const CadreMur: React.FC<{ x: number; y: number; k?: number; tourne?: number }> = ({ x, y, k = 1, tourne = 0 }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
      <path d="M-60 -250 L 0 -330 L 60 -250" fill="none" stroke={K.encre} strokeWidth={9} strokeLinejoin="round" /><circle cy={-332} r={13} fill={K.encre} />
      <rect x={-214} y={-250} width={428} height={500} rx={30} fill={K.encre} transform="translate(-12 16)" /><rect x={-214} y={-250} width={428} height={500} rx={30} fill={K.profond} /><rect x={-176} y={-212} width={352} height={424} rx={12} fill={K.lavande} /><rect x={-154} y={-190} width={308} height={380} rx={6} fill={K.blanc} />
      {[-76, 0, 76].map((a) => <circle key={a} cx={a} r={23} fill={K.violet} />)}
    </g>
  </svg>
);
/** Un flacon de musc à bouchon, et ce qui s'en échappe. */
export const Flacon: React.FC<{ x: number; y: number; k?: number; tourne?: number }> = ({ x, y, k = 1, tourne = 0 }) => {
  const corps = "M-34 -96 C -40 -60, -150 -46, -160 64 C -168 158, -108 206, -70 214 L 70 214 C 108 206, 168 158, 160 64 C 150 -46, 40 -60, 34 -96 Z";
  const etoile = (a: number, c: number, r: number) => <path key={`${a}`} d={`M${a} ${c - r} Q ${a + r * 0.16} ${c - r * 0.16}, ${a + r} ${c} Q ${a + r * 0.16} ${c + r * 0.16}, ${a} ${c + r} Q ${a - r * 0.16} ${c + r * 0.16}, ${a - r} ${c} Q ${a - r * 0.16} ${c - r * 0.16}, ${a} ${c - r} Z`} fill={K.blanc} />;
  return (
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
      <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
        <path d={corps} fill={K.encre} transform="translate(-12 16)" /><path d={corps} fill={K.blanc} />
        <path d="M-134 60 C -70 34, 60 88, 134 58 C 140 134, 98 180, 62 188 L -62 188 C -98 180, -140 134, -134 60 Z" fill={K.vif} /><path d="M-118 26 C -108 -14, -78 -32, -54 -42" stroke={K.lavande} strokeWidth={15} strokeLinecap="round" fill="none" />
        <rect x={-52} y={-132} width={104} height={42} rx={13} fill={K.profond} />
        <path d="M0 -330 C 12 -286, 66 -262, 66 -200 C 66 -160, 38 -138, 0 -138 C -38 -138, -66 -160, -66 -200 C -66 -262, -12 -286, 0 -330 Z" fill={K.encre} transform="translate(-8 10)" /><path d="M0 -330 C 12 -286, 66 -262, 66 -200 C 66 -160, 38 -138, 0 -138 C -38 -138, -66 -160, -66 -200 C -66 -262, -12 -286, 0 -330 Z" fill={K.lilas} /><path d="M-34 -196 C -34 -222, -20 -240, -8 -254" stroke={K.blanc} strokeWidth={12} strokeLinecap="round" fill="none" />
        {[etoile(-150, -190, 44), etoile(132, -270, 34), etoile(150, -110, 24)]}
      </g>
    </svg>
  );
};
/** Une petite bulle, pour une rafale de reproches. `vers` : où pointe sa queue, en degrés (0 à droite, 90 en bas). */
export const Rafale: React.FC<{ x: number; y: number; taille: number; tourne?: number; vers: number; fond?: string; encre?: string; children: string }> = ({ x, y, taille, tourne = 0, vers, fond = K.blanc, encre = K.encre, children }) => (
  <div style={{ position: "absolute", left: x, top: y, transform: `translate(-50%, -50%) rotate(${tourne}deg)` }}>
    <svg width={taille * 3} height={taille * 3} viewBox="-150 -150 300 300" style={{ position: "absolute", left: "50%", top: "50%", transform: `translate(-50%, -50%) rotate(${vers - tourne}deg)` }}><path d="M20 -34 L 140 6 L 20 34 Z" fill={fond} /></svg>
    <div style={{ position: "relative", background: fond, color: encre, borderRadius: taille * 0.34, padding: `${taille * 0.1}px ${taille * 0.3}px ${taille * 0.2}px`, font: `800 ${taille}px/1 'DM Sans'`, letterSpacing: "-0.045em", whiteSpace: "nowrap" }}>{children}</div>
  </div>
);
/** Un mois : les premières semaines sont pleines, puis plus rien. */
export const Mois: React.FC<{ x: number; y: number; k?: number; tourne?: number; pleines?: number }> = ({ x, y, k = 1, tourne = 6, pleines = 3 }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) rotate(${tourne}) scale(${k})`}>
      <rect x={-200} y={-230} width={400} height={460} rx={52} fill={K.encre} transform="translate(-12 18)" /><rect x={-200} y={-230} width={400} height={460} rx={52} fill={K.blanc} /><path d="M-200 -140 L -200 -178 A 52 52 0 0 1 -148 -230 L 148 -230 A 52 52 0 0 1 200 -178 L 200 -140 Z" fill={K.vif} />
      {[-92, 92].map((a) => <rect key={a} x={a - 11} y={-262} width={22} height={70} rx={11} fill={K.encre} />)}
      {[0, 1, 2, 3, 4].map((l) => [0, 1, 2, 3, 4].map((c) => <circle key={`${l}${c}`} cx={-132 + c * 66} cy={-88 + l * 66} r={22} fill={l < pleines ? K.violet : "#E6DDF6"} />))}
    </g>
  </svg>
);
/** Une horloge : dix-huit heures passées. `h`, `m` : l'heure et les minutes. */
export const Horloge: React.FC<{ x: number; y: number; k?: number; h: number; m: number }> = ({ x, y, k = 1, h, m }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) scale(${k})`}>
      <circle cx={-10} cy={16} r={206} fill={K.encre} /><circle r={206} fill={K.encre} /><circle r={178} fill={K.blanc} />
      <path d={`M0 0 L 0 -166 A 166 166 0 0 1 ${166 * Math.sin((m * Math.PI) / 30)} ${-166 * Math.cos((m * Math.PI) / 30)} Z`} fill={K.lavande} />
      {Array.from({ length: 12 }, (_, n) => <rect key={n} x={-6} y={-162} width={12} height={n % 3 ? 20 : 38} rx={6} fill={K.encre} transform={`rotate(${n * 30})`} />)}
      <rect x={-12} y={-92} width={24} height={110} rx={12} fill={K.encre} transform={`rotate(${(h % 12) * 30 + m / 2})`} /><rect x={-8} y={-140} width={16} height={160} rx={8} fill={K.vif} transform={`rotate(${m * 6})`} /><circle r={19} fill={K.encre} />
    </g>
  </svg>
);
/** Un jeune, de dos à nous, casque sur la tête : une arche, comme dans nos dessins. Jamais un visage. `haut` : le sommet de sa tête. */
export const Ado: React.FC<{ x: number; haut: number; large: number; couleur?: string }> = ({ x, haut, large, couleur = K.encre }) => {
  const r = large / 2, y = haut + r;
  return (
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
      <path d={`M${x - r} ${H + 20} L ${x - r} ${y} A ${r} ${r} 0 0 1 ${x + r} ${y} L ${x + r} ${H + 20} Z`} fill={couleur} />
      <path d={`M${x - r - 10} ${y + r * 0.28} L ${x - r - 10} ${y} A ${r + 10} ${r + 10} 0 0 1 ${x + r + 10} ${y} L ${x + r + 10} ${y + r * 0.28}`} fill="none" stroke={K.blanc} strokeWidth={large * 0.1} strokeLinecap="round" />
      {[-1, 1].map((c) => <rect key={c} x={x + c * (r + 6) - large * 0.13} y={y} width={large * 0.26} height={large * 0.44} rx={large * 0.12} fill={K.vif} stroke={K.blanc} strokeWidth={large * 0.045} />)}
    </svg>
  );
};
/** Un enfant derrière son livre ouvert : une arche, deux mains, des traits à la place des mots. `haut` : le sommet de sa tête. */
export const Enfant: React.FC<{ x: number; haut: number; large: number; couleur?: string }> = ({ x, haut, large, couleur = K.lilas }) => {
  const r = large / 2, u = large / 300;
  return (
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
      <path d={`M${x - r} ${H + 20} L ${x - r} ${haut + r} A ${r} ${r} 0 0 1 ${x + r} ${haut + r} L ${x + r} ${H + 20} Z`} fill={couleur} />
      <g transform={`translate(${x} ${haut + large * 1.24}) scale(${u})`}>
        <path d="M0 48 C -50 14, -120 4, -186 20 L -186 -138 C -120 -154, -50 -144, 0 -110 Z" fill={K.blanc} stroke={K.encre} strokeWidth={9} strokeLinejoin="round" /><path d="M0 48 C 50 14, 120 4, 186 20 L 186 -138 C 120 -154, 50 -144, 0 -110 Z" fill="#F1EAFC" stroke={K.encre} strokeWidth={9} strokeLinejoin="round" />
        <g stroke={K.lavande} strokeWidth={11} strokeLinecap="round" fill="none">{[0, 1, 2].map((n) => <g key={n}><path d={`M-34 ${-70 + n * 36} q -56 -24 -118 -18`} /><path d={`M34 ${-70 + n * 36} q 56 -24 118 -18`} /></g>)}</g>
        {[-1, 1].map((c) => <ellipse key={c} cx={c * 172} cy={2} rx={34} ry={42} fill={couleur} stroke={K.encre} strokeWidth={9} />)}
      </g>
    </svg>
  );
};
/** Un long soupir, qui sort de la bouche. */
export const Soupir: React.FC<{ x: number; y: number; k?: number; couleur?: string }> = ({ x, y, k = 1, couleur = K.lilas }) => (
  <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(${x} ${y}) scale(${k})`} fill="none" stroke={couleur} strokeWidth={19} strokeLinecap="round"><path d="M0 -22 C 90 -50, 170 -34, 236 -66 C 286 -92, 276 -146, 230 -140 C 200 -134, 200 -100, 224 -94" /><path d="M6 14 C 110 0, 210 24, 330 -6" /><path d="M0 50 C 80 60, 150 54, 214 84 C 262 108, 250 158, 208 150 C 182 144, 184 114, 206 110" /></g>
  </svg>
);
