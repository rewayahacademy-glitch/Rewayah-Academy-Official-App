/**
 * Les postures de la prière, pour les pages de classe : des silhouettes sans visage, en deux versions (homme ou garçon, femme ou fille). La femme prie comme
 * l'homme (cheikh Ibn Baz, https://binbaz.org.sa/fatwas/4025/) : mêmes postures, seul le vêtement change.
 *
 * De côté, le corps vient de `supports/priere/corps.ts` : les mêmes os, les mêmes positions que dans la leçon de l'élève. De face, trois dessins à part, pour ce
 * qui se voit mal de côté : les mains levées, les mains sur la poitrine. Chaque posture suit le livret du cheikh Ibn Baz (sources : REFERENCES-LECONS-VIVANTES.md).
 * Le vêtement d'un homme s'arrête au milieu du tibia (directeur, 22/12/2026) ; celui d'une femme couvre tout, sauf le visage et les mains.
 */
import { Pt } from "../../moteur/base";
import { dessinCorps, points, Position, POSITIONS } from "../priere/corps";

export type Qui = { femme: boolean; enfant: boolean };
const PEAU = "#8A5A3F", OMBRE = "#6E432D", BORD = "#54301F", POIL = "#2B2220", BLANC = "#F7F5FA", TRAIT = "#A698C2", VOILE = "#6A4BB0", VOILE_OMBRE = "#54399A", VOILE_BORD = "#402A7C", ROBE = "#C9BBE6", ROBE_OMBRE = "#B3A1DB", ROBE_BORD = "#8E7BBF";
const n1 = (v: number) => Math.round(v * 10) / 10, mix = (a: number, b: number, k: number) => a + (b - a) * k, entre = (a: Pt, b: Pt, k: number): Pt => ({ x: mix(a.x, b.x, k), y: mix(a.y, b.y, k) });
/** Un tronçon arrondi entre deux points, plus ou moins large à chaque bout. */
const os = (a: Pt, b: Pt, l1: number, l2: number) => { const d = Math.max(0.01, Math.hypot(b.x - a.x, b.y - a.y)), nx = (b.y - a.y) / d, ny = -(b.x - a.x) / d, r1 = l1 / 2, r2 = l2 / 2; return `<path d="M${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)} L ${n1(b.x + nx * r2)} ${n1(b.y + ny * r2)} A ${r2} ${r2} 0 0 1 ${n1(b.x - nx * r2)} ${n1(b.y - ny * r2)} L ${n1(a.x - nx * r1)} ${n1(a.y - ny * r1)} A ${r1} ${r1} 0 0 1 ${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)} Z"/>`; };
/** Plusieurs formes d'un seul tenant : le trait fait le tour de l'ensemble. */
const plein = (f: string, c: string, t: string, b = 5) => `<g fill="${t}" stroke="${t}" stroke-width="${b * 2}" stroke-linejoin="round">${f}</g><g fill="${c}">${f}</g>`;

/** La main, de côté, doigts joints. */
const main = (p: Pt, a: number, loin = false) => `<g transform="translate(${n1(p.x)} ${n1(p.y)}) rotate(${n1(a)})">${plein(`<path d="M-8 -15 C 10 -20, 34 -18, 58 -12 C 68 -9, 68 5, 58 8 L 24 15 C 8 18, -2 16, -8 13 Z"/><path d="M6 -10 C 10 -26, 22 -34, 32 -34 C 40 -33, 40 -25, 34 -21 C 28 -17, 24 -10, 22 -6 Z"/>`, loin ? OMBRE : PEAU, BORD, 3)}</g>`;
/** La main du tachahhoud : les doigts repliés, sauf l'index, qui montre la qibla. */
const index = (p: Pt, a: number) => `<g transform="translate(${n1(p.x)} ${n1(p.y)}) rotate(${n1(a)})">${plein('<path d="M-8 -16 C 6 -24, 30 -24, 36 -12 C 42 2, 34 18, 18 19 C 4 20, -4 18, -8 14 Z"/><path d="M20 -22 L 66 -28 C 76 -28, 76 -14, 67 -13 L 26 -7 Z"/>', PEAU, BORD, 3)}</g>`;

