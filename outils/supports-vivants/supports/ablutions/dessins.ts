/**
 * Les dessins des ablutions, tous faits ici, dans le trait de Sayyid Bilal : formes pleines, un contour doux, deux ombres.
 * On voit ses propres mains, son bras, son pied comme quand on se penche sur le lavabo ; le visage se voit dans le miroir.
 * Chaque dessin dit aussi où l'eau doit passer (`peau` : la forme à mouiller, `pieges` : les endroits qu'on oublie).
 */
export const PEAU = "#8A5A3F", OMBRE = "#6E432D", LUMIERE = "#A06C4E", PAUME = "#B58467", PAUME_OMBRE = "#9A6B50", ONGLE = "#CFA48B", CHEVEUX = "#2B2220", CHEVEUX_CLAIR = "#40332E";
const CONTOUR = "#54301F";
/** Une forme et son contour, sans trait entre les morceaux : on trace d'abord le bord de tout, puis on remplit. */
const plein = (formes: string, couleur: string, bord = 9, trait = CONTOUR) => `<g fill="${trait}" stroke="${trait}" stroke-width="${bord * 2}" stroke-linejoin="round" stroke-linecap="round">${formes}</g><g fill="${couleur}">${formes}</g>`;
const barre = (x1: number, y1: number, x2: number, y2: number, l: number) => { const a = (Math.atan2(y2 - y1, x2 - x1) * 180) / Math.PI, d = Math.hypot(x2 - x1, y2 - y1), r = l / 2; return `<rect x="${-r}" y="${-r}" width="${d + l}" height="${l}" rx="${r}" transform="translate(${x1} ${y1}) rotate(${a.toFixed(2)})"/>`; };

export type Rond = { x: number; y: number; r: number };
export type Dessin = {
  svg: string;
  /** La forme de la peau à mouiller (sert de découpe à l'eau). */
  peau: string;
  /** Vrai si l'eau doit passer en ce point. */
  dedans: (x: number, y: number) => boolean;
  /** Les endroits qu'on oublie, dans l'ordre où l'on en parle. */
  pieges: Record<string, Rond>;
  boite: [number, number, number, number];
};

/** Les bords d'une forme faite de barres et de ronds : assez juste pour savoir où passe un doigt. */
const pres = (B: [number, number, number, number, number][]) => (x: number, y: number) => B.some(([x1, y1, x2, y2, l]) => { const dx = x2 - x1, dy = y2 - y1, n = dx * dx + dy * dy, t = n ? Math.max(0, Math.min(1, ((x - x1) * dx + (y - y1) * dy) / n)) : 0; return Math.hypot(x - x1 - t * dx, y - y1 - t * dy) <= l / 2 - 6; });

// ───────── Une main ouverte, la paume vers nous (origine : le milieu du poignet) ─────────
/** `pouce` : 1 à droite, -1 à gauche. */
const formesMain = (pouce: number) => `<g transform="scale(${pouce} 1)">${barre(-62, -176, -72, -276, 40)}${barre(-22, -186, -26, -322, 43)}${barre(21, -186, 22, -334, 44)}${barre(62, -178, 72, -306, 43)}${barre(54, -66, 136, -168, 50)}<path d="M-55 6 C -66 -44, -90 -96, -82 -188 L 82 -192 C 92 -150, 96 -108, 76 -52 C 66 -26, 58 -14, 55 6 Z"/></g>`;
const plisMain = (pouce: number) => `<g transform="scale(${pouce} 1)" fill="none" stroke="${PAUME_OMBRE}" stroke-width="6" stroke-linecap="round"><path d="M-66 -122 C -30 -150, 22 -146, 66 -164 M-60 -92 C -20 -112, 22 -106, 44 -80 M48 -128 C 14 -110, 6 -60, 14 -14"/><path d="M-43 -190 L -46 -250 M0 -196 L 0 -300 M42 -192 L 47 -262" opacity=".7"/><path d="M-80 -236 l 24 -3 M-38 -258 l 28 0 M8 -264 l 28 0 M54 -244 l 28 4" opacity=".45" stroke-width="5"/></g>`;
/** Une main et son poignet, avec la manche relevée. */
const main = (x: number, y: number, k: number, pouce: number, manche: string, bord: string) => {
  const bras = `<path d="M-55 -10 C -56 60, -64 130, -68 330 L 68 330 C 64 130, 56 60, 55 -10 Z"/>`;
  return { formes: `<g transform="translate(${x} ${y}) scale(${k})">${formesMain(pouce)}${bras}</g>`, peau: `<g transform="translate(${x} ${y}) scale(${k})">${formesMain(pouce)}<path d="M-55 -10 C -56 40, -60 90, -62 140 L 62 140 C 60 90, 56 40, 55 -10 Z"/></g>`, dessus: `<g transform="translate(${x} ${y}) scale(${k})">${plisMain(pouce)}<path d="M-50 16 q 50 16 100 0" fill="none" stroke="${PAUME_OMBRE}" stroke-width="6" stroke-linecap="round" opacity=".75"/><rect x="-86" y="150" width="172" height="190" rx="26" fill="${manche}"/><rect x="-92" y="138" width="184" height="50" rx="22" fill="${bord}"/></g>` };
};
const lignesMain = (x: number, y: number, k: number, p: number): [number, number, number, number, number][] => ([[-62, -176, -72, -276, 40], [-22, -186, -26, -322, 43], [21, -186, 22, -334, 44], [62, -178, 72, -306, 43], [54, -66, 136, -168, 50], [-36, -40, -36, -150, 92], [36, -40, 36, -150, 92], [0, -30, 0, 70, 118]] as [number, number, number, number, number][]).map(([a, b, c, d, l]) => [x + a * k * p, y + b * k, x + c * k * p, y + d * k, l * k]);

