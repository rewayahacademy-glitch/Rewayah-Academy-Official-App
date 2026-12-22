/** Mini-série animée : les objets qui jouent, et le chat. Chaque objet est dessiné autour de (0, 0), son point de contact avec ce qui le porte. */
import { borne, courbe, hasard, mix, n1, Pt } from "./maths";

const R = (x: number, y: number, w: number, h: number, f: string, r = 0, plus = "") => `<rect x="${n1(x)}" y="${n1(y)}" width="${n1(w)}" height="${n1(h)}" rx="${r}" fill="${f}" ${plus}/>`;
const P = (d: string, f: string, plus = "") => `<path d="${d}" fill="${f}" ${plus}/>`;
const L = (d: string, c: string, e = 4, o = 1) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round" opacity="${o}"/>`;
const C = (x: number, y: number, r: number, f: string, plus = "") => `<circle cx="${n1(x)}" cy="${n1(y)}" r="${n1(r)}" fill="${f}" ${plus}/>`;
export const pose = (s: string, x: number, y: number, a = 0, k = 1, kx = 1) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(a)}) scale(${n1(k * kx * 1000) / 1000} ${n1(k * 1000) / 1000})">${s}</g>`;

/** La boîte à biscuits de papa, en fer. Il n'y a jamais eu de biscuits. `ouvre` : le couvercle s'en va. */
export const boite = (couvercle = true): string =>
  P("M-104 -84V-12Q-104 0 -92 0H92Q104 0 104 -12V-84Z", "#3E2A8C", 'stroke="#241555" stroke-width="5"') + R(-104, -60, 208, 30, "#FFB45E") + R(-104, -28, 208, 6, "#7B5BD6")
  + [-70, -24, 22, 68].map((x) => C(x, -45, 9, "#C97A34") + C(x - 3, -48, 2, "#7A4B2B") + C(x + 3, -43, 2, "#7A4B2B")).join("")
  + `<path d="M-96 -78V-8" stroke="#8C74E0" stroke-width="9" stroke-linecap="round" opacity=".55"/>` + (couvercle ? couvercleBoite() : `<ellipse cx="0" cy="-84" rx="104" ry="17" fill="#1C1142"/><ellipse cx="0" cy="-84" rx="104" ry="17" fill="none" stroke="#7B5BD6" stroke-width="5"/>`);
export const couvercleBoite = (): string => P("M-110 -98Q-110 -108 -98 -108H98Q110 -108 110 -98V-80Q110 -74 102 -74H-102Q-110 -74 -110 -80Z", "#5B3FC0", 'stroke="#241555" stroke-width="5"') + L("M-98 -99H60", "#A893F2", 5, 0.8);
/** Le couvercle vu de dessus : un biscuit dessiné, qui ment depuis onze ans. */
export const couvercleDessus = (): string => C(0, 0, 108, "#5B3FC0", 'stroke="#241555" stroke-width="6"') + C(0, 0, 90, "#3E2A8C") + C(0, 0, 58, "#E0A65A", 'stroke="#B9783A" stroke-width="6"') + [[-20, -18], [16, -26], [24, 12], [-8, 22], [-30, 10], [4, -2]].map(([x, y]) => C(x, y, 7, "#6E3F1E")).join("");
export const bobine = (c: string, sombre: string): string => R(-20, -46, 40, 46, c, 5) + [0, 1, 2, 3, 4].map((i) => L(`M-19 ${-38 + i * 8}L19 ${-41 + i * 8}`, sombre, 2.6, 0.6)).join("") + R(-27, -54, 54, 12, "#D9986A", 5) + R(-27, -4, 54, 12, "#D9986A", 5);
export const bouton = (c: string): string => C(0, 0, 14, c) + C(0, 0, 9.5, "none", `stroke="#241555" stroke-opacity=".35" stroke-width="2.5"`) + [[-3.6, -3.6], [3.6, -3.6], [-3.6, 3.6], [3.6, 3.6]].map(([x, y]) => C(x, y, 2, "#241555")).join("");
export const cle = (): string => `<g fill="none" stroke="#C98B3C" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"><circle cx="-30" cy="0" r="17"/><path d="M-12 0H52M36 0V16M50 0V20"/></g>` + L("M-40 -8a14 14 0 0 1 12 -8", "#FFE3B0", 4);
export const craie = (): string => P("M-34 7L-30 -9H26L34 5L28 12H-30Z", "#F7F1FC", 'stroke="#C9BBE0" stroke-width="3"') + L("M-24 -3H22", "#FFFFFF", 4);
/** Les ciseaux du tailleur ; `a` : l'ouverture en degrés. */
export const ciseaux = (a: number): string => [1, -1].map((k) => `<g transform="rotate(${n1((k * a) / 2)})"><path d="M0 -5L118 ${k > 0 ? -2 : -8}L120 0L0 7Z" fill="${k > 0 ? "#CFC8DD" : "#A79FC2"}" stroke="#6E6590" stroke-width="2.5"/><path d="M2 ${k * 2}C-22 ${k * 6} -34 ${k * 12} -44 ${k * 22}" fill="none" stroke="#C75C6E" stroke-width="13" stroke-linecap="round"/><ellipse cx="-64" cy="${k * 32}" rx="26" ry="18" fill="none" stroke="#C75C6E" stroke-width="12" transform="rotate(${k * -28} -64 ${k * 32})"/></g>`).join("") + C(0, 0, 6, "#4B3A80");