/** Une tête d'homme, de côté, tournée vers la droite : sans yeux, sans nez, sans bouche. `a` : de combien elle se penche. */
const teteHomme = (c: Pt, a: number, enfant: boolean) => { const k = enfant ? 1.14 : 1; return `<g transform="translate(${n1(c.x)} ${n1(c.y - (enfant ? 6 : 0))}) rotate(${n1(a)}) scale(${k})">${plein('<path d="M-46 4 C -50 -40, -26 -66, 6 -66 C 38 -66, 54 -40, 52 -8 C 51 24, 36 56, 10 58 C -14 58, -42 36, -46 4 Z"/>', PEAU, BORD, 3)}${enfant ? `<path d="M-49 8 C -52 -20, -44 -42, -34 -50 L -14 -34 C -20 -16, -16 2, -20 18 C -26 26, -42 24, -49 8 Z" fill="${POIL}"/>` : `<path d="M-49 8 C -52 -20, -44 -42, -34 -50 L -10 -34 C -16 -16, -12 -4, -12 6 C 2 24, 22 16, 51 4 C 50 34, 40 74, 16 76 C -10 77, -30 52, -38 32 C -44 26, -47 18, -49 8 Z" fill="${POIL}"/>`}<ellipse cx="-14" cy="4" rx="11" ry="16" fill="${PEAU}" stroke="${BORD}" stroke-width="3"/><path d="M-54 -26 C -56 -72, -24 -92, 8 -92 C 42 -92, 60 -66, 55 -30 C 24 -42, -20 -42, -54 -26 Z" fill="${BLANC}" stroke="${TRAIT}" stroke-width="4"/></g>`; };
/** La même, tournée vers nous (1) ou de dos (-1) : pour le salut. */
const teteHommeFace = (c: Pt, face: number, enfant: boolean) => { const k = enfant ? 1.14 : 1, cap = `<path d="M-56 -22 C -60 -76, -30 -94, 0 -94 C 30 -94, 60 -76, 56 -22 C 22 -34, -22 -34, -56 -22 Z" fill="${BLANC}" stroke="${TRAIT}" stroke-width="4"/>`, oreilles = `<ellipse cx="-53" cy="4" rx="9" ry="16" fill="${PEAU}" stroke="${BORD}" stroke-width="3"/><ellipse cx="53" cy="4" rx="9" ry="16" fill="${PEAU}" stroke="${BORD}" stroke-width="3"/>`; const visage = plein('<path d="M-50 -14 C -54 -50, -28 -70, 0 -70 C 28 -70, 54 -50, 50 -14 C 50 26, 30 60, 0 60 C -30 60, -50 26, -50 -14 Z"/>', PEAU, BORD, 3); return `<g transform="translate(${n1(c.x)} ${n1(c.y - (enfant ? 6 : 0))}) scale(${k})">${oreilles}${visage}${face < 0 ? `<path d="M-52 -14 C -54 -50, -28 -70, 0 -70 C 28 -70, 54 -50, 52 -14 C 50 14, 40 34, 26 40 L -26 40 C -40 34, -50 14, -52 -14 Z" fill="${POIL}"/>` : enfant ? "" : `<path d="M-52 0 C -34 16, -20 18, 0 18 C 20 18, 34 16, 52 0 C 52 44, 30 80, 0 80 C -30 80, -52 44, -52 0 Z" fill="${POIL}"/>`}${cap}</g>`; };

/** Une posture de côté, en homme. */
const homme = (p: Position, q: Qui, face: number, doigt: boolean) => dessinCorps(p, 0, { tete: (c, a) => (face ? teteHommeFace({ x: c.x - 4, y: c.y }, face, q.enfant) : teteHomme(c, a, q.enfant)), main: doigt ? (m, a) => index(m, a - 14) : undefined });

