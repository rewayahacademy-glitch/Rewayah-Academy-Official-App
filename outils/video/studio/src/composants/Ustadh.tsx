/**
 * L'ustadh : le personnage qui présente Rewayah Academy aux adultes (directeur, 20/12/2026 : « un personnage
 * que tu vas dessiner toi-même, adapté à un public qui n'est pas jeune » ; Praxis est mis de côté ; « pour le
 * personnage il doit toujours être africain »).
 *
 * Un enseignant d'âge mûr, africain, de trois quarts, tourné vers la droite : calotte blanche, barbe courte et grise
 * par endroits, lunettes fines. Dessin plat, deux ou trois tons par matière, une lumière lilas venue de la droite.
 *
 * Props : `x`, `y` (bas du buste dans la vidéo), `taille` (hauteur du dessin), `temps` (secondes), `parle`
 * (0 à 1 : la bouche bouge), `regard` (-1 à 1), `sens` (1 tourné vers la droite, -1 vers la gauche), `penche`
 * (degrés, tout le corps bascule depuis le bas), `cible` + `doigt` : il montre le point `cible` (pixels de la vidéo)
 * avec une baguette d'enseignant (« la main ne doit pas être aussi longue […] ou lui donner un objet pour pointer »).
 *
 * Refonte du 20/12/2026 (soir, consigne « personnage expressif » : visage, yeux, sourcils, sourire naturel, jamais une
 * seule posture) :
 * - `expression` : un nom de la bibliothèque `EXPRESSIONS` ou un réglage fin ; `melanger` passe de l'une à l'autre ;
 * - `main` + `geste` (0 à 1) : présenter, saluer (bienvenue), la main au menton (réflexion), hausser les épaules ;
 * - `tenue` : « violet » (qamis violet profond, sur fond clair) ou « blanc » (qamis blanc brodé de violet, sur fond
 *   sombre ; une lumière lilas dessine alors son contour).
 * La planche de toutes les poses : composition `ApercuUstadh`.
 */
import React from "react";
import { borne, C, lisse, rgba } from "../marque/jetons";

const PEAU = "#8A5A3F";
const PEAU_OMBRE = "#6E432D";
const PEAU_LUMIERE = "#A06C4E";
const BARBE = "#2E2834";
const BARBE_GRIS = "#6B6472";
const CALOTTE = "#F7F5FA";
const CALOTTE_OMBRE = "#DCD6E4";
const BOUCHE = "#3A171C";
/** Le contour du visage : la barbe ne le dépasse jamais. */
const VISAGE = "M212 260 C 214 186, 268 150, 322 152 C 384 154, 420 198, 424 258 C 427 296, 430 322, 438 342 C 442 352, 438 360, 430 362 L 428 392 C 420 430, 380 468, 322 470 C 262 470, 218 430, 214 370 Z";
const BARBE_FORME = "M214 344 C 220 420, 262 478, 328 484 C 388 486, 424 444, 432 384 C 418 398, 402 404, 390 402 C 374 418, 342 422, 322 414 C 298 404, 274 384, 256 350 C 244 342, 230 338, 214 344 Z";
const BARBE_CHAUDE = "#2B2220";
const BARBE_LISERE = "#5A3E31";

const TENUES = {
  violet: { base: "#3A1F63", ombre: "#2A1548", lumiere: "#55338A", broderie: rgba(C.lilas, 0.5), contour: "transparent" },
  blanc: { base: "#EEEAF4", ombre: "#C9C0D8", lumiere: "#FFFFFF", broderie: C.violet, contour: rgba(C.lilas, 0.55) },
  /** L'abaya lilas de Sayyida, sur fond sombre. */
  lilas: { base: "#D9C8FB", ombre: "#A88BE6", lumiere: "#F1E9FF", broderie: C.violet, contour: rgba(C.lilas, 0.55) },
};
/** Le khimar de Sayyida : violet profond, il couvre les cheveux, les oreilles et le cou (« femmes voilées, tenue pudique »). */
const KHIMAR = "#4A2490";
const KHIMAR_BORD = "#6A3FC0";
const KhimarArriere: React.FC<{ d: string }> = ({ d }) => <path d={d} fill={KHIMAR} stroke={rgba(C.lilas, 0.45)} strokeWidth={5} />;
const KhimarAvant: React.FC<{ d: string }> = ({ d }) => (
  <g>
    <path d={d} fill={KHIMAR} />
    <path d={d} fill="none" stroke={KHIMAR_BORD} strokeWidth={5} strokeLinejoin="round" />
  </g>
);
const KH_ARRIERE = "M300 96 C 200 96, 150 180, 160 300 C 166 400, 150 470, 104 566 C 180 610, 420 616, 526 566 C 474 484, 462 420, 466 320 C 470 170, 400 96, 300 96 Z";
const KH_AVANT = "M194 266 C 194 152, 268 110, 330 112 C 402 114, 448 168, 448 254 C 432 214, 400 184, 330 182 C 266 182, 222 214, 194 266 Z";
export type Tenue = keyof typeof TENUES;

/** Le réglage d'un visage : chaque valeur se mélange avec une autre, pour passer d'une expression à l'autre. */
export type Visage = {
  sourcils: number; // -1 froncés … 0 … 1 très levés
  arriere: number; // écart du sourcil lointain : > 0 plus haut, < 0 plus bas (un sourcil levé = interrogatif)
  inquiet: number; // les bouts intérieurs des sourcils montent
  yeux: number; // ouverture : 0.5 plissés … 1 … 1.35 écarquillés
  rieurs: number; // 0 à 1 : les joues remontent sous les yeux
  clin: number; // 0 à 1 : l'œil de devant se ferme (clin d'œil complice)
  ouvre: number; // 0 à 1 : la bouche s'ouvre
  large: number; // 0.4 (un « o ») … 1 … 1.2 (grand sourire)
  courbe: number; // -1 (moue) … 1 (sourire)
  dents: number; // 0 à 1
  tete: number; // degrés d'inclinaison ajoutés
  rire: number; // 0 à 1 : secousse du rire
};