/**
 * La lettre, pliée et cousue de trois points violets. `coupes` : combien de points sont coupés (0 à 3).
 * On ne lit rien dessus : de l'autre côté du papier, on devine à peine l'encre.
 */
export const lettrePliee = (coupes = 0): string => {
  let s = P("M-92 -58L90 -62L94 56L-88 62Z", "#F6E6CB", 'stroke="#CBAF84" stroke-width="4" stroke-linejoin="round"') + P("M-92 -58L90 -62L92 -4Q0 18 -90 4Z", "#FFF3DD", 'stroke="#CBAF84" stroke-width="3" stroke-linejoin="round"') + L("M-70 -40h28M-30 -43h52M36 -45h30", "#B79A72", 3, 0.25);
  [-46, 2, 50].forEach((x, i) => { s += i < coupes ? L(`M${x - 13} -4q-6 -10 -2 -20M${x + 13} 12q8 8 2 18`, "#7A3FE0", 5) : L(`M${x - 13} -7L${x + 13} 15`, "#7A3FE0", 7) + L(`M${x - 11} -8L${x + 11} 11`, "#B493FF", 2.4); });
  return s;
};
/** La lettre ouverte, vue de loin : des lignes d'écriture, jamais lisibles. */
export const lettreOuverte = (l = 190, h = 236): string => {
  let s = P(`M${-l / 2} ${-h / 2}L${l / 2} ${-h / 2 - 5}L${l / 2 + 4} ${h / 2}L${-l / 2 + 3} ${h / 2 + 5}Z`, "#FFF3DD", 'stroke="#CBAF84" stroke-width="4" stroke-linejoin="round"') + L(`M${-l / 2 + 4} 0Q0 7 ${l / 2} -2`, "#DCC49C", 4);
  for (let i = 0; i < 6; i++) { const y = -h / 2 + 34 + i * ((h - 58) / 5); let x = l / 2 - 20, d = ""; const fin = -l / 2 + 22 + hasard(i, 5) * 40; while (x > fin) { const w = 12 + hasard(i * 9 + x, 2) * 22; d += `M${n1(x)} ${n1(y)}q${n1(-w / 2)} ${n1(8 + hasard(x, 7) * 8)} ${n1(-w)} ${n1(-2 + hasard(x, 4) * 4)}`; if (hasard(x, 9) > 0.5) d += `M${n1(x - w / 2)} ${n1(y + (hasard(x, 3) > 0.5 ? 17 : -9))}h.1`; x -= w + 7; } s += L(d, "#4A3560", 4.6, 0.8); }
  return s;
};

