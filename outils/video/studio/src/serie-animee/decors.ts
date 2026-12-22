/**
 * Mini-série animée : les décors. La cuisine de Khadija, dessinée sans lumière : la lumière (lampe, nuit, aube) se pose par-dessus (`lumiere.ts`).
 * Repère : le sol au pied du mur est en y = 0, le milieu de la table en x = 0 ; le haut est négatif.
 */
import { hasard, n1 } from "./maths";

const R = (x: number, y: number, w: number, h: number, f: string, r = 0, plus = "") => `<rect x="${n1(x)}" y="${n1(y)}" width="${n1(w)}" height="${n1(h)}" rx="${r}" fill="${f}" ${plus}/>`;
const P = (d: string, f: string, plus = "") => `<path d="${d}" fill="${f}" ${plus}/>`;
const L = (d: string, c: string, e = 4, o = 1) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round" opacity="${o}"/>`;
const C = (x: number, y: number, r: number, f: string, plus = "") => `<circle cx="${n1(x)}" cy="${n1(y)}" r="${n1(r)}" fill="${f}" ${plus}/>`;
/** L'arche, la forme de la maison : une porte arrondie. */
const arche = (x: number, y: number, w: number, h: number) => `M${n1(x)} ${n1(y + h)}V${n1(y + w / 2)}A${n1(w / 2)} ${n1(w / 2)} 0 0 1 ${n1(x + w)} ${n1(y + w / 2)}V${n1(y + h)}Z`;

export const CUISINE = { x: -1560, y: -2300, l: 3760, h: 3100, plafond: -2300 };

