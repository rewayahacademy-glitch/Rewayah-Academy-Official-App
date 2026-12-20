/**
 * L'ustadh : le personnage qui présente Rewayah Academy aux adultes (directeur, 20/12/2026 : « un personnage
 * que tu vas dessiner toi-même, adapté à un public qui n'est pas jeune » ; Praxis est mis de côté).
 *
 * Un enseignant d'âge mûr, de trois quarts, tourné vers la droite : calotte blanche, barbe courte et grise par
 * endroits, lunettes fines, qamis violet profond. Dessin plat, deux ou trois tons par matière, une lumière lilas
 * venue de la droite (celle de l'écran qu'il présente). Aucune couleur hors de la marque, sauf la peau.
 *
 * Props : `x`, `y` (bas du buste dans la vidéo), `taille` (hauteur du dessin), `temps` (secondes), `parle`
 * (0 à 1 : la barbe bouge doucement), `geste` (0 à 1 : la main s'ouvre vers la droite), `regard` (-1 à 1).
 * Directeur, 20/12/2026 : « le personnage, il est figé en bas […] il faut qu'il interagisse avec le contenu ».
 * D'où : `sens` (1 tourné vers la droite, -1 vers la gauche), `penche` (degrés, tout le corps bascule depuis le
 * bas), et `cible` + `doigt` : il tend le bras et montre (ou touche) le point `cible`, donné en pixels de la vidéo,
 * avec une baguette d'enseignant. Directeur, 20/12/2026 : « la main ne doit pas être aussi longue, il faut que le
 * personnage soit normal, ou lui donner un objet pour pointer avec » : le bras garde des proportions normales,
 * c'est la baguette qui porte loin.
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
const QAMIS = "#3A1F63";
const QAMIS_OMBRE = "#2A1548";
const QAMIS_LUMIERE = "#55338A";

type Props = {
  x: number; y: number; taille: number; temps: number; parle?: number; geste?: number; regard?: number;
  sens?: number; penche?: number; cible?: { x: number; y: number }; doigt?: number;
};
/** Le bras, en unités du dessin (600 × 760), aux proportions normales ; puis le poing et la baguette. */
const HAUT_BRAS = 240, AVANT_BRAS = 210, MAIN = 70, BAGUETTE = 720;