/** La valise de papa, en carton bouilli, fermée à clé, en haut du placard. */
export const valise = (): string => R(-190, -152, 380, 152, "#8A4B3A", 18, 'stroke="#54281F" stroke-width="6"') + R(-190, -104, 380, 12, "#6E382B") + [-130, 104].map((x) => R(x, -152, 26, 152, "#6E382B")).join("") + `<path d="M-46 -152v-16q0 -14 14 -14h64q14 0 14 14v16" fill="none" stroke="#54281F" stroke-width="12"/>` + R(-20, -118, 40, 34, "#D9A85B", 6, 'stroke="#8A6128" stroke-width="4"') + C(0, -104, 5, "#54281F") + R(-2.5, -104, 5, 12, "#54281F") + [[-190, -152], [160, -152], [-190, -30], [160, -30]].map(([x, y]) => R(x, y, 30, 30, "#B06B50", 8)).join("");
/** Les chaussures blanches de farine, devant la porte de celui qui dort. */
export const chaussures = (): string => [[-46, 0], [40, 6]].map(([x, y]) => `<g transform="translate(${x} ${y})">` + P("M-40 -2C-46 -34 -30 -50 -8 -50L10 -48C18 -30 34 -24 50 -20C62 -16 62 -2 56 0H-34Z", "#5A4A86", 'stroke="#2A1650" stroke-width="5" stroke-linejoin="round"') + P("M-42 -8H58Q60 6 48 6H-32Q-42 6 -42 -8Z", "#F7F1FC", 'stroke="#2A1650" stroke-width="4"') + L("M6 -40l16 -8M14 -32l17 -7", "#EDE3FA", 5) + [[-24, -30, 9], [-10, -20, 6], [26, -14, 8], [40, -10, 5], [2, -36, 5]].map(([a, b, r]) => C(a, b, r, "#FFF8EC", 'opacity=".85"')).join("") + "</g>").join("") + [[-96, 8, 5], [-78, 13, 3], [84, 12, 4], [104, 8, 6], [8, 14, 4]].map(([a, b, r]) => C(a, b, r, "#FFF8EC", 'opacity=".7"')).join("");
export const chaise = (dos = true): string => (dos ? R(-92, -610, 26, 610, "#8A5433", 9) + R(66, -610, 26, 610, "#8A5433", 9) + `<path d="M-80 -390V-520A80 80 0 0 1 80 -520V-390Z" fill="#A66B42" stroke="#6E4125" stroke-width="8"/><path d="M-40 -404V-512A40 40 0 0 1 40 -512V-404" fill="none" stroke="#8A5433" stroke-width="10"/>` : "") + R(-104, -250, 208, 30, "#B4774A", 10) + R(-92, -226, 24, 226, "#8A5433", 7) + R(68, -226, 24, 226, "#8A5433", 7);
/** Le plat de Khadija : des oignons. Toujours des oignons. */
export const oignon = (k = 1): string => `<g transform="scale(${k})">` + P("M0 -46C-8 -34 -34 -26 -34 2C-34 24 -16 32 0 32C16 32 34 24 34 2C34 -26 8 -34 0 -46Z", "#C27AA0", 'stroke="#8A4268" stroke-width="4"') + L("M-14 -20C-24 -4 -22 16 -12 28M0 -34C-4 -10 -4 12 0 30M14 -20C24 -4 22 16 12 28", "#8A4268", 3, 0.6) + L("M0 -44q-4 -10 4 -16", "#8A6128", 5) + "</g>";
export const cuillere = (l = 190): string => L(`M-6 0L${l} 0`, "#B9783A", 15) + `<ellipse cx="${l + 26}" cy="0" rx="42" ry="28" fill="#E0A65A" stroke="#B9783A" stroke-width="6"/><ellipse cx="${l + 28}" cy="-2" rx="27" ry="16" fill="#C98B3C" opacity=".6"/>`;
/** La carte de la maîtresse : une seule lettre, très grande (le texte arabe se pose par-dessus, avec la vraie police). */
export const carte = (l = 210, h = 250): string => R(-l / 2, -h, l, h, "#FFFFFF", 14, 'stroke="#C9A3F2" stroke-width="7"');

