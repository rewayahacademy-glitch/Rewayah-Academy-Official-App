/**
 * La mise en pages du Coran aux grands mots : quelques lignes, des mots très grands (directeur, 22/12/2026). Le texte est celui du Mushaf de
 * Médine de l'application (KFGQPC, `web/livres/madina15-*`), jamais retapé, et ne se rend qu'avec sa police. On ne coupe jamais un mot. Un
 * verset qui tient sur une page n'est jamais coupé en deux ; un long verset s'écrit un peu plus petit, seul sur sa page, plutôt que d'être coupé ;
 * et s'il faut le couper quand même, c'est là où le cheikh reprend son souffle.
 */
import type { Ton } from "../../moteur/scene";

/** `pauses` : dans un long verset, le rang des mots après lesquels le cheikh s'arrête. */
export type Sourate = { s: number; nom: string; v: string[]; basmala: string; pauses?: Record<string, number[]> };
/** `v` : le verset (0 : la basmala d'ouverture) ; `i` : le rang du mot dans le verset ; `fin` : le numéro à poser après ce mot. */
export type Mot = { t: string; v: number; i: number; fin?: number };
/** `em` : la taille des mots, quand la page n'est pas à la taille ordinaire. */
export type Page = Mot[][] & { em?: number };
export type Taille = { em: number; lignes: number };
export const TAILLE: Record<Ton, Taille> = { enfant: { em: 16, lignes: 3 }, adolescent: { em: 12.2, lignes: 4 }, adulte: { em: 12.2, lignes: 4 } };
/** Pour un long verset : un peu plus petit, une ligne de plus. */
const LONG: Record<Ton, Taille> = { enfant: { em: 12.2, lignes: 4 }, adolescent: { em: 10, lignes: 5 }, adulte: { em: 10, lignes: 5 } };
let ctx: CanvasRenderingContext2D | null = null;
const largeur = (t: string) => { ctx ??= document.createElement("canvas").getContext("2d")!; ctx.font = "100px UthmanicHafs"; return ctx.measureText(t).width / 100; };
export const chiffre = (n: number) => String(n).split("").map((c) => String.fromCharCode(0x0660 + Number(c))).join("");

/** `libre` : la lecture « seulement le texte », où l'élève choisit la grandeur des mots ; un long verset y continue sur la page suivante, à la même taille. */
export const mettreEnPages = (S: Sourate, ton: Ton, libre?: Taille): Page[] => {
  const T = libre ?? TAILLE[ton], G = libre ?? LONG[ton], vide = 0.24, versets: Mot[][] = []; if (S.basmala) versets.push(S.basmala.split(" ").map((t, i) => ({ t, v: 0, i })));
  S.v.forEach((v, j) => { const M: Mot[] = v.split(" ").filter(Boolean).map((t, i) => ({ t, v: j + 1, i })); M[M.length - 1].fin = j + 1; versets.push(M); });
  const l = (m: Mot) => largeur(m.t) + (m.fin ? vide * 0.6 + largeur(chiffre(m.fin)) : 0), P: Page[] = []; let page: Page = [], ligne: Mot[] = [], x = 0;
  const finLigne = () => { if (ligne.length) { page.push(ligne); ligne = []; x = 0; } }, finPage = () => { finLigne(); if (page.length) { P.push(page); page = []; } };
  /** Les lignes de ces mots, à cette taille, la première déjà remplie jusqu'à `x0`. */
  const couper = (M: Mot[], { em }: Taille, x0 = 0) => { const L: Mot[][] = [[]]; let w = x0; for (const m of M) { const d = l(m); if (w && w + vide + d > 93 / em) { L.push([]); w = 0; } w += (w ? vide : 0) + d; L[L.length - 1].push(m); } return L; };
  for (const M of versets) {
    const v = M[0].v; if (v === 1 && S.basmala) finLigne(); const seul = couper(M, T).length;
    if (seul <= T.lignes) {
      if ((page.length || ligne.length) && page.length + couper(M, T, x).length > T.lignes) finPage(); couper(M, T, x).forEach((q, k) => { if (k) finLigne(); q.forEach((m) => { x += (x ? vide : 0) + l(m); ligne.push(m); }); }); if (v === 0) finLigne(); continue;
    }
    // Un long verset : seul, un peu plus petit ; et s'il déborde encore, on tourne la page à une pause du cheikh, sinon en parts égales.
    finPage(); const pauses = S.pauses?.[v] ?? []; let k = 0;
    while (k < M.length) {
      const reste = M.slice(k), L = couper(reste, G); let n = reste.length;
      if (L.length > G.lignes) { const tient = L.slice(0, G.lignes).flat().length, ici = pauses.filter((q) => q >= k && q < k + tient).pop(); n = ici !== undefined ? ici - k + 1 : Math.min(tient, Math.ceil(reste.length / Math.ceil(L.length / G.lignes))); }
      const bout = reste.slice(0, n), q: Page = couper(bout, T).length <= T.lignes ? couper(bout, T) : Object.assign(couper(bout, G), { em: G.em }); P.push(q); k += n;
    }
  }
  finPage(); return P;
};