/** Une posture de côté, en femme : le voile couvre la tête, les épaules, les bras et le haut du corps ; la robe couvre jusqu'aux pieds. */
const femme = (p: Position, q: Qui, face: number, doigt: boolean, nom: string) => {
  const k = q.enfant ? 1.1 : 1, b = points(p), a = (p.dos * Math.PI) / 180, u = { x: Math.sin(a), y: -Math.cos(a) }, v = { x: Math.cos(a), y: Math.sin(a) }, t = (p.tete * Math.PI) / 180, w = { x: Math.sin(t), y: -Math.cos(t) }, f = { x: Math.cos(t), y: Math.sin(t) };
  const va = (o: Pt, x: number, y: number): Pt => ({ x: o.x + v.x * x + u.x * y, y: o.y + v.y * x + u.y * y }), loin = (o: Pt): Pt => ({ x: o.x - 15, y: o.y - 4 }), debout = nom === "debout" || nom === "poitrine" || nom === "mains" || nom === "incline";
  // La robe : de la taille aux pieds, d'un seul tenant ; debout, elle tombe jusqu'au sol.
  const taille = va(b.hanche, 0, 30), sol = 862, robe = debout ? `<path d="M${n1(taille.x - 78)} ${n1(taille.y)} C ${n1(taille.x - 96)} ${n1(taille.y + 140)}, ${n1(b.cheville.x - 104)} 700, ${n1(b.cheville.x - 112)} ${sol} L ${n1(b.cheville.x + 128)} ${sol} C ${n1(b.cheville.x + 112)} 720, ${n1(taille.x + 92)} ${n1(taille.y + 150)}, ${n1(taille.x + 76)} ${n1(taille.y)} Z"/>` + os(taille, b.hanche, 150, 156)
    : os(taille, b.hanche, 152, 160) + os(b.hanche, b.genou, 160, 118) + os(b.genou, b.cheville, 112, 96) + os(b.cheville, { x: b.cheville.x - 46, y: Math.min(sol - 34, b.cheville.y + 26) }, 88, 66);
  // Le voile : la tête, les épaules, puis un pan qui tombe devant et derrière.
  const T = { x: b.tete.x, y: b.tete.y }, tete = os({ x: T.x - f.x * 4 + w.x * 8, y: T.y - f.y * 4 + w.y * 8 }, { x: T.x - f.x * 6 - w.x * 10, y: T.y - f.y * 6 - w.y * 10 }, 128 * k, 128 * k), epaule = va(b.epaule, 0, -6), dos = va(b.hanche, 0, nom === "incline" ? 34 : 24);
  const pan = nom === "incline" ? `<path d="M${n1(T.x + 30)} ${n1(T.y + 30)} C ${n1(T.x + 10)} ${n1(T.y + 110)}, ${n1(b.epaule.x + 20)} ${n1(b.epaule.y + 190)}, ${n1(b.epaule.x - 30)} ${n1(b.epaule.y + 200)} C ${n1(b.epaule.x - 100)} ${n1(b.epaule.y + 190)}, ${n1(b.hanche.x + 60)} ${n1(b.hanche.y + 140)}, ${n1(b.hanche.x + 20)} ${n1(b.hanche.y + 60)} Z"/>`
    : nom === "prosterne" ? `<path d="M${n1(T.x + 44)} ${n1(sol - 2)} L ${n1(b.genou.x + 86)} ${n1(sol - 2)} C ${n1(b.genou.x + 60)} ${n1(sol - 60)}, ${n1(b.hanche.x + 30)} ${n1(b.hanche.y + 60)}, ${n1(b.hanche.x + 40)} ${n1(b.hanche.y)} L ${n1(b.epaule.x + 10)} ${n1(b.epaule.y - 30)} Z"/>` : "";
  const corps = tete + os(T, epaule, 116 * k, 156) + os(epaule, dos, 168, debout ? 184 : 178) + pan;
  const bras = os(b.epaule, b.coude, 84, 78) + os(b.coude, entre(b.coude, b.main, 0.84), 76, 58);
  // Le visage : un ovale de peau, sans aucun trait.
  const visage = face > 0 ? `<ellipse cx="${n1(T.x)}" cy="${n1(T.y + 2)}" rx="${n1(38 * k)}" ry="${n1(46 * k)}" fill="${PEAU}" stroke="${VOILE_BORD}" stroke-width="5"/>` : face < 0 ? "" : `<g transform="translate(${n1(T.x)} ${n1(T.y)}) rotate(${n1(p.tete)}) scale(${k})"><path d="M22 -44 C 50 -40, 60 -14, 58 6 C 56 28, 44 44, 24 46 C 12 22, 10 -20, 22 -44 Z" fill="${PEAU}" stroke="${VOILE_BORD}" stroke-width="5" stroke-linejoin="round"/></g>`;
  const T2 = face ? { x: T.x, y: T.y } : null, teteF = T2 ? os({ x: T2.x, y: T2.y - 12 }, { x: T2.x, y: T2.y + 14 }, 126 * k, 122 * k) + os(T2, epaule, 116 * k, 156) + os(epaule, dos, 168, 178) : corps;
  const pli = (de: Pt, a_: Pt, c: Pt, col: string) => `<path d="M${n1(de.x)} ${n1(de.y)} Q ${n1(c.x)} ${n1(c.y)} ${n1(a_.x)} ${n1(a_.y)}" fill="none" stroke="${col}" stroke-width="6" stroke-linecap="round"/>`;
  const plis = debout ? pli({ x: b.cheville.x - 30, y: 720 }, { x: b.cheville.x - 40, y: 836 }, { x: b.cheville.x - 38, y: 780 }, ROBE_OMBRE) + pli({ x: b.cheville.x + 46, y: 730 }, { x: b.cheville.x + 58, y: 836 }, { x: b.cheville.x + 54, y: 780 }, ROBE_OMBRE) : "";
  return `<g>${main(loin(b.main), p.paume, true)}${plein(robe, ROBE, ROBE_BORD)}${plis}${plein(teteF, VOILE, VOILE_BORD)}${visage}${doigt ? index(b.main, p.paume - 14) : main(b.main, p.paume)}${plein(bras, VOILE_OMBRE, VOILE_BORD)}</g>`;
};