// ─────────── Monsieur, le chat : un smoking, des yeux à demi fermés, et un avis sur tout ───────────
export type EtatChat = { x: number; y: number; k: number; miroir: number; lacet: number; tangage: number; roulis: number; /** 0 fermés, 0,5 blasé, 1 ouverts. */ yeux: number; rx: number; ry: number; oreilles: number; queue: number; t: number; assis: number; patte: number };
export const CHAT: EtatChat = { x: 0, y: 0, k: 1, miroir: 1, lacet: 0, tangage: 0, roulis: 0, yeux: 0.45, rx: 0, ry: 0, oreilles: 0, queue: 0, t: 0, assis: 0, patte: 0 };
const NOIR = "#2A2145", OMBRE = "#191230", CLAIR = "#463A70", BLANC = "#FBF7FF";
export const chat = (e: EtatChat): string => {
  const s0 = Math.sin(e.t * 1.7) * 1.6, a = e.assis, hTete = mix(-132, -214, a), xTete = mix(-104, -66, a), q = e.queue + Math.sin(e.t * 1.3) * 8;
  const corps = a < 0.5
    ? `M-150 0C-176 -52 -150 -112 -86 -118C-20 ${-134 + s0} 78 ${-136 + s0} 122 -96C160 -60 156 -14 138 0Z`
    : `M-108 0C-124 -40 -118 -120 -86 -156C-58 -184 -24 ${-172 + s0} 6 -130C48 -76 84 -52 80 0Z`;
  const queue = a < 0.5 ? L(`M128 -30C178 -26 ${n1(196 + q * 0.4)} 10 ${n1(180 + q)} 62C${n1(176 + q)} 78 ${n1(170 + q * 1.5)} 88 ${n1(158 + q * 1.8)} 96`, OMBRE, 34) + L(`M128 -30C178 -26 ${n1(196 + q * 0.4)} 10 ${n1(180 + q)} 62C${n1(176 + q)} 78 ${n1(170 + q * 1.5)} 88 ${n1(158 + q * 1.8)} 96`, NOIR, 26) : L(`M66 -12C130 -8 ${n1(150 + q)} -52 ${n1(126 + q * 1.4)} -86`, OMBRE, 32) + L(`M66 -12C130 -8 ${n1(150 + q)} -52 ${n1(126 + q * 1.4)} -86`, NOIR, 24);
  let s = `<g transform="translate(${n1(e.x)} ${n1(e.y)}) scale(${n1(e.k * e.miroir * 1000) / 1000} ${n1(e.k * 1000) / 1000})">${queue}` + P(corps, NOIR, `stroke="${OMBRE}" stroke-width="6" stroke-linejoin="round"`) + L(a < 0.5 ? "M40 -116C84 -110 118 -84 126 -50" : "M-20 -150C20 -120 44 -80 54 -44", CLAIR, 7, 0.55);
  s += a < 0.5 ? P("M-150 -6C-160 -44 -146 -78 -112 -84C-84 -84 -72 -44 -78 -6Z", BLANC) + P("M-146 0q-2 -26 24 -26q26 0 26 26ZM-92 0q-2 -24 22 -24q24 0 24 24Z", BLANC, `stroke="${OMBRE}" stroke-width="4"`) : P("M-104 -30C-112 -80 -98 -132 -70 -138C-44 -130 -36 -70 -46 -20Z", BLANC) + [[-96, 0], [-44, e.patte * -46]].map(([x, y]) => P(`M${x - 24} ${y}q-2 -28 24 -28q26 0 24 28Z`, BLANC, `stroke="${OMBRE}" stroke-width="4"`)).join("");
  // La tête : large, plate, des oreilles qui disent tout.
  const lx = borne(e.lacet, -1, 1) * 20, ty = borne(e.tangage, -1, 1) * 11, or = e.oreilles * 22;
  const T: Pt[] = [{ x: -78, y: 6 }, { x: -70, y: -40 }, { x: -34, y: -60 }, { x: 34, y: -60 }, { x: 70, y: -40 }, { x: 78, y: 6 }, { x: 48, y: 44 }, { x: 0, y: 54 }, { x: -48, y: 44 }];
  const oreille = (c: number) => { const r = c * or; return `<g transform="rotate(${n1(r)} ${c * 48} -40)"><path d="M${c * 24} -52L${c * 60} -104Q${c * 68} -106 ${c * 70} -96L${c * 76} -24Z" fill="${NOIR}" stroke="${OMBRE}" stroke-width="6" stroke-linejoin="round"/><path d="M${c * 38} -56L${c * 60} -88L${c * 66} -38Z" fill="#8C5A86"/></g>`; };
  const oeil = (c: number) => { const o = borne(e.yeux, 0, 1.25), x = c * 32 + lx, y = -10 + ty, l = 20, hh = 15 * Math.min(1.2, 0.5 + o * 0.6), haut = -hh + (1 - Math.min(1, o)) * hh * 2 * 0.86, id = `ch${c > 0 ? 1 : 0}${n1(e.x)}${n1(e.t)}`.replace(/[^a-z0-9]/gi, "");
    if (o < 0.08) return L(`M${x - l} ${y}q${l} 9 ${l * 2} 0`, "#FFC477", 4);
    const f = `M${x - l} ${y}Q${x} ${n1(y + haut * 1.35)} ${x + l} ${y}Q${x} ${n1(y + hh * 1.5)} ${x - l} ${y}Z`;
    return `<clipPath id="${id}"><path d="${f}"/></clipPath><path d="${f}" fill="#FFB84D"/><g clip-path="url(#${id})"><ellipse cx="${n1(x + e.rx * 8)}" cy="${n1(y + 1 + e.ry * 5)}" rx="${n1(5 + Math.max(0, o - 0.7) * 11)}" ry="13" fill="#140C22"/><circle cx="${n1(x + e.rx * 8 - 5)}" cy="${n1(y - 5)}" r="3.4" fill="#FFF"/></g>` + L(`M${x - l - 2} ${y}Q${x} ${n1(y + haut * 1.4)} ${x + l + 2} ${y}`, OMBRE, 6); };
  s += `<g transform="translate(${n1(xTete)} ${n1(hTete + s0)}) rotate(${n1(e.roulis)})">${oreille(-1)}${oreille(1)}` + P(courbe(T, true), NOIR, `stroke="${OMBRE}" stroke-width="6"`) + P(`M${n1(-44 + lx)} ${n1(24 + ty)}C${n1(-40 + lx)} ${n1(2 + ty)} ${n1(-14 + lx)} ${n1(4 + ty)} ${n1(-4 + lx)} ${n1(-30 + ty)}Q${n1(lx)} ${n1(-40 + ty)} ${n1(4 + lx)} ${n1(-30 + ty)}C${n1(14 + lx)} ${n1(4 + ty)} ${n1(40 + lx)} ${n1(2 + ty)} ${n1(44 + lx)} ${n1(24 + ty)}C${n1(36 + lx)} ${n1(50 + ty * 0.4)} ${n1(-36 + lx)} ${n1(50 + ty * 0.4)} ${n1(-44 + lx)} ${n1(24 + ty)}Z`, BLANC)
    + oeil(-1) + oeil(1) + P(`M${n1(-9 + lx * 1.2)} ${n1(11 + ty)}h18l-9 10Z`, "#D98BA8") + L(`M${n1(lx * 1.2)} ${n1(21 + ty)}v6M${n1(-15 + lx * 1.2)} ${n1(30 + ty)}q8 6 15 -3q8 9 15 3`, "#5A4A72", 4) + [-1, 1].map((c) => L(`M${n1(c * 30 + lx)} ${n1(20 + ty)}l${c * 46} -6M${n1(c * 30 + lx)} ${n1(28 + ty)}l${c * 46} 6`, "#FFFFFF", 2.6, 0.75)).join("") + "</g>";
  return s + "</g>";
};

