/**
 * Mini-série animée : la cachette. On est assis par terre, sous une table, la nuit, une lampe de poche entre soi ; la nappe tombe tout autour.
 * Même repère que le décor de la cuisine : les visages sont vers y = −530, et le dessous de la table est tout de suite au-dessus d'eux.
 * Le dessous de la table est une vraie surface en perspective : `bois(u, v)` y place un point (u : −1 à 1 dans la largeur, v : 0 au fond, 1 tout près de nous).
 */
import { table } from "./decors";
import type { Nom } from "./gens";
import { GENS } from "./gens";
import { borne, hasard, lisse, mix, n1, Pt } from "./maths";

/** Le plafond est bas : on y tient à peine, la tête penchée. */
const OEIL = -528, H = 184, L = 312, PRES = 0.18;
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
  return R(-L, FOND, 2 * L, 1500, "#EBCFB0") + R(-L, FOND, 2 * L, 1500, "url(#cire)", 0, 'opacity=".62"') + plis(-L, L, 13, FOND, 700, 0.3) + cote(-1) + cote(1);
};
const pieds = (): string => [-1, 1].map((k) => R(k * (L - 12) - 23, FOND, 46, 1500, "#8A5433", 8, 'stroke="#4B2A19" stroke-width="5"') + T(`M${k * (L - 12) - 9} ${FOND + 70}V600`, "#B07851", 7, 0.6)).join("") + R(-L + 8, FOND, 2 * L - 16, 46, "#7A4A30", 5, 'stroke="#4B2A19" stroke-width="5"');
/** Tout ce qui est derrière eux. `dessous` : ce qu'on ajoute sur le bois, au-dessus des têtes. */
export const cachette = (dessous = ""): string => MOTIF + nappeDedans() + sol() + pieds() + planches() + dessous
  + `<defs><radialGradient id="cachlueur"><stop offset="0" stop-color="#FFD79A" stop-opacity=".7"/><stop offset=".45" stop-color="#FFC477" stop-opacity=".34"/><stop offset="1" stop-color="#FFC477" stop-opacity="0"/></radialGradient><linearGradient id="cachcone" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#FFF0CC" stop-opacity=".85"/><stop offset=".5" stop-color="#FFE0A8" stop-opacity=".3"/><stop offset="1" stop-color="#FFE0A8" stop-opacity="0"/></linearGradient></defs>`;
/** La lueur de la lampe : le faisceau entre eux, sur la nappe derrière eux, et un rond sur le bois. `k` : sa force. */
export const lueur = (k: number): string => (k < 0.01 ? "" : `<g opacity="${n1(k * 100) / 100}"><ellipse cx="0" cy="-520" rx="520" ry="400" fill="url(#cachlueur)"/><path d="M-20 -170L-200 -760H200L20 -170Z" fill="url(#cachcone)" style="filter:blur(14px)"/><ellipse cx="0" cy="-900" rx="320" ry="150" fill="url(#cachlueur)" opacity=".8"/><ellipse cx="0" cy="-40" rx="420" ry="86" fill="url(#cachlueur)" opacity=".9"/></g>`);
/** L'ombre de quelqu'un, agrandie sur la nappe par la lampe posée devant lui. */
export const ombrePortee = (x: number, y: number, k: number): string => (k < 0.01 ? "" : `<g opacity="${n1(k * 22) / 100}" style="filter:blur(16px)"><ellipse cx="${n1(x * 1.42)}" cy="${n1(y - 96)}" rx="164" ry="204" fill="#3A1C50"/><path d="M${n1(x * 1.42 - 260)} ${n1(y + 420)}C${n1(x * 1.42 - 250)} ${n1(y + 150)} ${n1(x * 1.42 - 130)} ${n1(y + 90)} ${n1(x * 1.42)} ${n1(y + 90)}S${n1(x * 1.42 + 250)} ${n1(y + 150)} ${n1(x * 1.42 + 260)} ${n1(y + 420)}Z" fill="#3A1C50"/></g>`);