export const Ustadh: React.FC<Props> = ({ x, y, taille, temps, parle = 0, geste = 0, regard = 0, sens = 1, penche = 0, cible, doigt = 0 }) => {
  const k = taille / 760;
  // Respiration, et un léger mouvement de tête quand il parle.
  const souffle = Math.sin(temps * 1.6) * 2.5;
  const tete = Math.sin(temps * 2.1) * 1.2 * parle + regard * 3;
  // Un clignement toutes les 4 secondes environ.
  const c = (temps % 4.1) / 4.1;
  const paupiere = c > 0.955 ? 0.15 : 1;
  const machoire = parle * (0.5 + 0.5 * Math.sin(temps * 17)) * (0.6 + 0.4 * Math.sin(temps * 5.3));
  const d = lisse(borne(doigt));
  const g = d > 0.01 && cible ? 0 : lisse(borne(geste));
  // Le bras qui montre : de l'épaule vers la cible, ramenée dans le repère du dessin (miroir compris).
  const gauche = x - 300 * k;
  const haut = y - 760 * k;
  let bras: React.ReactNode = null;
  if (cible && d > 0.01) {
    const cx0 = (cible.x - gauche) / k;
    const cx = sens < 0 ? 600 - cx0 : cx0;
    const cy = (cible.y - haut) / k;
    const ex = 468, ey = 586; // l'épaule de devant
    const dx = cx - ex, dy = cy - ey;
    const dist = Math.max(1, Math.hypot(dx, dy));
    const ux = dx / dist, uy = dy / dist;
    // Le poing reste sur le côté, à hauteur d'épaule, loin du visage ; c'est la baguette qui va vers la cible.
    const vx0 = ux + 1.1, vy0 = Math.max(uy, -0.55);
    const vn = Math.hypot(vx0, vy0);
    const bras0 = (HAUT_BRAS + AVANT_BRAS) * (0.55 + 0.35 * d);
    const px = ex + (vx0 / vn) * bras0, py = ey + (vy0 / vn) * bras0; // le poignet
    const hx = px + (vx0 / vn) * MAIN * 0.5, hy = py + (vy0 / vn) * MAIN * 0.5; // le poing
    const wx = cx - hx, wy = cy - hy;
    const wd = Math.max(1, Math.hypot(wx, wy));
    const lb = Math.min(wd, BAGUETTE) * (0.5 + 0.5 * d);
    const fx = hx + (wx / wd) * lb, fy = hy + (wy / wd) * lb; // le bout de la baguette
    // Le coude : loi des cosinus, plié du côté opposé au visage (jamais un bras raide comme un bâton).
    const dw = Math.max(1, Math.min(Math.hypot(px - ex, py - ey), HAUT_BRAS + AVANT_BRAS - 1));
    const a0 = Math.atan2(py - ey, px - ex);
    const da = Math.acos(borne((HAUT_BRAS ** 2 + dw ** 2 - AVANT_BRAS ** 2) / (2 * HAUT_BRAS * dw), -1, 1));
    const cands = [a0 + da, a0 - da].map((a) => ({ x: ex + Math.cos(a) * HAUT_BRAS, y: ey + Math.sin(a) * HAUT_BRAS }));
    const loin = (c: { x: number; y: number }) => Math.hypot(c.x - 320, c.y - 330);
    const coude = loin(cands[0]) > loin(cands[1]) ? cands[0] : cands[1];
    const angle = (Math.atan2(fy - hy, fx - hx) * 180) / Math.PI;
    const manche = `M${ex - 6} ${ey + 6} L ${coude.x} ${coude.y} L ${px} ${py}`;
    bras = (
      <g>
        <path d={manche} stroke={QAMIS_OMBRE} strokeWidth={74} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        <path d={manche} stroke={QAMIS} strokeWidth={60} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        <path d={`M${coude.x} ${coude.y} L ${px} ${py}`} stroke={rgba(C.lilas, 0.22)} strokeWidth={12} strokeLinecap="round" transform="translate(0 -18)" />
        <g transform={`translate(${px} ${py}) rotate(${angle})`}>
          {/* La baguette, tenue dans le poing, son bout clair ; puis le poignet du qamis et le poing fermé. */}
          <path d={`M${MAIN - 20} 0 L ${MAIN * 0.5 + lb} 0`} stroke={QAMIS_OMBRE} strokeWidth={13} strokeLinecap="round" />
          <path d={`M${MAIN - 20} -3 L ${MAIN * 0.5 + lb - 6} -3`} stroke={rgba(C.lilas, 0.35)} strokeWidth={3} strokeLinecap="round" />
          <circle cx={MAIN * 0.5 + lb} cy={0} r={11} fill={C.lilasPale} stroke={QAMIS_OMBRE} strokeWidth={3} />
          <rect x={-26} y={-36} width={22} height={72} rx={10} fill={QAMIS_OMBRE} />
          <path d="M-8 -30 C 20 -36, 58 -32, 70 -14 C 76 0, 74 18, 62 30 C 44 40, 8 38, -8 30 Z" fill={PEAU} />
          <path d="M18 -30 C 30 -42, 52 -40, 58 -26" stroke={PEAU_LUMIERE} strokeWidth={10} strokeLinecap="round" fill="none" />
          <path d="M30 6 L 58 6 M26 20 L 52 20" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" opacity={0.6} />
        </g>
      </g>
    );
  }
  return (
    <svg width={600 * k} height={760 * k} viewBox="0 0 600 760" style={{ position: "absolute", left: gauche, top: haut, overflow: "visible" }}>
      <defs>
        <linearGradient id="u-qamis" x1="0" x2="1" y1="0" y2="0">
          <stop offset="0" stopColor={QAMIS_OMBRE} />
          <stop offset="0.62" stopColor={QAMIS} />
          <stop offset="1" stopColor={QAMIS_LUMIERE} />
        </linearGradient>
        <linearGradient id="u-peau" x1="0" x2="1" y1="0" y2="0">
          <stop offset="0" stopColor={PEAU_OMBRE} />
          <stop offset="0.55" stopColor={PEAU} />
          <stop offset="1" stopColor={PEAU_LUMIERE} />
        </linearGradient>
      </defs>
      <g transform={`rotate(${penche} 300 760)${sens < 0 ? " translate(600 0) scale(-1 1)" : ""}`}>

      {/* Le buste. */}
      <g transform={`translate(0 ${souffle * 0.6})`}>
        <path d="M40 760 C 52 640, 110 560, 214 532 L 300 512 L 392 530 C 500 556, 560 640, 572 760 Z" fill="url(#u-qamis)" />
        {/* Le col du qamis, fermé, et sa patte boutonnée. */}
        <path d="M248 528 C 270 566, 330 572, 356 528 L 344 520 C 324 548, 280 548, 262 520 Z" fill={QAMIS_OMBRE} />
        <path d="M300 556 L 300 700" stroke={rgba(C.lilas, 0.22)} strokeWidth={3} />
        {[588, 626, 664].map((b) => <circle key={b} cx={300} cy={b} r={4.5} fill={rgba(C.lilas, 0.5)} />)}
        {/* La lumière de l'écran, sur l'épaule droite. */}
        <path d="M430 548 C 510 578, 556 650, 566 760 L 548 760 C 538 660, 500 596, 426 562 Z" fill={rgba(C.lilas, 0.28)} />
      </g>

      {/* Le cou. */}
      <path d="M262 440 L 262 522 C 284 540, 330 540, 350 520 L 346 440 Z" fill={PEAU_OMBRE} />

      {/* La tête, inclinée selon le regard. */}
      <g transform={`rotate(${tete} 305 420) translate(0 ${souffle * 0.4})`}>
        {/* L'oreille, à gauche (il regarde vers la droite). */}
        <ellipse cx={206} cy={318} rx={22} ry={36} fill={PEAU_OMBRE} />
        <ellipse cx={210} cy={318} rx={11} ry={22} fill={PEAU} opacity={0.6} />
        {/* Le visage. */}
        <path d="M212 260 C 214 186, 268 150, 322 152 C 384 154, 420 198, 424 258 C 427 296, 430 322, 438 342 C 442 352, 438 360, 430 362 L 428 392 C 420 430, 380 468, 322 470 C 262 470, 218 430, 214 370 Z" fill="url(#u-peau)" />
        {/* L'ombre sous la pommette et le long du nez. */}
        <path d="M396 300 C 404 318, 418 336, 432 348 C 422 352, 410 350, 402 344 Z" fill={PEAU_OMBRE} opacity={0.4} />
        {/* La barbe courte, grisonnante, qui épouse la mâchoire. */}
        <g transform={`translate(0 ${machoire * 3})`}>
          <path d="M216 340 C 220 420, 262 478, 328 484 C 388 486, 424 444, 432 384 C 418 398, 402 404, 390 402 C 374 418, 342 422, 322 414 C 298 404, 274 384, 256 350 C 244 342, 230 338, 216 340 Z" fill={BARBE} />
          <path d="M300 470 C 322 484, 352 484, 372 470" stroke={BARBE_GRIS} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.7} />
          <path d="M262 440 C 280 462, 296 470, 312 474" stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.5} />
          <path d="M392 432 C 402 424, 412 412, 418 398" stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.5} />
        </g>
        {/* La moustache, et la bouche à peine visible. */}
        <path d="M346 380 C 362 370, 392 368, 418 378 C 404 388, 376 390, 356 388 C 350 386, 348 384, 346 380 Z" fill={BARBE} />
        <path d={`M360 ${398 + machoire * 2} C 376 ${402 + machoire * 4}, 396 ${402 + machoire * 4}, 410 ${396 + machoire * 2}`} stroke={PEAU_OMBRE} strokeWidth={5} strokeLinecap="round" fill="none" />
        {/* Le nez, de trois quarts. */}
        <path d="M404 296 C 412 316, 422 332, 432 344 C 434 352, 428 356, 418 354" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" strokeLinejoin="round" fill="none" />
        {/* Les sourcils, épais, grisonnants. */}
        <path d="M300 250 C 318 238, 346 236, 368 244" stroke={BARBE} strokeWidth={10} strokeLinecap="round" fill="none" />
        <path d="M394 246 C 404 242, 414 242, 424 248" stroke={BARBE} strokeWidth={8} strokeLinecap="round" fill="none" />
        {/* Les yeux, qui clignent. */}
        <g transform={`translate(${regard * 4} 0)`}>
          <g transform={`translate(0 ${280 * (1 - paupiere)}) scale(1 ${paupiere})`}>
            <ellipse cx={338} cy={280} rx={15} ry={9} fill="#FBF8FF" />
            <circle cx={344} cy={280} r={7.5} fill={BARBE} />
            <ellipse cx={410} cy={280} rx={9} ry={8} fill="#FBF8FF" />
            <circle cx={414} cy={280} r={6} fill={BARBE} />
          </g>
          <path d="M320 272 C 332 264, 348 264, 358 272" stroke={PEAU_OMBRE} strokeWidth={3.5} strokeLinecap="round" fill="none" />
        </g>
        {/* Les lunettes fines. */}
        <g fill="none" stroke="#4A4458" strokeWidth={4}>
          <rect x={308} y={258} width={64} height={46} rx={20} />
          <rect x={392} y={258} width={42} height={46} rx={18} />
          <path d="M372 276 C 380 270, 386 270, 392 276" />
          <path d="M308 274 L 226 286" />
        </g>
        <rect x={312} y={262} width={22} height={8} rx={4} fill={rgba(C.blanc, 0.45)} />
        {/* La calotte blanche, sa bordure brodée de lilas. */}
        <path d="M206 250 C 206 168, 260 120, 318 120 C 380 120, 428 164, 430 242 C 372 222, 262 224, 206 250 Z" fill={CALOTTE} />
        <path d="M206 250 C 262 224, 372 222, 430 242 L 430 226 C 372 206, 262 208, 206 234 Z" fill={CALOTTE_OMBRE} />
        <path d="M210 242 C 264 218, 370 216, 428 234" stroke={rgba(C.violet, 0.55)} strokeWidth={4} strokeDasharray="2 10" strokeLinecap="round" fill="none" />
        <path d="M232 176 C 262 138, 312 126, 352 132" stroke={CALOTTE_OMBRE} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.8} />
        {/* La lumière lilas sur le bord droit du visage. */}
        <path d="M424 258 C 427 296, 430 322, 438 342" stroke={rgba(C.lilas, 0.55)} strokeWidth={4} strokeLinecap="round" fill="none" />
      </g>

      {/* La main, qui s'ouvre vers la droite pour présenter (paume dessinée en moufle, pouce levé). */}
      {g > 0.01 && (
        <g opacity={Math.min(1, g * 2)} transform={`translate(${452 + (1 - g) * -30} ${600 - g * 70}) rotate(${-18 + g * 10})`}>
          <path d="M-96 170 C -84 120, -62 84, -38 62 L 8 104 C -12 128, -36 156, -52 182 Z" fill={QAMIS} />
          <path d="M-40 70 C -30 40, -6 22, 26 18 L 92 14 C 108 14, 112 34, 96 38 L 70 42 C 84 48, 84 70, 66 72 L 20 80 C 6 96, -10 106, -24 108 Z" fill={PEAU} />
          <path d="M20 22 C 26 4, 40 -8, 54 -10 C 64 -10, 66 2, 58 8 L 40 24 Z" fill={PEAU_LUMIERE} />
          <path d="M30 44 L 80 40 M28 58 L 70 56" stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" opacity={0.6} />
        </g>
      )}
      {bras}
      </g>
    </svg>
  );
};