const fenetre = () => {
  const x = -1330, y = -1520, w = 520, h = 760;
  let s = R(x - 26, y - 26, w + 52, h + 60, "#B99BE0", 14) + R(x, y, w, h, "#251458");
  // La rue, le soir : les immeubles d'en face, quelques fenêtres allumées, un réverbère.
  s += `<clipPath id="fen"><rect x="${x}" y="${y}" width="${w}" height="${h}"/></clipPath><g clip-path="url(#fen)"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#ciel)"/>`;
  [[0, 330, 150, "#2C1A63"], [140, 240, 130, "#35206F"], [262, 380, 140, "#2A185E"], [392, 290, 150, "#372274"]].forEach(([dx, dy, lw, c], j) => {
    s += R(x + Number(dx), y + Number(dy), Number(lw), 700, String(c));
    for (let a = 0; a < 3; a++) for (let b = 0; b < 6; b++) { const v = hasard(a * 7 + b * 13 + j * 29, 3.3); if (v > 0.46) s += R(x + Number(dx) + 18 + a * 42, y + Number(dy) + 26 + b * 58, 24, 32, v > 0.72 ? "#FFC477" : "#6D4FB8", 3); }
  });
  s += R(x + 236, y + 470, 9, 320, "#150B3A") + L(`M${x + 240} ${y + 472}q2 -34 34 -34`, "#150B3A", 9) + C(x + 280, y + 446, 13, "#FFE3B0") + C(x + 280, y + 446, 74, "url(#halo)");
  s += `</g>` + R(x + w / 2 - 9, y, 18, h, "#CBB2EE") + R(x, y + h * 0.42, w, 16, "#CBB2EE");
  s += R(x - 48, y + h + 18, w + 96, 34, "#D6C1F2", 8) + R(x - 48, y + h + 46, w + 96, 12, "#8E6CC8", 6, 'opacity=".6"');
  // Une plante grasse et un petit poste de radio éteint sur le rebord.
  s += P(`M${x + 54} ${y + h + 20}l10 -62h66l10 62Z`, "#C9743F") + [-34, -12, 12, 34].map((a, i) => P(`M${x + 97} ${y + h - 40}q${a - 14} ${-60 - (i % 2) * 26} ${a} ${-116 - (i % 2) * 22}q${16} ${50} ${-a + 6} ${116 + (i % 2) * 22}Z`, i % 2 ? "#6F5BC4" : "#8A78DA")).join("");
  // Les rideaux, en pagne.
  const rideau = (c: number) => { const x0 = c < 0 ? x - 96 : x + w + 96, d = c < 0 ? 1 : -1; const o = `M${x0} ${y - 74}H${x0 + d * 196}C${x0 + d * 176} ${y + 260} ${x0 + d * 150} ${y + 420} ${x0 + d * 58} ${y + 520}C${x0 + d * 78} ${y + 660} ${x0 + d * 84} ${y + 760} ${x0 + d * 92} ${y + h + 30}H${x0}Z`; return P(o, "#C75C6E") + `<path d="${o}" fill="url(#pagne)"/>` + [40, 86, 132].map((q) => L(`M${x0 + d * q} ${y - 60}C${x0 + d * (q - 4)} ${y + 240} ${x0 + d * (q * 0.7)} ${y + 420} ${x0 + d * (q * 0.34 + 10)} ${y + 516}`, "#8E3752", 5, 0.55)).join("") + L(`M${x0} ${y + 516}Q${x0 + d * 40} ${y + 540} ${x0 + d * 72} ${y + 512}`, "#FFB45E", 14); };
  s += R(x - 120, y - 92, w + 240, 18, "#7A4B2B", 9) + C(x - 122, y - 83, 17, "#7A4B2B") + C(x + w + 122, y - 83, 17, "#7A4B2B") + rideau(-1) + rideau(1);
  return s;
};
const frigo = () => {
  const x = -690, w = 420, h = 1210, y = -h - 20;
  let s = R(x + 24, -26, 50, 26, "#4A3A78") + R(x + w - 74, -26, 50, 26, "#4A3A78") + R(x, y, w, h, "#EFE8F8", 34) + R(x + w - 46, y + 10, 40, h - 20, "#CFC0E6", 22) + R(x, y + 350, w, 9, "#BBA8DA") + R(x + 26, y + 210, 18, 110, "#A994CE", 9) + R(x + 26, y + 392, 18, 190, "#A994CE", 9);
  // Les aimants, un dessin d'enfant, une liste.
  s += R(x + 110, y + 62, 172, 214, "#FFFFFF", 4, 'transform="rotate(-3 -480 -1060)"') + `<g transform="rotate(-3 ${x + 196} ${y + 170})">` + C(x + 168, y + 150, 26, "#FFB45E") + C(x + 226, y + 156, 21, "#50279B") + L(`M${x + 168} ${y + 176}v46M${x + 226} ${y + 178}v42M${x + 150} ${y + 196}h36M${x + 208} ${y + 196}h36`, "#50279B", 6) + L(`M${x + 130} ${y + 232}h134`, "#C75C6E", 6) + `</g>` + C(x + 196, y + 60, 12, "#C75C6E");
  s += R(x + 312, y + 90, 62, 150, "#FFE9C9", 3, `transform="rotate(4 ${x + 340} ${y + 160})"`) + [0, 1, 2, 3, 4].map((i) => L(`M${x + 322} ${y + 116 + i * 24}h${40 - (i % 3) * 8}`, "#B58A5A", 4, 0.8)).join("") + C(x + 342, y + 92, 9, "#8652E6");
  [["#C75C6E", 128, 430], ["#8652E6", 190, 470], ["#FFB45E", 250, 424], ["#6F5BC4", 312, 480], ["#C75C6E", 220, 540], ["#50279B", 300, 560]].forEach(([c, dx, dy]) => { s += R(x + Number(dx), y + Number(dy), 34, 34, String(c), 9, `transform="rotate(${(Number(dx) % 17) - 8} ${x + Number(dx) + 17} ${y + Number(dy) + 17})"`); });
  // Dessus : une cuvette et un panier.
  s += P(`M${x + 60} ${y - 6}q8 -92 40 -96h190q32 4 40 96Z`, "#C9743F") + L(`M${x + 72} ${y - 58}h246M${x + 66} ${y - 30}h258`, "#9C5428", 6, 0.6) + R(x + 70, y - 116, 250, 24, "#DB8A52", 12);
  return s;
};
const plan = () => {
  const x = -230, w = 700, h = 520;
  let s = "";
  // Le carrelage du mur, la crédence.
  s += R(x - 20, -1010, w + 40, 500, "#F4ECFB");
  for (let i = 0; i <= 9; i++) s += L(`M${x - 20 + i * 82} -1010V-510`, "#D6C3EC", 4);
  for (let j = 0; j <= 6; j++) s += L(`M${x - 20} ${-1010 + j * 82}H${x + w + 20}`, "#D6C3EC", 4);
  // Les meubles du bas.
  s += R(x, -h + 30, w, h - 60, "#8D63CE") + R(x + 10, -34, w - 20, 34, "#5A3A97") + R(x - 24, -h - 14, w + 48, 46, "#D9986A", 10) + R(x - 24, -h + 20, w + 48, 12, "#A9693F", 6);
  [[x + 24, 200], [x + 460, 216]].forEach(([a, b]) => { s += R(a, -h + 62, b, h - 120, "#9D75DB", 14) + `<path d="${arche(a + 34, -h + 104, b - 68, h - 200)}" fill="none" stroke="#7B52BE" stroke-width="7"/>` + C(a + b - 26, -h + 210, 11, "#FFD79A"); });
  // La cuisinière.
  s += R(x + 236, -h - 18, 214, h - 10, "#4B3A80", 12) + R(x + 258, -h + 130, 170, 216, "#2B1F55", 14) + R(x + 270, -h + 144, 146, 130, "#5B3B72", 8) + R(x + 262, -h + 98, 162, 14, "#C9B8E8", 7) + [0, 1, 2, 3].map((i) => C(x + 270 + i * 48, -h + 50, 15, "#EDE3FA") + L(`M${x + 270 + i * 48} ${-h + 50}v-10`, "#4B3A80", 4)).join("");
  // La marmite.
  s += P(`M${x + 262} ${-h - 24}v-96q0 -16 16 -16h134q16 0 16 16v96q0 26 -30 26h-106q-30 0 -30 -26Z`, "#B9B2CC") + P(`M${x + 390} ${-h - 24}v-112h22q16 0 16 16v96q0 26 -30 26h-20q12 -10 12 -26Z`, "#8F86AE") + R(x + 246, -h - 112, 22, 20, "#6E6590", 8) + R(x + 422, -h - 112, 22, 20, "#6E6590", 8) + P(`M${x + 256} ${-h - 134}q88 -46 178 0Z`, "#D6D0E4") + R(x + 330, -h - 176, 30, 22, "#6E6590", 9);
  // Bouilloire, bocaux, planche.
  s += P(`M${x + 58} ${-h - 14}q-20 -92 34 -120h50q54 28 34 120Z`, "#C75C6E") + L(`M${x + 78} ${-h - 130}q38 -70 78 0`, "#5A2036", 12) + P(`M${x + 172} ${-h - 70}l42 -44l12 12l-38 60Z`, "#C75C6E") + R(x + 96, -h - 148, 42, 18, "#5A2036", 8);
  [["#FFD79A", 500, 92], ["#C9743F", 572, 74], ["#E9D8F8", 636, 108]].forEach(([c, dx, hh]) => { s += R(x + Number(dx), -h - 14 - Number(hh), 54, Number(hh), "#F7F1FC", 10, 'opacity=".9"') + R(x + Number(dx) + 6, -h - 14 - Number(hh) * 0.62, 42, Number(hh) * 0.62 - 4, String(c), 7) + R(x + Number(dx) - 2, -h - 28 - Number(hh), 58, 20, "#8E5A34", 8); });
  // Les meubles du haut.
  s += R(x - 20, -1560, w + 40, 440, "#8D63CE", 12) + R(x - 20, -1134, w + 40, 18, "#5A3A97", 6);
  for (let i = 0; i < 3; i++) { const a = x + i * 236; s += R(a, -1536, 226, 390, "#9D75DB", 14) + `<path d="${arche(a + 36, -1500, 154, 316)}" fill="none" stroke="#7B52BE" stroke-width="7"/>` + C(a + (i === 2 ? 26 : 200), -1190, 11, "#FFD79A"); }
  // La hotte et les louches pendues.
  s += L(`M${x + 20} -1066H${x + 210}`, "#8E5A34", 8) + [40, 92, 146].map((dx, i) => L(`M${x + dx} -1064v${110 + (i % 2) * 26}`, i === 1 ? "#C98B3C" : "#A79FC2", 8) + (i === 1 ? `<ellipse cx="${x + dx}" cy="-920" rx="20" ry="30" fill="#C98B3C"/>` : C(x + dx, -946 + (i % 2) * 26, 22, "#A79FC2"))).join("");
  return s;
};
/** Le placard haut : c'est là-haut que tout se joue. Son dessus est en y = −1 290 : la boîte et la valise sont des objets à part. */
export const PLACARD = { x: 520, l: 440, y: -1290 };
const placard = () => {
  const { x, l: w, y } = PLACARD;
  return R(x - 12, y, w + 24, 26, "#B4774A", 8) + R(x, y + 20, w, -y - 20, "#A66B42") + R(x + 14, -30, w - 28, 30, "#6E4125")
    + [0, 1].map((i) => { const a = x + 20 + i * 206; return R(a, y + 48, 194, 690, "#BE8154", 12) + `<path d="${arche(a + 28, y + 86, 138, 610)}" fill="#E7C49C" opacity=".32"/><path d="${arche(a + 28, y + 86, 138, 610)}" fill="none" stroke="#8A5433" stroke-width="7"/>` + R(a, y + 762, 194, 436, "#BE8154", 12) + `<path d="${arche(a + 28, y + 796, 138, 368)}" fill="none" stroke="#8A5433" stroke-width="7"/>` + C(a + (i ? 20 : 174), y + 452, 12, "#FFD79A") + C(a + (i ? 20 : 174), y + 970, 12, "#FFD79A"); }).join("")
    + [x + 60, x + 118, x + 176].map((a, i) => R(a - 10, y + 250 + (i % 2) * 12, 40, 96 - (i % 2) * 12, ["#C75C6E", "#8652E6", "#FFB45E"][i], 6, 'opacity=".5"')).join("");
};
/** La porte de la chambre : fermée. Les chaussures blanches de farine devant. */
export const PORTE = { x: 1060, l: 400, h: 1230 };
const porte = () => {
  const { x, l: w, h } = PORTE;
  let s = R(x - 34, -h - 40, w + 68, h + 40, "#CBB2EE", 16) + R(x, -h, w, h, "#6B45B4", 8);
  s += `<path d="${arche(x + 54, -h + 80, w - 108, 640)}" fill="#7A54C4"/><path d="${arche(x + 54, -h + 80, w - 108, 640)}" fill="none" stroke="#4F2F92" stroke-width="8"/>` + R(x + 54, -h + 780, w - 108, 360, "#7A54C4", 12, 'stroke="#4F2F92" stroke-width="8"') + C(x + 48, -h * 0.47, 23, "#FFD79A") + C(x + 43, -h * 0.47 - 6, 7, "#FFF3DC") + R(x + 6, -13, w - 12, 13, "#22123F");
  return s;
};
/** Au bout du couloir : des manteaux, un parapluie, et la porte d'entrée qu'on devine. */
const entree = () => {
  const x = 1580;
  let s = R(x, -1010, 330, 26, "#8A5433", 10) + [30, 120, 210, 300].map((dx) => L(`M${x + dx} -990v30q0 16 16 16`, "#C98B3C", 9)).join("");
  s += P(`M${x + 12} -948Q${x + 44} -972 ${x + 78} -948C${x + 116} -900 ${x + 116} -560 ${x + 108} -430H${x - 22}C${x - 26} -560 ${x - 24} -900 ${x + 12} -948Z`, "#5B4A8E") + L(`M${x + 44} -930V-436M${x + 18} -640h22M${x + 52} -640h22`, "#413171", 6, 0.8);
  s += P(`M${x + 196} -948Q${x + 226} -970 ${x + 256} -948C${x + 290} -900 ${x + 286} -640 ${x + 280} -540H${x + 172}C${x + 168} -640 ${x + 164} -900 ${x + 196} -948Z`, "#C9743F") + L(`M${x + 226} -930V-546`, "#9C5428", 6, 0.8);
  s += L(`M${x + 318} -960V-500`, "#2C1A63", 11) + P(`M${x + 300} -900Q${x + 318} -930 ${x + 336} -900L${x + 330} -560H${x + 306}Z`, "#4B3A80") + L(`M${x + 318} -960q0 -34 26 -34`, "#8A5433", 12);
  s += R(x + 20, -96, 270, 96, "#A66B42", 10) + R(x + 36, -76, 238, 26, "#6E4125", 6) + R(x + 36, -40, 238, 26, "#6E4125", 6);
  s += R(x + 400, -1290, 420, 1290, "#CBB2EE", 14) + R(x + 432, -1250, 400, 1250, "#8A5433", 6);
  return s;
};
/** L'étagère du Coran : haute, à l'écart, dans son étui de tissu. Rien ne s'en approche. */
const etagere = () => {
  const x = -1200, y = -1880;
  return R(x, y, 300, 22, "#B4774A", 8) + P(`M${x + 40} ${y + 22}l22 52h-22ZM${x + 260} ${y + 22}l-22 52h22Z`, "#8A5433") + R(x + 84, y - 58, 132, 58, "#5B2C86", 10) + R(x + 84, y - 40, 132, 10, "#C9A3F2", 0, 'opacity=".7"') + L(`M${x + 150} ${y - 58}V${y}`, "#C9A3F2", 6, 0.7) + C(x + 150, y - 35, 10, "#E6CFFF");
};
export const defs = () => `<linearGradient id="ciel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1B0F4A"/><stop offset=".6" stop-color="#4A2B8E"/><stop offset="1" stop-color="#8A4FA0"/></linearGradient>
<radialGradient id="halo"><stop offset="0" stop-color="#FFDFA8" stop-opacity=".75"/><stop offset="1" stop-color="#FFDFA8" stop-opacity="0"/></radialGradient>
<pattern id="pagne" width="92" height="92" patternUnits="userSpaceOnUse"><path d="M20 66V38C20 18 56 18 56 38V66M30 66V42C30 32 46 32 46 42V66" fill="none" stroke="#FFD79A" stroke-width="6" stroke-linecap="round"/><circle cx="76" cy="22" r="8" fill="#50279B"/><circle cx="76" cy="72" r="5" fill="#FFB45E"/></pattern>
<pattern id="papier" width="150" height="150" patternUnits="userSpaceOnUse"><path d="M50 104V70C50 42 100 42 100 70V104" fill="none" stroke="#B79AE2" stroke-width="4" stroke-linecap="round" opacity=".45"/><circle cx="0" cy="0" r="6" fill="#B79AE2" opacity=".4"/><circle cx="150" cy="0" r="6" fill="#B79AE2" opacity=".4"/><circle cx="0" cy="150" r="6" fill="#B79AE2" opacity=".4"/><circle cx="150" cy="150" r="6" fill="#B79AE2" opacity=".4"/></pattern>`;

