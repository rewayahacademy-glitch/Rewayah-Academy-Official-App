/**
 * Mini-série animée : la cachette. On est assis par terre, sous une table, la nuit, une lampe de poche entre soi ; la nappe tombe tout autour.
 * Même repère que le décor de la cuisine : les visages sont vers y = −530, et le dessous de la table est tout de suite au-dessus d'eux.
 * Le dessous de la table est une vraie surface en perspective : `bois(u, v)` y place un point (u : −1 à 1 dans la largeur, v : 0 au fond, 1 tout près de nous).
 */
import { table } from "./decors";
import { borne, hasard, lisse, mix, n1, Pt } from "./maths";

const OEIL = -528, H = 242, L = 306, PRES = 0.2345;
/** Un point du dessous de la table, et son échelle (1 au fond, 4 tout près). */
export const bois = (u: number, v: number): Pt & { k: number } => { const d = mix(1, PRES, v); return { x: (u * L) / d, y: OEIL - H / d, k: 1 / d }; };
export const FOND = bois(0, 0).y, BORD = bois(0, 1).y;
const P = (d: string, f: string, plus = "") => `<path d="${d}" fill="${f}" ${plus}/>`;
const T = (d: string, c: string, e: number, o = 1) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round"${o < 1 ? ` opacity="${o}"` : ""}/>`;
const R = (x: number, y: number, l: number, h: number, f: string, r = 0, plus = "") => `<rect x="${n1(x)}" y="${n1(y)}" width="${n1(l)}" height="${n1(h)}" rx="${r}" fill="${f}" ${plus}/>`;
const MOTIF = table().slice(0, table().indexOf("</defs>") + 7);

const planches = (): string => {
  let s = "";
  for (let i = 0; i < 6; i++) {
    const a = -1 + i / 3, b = a + 1 / 3, [p, q, r, z] = [bois(a, 0), bois(b, 0), bois(b, 1), bois(a, 1)];
    s += P(`M${n1(p.x)} ${n1(p.y)}L${n1(q.x)} ${n1(q.y)}L${n1(r.x)} ${n1(r.y)}L${n1(z.x)} ${n1(z.y)}Z`, ["#8A5A3C", "#7D4F34", "#925F40", "#815237", "#8C5B3D", "#7B4D32"][i], 'stroke="#5A3320" stroke-width="5" stroke-linejoin="round"');
    // Le fil du bois, et un nœud de temps en temps.
    for (let j = 0; j < 3; j++) { const u = a + (0.16 + 0.3 * j + (hasard(i * 3 + j, 4) - 0.5) * 0.1) / 3, v0 = hasard(i + j * 5, 8) * 0.45, v1 = v0 + 0.25 + hasard(i * 2 + j, 9) * 0.3; const m = [0, 0.33, 0.66, 1].map((k) => bois(u + Math.sin(k * 5 + i) * 0.012, mix(v0, v1, k))); s += T(`M${m.map((x) => `${n1(x.x)} ${n1(x.y)}`).join("L")}`, "#5A3320", 4, 0.28); }
    if (i % 2) { const n = bois(a + 0.19, 0.42 + hasard(i, 2) * 0.3); s += `<ellipse cx="${n1(n.x)}" cy="${n1(n.y)}" rx="${n1(11 * n.k * 0.6)}" ry="${n1(20 * n.k * 0.6)}" fill="#6E4129" opacity=".5"/><ellipse cx="${n1(n.x)}" cy="${n1(n.y)}" rx="${n1(5 * n.k * 0.6)}" ry="${n1(10 * n.k * 0.6)}" fill="#4B2A19" opacity=".6"/>`; }
  }
  // Une traverse, et les vis.
  const v = 0.52, [p, q, r, z] = [bois(-1, v), bois(1, v), bois(1, v + 0.07), bois(-1, v + 0.07)];
  s += P(`M${n1(p.x)} ${n1(p.y + 20)}L${n1(q.x)} ${n1(q.y + 20)}L${n1(r.x)} ${n1(r.y + 26)}L${n1(z.x)} ${n1(z.y + 26)}Z`, "#8A5433", 'stroke="#4B2A19" stroke-width="6" stroke-linejoin="round"') + P(`M${n1(p.x)} ${n1(p.y + 20)}H${n1(q.x)}V${n1(q.y + 44)}H${n1(p.x)}Z`, "#6E4129", 'stroke="#4B2A19" stroke-width="5"');
  return s;
};
/** La nappe vue de dedans : elle tombe derrière eux et sur les côtés, la lampe la fait luire. */
const nappeDedans = (): string => {
  const plis = (x0: number, x1: number, n: number, y0: number, y1: number, o: number) => Array.from({ length: n }, (_, i) => { const x = mix(x0, x1, (i + 0.5) / n) + (hasard(i, n) - 0.5) * 18; return T(`M${n1(x)} ${y0}C${n1(x + 7)} ${n1(mix(y0, y1, 0.3))} ${n1(x - 11)} ${n1(mix(y0, y1, 0.6))} ${n1(x + (hasard(i, 3) - 0.5) * 26)} ${y1}`, i % 2 ? "#FFF0DC" : "#A8765E", i % 2 ? 9 : 13, i % 2 ? 0.4 : o); }).join("");
  const cote = (k: 1 | -1) => { const a = bois(k, 0), b = bois(k, 1); return P(`M${n1(a.x)} ${n1(a.y)}L${n1(b.x)} ${n1(b.y)}V700H${n1(a.x)}Z`, "#D9B596") + P(`M${n1(a.x)} ${n1(a.y)}L${n1(b.x)} ${n1(b.y)}V700H${n1(a.x)}Z`, "url(#cire)", 'opacity=".3"') + plis(a.x + k * 26, b.x, 9, -820, 700, 0.34); };
  return R(-L, FOND, 2 * L, 1500, "#EBCFB0") + R(-L, FOND, 2 * L, 1500, "url(#cire)", 0, 'opacity=".5"') + plis(-L, L, 13, FOND, 700, 0.3) + cote(-1) + cote(1);
};
const pieds = (): string => [-1, 1].map((k) => R(k * (L - 12) - 23, FOND, 46, 1500, "#8A5433", 8, 'stroke="#4B2A19" stroke-width="5"') + T(`M${k * (L - 12) - 9} ${FOND + 70}V600`, "#B07851", 7, 0.6)).join("") + R(-L + 8, FOND, 2 * L - 16, 46, "#7A4A30", 5, 'stroke="#4B2A19" stroke-width="5"');
/** Tout ce qui est derrière eux. `dessous` : ce qu'on ajoute sur le bois, au-dessus des têtes. */
export const cachette = (dessous = ""): string => MOTIF + nappeDedans() + pieds() + planches() + dessous
  + `<defs><radialGradient id="cachlueur"><stop offset="0" stop-color="#FFD79A" stop-opacity=".7"/><stop offset=".45" stop-color="#FFC477" stop-opacity=".34"/><stop offset="1" stop-color="#FFC477" stop-opacity="0"/></radialGradient><linearGradient id="cachcone" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#FFF0CC" stop-opacity=".85"/><stop offset=".5" stop-color="#FFE0A8" stop-opacity=".3"/><stop offset="1" stop-color="#FFE0A8" stop-opacity="0"/></linearGradient></defs>`;