export const EXPRESSIONS: Record<string, Visage> = {
  neutre: { sourcils: 0, arriere: 0, inquiet: 0, yeux: 1, rieurs: 0, clin: 0, ouvre: 0, large: 1, courbe: 0.25, dents: 0, tete: 0, rire: 0 },
  sourire: { sourcils: 0.15, arriere: 0, inquiet: 0, yeux: 0.95, rieurs: 0.6, clin: 0, ouvre: 0.12, large: 1.1, courbe: 0.9, dents: 1, tete: -2, rire: 0 },
  rire: { sourcils: 0.35, arriere: 0, inquiet: 0.2, yeux: 0.55, rieurs: 1, clin: 0, ouvre: 0.85, large: 1.15, courbe: 1, dents: 1, tete: -6, rire: 1 },
  etonne: { sourcils: 1, arriere: 0, inquiet: 0.3, yeux: 1.3, rieurs: 0, clin: 0, ouvre: 0.75, large: 0.45, courbe: 0, dents: 0, tete: 3, rire: 0 },
  interroge: { sourcils: 0.3, arriere: -0.9, inquiet: 0, yeux: 1.05, rieurs: 0, clin: 0, ouvre: 0, large: 0.8, courbe: -0.1, dents: 0, tete: 6, rire: 0 },
  reflexion: { sourcils: -0.35, arriere: 0.5, inquiet: 0, yeux: 0.8, rieurs: 0, clin: 0, ouvre: 0, large: 0.75, courbe: -0.25, dents: 0, tete: 5, rire: 0 },
  complice: { sourcils: 0.1, arriere: 0.4, inquiet: 0, yeux: 0.95, rieurs: 0.7, clin: 1, ouvre: 0.05, large: 1.05, courbe: 0.85, dents: 0.6, tete: -5, rire: 0 },
  surpris: { sourcils: 1.15, arriere: 0.1, inquiet: 0, yeux: 1.38, rieurs: 0, clin: 0, ouvre: 0.4, large: 0.75, courbe: -0.2, dents: 0.4, tete: -4, rire: 0 },
  enthousiaste: { sourcils: 0.6, arriere: 0, inquiet: 0, yeux: 1.12, rieurs: 0.5, clin: 0, ouvre: 0.5, large: 1.2, courbe: 1, dents: 1, tete: -3, rire: 0 },
  /** Une parole religieuse ou un sujet sérieux : visage calme, aucun sourire, même quand il parle. */
  grave: { sourcils: 0.05, arriere: 0, inquiet: 0.22, yeux: 0.94, rieurs: 0, clin: 0, ouvre: 0, large: 0.94, courbe: -0.08, dents: 0, tete: 0, rire: 0 },
  /** Pour le dialogue (directeur, 22/12/2026 : « plus chaleureux entre les deux ») : un sourire doux, bouche fermée, tête un peu penchée. */
  tendre: { sourcils: 0.14, arriere: 0, inquiet: 0.22, yeux: 0.9, rieurs: 0.55, clin: 0, ouvre: 0, large: 1.06, courbe: 0.78, dents: 0, tete: -3, rire: 0 },
  /** Il pose la question en souriant : on a envie de répondre. */
  invite: { sourcils: 0.5, arriere: 0, inquiet: 0.12, yeux: 1.04, rieurs: 0.4, clin: 0, ouvre: 0.04, large: 1.06, courbe: 0.68, dents: 0.5, tete: 3, rire: 0 },
  /** Prêt à rire : le sourire est grand, les yeux plissés, les épaules bougent à peine. */
  amuse: { sourcils: 0.42, arriere: 0, inquiet: 0.1, yeux: 0.8, rieurs: 0.9, clin: 0, ouvre: 0.2, large: 1.16, courbe: 1, dents: 1, tete: 3, rire: 0.35 },
  /** Ce qu'il vient d'entendre le touche. */
  touche: { sourcils: 0.3, arriere: 0, inquiet: 0.62, yeux: 1, rieurs: 0.12, clin: 0, ouvre: 0.04, large: 0.96, courbe: 0.16, dents: 0, tete: 4, rire: 0 },
  gene: { sourcils: 0.4, arriere: 0, inquiet: 1, yeux: 0.95, rieurs: 0.2, clin: 0, ouvre: 0.1, large: 1, courbe: -0.35, dents: 0.7, tete: 7, rire: 0 },
};
export type NomExpression = keyof typeof EXPRESSIONS;

export const melanger = (a: Visage | NomExpression, b: Visage | NomExpression, t: number): Visage => {
  const va = typeof a === "string" ? EXPRESSIONS[a] : a;
  const vb = typeof b === "string" ? EXPRESSIONS[b] : b;
  const k = lisse(borne(t));
  const r = {} as Visage;
  (Object.keys(va) as (keyof Visage)[]).forEach((c) => { r[c] = va[c] + (vb[c] - va[c]) * k; });
  return r;
};

export type Main = "presente" | "salut" | "menton" | "haussement";