export const mains = (manche: string, bord: string): Dessin => {
  const k = 1.42, g = main(292, 742, k, -1, manche, bord), d = main(708, 742, k, 1, manche, bord);
  return { svg: plein(g.formes + d.formes, PAUME) + g.dessus + d.dessus, peau: g.peau + d.peau, dedans: pres([...lignesMain(292, 742, k, -1), ...lignesMain(708, 742, k, 1)]), pieges: { poignets: { x: 292, y: 790, r: 90 }, entre: { x: 708, y: 470, r: 90 } }, boite: [90, 250, 910, 860] };
};

// ───────── Le bras, de la main au coude ; la manche est relevée au-dessus du coude ─────────
/** Le bras droit ; le gauche est son miroir. */
export const bras = (gauche: boolean, manche: string, bord: string): Dessin => {
  const k = 0.98, mx = 372, my = 398, formes = `<g transform="translate(${mx} ${my}) rotate(-5) scale(${k})">${formesMain(1)}</g><path d="M314 380 C 306 470, 268 560, 270 690 C 270 790, 318 862, 424 872 L 1010 884 L 1010 690 L 560 690 C 520 690, 500 664, 492 620 C 476 540, 440 470, 428 380 Z"/>`;
  const dessus = `<g transform="translate(${mx} ${my}) rotate(-5) scale(${k})">${plisMain(1)}<path d="M-50 10 q 50 16 100 0" fill="none" stroke="${PAUME_OMBRE}" stroke-width="6" stroke-linecap="round" opacity=".75"/></g><path d="M500 664 C 512 690, 536 704, 566 706" fill="none" stroke="${PAUME_OMBRE}" stroke-width="8" stroke-linecap="round"/><path d="M296 768 C 304 812, 336 838, 376 846" fill="none" stroke="${PAUME_OMBRE}" stroke-width="8" stroke-linecap="round" opacity=".85"/><path d="M330 470 C 318 540, 304 600, 304 664" fill="none" stroke="#C79A7E" stroke-width="12" stroke-linecap="round" opacity=".7"/><path d="M742 640 L 1020 632 L 1020 940 L 742 932 Z" fill="${manche}"/><rect x="694" y="640" width="78" height="292" rx="34" fill="${bord}"/><path d="M820 700 C 840 760, 838 830, 816 890 M900 690 C 922 760, 920 840, 896 910" fill="none" stroke="${bord}" stroke-width="8" stroke-linecap="round" opacity=".7"/>`;
  const L: [number, number, number, number, number][] = [...lignesMain(mx, my, k, 1).map(([a, b, c, d, l]) => { const r = (x: number, y: number) => { const q = (-5 * Math.PI) / 180, X = x - mx, Y = y - my; return [mx + X * Math.cos(q) - Y * Math.sin(q), my + X * Math.sin(q) + Y * Math.cos(q)]; }, u = r(a, b), v = r(c, d); return [u[0], u[1], v[0], v[1], l] as [number, number, number, number, number]; }), [372, 420, 380, 600, 124], [384, 600, 384, 740, 190], [384, 780, 660, 786, 178]];
  const D: Dessin = { svg: plein(formes, PAUME) + dessus, peau: formes.replace("L 1010 884 L 1010 690", "L 700 879 L 700 690"), dedans: pres(L), pieges: { coude: { x: 350, y: 792, r: 100 } }, boite: [250, 80, 690, 880] };
  if (!gauche) return D;
  const m = (s: string) => `<g transform="translate(1000 0) scale(-1 1)">${s}</g>`; return { ...D, svg: m(D.svg), peau: m(D.peau), dedans: (x, y) => D.dedans(1000 - x, y), pieges: { coude: { x: 650, y: 792, r: 100 } }, boite: [310, 80, 750, 880] };
};

