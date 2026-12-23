/**
 * Mini-série animée : le chat de la maison, dans la marque. Un corps souple (une ligne, quatre pattes, une queue), qui passe d'une pose à l'autre sans saut.
 * Le sol est à y = 0, il regarde vers la droite (`miroir` −1 : vers la gauche) ; assis, il mesure environ 320 unités. Seuls ses yeux gardent leur couleur.
 */
import { M, plein, rond, trait } from "./marque";
import { borne, courbe, mix, n1, type Pt } from "./maths";

const POIL = M.nuit, OMBRE = M.encre, PLI = M.prof, CLAIR = M.pale, TOUR = M.lav, IRIS = "#FFB84D";
type P2 = [number, number];
/** Une forme le long d'une ligne, plus ou moins large : un corps, une patte, une queue. `l` : sa largeur à chaque point. */
export const boudin = (p: P2[], l: number[]) => {
  const n = p.length, S = 9, a = (i: number) => p[Math.max(0, Math.min(n - 1, i))], g: Pt[] = [], d: Pt[] = []; let bx = 0, by = 0;
  const pts: { x: number; y: number; w: number }[] = [];
  for (let i = 0; i < n - 1; i++) for (let s = 0; s <= S; s++) { if (i && !s) continue; const t = s / S, t2 = t * t, t3 = t2 * t, [p0, p1, p2, p3] = [a(i - 1), a(i), a(i + 1), a(i + 2)], c = (k: 0 | 1) => 0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2 + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t3); pts.push({ x: c(0), y: c(1), w: mix(l[i], l[i + 1], t * t * (3 - 2 * t)) }); }
  pts.forEach((q, i) => { const u = pts[Math.max(0, i - 1)], v = pts[Math.min(pts.length - 1, i + 1)], e = Math.hypot(v.x - u.x, v.y - u.y); if (e > 0.01) { bx = (v.x - u.x) / e; by = (v.y - u.y) / e; } g.push({ x: q.x - by * q.w / 2, y: q.y + bx * q.w / 2 }); d.push({ x: q.x + by * q.w / 2, y: q.y - bx * q.w / 2 }); });
  const r0 = l[0] / 2, r1 = l[n - 1] / 2, A = d.reverse();
  return `M${n1(g[0].x)} ${n1(g[0].y)}${g.slice(1).map((q) => `L${n1(q.x)} ${n1(q.y)}`).join("")}A${n1(r1)} ${n1(r1)} 0 0 0 ${n1(A[0].x)} ${n1(A[0].y)}${A.slice(1).map((q) => `L${n1(q.x)} ${n1(q.y)}`).join("")}A${n1(r0)} ${n1(r0)} 0 0 0 ${n1(g[0].x)} ${n1(g[0].y)}Z`;
};
/** Plusieurs morceaux, un seul contour autour de tous. */
export const masse = (ds: string[], f = POIL, c = TOUR, e = 5) => ds.map((d) => `<path d="${d}" fill="${c}" stroke="${c}" stroke-width="${e * 2}" stroke-linejoin="round"/>`).join("") + ds.map((d) => `<path d="${d}" fill="${f}"/>`).join("");