/** La lueur de la lampe : le faisceau entre eux, sur la nappe derrière eux, et un rond sur le bois. `k` : sa force. */
export const lueur = (k: number): string => (k < 0.01 ? "" : `<g opacity="${n1(k * 100) / 100}"><ellipse cx="0" cy="-520" rx="520" ry="400" fill="url(#cachlueur)"/><path d="M-20 -290L-200 -800H200L20 -290Z" fill="url(#cachcone)" style="filter:blur(14px)"/><ellipse cx="0" cy="-960" rx="300" ry="150" fill="url(#cachlueur)" opacity=".8"/></g>`);
/** L'ombre de quelqu'un, agrandie sur la nappe par la lampe posée devant lui. */
export const ombrePortee = (x: number, y: number, k: number): string => (k < 0.01 ? "" : `<g opacity="${n1(k * 22) / 100}" style="filter:blur(16px)"><ellipse cx="${n1(x * 1.42)}" cy="${n1(y - 96)}" rx="164" ry="204" fill="#3A1C50"/><path d="M${n1(x * 1.42 - 260)} ${n1(y + 420)}C${n1(x * 1.42 - 250)} ${n1(y + 150)} ${n1(x * 1.42 - 130)} ${n1(y + 90)} ${n1(x * 1.42)} ${n1(y + 90)}S${n1(x * 1.42 + 250)} ${n1(y + 150)} ${n1(x * 1.42 + 260)} ${n1(y + 420)}Z" fill="#3A1C50"/></g>`);