// ───────── Le pied, de côté ; le bas du pantalon est relevé au-dessus de la cheville ─────────
const PIED = "M560 150 C 562 300, 582 420, 566 512 C 552 588, 456 652, 350 706 C 284 738, 214 742, 182 780 C 156 812, 164 862, 214 872 C 322 888, 408 858, 494 854 C 578 850, 632 880, 716 882 C 796 882, 836 832, 820 758 C 808 704, 772 662, 766 604 C 758 530, 782 400, 786 150 Z";
export const pied = (gauche: boolean, manche: string, bord: string): Dessin => {
  const formes = `<path d="${PIED}"/>`;
  const dessus = `<path d="M430 846 C 500 806, 580 806, 640 852 C 600 846, 560 842, 494 846 Z" fill="${OMBRE}" opacity=".55"/><path d="M640 606 C 652 566, 706 560, 724 598" fill="none" stroke="${OMBRE}" stroke-width="9" stroke-linecap="round"/><path d="M790 726 C 806 770, 800 810, 776 836" fill="none" stroke="${OMBRE}" stroke-width="8" stroke-linecap="round" opacity=".7"/><path d="M322 728 C 296 758, 290 800, 304 842" fill="none" stroke="${OMBRE}" stroke-width="8" stroke-linecap="round"/><path d="M184 792 C 196 768, 226 760, 246 768 C 250 788, 236 806, 210 812 C 192 812, 180 806, 184 792 Z" fill="${ONGLE}"/><path d="M586 260 C 594 360, 608 440, 592 520 C 584 566, 540 606, 486 640" fill="none" stroke="${LUMIERE}" stroke-width="16" stroke-linecap="round"/><path d="M526 90 L 826 90 L 822 214 L 530 214 Z" fill="${manche}"/><rect x="508" y="196" width="334" height="74" rx="32" fill="${bord}"/>`;
  const L: [number, number, number, number, number][] = [[676, 280, 676, 560, 200], [672, 560, 700, 780, 190], [600, 600, 420, 760, 150], [420, 780, 240, 806, 118], [600, 800, 740, 800, 150]];
  const D: Dessin = { svg: plein(formes, PEAU) + dessus, peau: `<path d="${PIED.replace("M560 150 C 562 300, 582 420, 566 512", "M570 268 C 576 360, 580 440, 566 512").replace("758 530, 782 400, 786 150 Z", "762 500, 774 380, 778 268 Z")}"/>`, dedans: (x, y) => y > 262 && pres(L)(x, y), pieges: { talon: { x: 756, y: 800, r: 88 }, cheville: { x: 684, y: 590, r: 70 } }, boite: [170, 270, 830, 880] };
  if (!gauche) return D;
  const m = (s: string) => `<g transform="translate(1000 0) scale(-1 1)">${s}</g>`; return { ...D, svg: m(D.svg), peau: m(D.peau), dedans: (x, y) => D.dedans(1000 - x, y), pieges: { talon: { x: 244, y: 800, r: 88 }, cheville: { x: 316, y: 590, r: 70 } } };
};