/** La pantoufle qui tourne dans l'air, vue de dessus puis de dessous : `tour` en degrés autour de sa largeur. Longue d'environ 300 unités, pointe en haut. */
export const pantoufleVole = (tour: number): string => {
  const c = Math.cos((tour * Math.PI) / 180), s = Math.sin((tour * Math.PI) / 180), ky = Math.max(0.3, Math.abs(c)), ep = 34 * Math.abs(s);
  const forme = "M0 -152C52 -152 74 -108 70 -58C67 -18 54 6 55 46C57 96 40 150 0 150C-40 150 -57 96 -55 46C-54 6 -67 -18 -70 -58C-74 -108 -52 -152 0 -152Z";
  const tranche = `<g transform="translate(0 ${n1(ep * 0.5)}) scale(1 ${n1(ky * 100) / 100})">${P(forme, "#2C1552", 'stroke="#1D0D3A" stroke-width="8"')}</g>`;
  const dessus = P(forme, "#5B3FA8", 'stroke="#2C1552" stroke-width="7"') + P("M0 -112C30 -112 46 -86 44 -50C42 -18 34 8 35 46C36 84 24 124 0 124C-24 124 -36 84 -35 46C-34 8 -42 -18 -44 -50C-46 -86 -30 -112 0 -112Z", "#E9DBFF")
    + P("M-73 -46C-78 -112 -54 -160 0 -160C54 -160 78 -112 73 -46C70 -14 40 -2 0 -2C-40 -2 -70 -14 -73 -46Z", "#8652E6", 'stroke="#4E2983" stroke-width="7"') + L("M-66 -26C-40 -6 40 -6 66 -26", "#DCCAFD", 15) + L("M-44 -126C-28 -142 -10 -146 8 -146", "#B892FF", 11, 0.9) + C(0, -72, 36, "#FFF3E0", 'stroke="#D9C3A8" stroke-width="5"') + [[-13, -84, 11], [12, -80, 9], [-2, -58, 12]].map(([x, y, r]) => C(x, y, r, "#FFFFFF", 'opacity=".9"')).join("");
  const semelle = P(forme, "#3D2070", 'stroke="#1D0D3A" stroke-width="7"') + P("M0 -132C40 -132 56 -98 52 -56C49 -18 39 6 40 44C41 88 28 130 0 130C-28 130 -41 88 -40 44C-39 6 -49 -18 -52 -56C-56 -98 -40 -132 0 -132Z", "#523091") + [-104, -80, -56, -32, 60, 84, 106].map((y) => L(`M${-34 + Math.abs(y) * 0.06} ${y}Q0 ${y + 13} ${34 - Math.abs(y) * 0.06} ${y}`, "#2C1552", 8)).join("");
  return tranche + `<g transform="translate(0 ${n1(-ep * 0.5)}) scale(1 ${n1(ky * 100) / 100})">${c >= 0 ? dessus : semelle}</g>`;
};
export const couteau = (): string => P("M8 -9L128 -7C120 8 96 15 60 15L8 13Z", "#D6D0E4", 'stroke="#6E6590" stroke-width="3" stroke-linejoin="round"') + P("M-58 -9Q-62 2 -56 13H12V-11H-50Z", "#5A2036", 'stroke="#3A1022" stroke-width="3" stroke-linejoin="round"') + C(-38, 1, 3, "#D6D0E4") + C(-14, 1, 3, "#D6D0E4");
export const planche = (): string => R(-190, -22, 380, 24, "#C98B52", 9, 'stroke="#8A5433" stroke-width="4"') + L("M-160 -12H120", "#E3B27C", 4, 0.7);
/** Des rondelles d'oignon, `n` déjà coupées. */
export const rondelles = (n: number): string => Array.from({ length: n }, (_, i) => `<ellipse cx="${-70 + i * 21}" cy="${-33 - (i % 2) * 3}" rx="21" ry="12" fill="#F3D9E8" stroke="#C27AA0" stroke-width="4" transform="rotate(${(i % 3) * 7 - 7} ${-70 + i * 21} -33)"/>`).join("");
/** La pantoufle tenue par le talon, comme une raquette : pour `tientG` / `tientD` (repère de la main, pouce vers le haut). */
export const pantoufleEnMain = (): string => `<g transform="translate(32 -66) rotate(7) scale(.52)">${pantoufleVole(0)}</g>`;