/** La caisse de tomates retournée, qui leur sert de table basse ; le dessus est en y = −202. */
export const caisse = (): string => {
  const l = 344, lat = (y: number, h: number, c: string) => R(-l, y, 2 * l, h, c, 7, 'stroke="#7A4A28" stroke-width="5"') + T(`M${-l + 26} ${y + 13}H${l - 60}M${-l + 90} ${y + h - 14}H${l - 130}`, "#F2CD9B", 4, 0.5);
  let s = R(-l + 10, -190, 2 * l - 20, 470, "#4B2A19") + lat(-108, 78, "#D29A5E") + lat(-14, 78, "#C98F53") + lat(80, 78, "#D29A5E") + lat(174, 78, "#C98F53");
  s += [-1, 1].map((k) => R(k * (l - 26) - 26, -186, 52, 460, "#B9793F", 7, 'stroke="#7A4A28" stroke-width="5"')).join("");
  s += P(`M${-l + 22} -238H${l - 22}L${l + 8} -190Q${l + 10} -170 ${l - 8} -170H${-l + 8}Q${-l - 10} -170 ${-l - 8} -190Z`, "#E0AC6E", 'stroke="#7A4A28" stroke-width="5" stroke-linejoin="round"');
  s += T(`M${-l + 14} -214H${l - 14}`, "#7A4A28", 4, 0.55) + T(`M${-l + 60} -227H${l - 150}M${-l + 120} -196H${l - 60}`, "#F7D9AC", 4, 0.6);
  // Le tampon : une tomate.
  return s + `<g opacity=".5"><circle cx="0" cy="-66" r="27" fill="none" stroke="#A8412F" stroke-width="6"/><path d="M-13 -92L0 -84L13 -92M0 -84V-99" fill="none" stroke="#A8412F" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/></g>`;
};
/** La lampe de poche, debout sur la caisse, tournée vers le haut ; (0, 0) sous elle. `k` : allumée. */
export const lampeDePoche = (k = 1): string =>
  P("M-17 0L-15 -62H15L17 0Q0 6 -17 0Z", "#6F5BC4", 'stroke="#2A1650" stroke-width="4" stroke-linejoin="round"') + P("M-15 -62L-25 -86H25L15 -62Z", "#8D6FD2", 'stroke="#2A1650" stroke-width="4" stroke-linejoin="round"') + R(-6, -44, 12, 20, "#FFD79A", 5) + T("M-10 -8H10", "#A893F2", 4, 0.8)
  + `<ellipse cx="0" cy="-86" rx="25" ry="8" fill="${k > 0.4 ? "#FFF6E2" : "#4B3A80"}" stroke="#2A1650" stroke-width="4"/>` + (k > 0.02 ? `<ellipse cx="0" cy="-88" rx="46" ry="22" fill="#FFF0CC" opacity="${n1(k * 45) / 100}" style="filter:blur(9px)"/>` : "");
/** Un peu de poussière qui tombe du bois quand il craque (`a` : le temps depuis le craquement). */
export const poussiere = (a: number, x = 0, n = 26): string => {
  if (a < 0 || a > 2.6) return "";
  return Array.from({ length: n }, (_, i) => { const r = a - hasard(i, 21) * 0.22; if (r < 0) return ""; const px = x + (hasard(i, 22) - 0.5) * 300, y0 = -806 - hasard(i, 23) * 60, y = y0 + 70 * r + 190 * r * r * (0.35 + hasard(i, 24) * 0.5); return y > -210 ? "" : `<circle cx="${n1(px + Math.sin(r * 5 + i) * 9)}" cy="${n1(y)}" r="${n1(2.2 + hasard(i, 25) * 3.4)}" fill="#FFE9C4" opacity="${n1(borne((2.4 - a) * 1.3) * (0.45 + hasard(i, 26) * 0.5) * 100) / 100}"/>`; }).join("");
};

/**
 * La nappe de devant, entre eux et nous, dans le repère de l'écran (1 080 × 1 920). `k` : 0 baissée, 1 levée (il en reste deux pans, comme un rideau).
 * C'est la porte d'entrée de chaque épisode.
 */
export const nappeDevant = (k: number, t = 0): string => {
  const bas = mix(2060, -90, k), ond = 26 * (1 - k) + 8, m = 12; let d = `M-40 -60H1120V${n1(bas)}`;
  for (let i = 0; i < m; i++) { const b = 1120 - (1160 * (i + 1)) / m, a = b + 1160 / m; d += `Q${n1((a + b) / 2)} ${n1(bas + (i % 2 ? -ond : ond) + Math.sin(t * 5 + i) * 6)} ${n1(b)} ${n1(bas)}`; }
  d += "Z";
  const pan = (s: 1 | -1) => { const x = (v: number) => (s < 0 ? v : 1080 - v), w = Math.sin(t * 1.1 + s) * 4; return `<path d="M${x(-30)} -30H${x(196)}C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520C${x(40)} 640 ${x(12)} 700 ${x(-30)} 760Z" fill="#4A2C78"/><path d="M${x(-30)} -30H${x(196)}C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520C${x(40)} 640 ${x(12)} 700 ${x(-30)} 760Z" fill="url(#cire)" opacity=".5"/><path d="M${x(120)} -20C${x(90)} 130 ${x(34)} 260 ${x(18)} 520M${x(58)} -20C${x(44)} 140 ${x(12)} 260 ${x(2)} 420" fill="none" stroke="#2A1650" stroke-width="12" stroke-linecap="round" opacity=".45"/><path d="M${x(196)} -30C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520" fill="none" stroke="#8D63CE" stroke-width="7" opacity=".7"/>`; };
  return MOTIF + `<g opacity="${n1(lisse(k * 2 - 0.6) * 100) / 100}">${pan(-1)}${pan(1)}</g>` + (bas > -60 ? `<path d="${d}" fill="#5A3A8C"/><path d="${d}" fill="url(#cire)" opacity=".55"/>` + Array.from({ length: 9 }, (_, i) => T(`M${60 + i * 122} -40C${70 + i * 122} ${n1(bas * 0.4)} ${46 + i * 122} ${n1(bas * 0.7)} ${64 + i * 122} ${n1(bas - 20)}`, "#2A1650", 16, 0.3)).join("") : "");
};