type Props = {
  x: number; y: number; taille: number; temps: number; parle?: number; geste?: number; regard?: number;
  sens?: number; penche?: number; cible?: { x: number; y: number }; doigt?: number;
  expression?: Visage | NomExpression; main?: Main; tenue?: Tenue;
  /** 0 de trois quarts … 1 de face, les yeux dans la caméra (directeur, 20/12/2026 : « il regarde ailleurs au lieu de
   * faire face à la caméra »). Entre les deux, les deux têtes se fondent : on le voit se tourner vers nous. */
  face?: number;
  /** Sayyida : l'enseignante (khimar, sans barbe ni calotte ni lunettes) ; à utiliser avec `tenue="lilas"`. */
  femme?: boolean;
};
/** Le bras, en unités du dessin (600 × 760), aux proportions normales ; puis le poing et la baguette. */
const HAUT_BRAS = 240, AVANT_BRAS = 210, MAIN = 70, BAGUETTE = 720;

type P = { x: number; y: number };
const entre = (a: P, b: P, t: number): P => ({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });

/** Une main ouverte, doigts vers +x, pouce vers le haut. */
const MainOuverte: React.FC<{ p: P; angle: number; miroir?: boolean }> = ({ p, angle, miroir }) => (
  <g transform={`translate(${p.x} ${p.y}) rotate(${angle}) scale(1.3)${miroir ? " scale(1 -1)" : ""}`}>
    <path d="M-12 -30 C 0 -40, 30 -42, 50 -36 L 112 -36 C 128 -36, 130 -16, 114 -14 L 88 -12 C 102 -6, 102 14, 84 16 L 40 22 C 26 34, 6 40, -12 34 Z" fill={PEAU} />
    <path d="M24 -36 C 28 -56, 42 -70, 58 -72 C 68 -72, 70 -60, 62 -54 L 46 -34 Z" fill={PEAU_LUMIERE} />
    <path d="M44 -14 L 100 -18 M40 2 L 86 0" stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" opacity={0.6} />
  </g>
);
/** Une paume levée face à nous (bienvenue, salut) : quatre doigts, le pouce écarté. Le poignet en (0, 0). */
const PaumeLevee: React.FC<{ p: P; angle: number }> = ({ p, angle }) => (
  <g transform={`translate(${p.x} ${p.y}) rotate(${angle})`}>
    <ellipse cx={-44} cy={-44} rx={13} ry={30} transform="rotate(-38 -44 -44)" fill={PEAU} />
    {[[-28, 54], [-10, 62], [8, 60], [25, 50]].map(([fx, h]) => (
      <rect key={fx} x={fx - 8} y={-70 - h} width={16} height={h + 14} rx={8} fill={PEAU} />
    ))}
    <path d="M-38 -80 C -40 -40, -36 -10, -24 4 L 24 4 C 34 -10, 38 -40, 34 -80 Z" fill={PEAU} />
    <path d="M-20 -40 C -8 -32, 10 -32, 20 -42" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.6} />
    {[-19, -1, 17].map((fx) => <path key={fx} d={`M${fx} -84 L ${fx} -110`} stroke={PEAU_OMBRE} strokeWidth={2.5} strokeLinecap="round" opacity={0.35} />)}
    <path d="M-34 -78 C -36 -50, -32 -24, -24 -8" stroke={PEAU_LUMIERE} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.7} />
  </g>
);
/** Un poing fermé, doigts repliés vers +x. */
const Poing: React.FC<{ p: P; angle: number }> = ({ p, angle }) => (
  <g transform={`translate(${p.x} ${p.y}) rotate(${angle})`}>
    <path d="M-8 -30 C 20 -36, 58 -32, 70 -14 C 76 0, 74 18, 62 30 C 44 40, 8 38, -8 30 Z" fill={PEAU} />
    <path d="M18 -30 C 30 -42, 52 -40, 58 -26" stroke={PEAU_LUMIERE} strokeWidth={10} strokeLinecap="round" fill="none" />
    <path d="M30 6 L 58 6 M26 20 L 52 20" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" opacity={0.6} />
  </g>
);

/** La tête de face : le même homme (calotte, lunettes, barbe courte grisonnante), symétrique, les yeux dans la caméra. */
const CX = 306;
const m = (d: number) => CX + d;
const VISAGE_FACE = `M${m(-112)} 272 C ${m(-112)} 192, ${m(-62)} 150, ${CX} 150 C ${m(62)} 150, ${m(112)} 192, ${m(112)} 272 C ${m(114)} 332, ${m(108)} 384, ${m(94)} 424 C ${m(76)} 460, ${m(40)} 480, ${CX} 482 C ${m(-40)} 480, ${m(-76)} 460, ${m(-94)} 424 C ${m(-108)} 384, ${m(-114)} 332, ${m(-112)} 272 Z`;
const BARBE_FACE = `M${m(-114)} 352 C ${m(-106)} 438, ${m(-60)} 494, ${CX} 498 C ${m(60)} 494, ${m(106)} 438, ${m(114)} 352 C ${m(96)} 382, ${m(72)} 396, ${m(52)} 398 C ${m(30)} 418, ${m(-30)} 418, ${m(-52)} 398 C ${m(-72)} 396, ${m(-96)} 382, ${m(-114)} 352 Z`;