/**
 * La lettre dépliée, vue de dos (celui qui la lit nous la cache). Deux points coupés, le troisième tient encore le bas replié.
 * On devine l'encre à travers le papier : de gros mots, un par ligne, jamais lisibles.
 */
export const lettreDos = (l = 176, h = 236): string => {
  const p = h * 0.3, y0 = -h / 2, y1 = h / 2;
  let s = P(`M${-l / 2} ${y0 + 3}L${l / 2} ${y0 - 3}L${l / 2 + 3} ${y1}L${-l / 2 + 2} ${y1 + 3}Z`, "#FFF1D8", 'stroke="#CBAF84" stroke-width="4" stroke-linejoin="round"') + P(`M${-l / 2 + 1} ${y1 - p}L${l / 2 + 2} ${y1 - p - 4}L${l / 2 + 3} ${y1}L${-l / 2 + 2} ${y1 + 3}Z`, "#EFDCBB", 'opacity=".75"') + L(`M${-l / 2 + 3} ${y1 - p}L${l / 2} ${y1 - p - 4}M${-l / 2 + 3} ${y0 + h * 0.34}Q0 ${y0 + h * 0.36} ${l / 2 - 2} ${y0 + h * 0.33}`, "#D3B98F", 3.4, 0.9);
  for (let i = 0; i < 4; i++) { const y = y0 + 34 + i * ((h - p - 46) / 4), w = 50 + hasard(i, 11) * 46; let x = -w / 2 + (hasard(i, 3) - 0.5) * 16, d = ""; const fin = x + w; while (x < fin) { const q = 16 + hasard(i * 7 + x, 2) * 16; d += `M${n1(x)} ${n1(y)}q${n1(q / 2)} ${n1(9 + hasard(x, 7) * 9)} ${n1(q)} ${n1(-3 + hasard(x, 4) * 5)}`; if (hasard(x, 9) > 0.45) d += `M${n1(x + q / 2)} ${n1(y + (hasard(x, 3) > 0.5 ? 20 : -11))}h.1`; x += q + 5; } s += L(d, "#7C6590", 6, 0.26); }
  [-46, 2].forEach((x) => { s += L(`M${x - 6} ${n1(y1 - p - 14)}q-5 -8 0 -15M${x + 7} ${n1(y1 - p + 10)}q6 7 1 15`, "#7A3FE0", 4.4, 0.85); });
  return s + L(`M34 ${n1(y1 - p - 12)}L62 ${n1(y1 - p + 12)}`, "#7A3FE0", 8) + L(`M36 ${n1(y1 - p - 12)}L59 ${n1(y1 - p + 8)}`, "#B493FF", 2.6);
};