/** Le mot le plus large de ces pages, en cadratins : il doit tenir sur une ligne, sans jamais se couper. */
export const plusLarge = (P: Page[]) => Math.max(...P.flat(2).map((m) => largeur(m.t) + (m.fin ? 0.15 + largeur(chiffre(m.fin)) * 0.62 : 0)));
/** Les noms des sourates en lettres latines, comme dans l'application. */
export const LATIN: Record<number, string> = Object.fromEntries("1 Al-Fatiha,78 An-Naba',79 An-Nâzi'ât,80 'Abasa,81 At-Takwîr,82 Al-Infitâr,83 Al-Mutaffifîn,84 Al-Inshiqâq,85 Al-Burûj,86 At-Târiq,87 Al-A'lâ,88 Al-Ghâshiyah,89 Al-Fajr,90 Al-Balad,91 Ash-Shams,92 Al-Layl,93 Ad-Duhâ,94 Ash-Sharh,95 At-Tîn,96 Al-'Alaq,97 Al-Qadr,98 Al-Bayyinah,99 Az-Zalzalah,100 Al-'Âdiyât,101 Al-Qâri'a,102 At-Takâthur,103 Al-'Asr,104 Al-Humaza,105 Al-Fîl,106 Quraysh,107 Al-Mâ'ûn,108 Al-Kawthar,109 Al-Kâfirûn,110 An-Nasr,111 Al-Masad,112 Al-Ikhlâs,113 Al-Falaq,114 An-Nâs".split(",").map((x) => { const i = x.indexOf(" "); return [Number(x.slice(0, i)), x.slice(i + 1)]; }));