/** Le mur, le sol, les meubles fixes. */
export const cuisine = (): string => {
  const { x, y, l, h } = CUISINE;
  let s = `<defs>${defs()}</defs>` + R(x, y, l, -y, "#CDB3EE") + R(x, y, l, -y, "url(#papier)") + R(x, -330, l, 330, "#E8D9F7") + R(x, -338, l, 14, "#A585D6") + R(x, -40, l, 40, "#A585D6");
  // Le sol : des carreaux en légère perspective.
  s += R(x, 0, l, y + h, "#B893DE");
  const rang = [0, 60, 140, 246, 384, 560, 800];
  for (let j = 0; j < 6; j++) for (let i = -10; i <= 13; i++) { if ((i + j) % 2) continue; const f = (q: number, r: number) => q * (190 + r * 0.32); s += P(`M${f(i, rang[j])} ${rang[j]}H${f(i + 1, rang[j])}L${f(i + 1, rang[j + 1])} ${rang[j + 1]}H${f(i, rang[j + 1])}Z`, "#CFB2EC"); }
  s += fenetre() + etagere() + frigo() + plan() + placard() + porte() + entree();
  // Le tapis devant la porte et les ombres au pied des meubles.
  s += [[-690, 420], [-230, 700], [520, 440]].map(([a, b]) => `<ellipse cx="${a + b / 2}" cy="6" rx="${b * 0.56}" ry="17" fill="#3A2378" opacity=".28"/>`).join("");
  return s;
};