// ───────── La tête de profil, sans calotte : du front à la nuque, puis l'oreille ─────────
const CRANE = "M322 352 C 318 206, 440 96, 590 100 C 742 104, 846 220, 838 376 C 834 470, 792 516, 772 588 C 766 640, 778 700, 800 742 L 560 742 C 480 742, 420 700, 380 640 C 330 640, 296 640, 288 616 C 284 602, 292 596, 288 586 C 278 580, 278 570, 288 562 C 276 556, 252 552, 244 536 C 238 520, 262 492, 290 450 C 304 426, 322 400, 322 352 Z";
export const CHEMIN_TETE: [number, number][] = [[352, 262], [410, 176], [500, 122], [594, 102], [692, 122], [776, 184], [828, 276], [838, 380], [812, 474], [780, 552]];
const DESSUS_TETE = `<path d="M330 300 C 350 180, 460 102, 590 104 C 738 108, 840 222, 834 376 C 830 468, 790 514, 770 584 C 724 590, 706 560, 700 520 L 690 420 C 664 380, 610 372, 588 410 L 588 490 L 536 490 C 546 410, 540 372, 500 350 C 440 330, 380 330, 330 300 Z" fill="${CHEVEUX}"/><path d="M436 178 C 500 134, 600 124, 672 146" fill="none" stroke="${CHEVEUX_CLAIR}" stroke-width="16" stroke-linecap="round"/><path d="M536 470 C 536 536, 470 560, 392 556 C 340 556, 306 566, 290 570 C 300 580, 330 584, 344 596 C 312 604, 290 606, 290 618 C 300 640, 330 640, 330 660 C 340 722, 410 770, 500 764 C 580 758, 634 690, 640 560 C 616 560, 590 520, 588 470 Z" fill="${CHEVEUX}"/><path d="M296 596 C 312 600, 332 600, 346 592" fill="none" stroke="#5A2F2A" stroke-width="7" stroke-linecap="round"/><path d="M340 444 C 356 460, 384 460, 398 444" fill="none" stroke="#2E2834" stroke-width="9" stroke-linecap="round"/><path d="M332 392 C 354 374, 390 374, 410 390" fill="none" stroke="${CHEVEUX}" stroke-width="15" stroke-linecap="round"/><path d="M286 532 C 296 540, 306 536, 308 524" fill="none" stroke="${OMBRE}" stroke-width="8" stroke-linecap="round"/>`;
const OREILLE = `<path d="M600 452 C 604 396, 690 390, 700 452 C 706 500, 676 520, 668 556 C 660 584, 622 584, 614 552 C 608 524, 598 492, 600 452 Z" fill="${PEAU}" stroke="${CONTOUR}" stroke-width="8"/><path d="M626 460 C 632 430, 672 430, 676 460 C 678 486, 654 488, 652 512" fill="none" stroke="${OMBRE}" stroke-width="10" stroke-linecap="round"/>`;
/** La tête seule, avec ou sans calotte (la prière). */
export const teteNue = (calotte: boolean) => plein(`<path d="${CRANE}"/>`, PEAU) + DESSUS_TETE + OREILLE + (calotte ? `<path d="M316 330 C 306 190, 436 78, 592 82 C 752 86, 858 214, 850 356 C 700 318, 460 296, 316 330 Z" fill="#F7F5FA" stroke="#B9AECB" stroke-width="12" stroke-linejoin="round"/><path d="M322 300 C 470 268, 700 288, 850 322" fill="none" stroke="#8652E6" stroke-width="9" stroke-dasharray="4 24" stroke-linecap="round" opacity=".7"/>` : "");
export const CRANE_ = CRANE;
export const tete = (manche: string, bord: string): Dessin & { oreille: Rond; derriere: Rond } => {
  const formes = `<path d="${CRANE}"/>`;
  const dessus = DESSUS_TETE, oreille = OREILLE;
  const col = `<path d="M430 1010 C 420 850, 470 770, 560 742 L 800 742 C 900 780, 960 880, 970 1010 Z" fill="${manche}"/><path d="M548 730 C 600 780, 740 790, 812 734 L 826 776 C 750 838, 600 830, 530 774 Z" fill="${bord}"/>`;
  return { svg: plein(formes, PEAU) + col + dessus + oreille, peau: `<path d="M322 352 C 318 206, 440 96, 590 100 C 742 104, 846 220, 838 376 C 834 470, 792 516, 772 588 L 700 588 L 690 420 L 540 470 L 500 350 Z"/>`, dedans: () => false, pieges: {}, boite: [240, 90, 850, 760], oreille: { x: 648, y: 486, r: 74 }, derriere: { x: 722, y: 470, r: 60 } };
};

// ───────── Le robinet et le lavabo ─────────
export const robinet = (c: { metal: string; ombre: string; clair: string }) => `<path d="M452 -400 H 548 V 62 H 452 Z" fill="${c.metal}"/><path d="M476 -400 V 56" stroke="${c.clair}" stroke-width="14" stroke-linecap="round" opacity=".8"/><rect x="430" y="42" width="140" height="62" rx="24" fill="${c.metal}"/><rect x="450" y="92" width="100" height="26" rx="12" fill="${c.ombre}"/>`;
export const poignee = (c: { metal: string; ombre: string; clair: string }) => `<rect x="-26" y="-12" width="52" height="24" rx="12" fill="${c.ombre}"/>${[0, 90].map((a) => `<rect x="-62" y="-17" width="124" height="34" rx="17" fill="${c.metal}" transform="rotate(${a})"/>`).join("")}<circle r="22" fill="${c.clair}"/>`;
export const lavabo = (c: { metal: string; ombre: string; clair: string }, eau: string) => `<path d="M-40 896 H 1040 C 1040 960, 990 1000, 910 1000 H 90 C 10 1000, -40 960, -40 896 Z" fill="${c.metal}"/><rect x="-70" y="876" width="1140" height="42" rx="21" fill="${c.clair}"/><path d="M30 918 H 970 C 962 944, 940 958, 910 962 H 90 C 60 958, 38 944, 30 918 Z" fill="${eau}" opacity=".9"/>`;

// ───────── Les six gestes, en petit, pour les remettre dans l'ordre ─────────
export { plein, barre, main as mainSeule, formesMain, plisMain };