/** Le carrelage, sous eux ; il commence en y = −118. */
const sol = (): string => {
  const Y = -118, rang = [0, 34, 82, 150, 250, 400, 640]; let t = R(-1400, Y, 2800, 760, "#B48FC9");
  for (let j = 0; j < 6; j++) for (let i = -9; i <= 8; i++) { if ((i + j) % 2) continue; const f = (q: number, y: number) => n1(q * (128 + y * 0.5)); t += P(`M${f(i, rang[j])} ${Y + rang[j]}H${f(i + 1, rang[j])}L${f(i + 1, rang[j + 1])} ${Y + rang[j + 1]}H${f(i, rang[j + 1])}Z`, "#CDAEDC"); }
  return t + R(-1400, Y, 2800, 9, "#6E4129", 0, 'opacity=".35"');
};
/** Assis en tailleur, par terre : deux jambes sous la robe, l'une devant l'autre, et un pied qui dépasse. `x` : le milieu de la personne. */
export const genoux = (nom: Nom, x: number): string => {
  const b = nom === "bilal", t = GENS[nom].tenue, l = b ? 208 : 186, h = -206, [haut, bas, trait] = b ? ["#EFE8F7", "#B9ABD3", "#8F80B4"] : ["#CDB8F4", "#9479D6", "#7050BC"], X = (k: number, v: number) => n1(x + k * v);
  const jambe = (k: 1 | -1) => P(`M${X(k, -34)} ${h + 26}C${X(k, l * 0.34)} ${h - 12} ${X(k, l * 0.94)} ${h + 20} ${X(k, l + 10)} -116C${X(k, l + 16)} -62 ${X(k, l * 0.78)} -36 ${X(k, l * 0.4)} -34L${X(k, -58)} -38C${X(k, -92)} -44 ${X(k, -92)} -88 ${X(k, -52)} -98Q${X(k, -40)} -140 ${X(k, -34)} ${h + 26}Z`, `url(#gen${nom})`, `stroke="${trait}" stroke-width="5" stroke-linejoin="round"`)
    + T(`M${X(k, l - 18)} -104C${X(k, l * 0.6)} -84 ${X(k, l * 0.2)} -80 ${X(k, -44)} -84M${X(k, l * 0.86)} -140C${X(k, l * 0.5)} -128 ${X(k, l * 0.26)} -124 ${X(k, 8)} -128`, trait, 5, 0.5) + T(`M${X(k, l * 0.34)} ${h + 26}Q${X(k, l * 0.66)} ${h + 26} ${X(k, l * 0.84)} ${h + 58}`, t.clair, 8, 0.75);
  const pied = (k: 1 | -1) => P(`M${X(k, -52)} -92C${X(k, -96)} -96 ${X(k, -128)} -84 ${X(k, -132)} -58C${X(k, -134)} -38 ${X(k, -104)} -30 ${X(k, -50)} -36Z`, b ? "#F3EEF9" : "#FFB45E", `stroke="${b ? "#9C8DBD" : "#C97A34"}" stroke-width="4.5" stroke-linejoin="round"`) + T(`M${X(k, -76)} -86Q${X(k, -84)} -62 ${X(k, -76)} -38`, b ? "#9C8DBD" : "#C97A34", 4, 0.8);
  const devant = b ? -1 : 1;
  return `<defs><linearGradient id="gen${nom}" gradientUnits="userSpaceOnUse" x1="0" y1="${h}" x2="0" y2="-34"><stop offset="0" stop-color="${haut}"/><stop offset="1" stop-color="${bas}"/></linearGradient></defs><ellipse cx="${x}" cy="-40" rx="${l + 22}" ry="24" fill="#3A1C50" opacity=".4"/>` + jambe(-devant as 1 | -1) + pied(devant) + jambe(devant);
};
/** La lampe de poche, debout par terre, tournée vers le haut ; (0, 0) sous elle. `k` : allumée. */
export const lampeDePoche = (k = 1): string =>
  P("M-17 0L-15 -62H15L17 0Q0 6 -17 0Z", "#6F5BC4", 'stroke="#2A1650" stroke-width="4" stroke-linejoin="round"') + P("M-15 -62L-25 -86H25L15 -62Z", "#8D6FD2", 'stroke="#2A1650" stroke-width="4" stroke-linejoin="round"') + R(-6, -44, 12, 20, "#FFD79A", 5) + T("M-10 -8H10", "#A893F2", 4, 0.8)
  + `<ellipse cx="0" cy="-86" rx="25" ry="8" fill="${k > 0.4 ? "#FFF6E2" : "#4B3A80"}" stroke="#2A1650" stroke-width="4"/>` + (k > 0.02 ? `<ellipse cx="0" cy="-88" rx="46" ry="22" fill="#FFF0CC" opacity="${n1(k * 45) / 100}" style="filter:blur(9px)"/>` : "");
/** Un peu de poussière qui tombe du bois quand il craque (`a` : le temps depuis le craquement). */
export const poussiere = (a: number, x = 0, n = 26): string => {
  if (a < 0 || a > 2.6) return "";
  return Array.from({ length: n }, (_, i) => { const r = a - hasard(i, 21) * 0.22; if (r < 0) return ""; const px = x + (hasard(i, 22) - 0.5) * 300, y0 = -752 - hasard(i, 23) * 60, y = y0 + 70 * r + 190 * r * r * (0.35 + hasard(i, 24) * 0.5); return y > -60 ? "" : `<circle cx="${n1(px + Math.sin(r * 5 + i) * 9)}" cy="${n1(y)}" r="${n1(2.2 + hasard(i, 25) * 3.4)}" fill="#FFE9C4" opacity="${n1(borne((2.4 - a) * 1.3) * (0.45 + hasard(i, 26) * 0.5) * 100) / 100}"/>`; }).join("");
};