// ───────── Les paysages : autour du texte, jamais dessus ; aucun être vivant ─────────
export type Theme = "nuit" | "aube" | "jardin" | "mer" | "dunes";
const THEMES: Record<number, Theme> = { 1: "aube", 78: "jardin", 81: "nuit", 82: "nuit", 83: "jardin", 84: "nuit", 85: "nuit", 86: "nuit", 88: "jardin", 89: "aube", 91: "aube", 92: "nuit", 93: "aube", 95: "jardin", 97: "nuit", 98: "jardin", 103: "aube", 105: "dunes", 106: "dunes", 108: "mer", 113: "aube", 114: "nuit" };
export const themeDe = (s: number): Theme => THEMES[s] ?? (["mer", "dunes", "aube", "jardin"] as Theme[])[s % 4];
const etoile = (x: number, y: number, r: number, o: number) => `<path d="M0 ${-r} L ${r * 0.24} ${-r * 0.24} L ${r} 0 L ${r * 0.24} ${r * 0.24} L 0 ${r} L ${-r * 0.24} ${r * 0.24} L ${-r} 0 L ${-r * 0.24} ${-r * 0.24} Z" transform="translate(${x} ${y})" fill="#FFF3C4" opacity="${o}"/>`;
const palmier = (x: number, y: number, k: number) => `<g transform="translate(${x} ${y}) scale(${k.toFixed(3)})"><path d="M-7 0 C -4 -40, 2 -80, 8 -112 L 16 -110 C 12 -78, 8 -40, 9 0 Z" fill="#8A5A3F"/>${[-150, -118, -90, -58, -28].map((a) => `<path d="M0 0 C 20 -22, 52 -24, 72 0 C 48 -6, 22 0, 0 0 Z" transform="translate(12 -112) rotate(${a + 60})" fill="${a % 60 ? "#2F8F5B" : "#46B072"}"/>`).join("")}</g>`;
const mel = (a: string, b: string, t: number) => { const h = (c: string) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16)), x = h(a), y = h(b); return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, "0")).join(""); };
/** La bande du bas, 1000 × 210 : elle s'éclaire avec la lecture (`k`, de 0 à 1). */
export const paysage = (t: Theme, k: number): string => {
  const soleil = (y0: number, y1: number, c = "#FFD166", x = 500) => `<circle cx="${x}" cy="${(y0 + (y1 - y0) * k).toFixed(0)}" r="46" fill="${c}"/>`, dunes = (a: string, b: string) => `<path d="M0 150 C 160 90, 330 100, 500 140 C 680 180, 850 110, 1000 130 V 210 H 0 Z" fill="${a}"/><path d="M0 180 C 220 130, 420 170, 640 176 C 800 180, 920 160, 1000 170 V 210 H 0 Z" fill="${b}"/>`;
  if (t === "nuit") { const L = [[70, 50, 15], [170, 96, 10], [262, 38, 13], [352, 88, 9], [430, 40, 12], [540, 92, 11], [640, 44, 15], [716, 104, 9], [905, 100, 12], [950, 40, 9], [120, 30, 8], [585, 28, 8]]; return `<rect width="1000" height="210" fill="${mel("#2A1A55", "#3B2478", k)}"/>${L.map(([x, y, r], i) => etoile(x, y, r, i / L.length < k ? 1 : 0.14)).join("")}<path d="M812 26 A 40 40 0 1 0 850 92 A 32 32 0 1 1 812 26 Z" fill="#FFF3C4" opacity="${(0.4 + 0.6 * k).toFixed(2)}"/>${dunes("#4B2F8F", "#5B3AA8")}`; }
  if (t === "aube") return `<rect width="1000" height="210" fill="${mel("#6D4BB8", "#FFC9A3", k)}"/>${soleil(200, 62)}${dunes(mel("#54348F", "#C77DA8", k), mel("#3F2670", "#8C4FA3", k))}`;
  if (t === "jardin") return `<rect width="1000" height="210" fill="${mel("#A9C7F2", "#BFE6FF", k)}"/>${soleil(92, 48, "#FFE08A", 800)}<path d="M0 160 C 220 120, 440 160, 660 148 C 820 140, 930 150, 1000 140 V 210 H 0 Z" fill="#7CCB92"/>${[[110, 190, 0.94], [250, 198, 0.72], [470, 194, 0.84], [640, 200, 0.62], [905, 196, 0.9]].map(([x, y, s], i) => palmier(x, y, s * (0.35 + 0.65 * Math.max(0, Math.min(1, k * 5 - i))))).join("")}<path d="M0 196 C 300 176, 700 188, 1000 184 V 210 H 0 Z" fill="#4FAE73"/>`;
  if (t === "mer") { const x = 930 - 800 * k; return `<rect width="1000" height="210" fill="${mel("#7F6BD6", "#A9DBFF", k)}"/>${soleil(120, 56, "#FFE08A", 180)}<path d="M0 140 q 62 -16 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 V 210 H 0 Z" fill="#5AA9E6"/><g transform="translate(${x.toFixed(0)} 146)"><path d="M-52 0 H 52 L 34 26 H -34 Z" fill="#8A4B2A"/><path d="M4 -78 V -4" stroke="#6E3619" stroke-width="6" stroke-linecap="round"/><path d="M10 -76 C 46 -56, 50 -26, 46 -10 H 10 Z" fill="#fff"/><path d="M-2 -66 L -36 -10 H -2 Z" fill="#EDE4FB"/></g><path d="M0 172 q 62 -16 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 t 125 0 V 210 H 0 Z" fill="#3E8FD0"/>`; }
  return `<rect width="1000" height="210" fill="${mel("#F2B98A", "#FFE1B5", k)}"/>${soleil(86, 52, "#FFF0B8", 220)}${dunes("#E3A566", "#CF8B4A")}${[90, 230, 380, 530, 690, 850].map((x, i) => { const oui = i / 6 < k; return `<g transform="translate(${x} ${150 + (i % 2) * 16})"><rect x="-3" y="-4" width="6" height="34" fill="#6E3619"/><path d="M-13 -34 H 13 L 9 -4 H -9 Z" fill="${oui ? "#FFD166" : "#A86A3A"}" stroke="#6E3619" stroke-width="4"/></g>`; }).join("")}`;
};