// ───────── De face : ce qui se voit mal de côté ─────────
const X = 500;
/** La paume, doigts joints, levés vers le haut. `s` : 1 pour la main à notre droite, -1 pour celle à notre gauche. */
const paume = (x: number, y: number, s: number, a = 0) => `<g transform="translate(${x} ${y}) rotate(${a}) scale(${s} 1)">${plein('<path d="M-22 34 C -28 10, -27 -14, -24 -48 C -23 -62, -9 -62, -8 -50 C -8 -66, 6 -68, 7 -52 C 8 -64, 21 -62, 21 -48 C 22 -52, 32 -50, 31 -38 C 30 -12, 28 10, 20 34 Z"/><path d="M-20 14 C -36 4, -44 -10, -44 -20 C -43 -29, -33 -29, -29 -21 C -26 -14, -22 -8, -18 -4 Z"/>', "#B58467", BORD, 3)}<path d="M-8 -48 V -22 M7 -50 V -22 M21 -46 V -20" stroke="#9A6B50" stroke-width="3" stroke-linecap="round"/></g>`;
/** Le dos d'une main posée à plat, doigts vers la droite (`s` 1) ou vers la gauche (-1). */
const posee = (x: number, y: number, s: number, a = 0) => `<g transform="translate(${x} ${y}) scale(${s} 1) rotate(${a})">${plein('<path d="M-16 -20 C 6 -24, 30 -22, 58 -14 C 68 -11, 68 -2, 60 -1 C 70 0, 69 10, 59 10 C 66 13, 62 22, 52 20 L 14 22 C 0 24, -12 22, -16 18 Z"/>', PEAU, BORD, 3)}<path d="M30 -8 L 58 -2 M30 6 L 57 10" stroke="${OMBRE}" stroke-width="3" stroke-linecap="round"/></g>`;
const deFace = (q: Qui, geste: "leve" | "poitrine" | "debout"): string => {
  const T: Pt = { x: X, y: 200 }, k = q.enfant ? 1.1 : 1, yE = 296;
  // Les bras. Sa main droite est à notre gauche. Sur la poitrine, la droite est posée sur le dos de la main gauche, le poignet et l'avant-bras.
  const epG = { x: X - 78, y: yE + 12 }, epD = { x: X + 78, y: yE + 12 }, manche = (a: Pt, b: Pt, c: Pt, l: [number, number, number]) => os(a, b, l[0], l[1]) + os(b, c, l[1], l[2]), L: [number, number, number] = q.femme ? [86, 82, 66] : [66, 60, 48];
  const leve = [manche(epG, { x: X - 152, y: 412 }, { x: X - 146, y: 300 }, L), manche(epD, { x: X + 152, y: 412 }, { x: X + 146, y: 300 }, L)], croise = [manche(epD, { x: X + 116, y: 452 }, { x: X + 14, y: 420 }, L), manche(epG, { x: X - 116, y: 452 }, { x: X - 26, y: 404 }, L)], long = [manche(epG, { x: X - 100, y: 430 }, { x: X - 96, y: 540 }, L), manche(epD, { x: X + 100, y: 430 }, { x: X + 96, y: 540 }, L)];
  const c = q.femme ? VOILE_OMBRE : "#F6F3FA", t = q.femme ? VOILE_BORD : TRAIT;
  const bras = geste === "leve" ? paume(X - 146, 250, -1, -4) + paume(X + 146, 250, 1, 4) + leve.map((b) => plein(b, c, t)).join("") : geste === "poitrine" ? posee(X + 4, 418, -1, -8) + plein(croise[0], c, t) + posee(X - 14, 402, 1, 6) + plein(croise[1], c, t) : long.map((b, i) => `<g transform="translate(${i ? X + 96 : X - 96} 556) rotate(${i ? 84 : 96})">${plein('<path d="M-8 -15 C 10 -20, 34 -18, 58 -12 C 68 -9, 68 5, 58 8 L 24 15 C 8 18, -2 16, -8 13 Z"/>', PEAU, BORD, 3)}</g>${plein(b, c, t)}`).join("");
  if (q.femme) {
    const robe = plein(`<path d="M${X - 96} 520 C ${X - 118} 640, ${X - 142} 760, ${X - 150} 862 L ${X + 150} 862 C ${X + 142} 760, ${X + 118} 640, ${X + 96} 520 Z"/>`, ROBE, ROBE_BORD), voile = plein(`<path d="M${X - 64 * k} ${T.y + 6} C ${X - 70 * k} ${T.y - 84 * k}, ${X + 70 * k} ${T.y - 84 * k}, ${X + 64 * k} ${T.y + 6} C ${X + 66} ${T.y + 56}, ${X + 104} ${yE - 8}, ${X + 116} ${yE + 44} C ${X + 134} 420, ${X + 136} 520, ${X + 126} 604 Q ${X} 646 ${X - 126} 604 C ${X - 136} 520, ${X - 134} 420, ${X - 116} ${yE + 44} C ${X - 104} ${yE - 8}, ${X - 66} ${T.y + 56}, ${X - 64 * k} ${T.y + 6} Z"/>`, VOILE, VOILE_BORD);
    return `<g>${robe}<path d="M${X - 40} 690 Q ${X - 50} 770 ${X - 52} 838 M${X + 40} 690 Q ${X + 50} 770 ${X + 52} 838" fill="none" stroke="${ROBE_OMBRE}" stroke-width="6" stroke-linecap="round"/>${voile}<ellipse cx="${X}" cy="${T.y}" rx="${n1(38 * k)}" ry="${n1(47 * k)}" fill="${PEAU}" stroke="${VOILE_BORD}" stroke-width="5"/>${bras}</g>`;
  }
  const pied = (s: number) => plein(`<path d="M${X + s * 44 - 20} 770 L ${X + s * 44 + 20} 770 L ${X + s * 44 + 18} 822 C ${X + s * 44 + 34} 836, ${X + s * 44 + 36} 858, ${X + s * 44 + 20} 860 L ${X + s * 44 - 20} 860 C ${X + s * 44 - 36} 858, ${X + s * 44 - 34} 836, ${X + s * 44 - 18} 822 Z"/>`, PEAU, BORD, 3), jambe = (s: number) => plein(`<path d="M${X + s * 6} 640 L ${X + s * 88} 640 L ${X + s * 82} 762 L ${X + s * 10} 762 Z"/>`, ROBE, "#AD9BD3");
  const tunique = plein(`<path d="M${X - 40} ${yE - 26} C ${X - 80} ${yE - 20}, ${X - 104} ${yE - 6}, ${X - 106} ${yE + 34} C ${X - 104} 440, ${X - 112} 560, ${X - 122} 664 Q ${X} 690 ${X + 122} 664 C ${X + 112} 560, ${X + 104} 440, ${X + 106} ${yE + 34} C ${X + 104} ${yE - 6}, ${X + 80} ${yE - 20}, ${X + 40} ${yE - 26} Z"/>`, "#F6F3FA", TRAIT);
  return `<g>${pied(-1)}${pied(1)}${jambe(-1)}${jambe(1)}${plein(`<path d="M${X - 26} ${T.y + 30} H ${X + 26} V ${yE - 8} H ${X - 26} Z"/>`, OMBRE, BORD, 3)}${tunique}<path d="M${X - 122} 646 Q ${X} 672 ${X + 122} 646" fill="none" stroke="#8652E6" stroke-width="6" opacity=".8"/><path d="M${X - 38} ${yE - 24} Q ${X} ${yE + 14} ${X + 38} ${yE - 24}" fill="none" stroke="#8652E6" stroke-width="12" stroke-linecap="round"/>${teteHommeFace({ x: X, y: T.y }, 1, q.enfant)}${bras}</g>`;
};