/** La table, devant : le plateau est en y = −352 ; la toile cirée tombe devant, on ne voit pas les jambes de ceux qui sont assis. */
export const TABLE = { y: -352, l: 960 };
export const table = (l = TABLE.l): string => {
  const y = TABLE.y, g = -l / 2, d = l / 2, x0 = g + 34, x1 = d - 34, ond = 15, n = 9;
  let s = `<ellipse cx="0" cy="${40}" rx="${l * 0.56}" ry="34" fill="#2A1650" opacity=".32"/>` + R(g + 60, y + 60, 44, -y + 0, "#8A5433", 8) + R(d - 104, y + 60, 44, -y + 0, "#8A5433", 8);
  const t0 = y + 206; let bas = `M${x0} ${y + 20}V${t0}`;
  for (let i = 0; i < n; i++) { const a = x0 + ((x1 - x0) * i) / n, b = x0 + ((x1 - x0) * (i + 1)) / n; bas += `Q${n1((a + b) / 2)} ${t0 + (i % 2 ? -ond : ond * 1.6)} ${n1(b)} ${t0}`; }
  bas += `V${y + 20}Z`;
  s += P(bas, "#F3E3D2") + `<path d="${bas}" fill="url(#cire)"/>` + [0.12, 0.27, 0.46, 0.63, 0.82].map((u) => L(`M${x0 + (x1 - x0) * u} ${y + 44}V${t0 - 8}`, "#C79B8A", 6, 0.35)).join("");
  s += P(`M${g + 26} ${y - 34}H${d - 26}L${d} ${y + 22}Q${d} ${y + 34} ${d - 14} ${y + 34}H${g + 14}Q${g} ${y + 34} ${g} ${y + 22}Z`, "#F8EADB") + `<path d="M${g + 26} ${y - 34}H${d - 26}L${d} ${y + 22}Q${d} ${y + 34} ${d - 14} ${y + 34}H${g + 14}Q${g} ${y + 34} ${g} ${y + 22}Z" fill="url(#cire)" opacity=".55"/>` + L(`M${g + 12} ${y + 31}H${d - 12}`, "#C79B8A", 6, 0.6);
  return `<defs><pattern id="cire" width="96" height="96" patternUnits="userSpaceOnUse"><path d="M0 48H96M48 0V96" stroke="#C75C6E" stroke-width="5" opacity=".28"/><circle cx="48" cy="48" r="9" fill="#C75C6E" opacity=".45"/><circle cx="0" cy="0" r="6" fill="#8652E6" opacity=".45"/><circle cx="96" cy="0" r="6" fill="#8652E6" opacity=".45"/><circle cx="0" cy="96" r="6" fill="#8652E6" opacity=".45"/><circle cx="96" cy="96" r="6" fill="#8652E6" opacity=".45"/></pattern></defs>${s}`;
};
/** La suspension au-dessus de la table : l'ampoule est en (0, −1 180). */
export const LAMPE = { x: 0, y: -1180 };
export const lampe = (): string => L(`M0 ${CUISINE.plafond}V-1420`, "#3A2378", 9) + P("M-46 -1424Q0 -1470 46 -1424L188 -1226Q196 -1206 172 -1206H-172Q-196 -1206 -188 -1226Z", "#C75C6E") + P("M-46 -1424Q0 -1470 46 -1424L82 -1374Q0 -1398 -82 -1374Z", "#FFB45E") + L("M-176 -1212H176", "#FFE3B0", 10) + `<ellipse cx="0" cy="-1196" rx="58" ry="26" fill="#FFF6E2"/>`;