// ─────────── Sa tête : large, plate, des oreilles qui disent tout ───────────
export type TeteChat = { /** 0 : de face ; 1 : l'arrière du crâne (il nous tourne le dos). */ tour: number; lacet: number; tangage: number; roulis: number; /** 0 fermés, 0,45 blasé, 1 ouverts, 1,3 ronds. */ yeux: number; /** 1 : la pupille prend tout l'œil. */ pupille: number; rx: number; ry: number; /** 1 : couchées, −1 : dressées. */ oreilles: number; /** Il en reste bouche bée (0 à 1). */ bee?: number };
export const TETE: TeteChat = { tour: 0, lacet: 0, tangage: 0, roulis: 0, yeux: 0.5, pupille: 0, rx: 0, ry: 0, oreilles: 0 };
export const teteChat = (x: number, y: number, k: number, e: Partial<TeteChat>, id: string) => {
  const h = { ...TETE, ...e }, lx = borne(h.lacet, -1.4, 1.4) * 20 + h.tour * 176, ty = borne(h.tangage, -1.6, 1.6) * 11, face = 1 - borne(Math.abs(h.tour) * 1.5), T: Pt[] = [{ x: -78, y: 6 }, { x: -70, y: -40 }, { x: -34, y: -60 }, { x: 34, y: -60 }, { x: 70, y: -40 }, { x: 78, y: 6 }, { x: 48, y: 44 }, { x: 0, y: 54 }, { x: -48, y: 44 }], C = courbe(T, true);
  const oreille = (c: number) => ({ d: `M${c * 24} -50L${c * 58} -106Q${c * 66} -110 ${c * 70} -98L${c * 76} -22Z`, r: c * h.oreilles * 24, c }), O = [oreille(-1), oreille(1)], tr = (o: { r: number; c: number }) => `rotate(${n1(o.r)} ${o.c * 48} -38)`;
  const contour = O.map((o) => `<path d="${o.d}" transform="${tr(o)}" fill="${TOUR}" stroke="${TOUR}" stroke-width="10" stroke-linejoin="round"/>`).join("") + `<path d="${C}" fill="${TOUR}" stroke="${TOUR}" stroke-width="10"/>`;
  const oeil = (c: number) => {
    const o = borne(h.yeux, 0, 1.35), X = c * 32 + lx, Y = -10 + ty, l = 20 + Math.max(0, o - 1) * 9, hh = 15 * Math.min(1.4, 0.5 + o * 0.62), haut = -hh + (1 - Math.min(1, o)) * hh * 2 * 0.86, i = `${id}y${c > 0 ? 1 : 0}`;
    if (o < 0.08) return trait(`M${n1(X - l)} ${n1(Y)}q${l} 11 ${l * 2} 0`, IRIS, 5);
    const f = `M${n1(X - l)} ${n1(Y)}Q${n1(X)} ${n1(Y + haut * 1.35)} ${n1(X + l)} ${n1(Y)}Q${n1(X)} ${n1(Y + hh * 1.5)} ${n1(X - l)} ${n1(Y)}Z`, px = X + h.rx * 9, py = Y + 1 + h.ry * 6, pr = 5.5 + h.pupille * 10;
    return `<clipPath id="${i}"><path d="${f}"/></clipPath><path d="${f}" fill="${IRIS}"/><g clip-path="url(#${i})"><ellipse cx="${n1(px)}" cy="${n1(py)}" rx="${n1(pr)}" ry="${n1(13 + h.pupille * 3)}" fill="${M.encre}"/>${rond(px - 5 - h.pupille * 2, py - 6, 3.6 + h.pupille * 2.4, M.pale)}${h.pupille > 0.4 ? rond(px + 6, py + 6, 2.6, M.pale) : ""}</g>` + trait(`M${n1(X - l - 2)} ${n1(Y)}Q${n1(X)} ${n1(Y + haut * 1.4)} ${n1(X + l + 2)} ${n1(Y)}`, OMBRE, 6);
  };
  const L = (v: number) => n1(v + lx), V = (v: number) => n1(v + ty), N = (v: number) => n1(v + lx * 1.2);
  const visage = plein(`M${L(-44)} ${V(24)}C${L(-40)} ${V(2)} ${L(-14)} ${V(4)} ${L(-4)} ${V(-30)}Q${L(0)} ${V(-42)} ${L(4)} ${V(-30)}C${L(14)} ${V(4)} ${L(40)} ${V(2)} ${L(44)} ${V(24)}C${L(36)} ${n1(52 + ty * 0.4)} ${L(-36)} ${n1(52 + ty * 0.4)} ${L(-44)} ${V(24)}Z`, CLAIR) + oeil(-1) + oeil(1) + plein(`M${N(-9)} ${V(11)}h18l-9 10Z`, M.violet) + ((h.bee ?? 0) < 0.05 ? trait(`M${N(0)} ${V(21)}v6M${N(-15)} ${V(30)}q8 6 15 -3q8 9 15 3`, PLI, 4) : trait(`M${N(0)} ${V(20)}v5`, PLI, 4) + `<ellipse cx="${N(0)}" cy="${n1(32 + ty + (h.bee ?? 0) * 5)}" rx="${n1(5 + (h.bee ?? 0) * 5)}" ry="${n1(3 + (h.bee ?? 0) * 11)}" fill="${M.encre}"/><ellipse cx="${N(0)}" cy="${n1(36 + ty + (h.bee ?? 0) * 9)}" rx="${n1(3 + (h.bee ?? 0) * 3)}" ry="${n1((h.bee ?? 0) * 5)}" fill="${M.violet}"/>`);
  const moust = face > 0.05 ? [-1, 1].map((c) => trait(`M${n1(c * 34 + lx)} ${V(18)}l${c * 56} -8M${n1(c * 34 + lx)} ${V(27)}l${c * 56} 7`, TOUR, 3, `opacity="${n1(face * 10) / 10}"`)).join("") : "";
  return `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(h.roulis)}) scale(${n1(k * 1000) / 1000})">${contour}${O.map((o) => `<path d="${o.d}" transform="${tr(o)}" fill="${POIL}"/>`).join("")}${face > 0.05 ? O.map((o) => `<path d="M${o.c * 38} -54L${o.c * 59} -90L${o.c * 66} -38Z" transform="${tr(o)}" fill="${M.violet}" opacity="${n1(face * 10) / 10}"/>`).join("") : ""}<path d="${C}" fill="${POIL}"/><clipPath id="${id}h"><path d="${C}"/></clipPath><g clip-path="url(#${id}h)">${Math.abs(h.tour) < 0.97 ? visage : ""}${Math.abs(h.tour) > 0.5 ? trait(`M${n1((h.tour - 1) * 90)} -52Q${n1((h.tour - 1) * 90 + 5)} -30 ${n1((h.tour - 1) * 90)} -6`, M.ombre, 9) : ""}</g>${moust}</g>`;
};