export type Pose = "debout" | "leve" | "poitrine" | "incline" | "prosterne" | "assis" | "doigt" | "droite" | "gauche";
const DE: Record<Pose, [keyof typeof POSITIONS, number, boolean]> = { debout: ["debout", 0, false], leve: ["mains", 0, false], poitrine: ["poitrine", 0, false], incline: ["incline", 0, false], prosterne: ["prosterne", 0, false], assis: ["assis", 0, false], doigt: ["assis", 0, true], droite: ["assis", 1, false], gauche: ["assis", -1, false] };
/** Où finit le tapis, à gauche et à droite. */
const TAPIS: Record<string, [number, number]> = { prosterne: [330, 930], incline: [300, 760], debout: [300, 700], leve: [300, 700], poitrine: [300, 700] };
let no = 0;
const corpsDe = (n: Pose, q: Qui): string => {
  const [p, face, doigt] = DE[n], c = n === "debout" || n === "leve" || n === "poitrine" ? deFace(q, n) : q.femme ? femme(POSITIONS[p], q, face, doigt, p) : homme(POSITIONS[p], q, face, doigt), k = `sol-c${++no}`;
  return `<clipPath id="${k}"><rect x="0" y="-200" width="1200" height="1066"/></clipPath><g clip-path="url(#${k})">${c}</g>`; // rien ne passe sous le sol
};
/** Une posture. Le sol est à 862 ; debout, on la voit de face, sinon de côté, tournée vers la droite. */
export const posture = (n: Pose, q: Qui): string => { const [g, d] = TAPIS[n] ?? [300, 700]; return `${corpsDe(n, q)}<rect x="${g}" y="858" width="${d - g}" height="30" rx="12" fill="#fff" stroke="#A698C2" stroke-width="5"/>`; };
/** Quelqu'un debout, de côté, tourné vers la droite (`k` négatif : vers la gauche), les pieds en `x`, `y` ; le bras le long du corps, ou levé pour tenir quelque chose (`avec` : ce qu'il tient, dans ses propres mesures). */
export const TIENT = { rien: POSITIONS.debout, mouchoir: { ...POSITIONS.debout, coude: [508, 398], main: [546, 296], paume: -76 }, cadeau: { ...POSITIONS.debout, tete: 12, coude: [474, 392], main: [574, 404], paume: 6 } } satisfies Record<string, Position>;
export const deCote = (q: Qui, x: number, y: number, k: number, p: Position = TIENT.rien, avec = ""): string => `<g transform="translate(${x} ${y}) scale(${k} ${Math.abs(k)}) translate(-440 -862)">${q.femme ? femme(p, q, 0, false, "debout") : homme(p, q, 0, false)}${avec}</g>`;
export const personne = (q: Qui, x: number, y: number, k: number): string => `<g transform="translate(${x} ${y}) scale(${k}) translate(-500 -862)">${deFace(q, "debout")}</g>`;
/** Ce qu'on montre de chaque posture. */
export const VUES: Record<Pose, [number, number, number, number]> = { debout: [190, 80, 620, 840], leve: [190, 80, 620, 840], poitrine: [190, 80, 620, 840], incline: [240, 250, 600, 660], prosterne: [290, 400, 680, 510], assis: [230, 280, 540, 630], doigt: [230, 280, 540, 630], droite: [230, 280, 540, 630], gauche: [230, 280, 540, 630] };