/** Les deux ombres, et la toile quand la lampe est allumée derrière. */
const BUSTE = { voile: "M0 -88C-52 -88 -78 -46 -76 6C-74 50 -112 92 -128 190L-140 900H140L128 190C112 92 74 50 76 6C78 -46 52 -88 0 -88Z", calotte: "M-58 -56C-58 -108 58 -108 58 -56L63 -42V10C63 44 34 70 22 78C70 92 124 104 136 190L150 900H-150L-136 190C-124 104 -70 92 -22 78C-34 70 -63 44 -63 10V-42Z" };
const TOILE = `<stop offset="0" stop-color="#FFF0C8"/><stop offset=".42" stop-color="#FFCB85"/><stop offset=".78" stop-color="#D98A6A"/><stop offset="1" stop-color="#8A4F86"/>`;

/**
 * La nappe de devant, entre eux et nous, dans le repère de l'écran (1 080 × 1 920). `k` : 0 baissée, 1 levée (il en reste deux pans, comme un rideau).
 * C'est la porte d'entrée de chaque épisode.
 */
export const nappeDevant = (k: number, t = 0, luit = false): string => {
  const bas = mix(2060, -90, k), ond = 26 * (1 - k) + 8, m = 12; let d = `M-40 -60H1120V${n1(bas)}`;
  for (let i = 0; i < m; i++) { const b = 1120 - (1160 * (i + 1)) / m, a = b + 1160 / m; d += `Q${n1((a + b) / 2)} ${n1(bas + (i % 2 ? -ond : ond) + Math.sin(t * 5 + i) * 6)} ${n1(b)} ${n1(bas)}`; }
  d += "Z";
  const pan = (s: 1 | -1) => { const x = (v: number) => (s < 0 ? v : 1080 - v), w = Math.sin(t * 1.1 + s) * 4; return `<path d="M${x(-30)} -30H${x(196)}C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520C${x(40)} 640 ${x(12)} 700 ${x(-30)} 760Z" fill="#4A2C78"/><path d="M${x(-30)} -30H${x(196)}C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520C${x(40)} 640 ${x(12)} 700 ${x(-30)} 760Z" fill="url(#cire)" opacity=".5"/><path d="M${x(120)} -20C${x(90)} 130 ${x(34)} 260 ${x(18)} 520M${x(58)} -20C${x(44)} 140 ${x(12)} 260 ${x(2)} 420" fill="none" stroke="#2A1650" stroke-width="12" stroke-linecap="round" opacity=".45"/><path d="M${x(196)} -30C${x(150 + w)} 120 ${x(70)} 250 ${x(46 + w)} 520" fill="none" stroke="#8D63CE" stroke-width="7" opacity=".7"/>`; };
  const pied = (s: 1 | -1) => { const x = (v: number) => (s < 0 ? v : 1080 - v); return `<path d="M${x(-30)} -20H${x(50)}L${x(44)} 1940H${x(-30)}Z" fill="#4B2A19" stroke="#2A1408" stroke-width="7"/><path d="M${x(18)} 0V1920" stroke="#7A4A30" stroke-width="13" opacity=".7"/>`; };
  return MOTIF + pied(-1) + pied(1) + `<g opacity="${n1(lisse(k * 2 - 0.6) * 100) / 100}">${pan(-1)}${pan(1)}</g>` + (bas > -60 ? `${luit ? `<defs><radialGradient id="devtoile" gradientUnits="userSpaceOnUse" cx="540" cy="1080" r="1060">${TOILE}</radialGradient><clipPath id="devclip"><path d="${d}"/></clipPath></defs>` : ""}<path d="${d}" fill="${luit ? "url(#devtoile)" : "#6B4A92"}"/><path d="${d}" fill="url(#cire)" opacity=".55"/>` + Array.from({ length: 9 }, (_, i) => T(`M${60 + i * 122} -40C${70 + i * 122} ${n1(bas * 0.4)} ${46 + i * 122} ${n1(bas * 0.7)} ${64 + i * 122} ${n1(bas - 20)}`, luit ? "#B98A86" : "#2A1650", 16, luit ? 0.42 : 0.3)).join("") + (luit ? `<g clip-path="url(#devclip)"><g style="filter:blur(5px)" fill="#4A2040" opacity=".82"><path d="${BUSTE.voile}" transform="translate(275 ${n1(1010 - k * 700)}) scale(2.1)"/><path d="${BUSTE.calotte}" transform="translate(800 ${n1(980 - k * 700)}) scale(2.1)"/></g></g>` : "") : "");
};