// ─────────── Son corps, de profil : une ligne, quatre pattes, une queue ───────────
/** `dos` : la croupe, le milieu, les épaules ; `gros` : l'épaisseur aux mêmes endroits. Chaque patte : le genou, puis le bout. Dans l'ordre : avant et arrière de notre côté, avant et arrière de l'autre. `queue` : quatre points. `tete` : où elle est, sa taille, son inclinaison. */
export type PoseChat = { dos: P2[]; gros: number[]; pattes: [number, number, number, number][]; queue: P2[]; tete: [number, number, number, number]; /** L'angle des quatre bouts de patte (0 : à plat). */ bout: number[] };
const DEBOUT: PoseChat = { dos: [[-84, -124], [0, -132], [80, -122]], gros: [112, 104, 100], pattes: [[88, -58, 86, 0], [-84, -58, -96, 0], [62, -58, 60, 0], [-110, -58, -122, 0]], queue: [[-128, -146], [-178, -196], [-176, -276], [-150, -330]], tete: [132, -196, 0.92, 0], bout: [0, 0, 0, 0] };
/** Ramassé, prêt à sauter. */
const TAPI: PoseChat = { dos: [[-74, -88], [0, -78], [74, -56]], gros: [128, 108, 92], pattes: [[104, -34, 96, 0], [-22, -40, -64, 0], [78, -34, 72, 0], [-50, -40, -92, 0]], queue: [[-128, -80], [-186, -60], [-222, -84], [-240, -124]], tete: [132, -112, 0.92, 0], bout: [0, 0, 0, 0] };
/** En l'air, étiré de tout son long. */
const SAUTE: PoseChat = { dos: [[-98, -92], [0, -136], [94, -184]], gros: [104, 88, 90], pattes: [[164, -186, 208, -226], [-168, -52, -218, -10], [146, -170, 188, -204], [-148, -40, -192, 6]], queue: [[-142, -74], [-196, -36], [-240, -28], [-276, -52]], tete: [146, -250, 0.92, -12], bout: [-50, 40, -50, 40] };
/** Soulevé d'une main sous le ventre : il pend des deux côtés, comme un torchon. (0, 0) : la main. */
const MOU: PoseChat = { dos: [[-92, 48], [0, -46], [90, 40]], gros: [104, 100, 94], pattes: [[102, 118, 100, 176], [-92, 128, -90, 192], [72, 110, 70, 164], [-118, 124, -118, 186]], queue: [[-134, 66], [-160, 118], [-158, 172], [-146, 214]], tete: [146, 24, 0.92, 9], bout: [64, 68, 64, 68] };
/** Assis, de trois quarts. */
const ASSIS: PoseChat = { dos: [[-40, -62], [-6, -122], [30, -184]], gros: [136, 122, 88], pattes: [[62, -96, 66, 0], [-6, -44, 22, 0], [34, -96, 36, 0], [-60, -30, -24, 0]], queue: [[-98, -28], [-160, -10], [-206, -14], [-226, -52]], tete: [44, -250, 0.96, 0], bout: [0, 0, 0, 0] };
/** Il se pose : l'avant d'abord. */
const POSE: PoseChat = { dos: [[-86, -128], [0, -104], [76, -78]], gros: [112, 104, 96], pattes: [[104, -40, 100, 0], [-96, -62, -108, 0], [78, -40, 76, 0], [-122, -62, -134, 0]], queue: [[-128, -154], [-176, -190], [-196, -250], [-186, -300]], tete: [140, -136, 0.92, 6], bout: [0, 0, 0, 0] };
export const POSES = { debout: DEBOUT, tapi: TAPI, saute: SAUTE, mou: MOU, assis: ASSIS, pose: POSE };
export type NomPose = keyof typeof POSES;
/** D'une pose à l'autre. */
export const entrePoses = (a: PoseChat, b: PoseChat, k: number): PoseChat => { const m = (x: number[], y: number[]) => x.map((v, i) => mix(v, y[i], k)); return { dos: a.dos.map((v, i) => m(v, b.dos[i]) as P2), gros: m(a.gros, b.gros), pattes: a.pattes.map((v, i) => m(v, b.pattes[i]) as [number, number, number, number]), queue: a.queue.map((v, i) => m(v, b.queue[i]) as P2), tete: m(a.tete, b.tete) as [number, number, number, number], bout: m(a.bout, b.bout) }; };
/** La marche, posée : `pas` en radians, `ampleur` la foulée. */
export const marche = (pas: number, ampleur = 34, p: PoseChat = DEBOUT): PoseChat => {
  const ph = [0, 1.5 * Math.PI, Math.PI, 0.5 * Math.PI], b = Math.sin(pas * 2) * 3;
  return { ...p, dos: p.dos.map(([x, y], i) => [x, y + b * (i - 1)] as P2), tete: [p.tete[0] + Math.sin(pas * 2 + 0.6) * 4, p.tete[1] + Math.cos(pas * 2) * 2, p.tete[2], p.tete[3]], queue: p.queue.map(([x, y], i) => [x + Math.sin(pas + i * 0.7) * 5 * i, y] as P2), pattes: p.pattes.map(([gx, gy, x, y], i) => { const u = pas + ph[i], c = Math.cos(u), l = Math.max(0, Math.sin(u)); return [gx + c * ampleur * 0.45 + l * 12, gy - l * 12, x + c * ampleur, y - l * 26] as [number, number, number, number]; }), bout: p.bout.map((v, i) => v + Math.max(0, Math.sin(pas + ph[i])) * 26) };
};
/** Le chat de profil. `queue` : ce que le bout de la queue fait en plus. */
export const chatCote = (o: { x: number; y: number; k?: number; miroir?: 1 | -1; r?: number; p: PoseChat; t?: Partial<TeteChat>; q?: number; ombre?: number }, id: string) => {
  const { p } = o, k = o.k ?? 1, m = o.miroir ?? 1, [H, , S] = p.dos, q = o.q ?? 0, A: P2 = [S[0] + 6, S[1] + 14], B: P2 = [H[0] - 4, H[1] + 10];
  const patte = (i: number) => { const [gx, gy, x, y] = p.pattes[i], h = i % 2 ? B : A, c = i > 1 ? -22 : 0; return boudin([[h[0] + c, h[1]], [gx, gy], [x, y - 14]], [i % 2 ? 84 : 66, i % 2 ? 46 : 40, 32]); };
  /** Le gant blanc : le bas de la patte, et les doigts qui dépassent vers l'avant. */
  const gant = (i: number) => { const [gx, gy, x, y] = p.pattes[i], d = Math.hypot(gx - x, gy - (y - 14)) || 1, u: P2 = [(gx - x) / d, (gy - (y - 14)) / d], a = (p.bout[i] * Math.PI) / 180; return boudin([[x + u[0] * 24, y - 14 + u[1] * 24], [x, y - 14], [x + Math.cos(a) * 18, y - 14 + Math.sin(a) * 18]], [32, 33, 28]); };
  const qu = p.queue.map(([x, y], i) => [x + q * i * i * 0.11, y + Math.abs(q) * i * 0.1] as P2), queue = boudin([[H[0] - 26, H[1] - 14], ...qu], [40, 34, 32, 30, 24]), corps = boudin(p.dos, p.gros), cou = boudin([S, [(S[0] + p.tete[0]) / 2, (S[1] + p.tete[1]) / 2 + 6], [p.tete[0] - 10, p.tete[1] + 6]], [p.gros[2], 84, 80]);
  const loin = [2, 3], pres = [0, 1];
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(k * m * 1000) / 1000} ${n1(k * 1000) / 1000})${o.r ? ` rotate(${n1(o.r)})` : ""}">${o.ombre ? `<ellipse cx="0" cy="2" rx="${n1(150 * o.ombre)}" ry="${n1(15 * o.ombre)}" fill="${M.encre}" opacity=".3"/>` : ""}`
    + masse(loin.flatMap((i) => [patte(i), gant(i)]), OMBRE) + loin.map((i) => plein(gant(i), M.lilas)).join("") + masse([queue, corps, cou, ...pres.flatMap((i) => [patte(i), gant(i)])])
    // Le reflet du dos, le pli de la cuisse, le plastron, les gants.
    + trait(courbe(p.dos.map(([x, y], i) => ({ x: x + 4, y: y - p.gros[i] * 0.33 }))), PLI, 8) + trait(`M${n1(H[0] + 40)} ${n1(H[1] - 6)}C${n1(H[0] + 50)} ${n1(H[1] + 34)} ${n1(mix(H[0], p.pattes[1][0], 0.5) + 40)} ${n1(mix(H[1], p.pattes[1][1], 0.7) + 4)} ${n1(p.pattes[1][0] + 24)} ${n1(p.pattes[1][1] + 6)}`, PLI, 6)
    + plein(boudin([[mix(S[0], p.tete[0], 0.45) + 20, mix(S[1], p.tete[1], 0.45) + 14], [S[0] + 34, S[1] + 6], [S[0] + 24, S[1] + 40]], [40, 46, 22]), CLAIR) + pres.map((i) => plein(gant(i), CLAIR)).join("")
    // Son collier, puis sa tête, toujours à l'endroit pour nous.
    + `<g transform="translate(${n1(p.tete[0])} ${n1(p.tete[1])}) scale(${m} 1)">${teteChat(0, 0, p.tete[2], { ...o.t, roulis: (o.t?.roulis ?? 0) + p.tete[3] * m }, id)}</g></g>`;
};