// ─────────── Le frigo, vu de dedans ───────────
/** La brique de lait, tenue par le milieu ; (0, 0) au centre. Une vache étonnée, et le mot. */
export const brique = (): string => P("M-58 -74L58 -74L58 92L-58 92Z", "#F7F1FC", 'stroke="#8D6FD2" stroke-width="6" stroke-linejoin="round"') + P("M-58 -74L-40 -118H40L58 -74Z", "#D9CBF5", 'stroke="#8D6FD2" stroke-width="6" stroke-linejoin="round"') + R(-42, -138, 84, 22, "#8652E6", 5, 'stroke="#4E2983" stroke-width="5"') + R(-58, -60, 116, 54, "#8652E6")
  + `<text x="0" y="-19" font-family="'DM Sans',sans-serif" font-weight="800" font-size="42" text-anchor="middle" fill="#FFFFFF">LAIT</text>`
  + P("M-26 26C-46 14 -48 34 -30 40C-28 66 -14 80 0 80C14 80 28 66 30 40C48 34 46 14 26 26C16 16 -16 16 -26 26Z", "#FFFFFF", 'stroke="#241555" stroke-width="4"') + P("M4 20C18 16 30 24 30 40C20 46 8 40 4 20Z", "#241555") + `<ellipse cx="0" cy="66" rx="19" ry="12" fill="#F2B8C6" stroke="#241555" stroke-width="3"/>` + C(-7, 66, 2.6, "#241555") + C(7, 66, 2.6, "#241555") + C(-13, 42, 4.4, "#241555") + C(15, 40, 4.4, "#FFFFFF") + C(15, 40, 2.6, "#241555");
