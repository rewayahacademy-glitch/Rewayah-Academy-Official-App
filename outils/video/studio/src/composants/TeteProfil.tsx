/**
 * La tête de profil, en coupe : d'où sortent les lettres (règle du programme « Le point de sortie des lettres »).
 * Dessin sobre, au trait lilas sur le fond nuit : la gorge, la langue, le palais, la luette, les dents.
 * Sert à V02, V08 et V10 de la série (masterplan du 20/12/2026). Aucun son de lettre n'est joué : on montre seulement.
 *
 * Props : `x`, `y` (coin haut gauche), `taille` (côté du carré), `points` (lieux allumés, avec leur force 0 à 1 et des
 * ondes pour « avec la voix »), `machoire` (0 à 1 : la petite vue d'en haut de la mâchoire, pour ض).
 */
import React from "react";
import { C, rgba } from "../marque/jetons";

export const LIEUX = {
  /** Le milieu de la gorge (ح, ع). */
  gorge: { x: 287, y: 450 },
  /** Le fond de la gorge, le plus bas, près du larynx (ء, ه). */
  fond: { x: 288, y: 530 },
  /** Le fond de la langue contre le palais mou, près de la luette (ق). */
  luette: { x: 316, y: 352 },
  /** Un peu plus en avant que la luette, contre le palais (ك). */
  palais: { x: 352, y: 338 },
  /** La pointe de la langue derrière les dents du haut. */
  pointe: { x: 462, y: 356 },
  /** Les lèvres. */
  levres: { x: 500, y: 372 },
} as const;
export type Lieu = keyof typeof LIEUX;

const TRAIT = C.lilas;
const ROSE = "#E58FA0";

export const TeteProfil: React.FC<{
  x: number; y: number; taille: number; temps: number;
  points?: { lieu: Lieu; force: number; ondes?: number }[]; machoire?: number; opacite?: number;
}> = ({ x, y, taille, temps, points = [], machoire = 0, opacite = 1 }) => (
  <svg width={taille} height={taille} viewBox="0 0 600 600" style={{ position: "absolute", left: x, top: y, overflow: "visible", opacity: opacite }}>
    <defs>
      <radialGradient id="tp-lueur">
        <stop offset="0" stopColor={C.lilas} stopOpacity={0.9} />
        <stop offset="1" stopColor={C.lilas} stopOpacity={0} />
      </radialGradient>
    </defs>
    {/* Le contour : crâne, front, nez, lèvres, menton, cou. */}
    <path d="M150 80 C 250 20, 420 30, 468 140 C 480 170, 478 198, 470 220 L 520 298 C 526 310, 516 318, 496 318 L 500 344 C 506 352, 500 360, 490 362 L 496 378 C 496 392, 488 400, 478 402 C 480 430, 470 455, 440 462 C 400 472, 362 472, 332 470 L 332 590"
      fill="none" stroke={TRAIT} strokeWidth={6} strokeLinecap="round" strokeLinejoin="round" />
    <path d="M150 80 C 90 130, 78 240, 118 330 C 150 400, 210 440, 222 470 L 222 590" fill="none" stroke={TRAIT} strokeWidth={6} strokeLinecap="round" />
    <path d="M150 80 C 250 20, 420 30, 468 140 C 480 170, 478 198, 470 220 L 520 298 C 526 310, 516 318, 496 318 L 500 344 L 490 362 L 478 402 C 480 430, 470 455, 440 462 C 400 472, 362 472, 332 470 L 332 590 L 222 590 L 222 470 C 210 440, 150 400, 118 330 C 78 240, 90 130, 150 80 Z" fill={rgba(C.lilas, 0.06)} />
    {/* L'œil, une simple ligne. */}
    <path d="M410 196 C 420 190, 434 190, 444 196" stroke={TRAIT} strokeWidth={5} strokeLinecap="round" fill="none" />
    {/* Le palais dur, le palais mou, la luette. */}
    <path d="M474 342 C 440 312, 392 306, 350 318 C 330 326, 314 338, 302 348" fill="none" stroke={TRAIT} strokeWidth={5} strokeLinecap="round" />
    <path d="M302 348 C 298 360, 300 372, 306 376 C 312 372, 312 360, 306 350" fill={ROSE} opacity={0.85} />
    {/* Les dents du haut et du bas. */}
    <rect x={468} y={342} width={14} height={20} rx={4} fill={C.blanc} />
    <rect x={464} y={374} width={14} height={18} rx={4} fill={C.blanc} />
    {/* La langue. */}
    <path d="M462 372 C 440 352, 370 344, 330 366 C 300 384, 292 430, 300 480 C 330 468, 400 420, 462 392 Z" fill={ROSE} opacity={0.75} />
    {/* La gorge (le pharynx) et le larynx. */}
    <path d="M272 340 L 272 590" stroke={TRAIT} strokeWidth={5} strokeLinecap="round" />
    <path d="M300 482 C 302 520, 304 556, 304 590" stroke={TRAIT} strokeWidth={5} strokeLinecap="round" fill="none" />
    <rect x={276} y={520} width={24} height={30} rx={8} fill="none" stroke={rgba(C.lilas, 0.6)} strokeWidth={4} />
    {/* Les lieux allumés. */}
    {points.map((p, i) => {
      const l = LIEUX[p.lieu];
      const pouls = 1 + 0.12 * Math.sin(temps * 6 + i);
      return (
        <g key={i} opacity={p.force}>
          <circle cx={l.x} cy={l.y} r={60 * pouls} fill="url(#tp-lueur)" />
          {(p.ondes ?? 0) > 0 && [0, 1, 2].map((k) => {
            const r = 30 + (((temps * 1.4 + k / 3) % 1) * 70);
            return <circle key={k} cx={l.x} cy={l.y} r={r} fill="none" stroke={C.lilas} strokeWidth={4} opacity={(p.ondes ?? 0) * (1 - (r - 30) / 70)} />;
          })}
          <circle cx={l.x} cy={l.y} r={16} fill={C.blanc} stroke={C.violet} strokeWidth={6} />
        </g>
      );
    })}
    {/* La mâchoire vue d'en haut (pour ض : le bord de la langue contre les molaires du haut). */}
    {machoire > 0.01 && (
      <g opacity={machoire} transform={`translate(330 40) scale(${0.8 + 0.2 * machoire})`}>
        <rect x={0} y={0} width={250} height={250} rx={40} fill={C.nuitViolette} stroke={rgba(C.lilas, 0.5)} strokeWidth={4} />
        {Array.from({ length: 14 }).map((_, i) => {
          const a = Math.PI * (0.08 + (0.84 * i) / 13);
          return <rect key={i} x={125 + Math.cos(a) * 90 - 9} y={60 + Math.sin(a) * 150 - 9} width={18} height={18} rx={5} fill={C.blanc} />;
        })}
        <ellipse cx={125} cy={130} rx={62} ry={90} fill={ROSE} opacity={0.75} />
        {[-1, 1].map((sg) => {
          const a = Math.PI * (0.5 + sg * 0.36);
          const px = 125 + Math.cos(a) * 90, py = 60 + Math.sin(a) * 150;
          return (
            <g key={sg}>
              <circle cx={px} cy={py} r={30 * (1 + 0.12 * Math.sin(temps * 6))} fill="url(#tp-lueur)" />
              <circle cx={px} cy={py} r={11} fill={C.blanc} stroke={C.violet} strokeWidth={5} />
            </g>
          );
        })}
      </g>
    )}
  </svg>
);