const KHF_ARRIERE = `M${CX} 92 C ${m(-110)} 92, ${m(-150)} 190, ${m(-146)} 300 C ${m(-144)} 420, ${m(-170)} 500, ${m(-214)} 584 C ${m(-100)} 624, ${m(100)} 624, ${m(214)} 584 C ${m(170)} 500, ${m(144)} 420, ${m(146)} 300 C ${m(150)} 190, ${m(110)} 92, ${CX} 92 Z`;
const KHF_AVANT = `M${m(-126)} 270 C ${m(-126)} 160, ${m(-60)} 110, ${CX} 110 C ${m(60)} 110, ${m(126)} 160, ${m(126)} 270 C ${m(102)} 214, ${m(58)} 184, ${CX} 184 C ${m(-58)} 184, ${m(-102)} 214, ${m(-126)} 270 Z`;
const TeteFace: React.FC<{ v: Visage; tete: number; dy: number; regard: number; paupiere: number; machoire: number; tenue: Tenue; id: string; opacite: number; femme?: boolean }> = ({
  v, tete, dy, regard, paupiere, machoire, tenue, id, opacite, femme,
}) => {
  const leve = v.sourcils * 26;
  const ouvYeux = v.yeux * paupiere * (1 - v.rieurs * 0.32);
  const droitOuv = ouvYeux * (1 - v.clin);
  const ouvre = borne(v.ouvre + machoire * 0.45);
  const w = 40 * v.large;
  const by = 412;
  const coin = by - v.courbe * 10;
  const gL = CX - w, gR = CX + w;
  const lvr = by + 2 + ouvre * 46 + Math.max(0, v.courbe) * 8;
  const levre = `M${gL} ${coin} Q ${CX} ${by - 2 + v.courbe * 3} ${gR} ${coin} Q ${CX} ${lvr + 6} ${gL} ${coin} Z`;
  const pli = (v.yeux - 1) * 10;
  const px = regard * 3;
  const oeil = (cx: number, o: number) => (
    <g transform={`translate(0 ${282 * (1 - o)}) scale(1 ${Math.max(0.02, o)})`}>
      <ellipse cx={cx} cy={282} rx={19} ry={13} fill="#FBF8FF" />
      <circle cx={cx + px} cy={282} r={9.5} fill={BARBE} />
      <circle cx={cx + px + 4} cy={277} r={3.4} fill="#FFFFFF" />
    </g>
  );
  return (
    <g opacity={opacite} transform={`rotate(${tete * 0.7} ${CX} 430) translate(0 ${dy})`}>
      {femme ? <KhimarArriere d={KHF_ARRIERE} /> : (
        <>
          <ellipse cx={m(-114)} cy={322} rx={16} ry={32} fill={PEAU_OMBRE} />
          <ellipse cx={m(114)} cy={322} rx={16} ry={32} fill={PEAU} />
        </>
      )}
      <path d={VISAGE_FACE} fill="url(#u-peau)" stroke={tenue === "blanc" ? rgba(C.lilas, 0.35) : "none"} strokeWidth={4} />
      {v.rieurs > 0.05 && (
        <g opacity={v.rieurs}>
          {[-1, 1].map((sg) => <ellipse key={sg} cx={m(sg * 58)} cy={338} rx={22} ry={9} fill={PEAU_LUMIERE} opacity={0.5} />)}
        </g>
      )}
      <clipPath id={`u-vf-${id}`}><path d={VISAGE_FACE} /></clipPath>
      <g clipPath={`url(#u-vf-${id})`} opacity={femme ? 0 : 1}>
        <g transform={`translate(0 ${ouvre * 4})`}>
          <path d={BARBE_FACE} fill="none" stroke={BARBE_LISERE} strokeWidth={16} strokeLinejoin="round" opacity={0.55} />
          <path d={BARBE_FACE} fill={BARBE_CHAUDE} />
          <path d={`M${m(-34)} 474 C ${m(-12)} 486, ${m(12)} 486, ${m(34)} 474`} stroke={BARBE_GRIS} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.6} />
          <path d={`M${m(-92)} 420 C ${m(-80)} 444, ${m(-64)} 458, ${m(-46)} 466`} stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.45} />
          <path d={`M${m(92)} 420 C ${m(80)} 444, ${m(64)} 458, ${m(46)} 466`} stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.45} />
        </g>
      </g>
      <path d={levre} fill={ouvre > 0.04 ? BOUCHE : "#6A3034"} />
      {v.dents > 0.02 && (
        <g opacity={v.dents}>
          <clipPath id={`u-bf-${id}`}><path d={levre} /></clipPath>
          <rect clipPath={`url(#u-bf-${id})`} x={gL} y={coin - 14} width={gR - gL} height={18 + ouvre * 4} fill="#FBF8FF" />
        </g>
      )}
      <path d={levre} fill="none" stroke="#8E4A4C" strokeWidth={4} strokeLinejoin="round" />
      {/* La moustache, en deux moitiés. */}
      <path opacity={femme ? 0 : 1} d={`M${CX} ${384 - v.courbe * 2} C ${m(-16)} 374, ${m(-44)} 374, ${m(-58)} ${392 - v.courbe * 4} C ${m(-40)} 398, ${m(-16)} 396, ${CX} 392 C ${m(16)} 396, ${m(40)} 398, ${m(58)} ${392 - v.courbe * 4} C ${m(44)} 374, ${m(16)} 374, ${CX} ${384 - v.courbe * 2} Z`} fill={BARBE} />
      {/* Le nez. */}
      <path d={`M${m(-6)} 300 C ${m(-8)} 326, ${m(-14)} 344, ${m(-20)} 354 C ${m(-12)} 364, ${m(12)} 364, ${m(20)} 354`} stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" strokeLinejoin="round" fill="none" />
      <ellipse cx={m(10)} cy={340} rx={8} ry={14} fill={PEAU_LUMIERE} opacity={0.5} />
      {/* Les sourcils. */}
      <path d={`M${m(-74)} 250 C ${m(-60)} 238, ${m(-38)} 236, ${m(-20)} 244`} stroke={BARBE} strokeWidth={femme ? 7 : 11} strokeLinecap="round" fill="none"
        transform={`translate(0 ${-leve - v.arriere * 10}) rotate(${-v.inquiet * 12} ${m(-46)} 244)`} />
      <path d={`M${m(20)} 244 C ${m(38)} 236, ${m(60)} 238, ${m(74)} 250`} stroke={BARBE} strokeWidth={femme ? 7 : 11} strokeLinecap="round" fill="none"
        transform={`translate(0 ${-leve + v.arriere * 10}) rotate(${v.inquiet * 12} ${m(46)} 244)`} />
      {/* Les yeux, dans la caméra ; l'œil droit peut faire un clin d'œil. */}
      {oeil(m(-46), ouvYeux)}
      {oeil(m(46), droitOuv)}
      {v.clin > 0.5 && <path d={`M${m(26)} 280 C ${m(38)} 292, ${m(56)} 292, ${m(66)} 280`} stroke={BARBE} strokeWidth={6} strokeLinecap="round" fill="none" />}
      {[-1, 1].map((sg) => (sg > 0 && v.clin > 0.5 ? null : (
        <path key={sg} d={`M${m(sg * 46 - 20)} ${274 - pli} C ${m(sg * 46 - 8)} ${266 - pli * 1.2}, ${m(sg * 46 + 8)} ${266 - pli * 1.2}, ${m(sg * 46 + 20)} ${274 - pli}`}
          stroke={PEAU_OMBRE} strokeWidth={3.5} strokeLinecap="round" fill="none" />
      )))}
      {femme && [-1, 1].map((sg) => <path key={sg} d={`M${m(sg * 62)} ${278} l ${sg * 10} -8`} stroke={BARBE} strokeWidth={4} strokeLinecap="round" />)}
      {/* Les lunettes fines. */}
      <g fill="none" stroke="#4A4458" strokeWidth={4} opacity={femme ? 0 : 1}>
        <rect x={m(-80)} y={260} width={66} height={46} rx={20} />
        <rect x={m(14)} y={260} width={66} height={46} rx={20} />
        <path d={`M${m(-14)} 278 C ${m(-6)} 272, ${m(6)} 272, ${m(14)} 278`} />
        <path d={`M${m(-80)} 276 L ${m(-110)} 284 M${m(80)} 276 L ${m(110)} 284`} />
      </g>
      {!femme && <rect x={m(30)} y={264} width={22} height={8} rx={4} fill={rgba(C.blanc, 0.45)} />}
      {femme && <KhimarAvant d={KHF_AVANT} />}
      {/* La calotte. */}
      <g transform="translate(0 -26)" opacity={femme ? 0 : 1}>
        <path d={`M${m(-116)} 252 C ${m(-116)} 168, ${m(-62)} 120, ${CX} 120 C ${m(62)} 120, ${m(116)} 168, ${m(116)} 252 C ${m(60)} 228, ${m(-60)} 228, ${m(-116)} 252 Z`} fill={CALOTTE} />
        <path d={`M${m(-116)} 252 C ${m(-60)} 228, ${m(60)} 228, ${m(116)} 252 L ${m(116)} 236 C ${m(60)} 212, ${m(-60)} 212, ${m(-116)} 236 Z`} fill={CALOTTE_OMBRE} />
        <path d={`M${m(-110)} 244 C ${m(-56)} 222, ${m(56)} 222, ${m(110)} 244`} stroke={rgba(C.violet, 0.55)} strokeWidth={4} strokeDasharray="2 10" strokeLinecap="round" fill="none" />
        <path d={`M${m(-80)} 172 C ${m(-50)} 136, ${m(0)} 126, ${m(40)} 132`} stroke={CALOTTE_OMBRE} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.8} />
      </g>
      <path d={`M${m(112)} 272 C ${m(114)} 332, ${m(108)} 384, ${m(94)} 424`} stroke={rgba(C.lilas, 0.55)} strokeWidth={4} strokeLinecap="round" fill="none" />
    </g>
  );
};