/** Le bord du frigo, tout près de l'objectif : les parois, la grille du haut, l'étagère du bas et ce qu'on y range. Repère de l'écran (1 080 × 1 920). */
export const dansLeFrigo = (): string => {
  let s = P("M0 0H1080V1920H0ZM84 150Q84 120 114 120H966Q996 120 996 150V1800H84Z", "#DCE6F7", 'fill-rule="evenodd"') + P("M0 0H84V1920H0Z", "#C3D0EA") + P("M996 0H1080V1920H996Z", "#B4C3E2") + L("M84 150V1790M996 150V1790", "#98A9CF", 7, 0.7);
  s += [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((i) => L(`M${126 + i * 92} 0V112`, "#A9BADD", 12)).join("") + R(0, 100, 1080, 26, "#EEF4FF") + R(372, 126, 336, 44, "#FFFFFF", 22, 'opacity=".95"');
  s += R(0, 1786, 1080, 34, "#F4F8FF") + R(0, 1820, 1080, 100, "#A9BADD") + L("M0 1824H1080", "#7F93C2", 8, 0.6) + `<g transform="translate(0 234)">`;
  // Un bocal, des œufs, un citron, un reste.
  s += R(14, 1330, 178, 226, "#F7F1FC", 26, 'opacity=".9"') + R(28, 1396, 150, 146, "#C75C6E", 18) + R(6, 1296, 194, 50, "#8E5A34", 14);
  s += [0, 1, 2].map((i) => `<ellipse cx="${272 + i * 74}" cy="1506" rx="36" ry="46" fill="${i === 1 ? "#F3DCC6" : "#FBEBDD"}" stroke="#D9B79A" stroke-width="4"/>`).join("") + P("M222 1512H434L420 1556H236Z", "#8D63CE", 'stroke="#5A3A97" stroke-width="5"');
  s += `<ellipse cx="820" cy="1506" rx="58" ry="46" fill="#FFD25E" stroke="#C98B3C" stroke-width="5"/>` + P("M878 1506q16 -6 20 4q-8 10 -20 8Z", "#FFD25E", 'stroke="#C98B3C" stroke-width="5"') + R(926, 1392, 150, 164, "#6F5BC4", 20, 'stroke="#43278E" stroke-width="6"') + R(916, 1366, 170, 40, "#F7F1FC", 12, 'stroke="#43278E" stroke-width="6"');
  return s + "</g>";
};
/** Le verre de thé de Bilal, tenu par le bord ; (0, 0) au milieu. */
export const verreThe = (): string => P("M-25 -38C-21 -10 -21 14 -17 34Q0 42 17 34C21 14 21 -10 25 -38Z", "#FFFFFF", 'opacity=".5"') + P("M-22 -16C-20 0 -20 18 -16 32Q0 39 16 32C20 18 20 0 22 -16Q0 -10 -22 -16Z", "#C9743F") + `<ellipse cx="0" cy="-16" rx="22" ry="5.5" fill="#E29A63"/>` + L("M-25 -38C-21 -10 -21 14 -17 34Q0 42 17 34C21 14 21 -10 25 -38", "#8D6FD2", 4.4) + `<ellipse cx="0" cy="-38" rx="25" ry="6" fill="none" stroke="#8D6FD2" stroke-width="4.4"/>` + L("M-14 -28C-12 -8 -12 8 -10 22", "#FFFFFF", 4, 0.8);
/** Le carnet du tailleur (il y dessinait ses clients), et son mètre ruban déroulé. */
export const carnet = (): string => R(-58, -40, 116, 80, "#5A2036", 8, 'stroke="#3A1024" stroke-width="5"') + R(-46, -34, 98, 68, "#8E3752", 5) + R(30, -40, 12, 80, "#FFB45E") + C(-10, -6, 13, "none", 'stroke="#FFD79A" stroke-width="4.5"') + L("M-32 22Q-10 2 12 22", "#FFD79A", 4.5);
export const metre = (): string => { const c = courbeRuban; return L(c, "#B9783A", 25) + L(c, "#FFD25E", 18) + `<path d="${c}" fill="none" stroke="#7E3F1C" stroke-width="9" stroke-dasharray="2.5 11"/>`; };
const courbeRuban = "M-120 20C-80 -30 -30 -20 -20 10C-10 44 40 40 46 6C52 -30 100 -30 124 10";