// ─────────── La même table, vue du dehors ───────────
export const DEHORS = { dessus: -202, bord: -168, ourlet: 118 };
/** La nappe, presque jusqu'au sol. `leve` : soulevée au milieu, comme une porte (0 à 1). */
const contour = (leve: number): string => {
  const Y = DEHORS.ourlet, a = 262, yA = mix(Y, -112, leve), feston = (x0: number, x1: number, n: number) => Array.from({ length: n }, (_, i) => { const p = mix(x0, x1, i / n), q = mix(x0, x1, (i + 1) / n); return `Q${n1((p + q) / 2)} ${Y + (i % 2 ? -13 : 20)} ${n1(q)} ${Y}`; }).join("");
  return `M-446 -190H446V${Y}` + (leve < 0.02 ? feston(446, -446, 9) : `${feston(446, a, 2)}C${n1(a - 14)} ${n1(mix(Y, 30, leve))} ${n1(a - 60)} ${n1(yA + 6)} ${n1(a * 0.36)} ${n1(yA)}Q0 ${n1(yA - 9 * leve)} ${n1(-a * 0.36)} ${n1(yA)}C${n1(-a + 60)} ${n1(yA + 6)} ${n1(-a + 14)} ${n1(mix(Y, 30, leve))} ${-a} ${Y}${feston(-a, -446, 2)}`) + "Z";
};
const plisDehors = (leve: number): string => [-0.86, -0.7, -0.5, -0.27, 0, 0.27, 0.5, 0.7, 0.86].map((u) => { const x = u * 446, haut = Math.abs(x) < 250 ? mix(DEHORS.ourlet, -116, leve) : DEHORS.ourlet; return haut < -60 ? "" : T(`M${n1(x)} -150C${n1(x + 5)} ${n1(mix(-150, haut, 0.4))} ${n1(x - 7)} ${n1(mix(-150, haut, 0.7))} ${n1(x + 3)} ${n1(haut - 10)}`, "#B98A86", 9, 0.42); }).join("");
/** `dedans` : ce qu'on voit sous la nappe quand elle est soulevée. */
export const tableDehors = (leve = 0, dedans = ""): string => MOTIF + `<ellipse cx="0" cy="146" rx="520" ry="34" fill="#1B0F3A" opacity=".5"/>` + [-1, 1].map((k) => R(k * 404 - 22, -160, 44, 306, "#7A4A30", 8, 'stroke="#4B2A19" stroke-width="4"')).join("")
  + (leve > 0.02 ? `<clipPath id="souslanappe"><path d="M-440 -180H440V132H-440Z"/></clipPath><g clip-path="url(#souslanappe)">${R(-440, -180, 880, 320, "#0D0626")}${dedans}</g>` : "") + `<path d="${contour(leve)}" fill="#F3E3D2" stroke="#C79B8A" stroke-width="5" stroke-linejoin="round"/><path d="${contour(leve)}" fill="url(#cire)"/>` + plisDehors(leve)
  + P("M-454 -236H454L480 -180Q480 -168 466 -168H-466Q-480 -168 -480 -180Z", "#F8EADB") + `<path d="M-454 -236H454L480 -180Q480 -168 466 -168H-466Q-480 -168 -480 -180Z" fill="url(#cire)" opacity=".55"/>` + T("M-468 -171H468", "#C79B8A", 6, 0.6);
/** La lampe allumée là-dessous : la toile luit, et on y voit deux ombres. À poser par-dessus la nuit. */
export const lueurDehors = (k: number, ombres: [number, number, number, number]): string => (k < 0.02 ? "" : `<defs><radialGradient id="dehtoile" gradientUnits="userSpaceOnUse" cx="0" cy="40" r="470">${TOILE}</radialGradient><radialGradient id="dehsol"><stop offset="0" stop-color="#FFD79A" stop-opacity=".8"/><stop offset="1" stop-color="#FFB45E" stop-opacity="0"/></radialGradient><clipPath id="dehclip"><path d="${contour(0)}"/></clipPath></defs><g opacity="${n1(k * 100) / 100}"><ellipse cx="0" cy="142" rx="560" ry="70" fill="url(#dehsol)"/><path d="${contour(0)}" fill="url(#dehtoile)"/><path d="${contour(0)}" fill="url(#cire)" opacity=".5"/>${plisDehors(0)}<g clip-path="url(#dehclip)"><g style="filter:blur(3px)" fill="#4A2040" opacity=".82"><path d="${BUSTE.voile}" transform="translate(${n1(ombres[0])} ${n1(ombres[1])})"/><path d="${BUSTE.calotte}" transform="translate(${n1(ombres[2])} ${n1(ombres[3])})"/></g></g></g>`);