export const Ustadh: React.FC<Props> = ({
  x, y, taille, temps, parle = 0, geste = 0, regard = 0, sens = 1, penche = 0, cible, doigt = 0,
  expression = "neutre", main = "presente", tenue = "violet", face = 0, femme = false,
}) => {
  const fa = lisse(borne(face));
  const T = TENUES[tenue];
  const v = typeof expression === "string" ? EXPRESSIONS[expression] ?? EXPRESSIONS.neutre : expression;
  const k = taille / 760;
  const souffle = Math.sin(temps * 1.6) * 2.5;
  const secousse = v.rire * Math.sin(temps * 22) * 3;
  const g0 = lisse(borne(geste));
  const epaules = main === "haussement" ? g0 * 14 : 0;
  const tete = Math.sin(temps * 2.1) * 1.2 * parle + regard * 3 + v.tete;
  const c = (temps % 4.1) / 4.1;
  const paupiere = c > 0.955 ? 0.15 : 1;
  const machoire = parle * (0.5 + 0.5 * Math.sin(temps * 17)) * (0.6 + 0.4 * Math.sin(temps * 5.3));
  const d = lisse(borne(doigt));
  const g = d > 0.01 && cible ? 0 : g0;
  const gauche = x - 300 * k;
  const haut = y - 760 * k;

  // Le bras à la baguette.
  let bras: React.ReactNode = null;
  if (cible && d > 0.01) {
    const cx0 = (cible.x - gauche) / k;
    const cx = sens < 0 ? 600 - cx0 : cx0;
    const cy = (cible.y - haut) / k;
    const ex = 468, ey = 586;
    const dx = cx - ex, dy = cy - ey;
    const dist = Math.max(1, Math.hypot(dx, dy));
    const ux = dx / dist, uy = dy / dist;
    const vx0 = ux + 1.1, vy0 = Math.max(uy, -0.55);
    const vn = Math.hypot(vx0, vy0);
    const bras0 = (HAUT_BRAS + AVANT_BRAS) * (0.55 + 0.35 * d);
    const px = ex + (vx0 / vn) * bras0, py = ey + (vy0 / vn) * bras0;
    const hx = px + (vx0 / vn) * MAIN * 0.5, hy = py + (vy0 / vn) * MAIN * 0.5;
    const wx = cx - hx, wy = cy - hy;
    const wd = Math.max(1, Math.hypot(wx, wy));
    const lb = Math.min(wd, BAGUETTE) * (0.5 + 0.5 * d);
    const dw = Math.max(1, Math.min(Math.hypot(px - ex, py - ey), HAUT_BRAS + AVANT_BRAS - 1));
    const a0 = Math.atan2(py - ey, px - ex);
    const da = Math.acos(borne((HAUT_BRAS ** 2 + dw ** 2 - AVANT_BRAS ** 2) / (2 * HAUT_BRAS * dw), -1, 1));
    const cands = [a0 + da, a0 - da].map((a) => ({ x: ex + Math.cos(a) * HAUT_BRAS, y: ey + Math.sin(a) * HAUT_BRAS }));
    const loin = (q: P) => Math.hypot(q.x - 320, q.y - 330);
    const coude = loin(cands[0]) > loin(cands[1]) ? cands[0] : cands[1];
    const angle = (Math.atan2(wy, wx) * 180) / Math.PI;
    const dd = `M${ex - 6} ${ey + 6} L ${coude.x} ${coude.y} L ${px} ${py}`;
    bras = (
      <g>
        <path d={dd} stroke={T.ombre} strokeWidth={74} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        <path d={dd} stroke={T.base} strokeWidth={60} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        <g transform={`translate(${px} ${py}) rotate(${angle})`}>
          <path d={`M${MAIN - 20} 0 L ${MAIN * 0.5 + lb} 0`} stroke="#2A1548" strokeWidth={13} strokeLinecap="round" />
          <path d={`M${MAIN - 20} -3 L ${MAIN * 0.5 + lb - 6} -3`} stroke={rgba(C.lilas, 0.45)} strokeWidth={3} strokeLinecap="round" />
          <circle cx={MAIN * 0.5 + lb} cy={0} r={11} fill={C.lilasPale} stroke="#2A1548" strokeWidth={3} />
          <rect x={-26} y={-36} width={22} height={72} rx={10} fill={T.ombre} />
          <Poing p={{ x: 0, y: 0 }} angle={0} />
        </g>
      </g>
    );
  }

  // Les gestes de la main libre : une manche (épaule, coude, poignet) puis la main.
  const manche = (e: P, co: P, po: P) => {
    const dd = `M${e.x} ${e.y} L ${co.x} ${co.y} L ${po.x} ${po.y}`;
    return (
      <>
        <path d={dd} stroke={T.ombre} strokeWidth={70} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        <path d={dd} stroke={T.base} strokeWidth={56} strokeLinecap="round" strokeLinejoin="round" fill="none" />
      </>
    );
  };
  let mains: React.ReactNode = null;
  if (g > 0.01) {
    const repos = (px: number): P => ({ x: px, y: 820 });
    if (main === "salut") {
      const e = { x: 470, y: 600 }, co = entre(repos(540), { x: 548, y: 620 }, g), po = entre(repos(520), { x: 530, y: 470 }, g);
      const vague = Math.sin(temps * 7) * 8 * g;
      mains = <g>{manche(e, co, po)}<PaumeLevee p={po} angle={8 + vague} /></g>;
    } else if (main === "menton") {
      const e = { x: 440, y: 640 }, co = entre(repos(470), { x: 478, y: 700 }, g), po = entre(repos(420), { x: 404, y: 548 }, g);
      mains = <g>{manche(e, co, po)}<Poing p={{ x: po.x - 10, y: po.y - 30 }} angle={-118} /></g>;
    } else if (main === "haussement") {
      const ed = { x: 470, y: 600 - epaules }, cod = entre(repos(540), { x: 540, y: 712 }, g), pod = entre(repos(560), { x: 600, y: 640 }, g);
      const eg = { x: 140, y: 600 - epaules }, cog = entre(repos(70), { x: 62, y: 712 }, g), pog = entre(repos(40), { x: 4, y: 640 }, g);
      mains = (
        <g>
          {manche(eg, cog, pog)}<MainOuverte p={pog} angle={192} miroir />
          {manche(ed, cod, pod)}<MainOuverte p={pod} angle={-12} />
        </g>
      );
    } else {
      mains = (
        <g opacity={Math.min(1, g * 2)} transform={`translate(${452 + (1 - g) * -30} ${600 - g * 70}) rotate(${-18 + g * 10})`}>
          <path d="M-96 170 C -84 120, -62 84, -38 62 L 8 104 C -12 128, -36 156, -52 182 Z" fill={T.base} stroke={T.ombre} strokeWidth={4} />
          <path d="M-40 70 C -30 40, -6 22, 26 18 L 92 14 C 108 14, 112 34, 96 38 L 70 42 C 84 48, 84 70, 66 72 L 20 80 C 6 96, -10 106, -24 108 Z" fill={PEAU} />
          <path d="M20 22 C 26 4, 40 -8, 54 -10 C 64 -10, 66 2, 58 8 L 40 24 Z" fill={PEAU_LUMIERE} />
          <path d="M30 44 L 80 40 M28 58 L 70 56" stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" opacity={0.6} />
        </g>
      );
    }
  }

  // Le visage : sourcils, yeux, bouche, d'après le réglage.
  const leve = v.sourcils * 26;
  const sourcilAvant = `translate(0 ${-leve}) rotate(${-v.inquiet * 14 - v.sourcils * 3} 334 246)`;
  const sourcilArriere = `translate(0 ${-leve - v.arriere * 22}) rotate(${v.inquiet * 12 - v.arriere * 6} 409 245)`;
  const ouvYeux = v.yeux * paupiere * (1 - v.rieurs * 0.32);
  const avantOuv = ouvYeux * (1 - v.clin);
  const ouvre = borne(v.ouvre + machoire * 0.45);
  const w = 38 * v.large;
  const bx = 384, by = 404;
  const coin = by - v.courbe * 10;
  const gL = bx - w, gR = bx + w * 0.78;
  const lvr = by + 2 + ouvre * 46 + Math.max(0, v.courbe) * 8;
  const levre = `M${gL} ${coin} Q ${bx} ${by - 2 + v.courbe * 3} ${gR} ${coin} Q ${bx + 4} ${lvr + 6} ${gL} ${coin} Z`;
  const pli = (v.yeux - 1) * 10;

  return (
    <svg width={600 * k} height={760 * k} viewBox="0 0 600 760" style={{ position: "absolute", left: gauche, top: haut, overflow: "visible" }}>
      <defs>
        <linearGradient id={`u-qamis-${tenue}`} x1="0" x2="1" y1="0" y2="0">
          <stop offset="0" stopColor={T.ombre} />
          <stop offset="0.62" stopColor={T.base} />
          <stop offset="1" stopColor={T.lumiere} />
        </linearGradient>
        <linearGradient id="u-peau" x1="0" x2="1" y1="0" y2="0">
          <stop offset="0" stopColor={PEAU_OMBRE} />
          <stop offset="0.55" stopColor={PEAU} />
          <stop offset="1" stopColor={PEAU_LUMIERE} />
        </linearGradient>
      </defs>
      <g transform={`rotate(${penche} 300 760)${sens < 0 ? " translate(600 0) scale(-1 1)" : ""}`}>

      {/* Le buste. */}
      <g transform={`translate(0 ${souffle * 0.6 + secousse * 0.4})`}>
        <path d={`M40 760 C 52 640, 110 ${560 - epaules}, 214 ${532 - epaules} L 300 512 L 392 ${530 - epaules} C 500 ${556 - epaules}, 560 640, 572 760 Z`}
          fill={`url(#u-qamis-${tenue})`} stroke={T.contour} strokeWidth={6} />
        <path d="M248 528 C 270 566, 330 572, 356 528 L 344 520 C 324 548, 280 548, 262 520 Z" fill={tenue === "blanc" ? C.violet : T.ombre} />
        <path d="M300 556 L 300 700" stroke={T.broderie} strokeWidth={tenue === "blanc" ? 5 : 3} strokeDasharray={tenue === "blanc" ? "3 9" : undefined} strokeLinecap="round" />
        {[588, 626, 664].map((b) => <circle key={b} cx={300} cy={b} r={tenue === "blanc" ? 5.5 : 4.5} fill={T.broderie} />)}
        <path d="M430 548 C 510 578, 556 650, 566 760 L 548 760 C 538 660, 500 596, 426 562 Z" fill={rgba(C.lilas, tenue === "blanc" ? 0.18 : 0.28)} />
      </g>

      {/* Le cou. */}
      <path d="M262 440 L 262 522 C 284 540, 330 540, 350 520 L 346 440 Z" fill={PEAU_OMBRE} />

      {/* La tête. */}
      {fa > 0.01 && (
        <TeteFace v={v} tete={tete} dy={souffle * 0.4 + epaules * 0.5 + secousse} regard={regard} paupiere={paupiere} machoire={machoire}
          tenue={tenue} id={`${Math.round(x)}-${Math.round(y)}`} opacite={fa} femme={femme} />
      )}
      {fa < 0.99 && (
      <g opacity={1 - fa} transform={`rotate(${tete} 305 420) translate(0 ${souffle * 0.4 + epaules * 0.5 + secousse})`}>
        {femme ? <KhimarArriere d={KH_ARRIERE} /> : (
          <>
            <ellipse cx={206} cy={318} rx={22} ry={36} fill={PEAU_OMBRE} />
            <ellipse cx={210} cy={318} rx={11} ry={22} fill={PEAU} opacity={0.6} />
          </>
        )}
        <path d={VISAGE}
          fill="url(#u-peau)" stroke={tenue === "blanc" ? rgba(C.lilas, 0.35) : "none"} strokeWidth={4} />
        <path d="M396 300 C 404 318, 418 336, 432 348 C 422 352, 410 350, 402 344 Z" fill={PEAU_OMBRE} opacity={0.4} />
        {v.rieurs > 0.05 && (
          <g opacity={v.rieurs}>
            <path d="M314 318 C 330 326, 352 326, 366 316" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.7} />
            <ellipse cx={350} cy={334} rx={22} ry={9} fill={PEAU_LUMIERE} opacity={0.5} />
          </g>
        )}
        {/* La barbe courte, grisonnante, d'un noir chaud accordé à la peau. Elle reste dans le contour du visage
            (directeur, 20/12/2026 : « que la barbe soit cohérente et bien assortie à la peau du visage car actuellement ça
            déborde ») ; un liseré mi-peau mi-barbe adoucit sa limite sur la joue. */}
        <clipPath id={`u-v-${Math.round(x)}-${Math.round(y)}`}><path d={VISAGE} /></clipPath>
        <g clipPath={`url(#u-v-${Math.round(x)}-${Math.round(y)})`} opacity={femme ? 0 : 1}>
          <g transform={`translate(0 ${ouvre * 4})`}>
            <path d={BARBE_FORME} fill="none" stroke={BARBE_LISERE} strokeWidth={16} strokeLinejoin="round" opacity={0.55} />
            <path d={BARBE_FORME} fill={BARBE_CHAUDE} />
            <path d="M300 462 C 322 474, 350 474, 370 462" stroke={BARBE_GRIS} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.6} />
            <path d="M262 432 C 280 452, 296 460, 312 464" stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.45} />
            <path d="M392 428 C 402 420, 412 410, 418 398" stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.45} />
          </g>
        </g>
        {/* La bouche, par-dessus la barbe : lèvres, intérieur, dents. */}
        <path d={levre} fill={ouvre > 0.04 ? BOUCHE : "#6A3034"} />
        {v.dents > 0.02 && (
          <g opacity={v.dents}>
            <clipPath id={`u-b-${Math.round(x)}-${Math.round(y)}`}><path d={levre} /></clipPath>
            <rect clipPath={`url(#u-b-${Math.round(x)}-${Math.round(y)})`} x={gL} y={coin - 14} width={gR - gL} height={18 + ouvre * 4} fill="#FBF8FF" />
          </g>
        )}
        <path d={levre} fill="none" stroke="#8E4A4C" strokeWidth={4} strokeLinejoin="round" />
        {v.courbe > 0.4 && (
          <path d={`M${gR + 2} ${coin - 4} q 8 4 6 14`} stroke={PEAU_OMBRE} strokeWidth={3.5} strokeLinecap="round" fill="none" opacity={v.courbe * 0.8} />
        )}
        {/* La moustache. */}
        <path opacity={femme ? 0 : 1} d={`M346 ${380 - v.courbe * 3} C 362 370, 392 368, 418 ${378 - v.courbe * 3} C 404 388, 376 390, 356 388 C 350 386, 348 384, 346 ${380 - v.courbe * 3} Z`} fill={BARBE} />
        {/* Le nez. */}
        <path d="M404 296 C 412 316, 422 332, 432 344 C 434 352, 428 356, 418 354" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        {/* Les sourcils. */}
        <path d="M300 250 C 318 238, 346 236, 368 244" stroke={BARBE} strokeWidth={femme ? 7 : 11} strokeLinecap="round" fill="none" transform={sourcilAvant} />
        <path d="M394 246 C 404 242, 414 242, 424 248" stroke={BARBE} strokeWidth={femme ? 6 : 9} strokeLinecap="round" fill="none" transform={sourcilArriere} />
        {/* Les yeux, avec un reflet ; l'œil de devant peut faire un clin d'œil. */}
        <g transform={`translate(${regard * 4} 0)`}>
          <g transform={`translate(0 ${280 * (1 - avantOuv)}) scale(1 ${Math.max(0.02, avantOuv)})`}>
            <ellipse cx={338} cy={280} rx={18} ry={13} fill="#FBF8FF" />
            <circle cx={344} cy={280} r={9.5} fill={BARBE} />
            <circle cx={348} cy={275} r={3.4} fill="#FFFFFF" />
          </g>
          {v.clin > 0.5 && <path d="M318 278 C 330 290, 350 290, 362 278" stroke={BARBE} strokeWidth={6} strokeLinecap="round" fill="none" />}
          <g transform={`translate(0 ${280 * (1 - ouvYeux)}) scale(1 ${Math.max(0.02, ouvYeux)})`}>
            <ellipse cx={410} cy={280} rx={11} ry={10} fill="#FBF8FF" />
            <circle cx={414} cy={280} r={6.5} fill={BARBE} />
            <circle cx={416} cy={277} r={2} fill="#FFFFFF" />
          </g>
          {v.clin <= 0.5 && <path d={`M320 ${272 - pli} C 332 ${264 - pli * 1.2}, 348 ${264 - pli * 1.2}, 358 ${272 - pli}`} stroke={PEAU_OMBRE} strokeWidth={3.5} strokeLinecap="round" fill="none" />}
        </g>
        {femme && <path d="M318 276 l -10 -8 M426 276 l 8 -7" stroke={BARBE} strokeWidth={4} strokeLinecap="round" />}
        {/* Les lunettes fines. */}
        <g fill="none" stroke="#4A4458" strokeWidth={4} opacity={femme ? 0 : 1}>
          <rect x={308} y={258} width={64} height={46} rx={20} />
          <rect x={392} y={258} width={42} height={46} rx={18} />
          <path d="M372 276 C 380 270, 386 270, 392 276" />
          <path d="M308 274 L 226 286" />
        </g>
        {!femme && <rect x={312} y={262} width={22} height={8} rx={4} fill={rgba(C.blanc, 0.45)} />}
        {femme && <KhimarAvant d={KH_AVANT} />}
        {/* La calotte blanche, sa bordure brodée ; portée haut, pour que le front et les sourcils restent visibles. */}
        <g transform="translate(0 -26)" opacity={femme ? 0 : 1}>
        <path d="M206 250 C 206 168, 260 120, 318 120 C 380 120, 428 164, 430 242 C 372 222, 262 224, 206 250 Z" fill={CALOTTE} />
        <path d="M206 250 C 262 224, 372 222, 430 242 L 430 226 C 372 206, 262 208, 206 234 Z" fill={CALOTTE_OMBRE} />
        <path d="M210 242 C 264 218, 370 216, 428 234" stroke={rgba(C.violet, 0.55)} strokeWidth={4} strokeDasharray="2 10" strokeLinecap="round" fill="none" />
        <path d="M232 176 C 262 138, 312 126, 352 132" stroke={CALOTTE_OMBRE} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.8} />
        </g>
        <path d="M424 258 C 427 296, 430 322, 438 342" stroke={rgba(C.lilas, 0.55)} strokeWidth={4} strokeLinecap="round" fill="none" />
      </g>
      )}

      {mains}
      {bras}
      </g>
    </svg>
  );
};