const pastille = (x: number, y: number, n: number) => `<circle cx="${x}" cy="${y}" r="24" fill="#6538E4" stroke="#fff" stroke-width="5"/><text x="${x}" y="${y + 11}" text-anchor="middle" font-family="DM Sans,sans-serif" font-weight="700" font-size="31" fill="#fff">${n}</text>`;
/** Les sept appuis : le corps de côté, et dessous le tapis vu d'en haut, avec la place du front et du nez (1), des mains (2, 3), des genoux (4, 5), du bout des pieds (6, 7). */
export const appuis = (q: Qui): string => {
  const b = points(POSITIONS.prosterne), T = b.tete.x + 30, M = b.main.x + 16, G = b.genou.x + 10, P = b.cheville.x - 6, y = 1082, trace = (x: number, y_: number, rx: number, ry: number) => `<ellipse cx="${x}" cy="${y_}" rx="${rx}" ry="${ry}" fill="#C9BBE6"/>`;
  return `${corpsDe("prosterne", q)}<rect x="330" y="858" width="${T + 90 - 330}" height="24" rx="10" fill="#fff" stroke="#A698C2" stroke-width="5"/><rect x="330" y="940" width="${T + 90 - 330}" height="284" rx="18" fill="#fff" stroke="#A698C2" stroke-width="5"/><rect x="348" y="958" width="${T + 90 - 366}" height="248" rx="10" fill="none" stroke="#DCCAFD" stroke-width="5"/>
${trace(T, y, 36, 34)}${[-1, 1].map((s) => trace(M, y + s * 84, 40, 26) + trace(G, y + s * 46, 38, 30) + trace(P, y + s * 46, 24, 20)).join("")}<g stroke="#6538E4" stroke-width="5" stroke-dasharray="2 13" stroke-linecap="round" opacity=".75">${[T, M, G, P].map((x) => `<path d="M${n1(x)} 890 V 936"/>`).join("")}</g>${pastille(T, y, 1)}${pastille(M, y - 84, 2)}${pastille(M, y + 84, 3)}${pastille(G, y - 46, 4)}${pastille(G, y + 46, 5)}${pastille(P, y - 46, 6)}${pastille(P, y + 46, 7)}`;
};
export const VUE_APPUIS: [number, number, number, number] = [250, 440, 760, 810];
/** Une unité entière, en six petites postures, dans l'ordre. Toutes à la même échelle : c'est la même personne. */
export const unite = (q: Qui): string => (["poitrine", "incline", "leve", "prosterne", "assis", "prosterne"] as Pose[]).map((n, i) => { const [g, d] = TAPIS[n] ?? [300, 700], k = 0.52, X = (i % 2) * 460 + 14, y = [470, 470, 920, 920, 1290, 1290][i]; return `<g transform="translate(${X + 236} ${y}) scale(${k}) translate(${-(g + d) / 2} -888)">${posture(n, q)}</g><g transform="translate(${X + 40} ${y - [330, 230, 330, 180, 230, 180][i]}) scale(1.3)">${pastille(0, 0, i + 1)}</g>`; }).join("");
export const VUE_UNITE: [number, number, number, number] = [0, 40, 960, 1280];