// ─────────── De dos ───────────
/** Assis, de dos : sa tête peut se retourner vers nous (`t.tour`). `tasse` : il se ramasse ; `remue` : l'arrière-train qui prépare le saut. */
export const chatDos = (o: { x: number; y: number; k?: number; /** La queue à droite (1) ou à gauche (−1). */ cote?: 1 | -1; tasse?: number; remue?: number; q?: number; t?: Partial<TeteChat> }, id: string) => {
  const s = o.tasse ?? 0, w = o.remue ?? 0, q = o.q ?? 0, X = (x: number, y: number) => n1(x * (1 + 0.13 * s) + w * (1 - borne(-y / 230)) ), Y = (y: number) => n1(y * (1 - 0.3 * s)), pt = (x: number, y: number) => `${X(x, y)} ${Y(y)}`;
  const corps = `M${pt(-104, -22)}C${pt(-130, -92)} ${pt(-86, -150)} ${pt(-64, -198)}C${pt(-50, -230)} ${pt(50, -230)} ${pt(64, -198)}C${pt(86, -150)} ${pt(130, -92)} ${pt(104, -22)}C${pt(100, 6)} ${pt(60, 8)} ${pt(0, 8)}C${pt(-60, 8)} ${pt(-100, 6)} ${pt(-104, -22)}Z`;
  const c = o.cote ?? 1, queue = boudin([[X(58 * c, -20) as number, Y(-20) as number], [n1(128 * c + w), -8], [n1(192 * c + w), -20], [n1((212 + q * 0.3) * c + w), n1(-66 - Math.abs(q) * 0.4)], [n1((180 + q) * c + w), n1(-96 - Math.abs(q) * 0.3)]], [44, 36, 34, 30, 22]);
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${o.k ?? 1})"><ellipse cx="${20 * c}" cy="6" rx="176" ry="18" fill="${M.encre}" opacity=".45"/>${masse([queue, corps])}${trait(`M${pt(-92, -4)}C${pt(-100, -70)} ${pt(-58, -92)} ${pt(-34, -58)}M${pt(92, -4)}C${pt(100, -70)} ${pt(58, -92)} ${pt(34, -58)}`, PLI, 7)}${trait(`M${pt(0, -176)}Q${pt(5, -110)} ${pt(0, -46)}`, M.ombre, 9)}`
    + trait(`M${pt(-56, -204)}Q${pt(0, -184)} ${pt(56, -204)}`, M.violet, 15) + teteChat(X(0, -250) as number, n1((Y(-244) as number) + 0), 1, o.t ?? {}, id) + "</g>";
};
/** Suspendu par les pattes de devant, de dos, de tout son long. (0, 0) : ce à quoi il s'accroche ; `a` : il se balance ; `l` : il s'étire. */
export const chatPendu = (o: { x: number; y: number; k?: number; a?: number; l?: number; q?: number; pattes?: number; t?: Partial<TeteChat> }, id: string) => {
  const l = o.l ?? 1, y = (v: number) => (v < 90 ? v : 90 + (v - 90) * l), g = o.pattes ?? 0, q = o.q ?? 0;
  const corps = boudin([[0, 104], [0, y(230)], [0, y(330)]], [104, 104, 128]), bras = (c: number) => boudin([[c * 34, 120], [c * 32, 60], [c * 22, 8]], [62, 40, 32]), jambe = (c: number) => boudin([[c * 34, y(340)], [c * 46 + g * c, y(400)], [c * 42 - g * 0.5, y(446)]], [84, 48, 32]), gant = (c: number) => boudin([[c * 43 - g * 0.4, y(432)], [c * 41 - g * 0.5, y(462)]], [33, 30]), poing = (c: number) => boudin([[c * 23, 22], [c * 20, -6]], [34, 36]);
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${o.k ?? 1}) rotate(${n1(o.a ?? 0)})">${masse([boudin([[0, y(350)], [14 + q * 0.3, y(430)], [10 + q, y(506)], [34 + q * 1.6, y(560)]], [42, 32, 30, 22]), corps, bras(-1), bras(1), jambe(-1), jambe(1), gant(-1), gant(1), poing(-1), poing(1)])}${[-1, 1].map((c) => plein(gant(c), CLAIR) + plein(poing(c), CLAIR)).join("")}${trait(`M0 ${y(196)}Q5 ${y(260)} 0 ${y(318)}`, M.ombre, 9)}${trait(`M-52 ${y(326)}C-50 ${y(290)} -26 ${y(290)} -16 ${y(312)}M52 ${y(326)}C50 ${y(290)} 26 ${y(290)} 16 ${y(312)}`, PLI, 7)}${trait("M-50 142Q0 162 50 142", M.violet, 15)}${teteChat(0, 96, 1, o.t ?? {}, id)}</g>`;
};
/** Il s'en va, de dos, la queue en l'air : `pas` en radians. */
export const chatPart = (o: { x: number; y: number; k?: number; pas?: number; q?: number; t?: Partial<TeteChat> }, id: string) => {
  const u = o.pas ?? 0, b = Math.sin(u) * 5, h = Math.abs(Math.cos(u)) * 4, l = (c: number) => Math.max(0, Math.sin(u) * c) * 20, q = o.q ?? 0, jambe = (c: number) => boudin([[c * 34 + b, -96 - h], [c * 48, -54 - l(c)], [c * 40, -14 - l(c)]], [78, 46, 32]), gant = (c: number) => boudin([[c * 41, -24 - l(c)], [c * 39, -9 - l(c)]], [34, 32]);
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${o.k ?? 1})"><ellipse cx="0" cy="2" rx="104" ry="13" fill="${M.encre}" opacity=".3"/>${teteChat(b * -0.6, -196 - h, 0.86, { tour: 1, ...o.t }, id)}${masse([boudin([[b * -0.5, -150 - h], [b, -104 - h]], [104, 132]), jambe(-1), jambe(1), gant(-1), gant(1), boudin([[b, -138 - h], [b * 1.5 + q * 0.2, -214], [q * 0.7, -288], [22 + q, -352]], [40, 34, 32, 26])])}${[-1, 1].map((c) => plein(gant(c), CLAIR)).join("")}${trait(`M-58 ${n1(-70 - h)}C-56 ${n1(-112 - h)} -34 ${n1(-118 - h)} -20 ${n1(-92 - h)}M58 ${n1(-70 - h)}C56 ${n1(-112 - h)} 34 ${n1(-118 - h)} 20 ${n1(-92 - h)}`, PLI, 7)}</g>`;
};

// ─────────── Chez elle ───────────
/** En boule, qui ronronne. (0, 0) : le milieu de ce qui le porte ; environ 300 de large. `s` : le souffle, de −1 à 1. */
export const chatBoule = (o: { x: number; y: number; k?: number; miroir?: 1 | -1; s?: number; q?: number; t?: Partial<TeteChat> }, id: string) => {
  const s = (o.s ?? 0) * 4, m = o.miroir ?? 1, q = o.q ?? 0;
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1((o.k ?? 1) * m * 1000) / 1000} ${o.k ?? 1})">${masse([`M-150 -34C-168 ${n1(-110 - s)} -96 ${n1(-160 - s)} -10 ${n1(-158 - s)}C80 ${n1(-156 - s)} 142 -110 140 -44C138 -4 110 6 60 6H-80C-124 6 -146 -4 -150 -34Z`, boudin([[-132, -30], [-120, 4], [-40, 10], [30 + q * 0.4, n1(4 - Math.abs(q) * 0.3)]], [48, 40, 36, 28])])}${trait(`M-116 ${n1(-96 - s)}C-86 ${n1(-138 - s)} -30 ${n1(-146 - s)} 20 ${n1(-140 - s)}`, PLI, 8)}${trait("M-34 -24C-70 -34 -76 -84 -34 -96", PLI, 7)}${trait(`M-120 -6Q-60 -8 ${n1(26 + q * 0.4)} -10`, M.ombre, 6)}${masse([boudin([[64, -14], [96, -8]], [36, 34]), boudin([[106, -12], [138, -6]], [36, 34])], CLAIR)}<g transform="translate(92 ${n1(-66 - s * 0.6)}) scale(${m} 1)">${teteChat(0, 0, 0.98, { yeux: 0, roulis: 5 * m, ...o.t }, id)}</g></g>`;
};
/** Dans des bras, debout contre elle. (0, 0) : le milieu de l'avant-bras qui le tient. `derriere` : ce que le bras cache ; `devant` : ses deux pattes posées dessus, et sa tête. */
export const chatBras = (e: { q?: number; pend?: number; t?: Partial<TeteChat>; dy?: number }, id: string) => {
  const q = e.q ?? 0, d = e.pend ?? 0, y = e.dy ?? 0;
  return {
    derriere: masse([boudin([[0, -116], [0, -20], [4 + d * 0.4, 84], [8 + d, 142]], [104, 120, 116, 104]), boudin([[-28 + d, 140], [-38 + d * 1.2, 196], [-34 + d * 1.4, 236]], [70, 42, 32]), boudin([[40 + d, 138], [48 + d * 1.2, 190], [44 + d * 1.4, 228]], [70, 42, 32]), boudin([[-34 + d * 1.4, 226], [-34 + d * 1.5, 250]], [34, 30]), boudin([[44 + d * 1.4, 218], [44 + d * 1.5, 242]], [34, 30]), boudin([[8 + d, 150], [12 + d * 1.3 + q * 0.3, 226], [4 + d * 1.5 + q, 300], [30 + d * 1.6 + q * 1.4, 348]], [38, 32, 30, 22])]) + plein(boudin([[0, -78], [0, -24], [0, 30]], [58, 72, 56]), CLAIR) + plein(boudin([[-34 + d * 1.4, 226], [-34 + d * 1.5, 250]], [34, 30]), CLAIR) + plein(boudin([[44 + d * 1.4, 218], [44 + d * 1.5, 242]], [34, 30]), CLAIR),
    devant: [-1, 1].map((c) => masse([boudin([[c * 40, -46], [c * 50, -8], [c * 46, 36]], [46, 42, 36])]) + plein(boudin([[c * 47, 20], [c * 45, 42]], [36, 34]), CLAIR) + trait(`M${c * 45 - 6} 50v-9M${c * 45 + 6} 50v-9`, M.lav, 4)).join("") + trait("M-46 -84Q0 -60 46 -84", M.violet, 15) + teteChat(0, -132 + y, 1.04, e.t ?? {}, id),
  };
};
