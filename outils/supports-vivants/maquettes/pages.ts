/**
 * Les pages intérieures des livres, en trois propositions (directeur, 23/12/2026 : « ça doit avoir des guides visuels agréables […] des lignes séparatrices, des tableaux au besoin… Je veux des
 * maquettes » ; « il faut trouver le moyen qu'une ligne prenne toute la place »). Chaque page est un dessin de 1000 sur 1700, dans les couleurs de l'application, claires et sombres.
 *
 * Dans les trois, une ligne va toujours du bord droit au bord gauche : `moteur/ligne.ts` pour un texte, `reglees` pour des lettres et des syllabes. Le contenu est celui des livres : aucune ligne n'est
 * réécrite ici, et rien n'est retapé du Coran.
 */
import { AGES, TRACE } from "../moteur/classe";
import { Element, mesurer, Place, preparer, remplir } from "../moteur/ligne";
import { ajouterPoints, arabeRond } from "../moteur/scene";
import { imageDe } from "../moteur/illustre";

export type Style = "cahier" | "tableau" | "bandes";
export type Nom = "alphabet" | "lettres" | "voyelles" | "coran" | "invocation";
type D = { coran: { s: number; titre: string; basmala: string; v: string[] }[]; classe: { lettres: { unites: { code: string; lignes: string[] }[] }; voyelles: { unites: { code: string; titre: string; lignes: string[] }[] }; formes: { points: Parameters<typeof ajouterPoints>[0]; descend: Parameters<typeof ajouterPoints>[1] }; illustres: { paroles: Record<string, { ar: string; lit: string; fr: string }> } } };
declare const DONNEES: D;
void AGES;

/** Les couleurs de l'application (`app_palette.dart`), claires et sombres. `filet` : assez visible pour guider l'œil, assez pâle pour ne pas gêner la lecture. */
const CLAIR = { fond: "#FFFFFF", encre: "#110E20", doux: "#655E70", accent: "#6538E4", violet: "#8652E6", lavis: "#EEE6FA", surLavis: "#4E2983", filet: "#D9CFEA", bande: "#F2ECFD", autre: "#FBF4E4", surAutre: "#755200", fort: "#4E2983", surFort: "#FFFFFF", douxFort: "#DCCAFD", carre: "#8652E6", surCarre: "#FFFFFF" };
type Theme = typeof CLAIR;
const SOMBRE: Theme = { fond: "#272734", encre: "#F5F2FA", doux: "#AEB1CE", accent: "#C9AEFF", violet: "#BA98FB", lavis: "#3A2C4D", surLavis: "#E8D8FF", filet: "#4A4860", bande: "#343346", autre: "#433259", surAutre: "#E8D8FF", fort: "#3A2360", surFort: "#F5F2FA", douxFort: "#C9AEFF", carre: "#BA98FB", surCarre: "#25113F" };
export const THEMES = { clair: CLAIR, sombre: SOMBRE };

const TEXTE = "'Plus Jakarta Sans'", TITRE = "'DM Sans'", ARABE = "UthmanicHafs";
const G = 60, DR = 940; // les deux bords de la page : tout s'y aligne
const toile = document.createElement("canvas").getContext("2d")!;
const r2 = (v: number) => Math.round(v * 100) / 100;
const t = (s: string, x: number, y: number, taille: number, couleur: string, { a = "middle", f = TEXTE, g = 600, plus = "" }: { a?: "start" | "middle" | "end"; f?: string; g?: number; plus?: string } = {}) => `<text x="${r2(x)}" y="${r2(y)}" font-family="${f}" font-size="${r2(taille)}" font-weight="${f === ARABE ? 400 : g}" text-anchor="${a}" fill="${couleur}" ${f === ARABE ? 'direction="rtl"' : ""} ${plus}>${s}</text>`;
const rect = (x: number, y: number, l: number, h: number, fond: string, r = 0, plus = "") => `<rect x="${r2(x)}" y="${r2(y)}" width="${r2(l)}" height="${r2(h)}" rx="${r}" fill="${fond}" ${plus}/>`;
const trait = (x1: number, y1: number, x2: number, y2: number, c: string, e = 2) => `<path d="M${r2(x1)} ${r2(y1)}L${r2(x2)} ${r2(y2)}" stroke="${c}" stroke-width="${e}" fill="none"/>`;
const ornement = (cx: number, cy: number, h: number, c: string, creux = false) => `<g transform="translate(${r2(cx - (h * 457) / 744 / 2)} ${r2(cy - h / 2)}) scale(${(h / 744).toFixed(4)})"><path d="${TRACE}" ${creux ? `fill="none" stroke="${c}" stroke-width="44"` : `fill="${c}"`}/></g>`;
const enArabe = (n: number) => String(n).replace(/\d/g, (c) => "٠١٢٣٤٥٦٧٨٩"[Number(c)]);
/** La marque de fin de verset, et le numéro de la page : les cotes du lecteur de l'application. */
const rosace = (cx: number, cy: number, em: number, n: number, c: Theme, fond = "none") => { const x = enArabe(n), k = em * (n > 9 ? 0.62 : 0.72); toile.font = `400 200px ${ARABE}`; toile.textAlign = "center"; toile.direction = "rtl"; const m = toile.measureText(x), dx = ((m.actualBoundingBoxLeft - m.actualBoundingBoxRight) / 400) * k, dy = ((m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 400) * k; return `<circle cx="${r2(cx)}" cy="${r2(cy)}" r="${r2(em * 0.438)}" fill="${fond}" stroke="${c.accent}" stroke-width="${r2(Math.max(1.6, em * 0.024))}"/>${t(x, cx + dx, cy + dy, k, c.encre, { f: ARABE })}`; };

// ───────── Les bords ─────────
/** Le cadre du Moushaf de l'application : un ornement en haut et en bas, entre deux filets ; `ferme`, le cadre tout autour. */
const cadre = (c: Theme, ferme: boolean) => {
  const e = 34, y = [e / 2, 1700 - e / 2], h = e * 0.8, l = (h * 457) / 744; let s = "";
  for (const v of y) s += ornement(500, v, h, c.violet) + ornement(500 - l * 1.5, v, h * 0.68, c.violet, true) + ornement(500 + l * 1.5, v, h * 0.68, c.violet, true) + trait(e * 0.5, v, 500 - l * 2.4, v, c.violet, 2.4) + trait(500 + l * 2.4, v, 1000 - e * 0.5, v, c.violet, 2.4);
  if (ferme) s += trait(e * 0.5, y[0], e * 0.5, y[1], c.violet, 2.4) + trait(1000 - e * 0.5, y[0], 1000 - e * 0.5, y[1], c.violet, 2.4) + `<rect x="${e * 0.95}" y="${e * 0.95}" width="${1000 - e * 1.9}" height="${1700 - e * 1.9}" fill="none" stroke="${c.violet}" stroke-width="1.2" opacity=".55"/>`;
  return s;
};
const reperes = (c: Theme, gauche: string, droite: string, arabe = false, y = 74) => (arabe ? t(droite, DR, y + 4, 34, c.doux, { f: ARABE, a: "start" }) + t(gauche, G, y + 4, 34, c.doux, { f: ARABE, a: "end" }) : t(gauche, G, y, 27, c.doux, { a: "start" }) + t(droite, DR, y, 27, c.doux, { a: "end" }));
const pied = (c: Theme, n: number, y = 1642) => rosace(500, y, 50, n, c);
/** Le bandeau : celui des sourates dans l'application, deux filets et un ornement à chaque bout. */
const bandeau = (c: Theme, y: number, h: number, dedans: string) => rect(G, y, DR - G, h, c.lavis) + ornement(G + 42, y + h / 2, h * 0.62, c.violet) + ornement(DR - 42, y + h / 2, h * 0.62, c.violet) + trait(G + 88, y + h * 0.12, DR - 88, y + h * 0.12, c.violet, 4) + trait(G + 88, y + h * 0.88, DR - 88, y + h * 0.88, c.violet, 4) + dedans;

// ───────── Des lettres et des syllabes, à lire une par une ─────────
/** Ce que l'encre d'une lettre prend à gauche et à droite de son milieu, en cadratins. */
const encre = (x: string): [number, number] => { toile.font = `400 200px ${ARABE}`; toile.direction = "rtl"; toile.textAlign = "center"; const m = toile.measureText(x); return [m.actualBoundingBoxLeft / 200, m.actualBoundingBoxRight / 200]; };
/** Une lettre à nos points ronds, son milieu en `x`, sur la ligne d'écriture `y`. `signes` : la couleur de ses voyelles, si elles en ont une à elles. */
const lettre = (x: string, cx: number, y: number, em: number, c: string, signes?: string) => (signes && /\p{M}/u.test(x) ? arabeRond(x, em, cx, y, signes) + arabeRond(x.replace(/\p{M}/gu, ""), em, cx, y, c) : arabeRond(x, em, cx, y, c));
/** Une ligne de lettres : l'encre de la première touche le bord droit, celle de la dernière le bord gauche, les autres à distances égales. Les colonnes se suivent d'une ligne à l'autre : `DEMI` est
 * la moitié d'une lettre ordinaire, ce que la première et la dernière gardent entre leur milieu et le bord. */
const DEMI = 0.27, reglees = (X: string[], x0: number, x1: number, y: number, em: number, c: string, signes?: string) => {
  const n = X.length, a = x1 - DEMI * em, b = x0 + DEMI * em; return X.map((x, i) => { const [g, d] = encre(x), k = n === 1 ? 0.5 : i / (n - 1), cx = i === 0 && n > 1 ? x1 - d * em : i === n - 1 && n > 1 ? x0 + g * em : a + (b - a) * k; return `<g data-bord="${n > 1 ? (i === 0 ? "d" : i === n - 1 ? "g" : "") : ""}">${lettre(x, cx, y, em, c, signes)}</g>`; }).join("");
};
/** Les mêmes, chacune au milieu de sa case. */
const encases = (X: string[], x0: number, x1: number, y: number, em: number, c: string, signes?: string) => X.map((x, i) => lettre(x, x1 - ((i + 0.5) * (x1 - x0)) / X.length, y, em, c, signes)).join("");
/** Ce qui monte et ce qui descend dans une ligne, de part et d'autre de la ligne d'écriture, en cadratins. */
const taille = (X: string[]): [number, number] => { toile.font = `400 200px ${ARABE}`; toile.direction = "rtl"; toile.textAlign = "center"; const M = X.map((x) => toile.measureText(x)); return [Math.max(...M.map((m) => m.actualBoundingBoxAscent)) / 200, Math.max(...M.map((m) => m.actualBoundingBoxDescent)) / 200]; };
/** La ligne d'écriture qui met ces lettres au milieu de leur ligne, pas plus haut ni plus bas. */
const milieu = (haut: number, h: number, em: number, X: string[]) => { const [m, d] = taille(X); return haut + h / 2 + ((m - d) / 2) * em; };
/** La plus grande taille pour laquelle toutes ces lignes tiennent dans leur hauteur, sans se toucher. */
const corps = (L: string[][], h: number, max: number) => Math.min(max, ...L.map((X) => { const [m, d] = taille(X); return (h * 0.9) / (m + d); }));

// ───────── Un texte ─────────
/** Une ligne de texte posée : les mots, les marques de fin de verset. */
const posee = (P: Place[], x0: number, y: number, em: number, c: Theme, num: (p: Place) => number) => P.map((p) => (p.mot ? t(p.texte!, x0 + p.x * em, y, em, c.encre, { f: ARABE, a: "start", plus: `data-mot="${p.mot}"` }) : rosace(x0 + (p.x - p.large / 2) * em, y - em * 0.28, em, num(p), c))).join("");
type Marque = Element & { v?: number };
/** Une ligne d'une parole qui n'est pas du Coran : mêmes règles, même taille. */
const parole = (s: string, x0: number, x1: number, y: number, em: number, c: Theme, traits = 4) => posee(remplir(s.split(" ").map((mot) => ({ mot })), (x1 - x0) / em, traits).P, x0, y, em, c, () => 0);
/** La plus grande taille pour laquelle ces lignes tiennent entre deux bords. */
const taillePour = (L: string[], large: number, max: number) => Math.min(max, ...L.map((l) => { const M = l.split(" ").map(mesurer); return large / (M.reduce((a, m) => a + m.w, 0) + (M.length - 1) * 0.24 - M[0].avant - M[M.length - 1].apres); }));
/** Une phrase en français, coupée là où la place manque. */
const phrase = (s: string, x: number, y: number, large: number, taille: number, c: string, o: Parameters<typeof t>[5] = {}, saut = 1.34) => { toile.font = `${o.g ?? 600} ${taille}px ${o.f ?? TEXTE}`; toile.textAlign = "left"; toile.direction = "ltr"; const L: string[] = []; for (const m of s.split(" ")) { const e = L.length ? `${L[L.length - 1]} ${m}` : m; if (L.length && toile.measureText(e).width <= large) L[L.length - 1] = e; else L.push(m); } return { svg: L.map((l, i) => t(l, x, y + i * taille * saut, taille, c, o)).join(""), n: L.length }; };

// ───────── Les cinq pages ─────────
const ALPHABET = "ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي".split(" ");
const FAMILLES = [4, 3, 4, 4, 4, 4, 5], SANS_SUITE = "ادذرزو", Z = "\u200d";
const formes = (x: string) => (SANS_SUITE.includes(x) ? [x, Z + x, Z + x] : [x + Z, Z + x + Z, Z + x]);

const alphabet = (st: Style, c: Theme) => {
  let s = "";
  if (st === "cahier") {
    s += cadre(c, false) + reperes(c, "Les lettres", "Tout l'alphabet") + bandeau(c, 100, 112, t("Les vingt-huit lettres", 500, 170, 44, c.surLavis, { f: TITRE, g: 700 })); const h = 197, y0 = 224, R = [0, 1, 2, 3, 4, 5, 6].map((i) => ALPHABET.slice(i * 4, i * 4 + 4)), em = corps(R, h, 208);
    R.forEach((X, i) => { if (i) s += trait(G, y0 + i * h, DR, y0 + i * h, c.filet); s += reglees(X, G, DR, milieu(y0 + i * h, h, em, X), em, c.encre); });
  } else if (st === "tableau") {
    s += cadre(c, true) + reperes(c, "Les lettres", "Tout l'alphabet", false, 82); const y0 = 108, tete = 62, h = 203, l = (DR - G) / 4;
    s += rect(G, y0, DR - G, tete + 7 * h, c.fond, 16) + `<path d="M${G} ${y0 + tete}V${y0 + 16}a16 16 0 0 1 16 -16H${DR - 16}a16 16 0 0 1 16 16V${y0 + tete}Z" fill="${c.lavis}"/>` + t("La lettre, puis au début, au milieu et à la fin d'un mot", 500, y0 + 41, 28, c.surLavis, { g: 700 });
    const R = [0, 1, 2, 3, 4, 5, 6].map((i) => ALPHABET.slice(i * 4, i * 4 + 4)), em = corps(R, 142, 118); for (let i = 0; i < 7; i++) s += trait(G, y0 + tete + i * h, DR, y0 + tete + i * h, c.filet); for (let i = 1; i < 4; i++) s += trait(G + i * l, y0 + tete, G + i * l, y0 + tete + 7 * h, c.filet);
    ALPHABET.forEach((x, k) => { const cx = DR - ((k % 4) + 0.5) * l, y = y0 + tete + Math.floor(k / 4) * h; s += lettre(x, cx, milieu(y + 2, 142, em, R[Math.floor(k / 4)]), em, c.encre) + trait(cx - 82, y + 144, cx + 82, y + 144, c.filet, 1.6); formes(x).forEach((f, j) => { s += arabeRond(f, 50, cx + 64 - j * 64, y + 174, c.accent); }); });
    s += `<rect x="${G}" y="${y0}" width="${DR - G}" height="${tete + 7 * h}" rx="16" fill="none" stroke="${c.violet}" stroke-width="3"/>`;
  } else {
    s += tete(c, "Tout l'alphabet", "Vingt-huit lettres, par familles"); const y0 = 184, h = 190, e = 12; let k = 0; const R = FAMILLES.map((n) => ALPHABET.slice(k, (k += n))), em = corps(R, h, 200);
    R.forEach((X, i) => { const y = y0 + i * (h + e); s += rect(G - 20, y, DR - G + 40, h, i % 2 ? c.autre : c.bande, 30) + reglees(X, G + 10, DR - 10, milieu(y, h, em, X), em, c.encre); });
  }
  return s + pied(c, 1);
};
/** L'en-tête des bandes : un aplat, d'un bord à l'autre de la page. */
const tete = (c: Theme, titre: string, droite: string, arabe = false) => rect(0, 0, 1000, 160, c.fort) + t(titre, G, 100, 52, c.surFort, { a: "start", f: TITRE, g: 700 }) + (arabe ? t(droite, DR, 108, 62, c.douxFort, { f: ARABE, a: "start" }) : t(droite, DR, 98, 28, c.douxFort, { a: "end" }));

/** Les premières lignes d'une leçon : les lettres nouvelles, côte à côte et plus grandes, puis les lignes à lire. `vues` : les lignes où revient une lettre d'une leçon passée. */
const lettres = (st: Style, c: Theme) => {
  const u = DONNEES.classe.lettres.unites.find((x) => x.code === "L2")!, L = u.lignes.slice(0, 7), neuves = L.slice(0, 2), suite = L.slice(2).map((l) => l.split(" ")), vue = (X: string[]) => X.some((x) => !neuves.includes(x)); let s = "";
  if (st === "cahier") {
    const M = 868, y0 = 232, H = 290, h = 206, y1 = y0 + H; s += cadre(c, false) + reperes(c, "Les lettres", "Leçon 2 · lignes 1 à 7") + bandeau(c, 100, 112, t("Leçon 2", 500, 174, 56, c.surLavis, { f: TITRE, g: 700 }));
    s += reglees(neuves, G, M - 30, milieu(y0, H, 380, neuves), 380, c.encre) + t("1", (M + DR) / 2, y0 + H / 2 + 10, 30, c.doux) + t("2", (G + M) / 2 - 38, y0 + H / 2 + 10, 30, c.doux) + trait((G + M) / 2, y0 + 24, (G + M) / 2, y1 - 24, c.filet);
    suite.forEach((X, i) => { const y = y1 + i * h; s += trait(G, y, DR, y, c.filet) + reglees(X, G, M - 30, milieu(y, h, 212, X), 212, c.encre) + t(String(i + 3), (M + DR) / 2, y + h / 2 + (vue(X) ? -6 : 10), 30, c.doux) + (vue(X) ? ornement((M + DR) / 2, y + h / 2 + 34, 36, c.violet, true) : ""); });
    s += trait(M, y0, M, y1 + 5 * h, c.violet, 2.4) + ornement(G + 10, 1642, 30, c.violet, true) + t("une lettre déjà vue", G + 32, 1651, 25, c.doux, { a: "start" });
  } else if (st === "tableau") {
    const M = 866, y0 = 108, T = 104, H = 292, h = 200, y1 = y0 + T + H, bas = y1 + 5 * h; s += cadre(c, true) + reperes(c, "Les lettres", "Leçon 2 · lignes 1 à 7", false, 82);
    s += rect(G, y0, DR - G, bas - y0, c.fond, 16) + `<path d="M${G} ${y0 + T}V${y0 + 16}a16 16 0 0 1 16 -16H${DR - 16}a16 16 0 0 1 16 16V${y0 + T}Z" fill="${c.lavis}"/>` + `<path d="M${M} ${y0 + T}H${DR}V${bas - 16}a16 16 0 0 1 -16 16H${M}Z" fill="${c.lavis}"/>` + t("Leçon 2", 500, y0 + 68, 50, c.surLavis, { f: TITRE, g: 700 });
    const l = (M - G) / 2; neuves.forEach((x, i) => { s += lettre(x, M - (i + 0.5) * l, milieu(y0 + T, H, 370, neuves), 370, c.encre); }); s += t("1", (M + DR) / 2, y0 + T + H / 2 + 11, 32, c.surLavis, { g: 700 }) + rect(M - l - 58, y0 + T, 58, 58, c.lavis) + t("2", M - l - 29, y0 + T + 40, 30, c.surLavis, { g: 700 }) + trait(M - l, y0 + T, M - l, y1, c.filet, 2.4);
    suite.forEach((X, i) => { const y = y1 + i * h; if (vue(X)) s += rect(G, y, M - G, h, c.autre, i === 4 ? 0 : 0); s += trait(G, y, DR, y, c.filet, 2.4); for (let k = 1; k < X.length; k++) s += trait(G + (k * (M - G)) / X.length, y, G + (k * (M - G)) / X.length, y + h, c.filet, 2.4); s += encases(X, G, M, milieu(y, h, 206, X), 206, c.encre) + t(String(i + 3), (M + DR) / 2, y + h / 2 + 11, 32, c.surLavis, { g: 700 }); });
    s += trait(M, y0 + T, M, bas, c.filet, 2.4) + `<rect x="${G}" y="${y0}" width="${DR - G}" height="${bas - y0}" rx="16" fill="none" stroke="${c.violet}" stroke-width="3"/>` + rect(G, 1626, 30, 30, c.autre, 6, `stroke="${c.filet}" stroke-width="2"`) + t("avec une lettre déjà vue", G + 44, 1650, 25, c.doux, { a: "start" });
  } else {
    const y0 = 186, H = 286, h = 196, e = 14, y1 = y0 + H + e; s += tete(c, "Leçon 2", "Les lettres · lignes 1 à 7");
    const l = (DR - G + 40 - e) / 2; neuves.forEach((x, i) => { const a = DR + 20 - (i + 1) * l - i * e; s += rect(a, y0, l, H, c.carre, 34) + lettre(x, a + l / 2, milieu(y0, H, 370, neuves), 370, c.surCarre) + t(String(i + 1), a + l - 40, y0 + 56, 32, c.surCarre, { g: 700 }); });
    suite.forEach((X, i) => { const y = y1 + i * (h + e), v = vue(X); s += rect(G - 20, y, DR - G + 40, h, v ? c.autre : c.bande, 30) + reglees(X, G + 10, DR - 86, milieu(y, h, 206, X), 206, c.encre) + `<circle cx="${DR - 20}" cy="${y + h / 2}" r="29" fill="${c.fond}"/>` + t(String(i + 3), DR - 20, y + h / 2 + 11, 31, v ? c.surAutre : c.surLavis, { g: 700 }); });
    s += rect(G - 20, 1626, 34, 34, c.bande, 9, `stroke="${c.filet}" stroke-width="2"`) + t("nouveau", G + 26, 1651, 25, c.doux, { a: "start" }) + t("déjà vu", DR - 26, 1651, 25, c.doux, { a: "end" }) + rect(DR - 14, 1626, 34, 34, c.autre, 9, `stroke="${c.filet}" stroke-width="2"`);
  }
  return s + pied(c, 5);
};

const SONS: [string, string][] = [["\u0640\u064e", "a"], ["\u0640\u0650", "i"], ["\u0640\u064f", "ou"]];
const voyelles = (st: Style, c: Theme) => {
  const u = DONNEES.classe.voyelles.unites.find((x) => x.code === "L8")!, L = u.lignes.slice(0, 5).map((l) => l.split(" ")), nu = (x: string) => x.replace(/\p{M}/gu, ""); let s = "";
  /** La clé : chaque signe, et le son qu'il donne. Ramassée au milieu, dans un cartouche à elle : l'ordre des voyelles change à chaque ligne, elle ne doit pas passer pour un titre de colonnes. */
  const cle = (cx: number, cy: number, fond: string, coul: string, son: string) => rect(cx - 270, cy - 42, 540, 84, fond, 42) + SONS.map(([g, a], i) => { const x = cx + 168 - i * 168; return t(g, x + 34, cy + (i === 1 ? -4 : 20), 78, coul, { f: ARABE }) + t(a, x - 34, cy + 13, 38, son, { g: 700 }); }).join("");
  if (st === "cahier") {
    const M = 868, y0 = 342, h = 249, em = corps(L, h, 186); s += cadre(c, false) + reperes(c, "Les voyelles", "Leçon 8 · lignes 1 à 5") + bandeau(c, 100, 112, t("Leçon 8", 500, 150, 42, c.surLavis, { f: TITRE, g: 700 }) + t("Les trois voyelles", 500, 189, 28, c.surLavis)) + cle(500, 278, c.fond, c.accent, c.encre);
    L.forEach((X, i) => { const y = y0 + i * h; s += trait(G, y, DR, y, c.filet) + reglees(X, G, M - 30, milieu(y, h, em, X), em, c.encre) + t(String(i + 1), (M + DR) / 2, y + h / 2 + 10, 30, c.doux); }); s += trait(M, y0, M, y0 + 5 * h, c.violet, 2.4);
  } else if (st === "tableau") {
    const M = 878, N = 690, y0 = 108, T = 96, K = 112, h = 254, y1 = y0 + T + K, bas = y1 + 5 * h, em = corps(L, h, 186); s += cadre(c, true) + reperes(c, "Les voyelles", "Leçon 8 · lignes 1 à 5", false, 82);
    s += rect(G, y0, DR - G, bas - y0, c.fond, 16) + `<path d="M${G} ${y0 + T}V${y0 + 16}a16 16 0 0 1 16 -16H${DR - 16}a16 16 0 0 1 16 16V${y0 + T}Z" fill="${c.lavis}"/>` + rect(G, y0 + T, DR - G, K, c.lavis) + `<path d="M${N} ${y1}H${DR}V${bas - 16}a16 16 0 0 1 -16 16H${N}Z" fill="${c.lavis}"/>` + t("Leçon 8 · Les trois voyelles", 500, y0 + 66, 42, c.surLavis, { f: TITRE, g: 700 }) + cle(500, y0 + T + K / 2 - 6, c.fond, c.accent, c.encre);
    L.forEach((X, i) => { const y = y1 + i * h; s += trait(G, y, DR, y, c.filet, 2.4) + lettre(nu(X[0]), (N + M) / 2, milieu(y, h, em, X), em, c.surLavis) + encases(X, G, N, milieu(y, h, em, X), em, c.encre) + t(String(i + 1), (M + DR) / 2 - 2, y + h / 2 + 10, 28, c.surLavis, { g: 700 }); });
    for (let k = 1; k < 3; k++) s += trait(G + (k * (N - G)) / 3, y1, G + (k * (N - G)) / 3, bas, c.filet, 2.4); s += trait(N, y1, N, bas, c.filet, 2.4) + trait(M, y1, M, bas, c.filet, 2.4) + `<rect x="${G}" y="${y0}" width="${DR - G}" height="${bas - y0}" rx="16" fill="none" stroke="${c.violet}" stroke-width="3"/>`;
  } else {
    const y0 = 300, h = 248, e = 14, em = corps(L, h, 186); s += tete(c, "Leçon 8", "Les trois voyelles") + cle(500, 230, c.fond, c.accent, c.encre);
    L.forEach((X, i) => { const y = y0 + i * (h + e); s += rect(G - 20, y, DR - G + 40, h, i % 2 ? c.autre : c.bande, 30) + reglees(X, G + 10, DR - 86, milieu(y, h, em, X), em, c.encre, c.accent) + `<circle cx="${DR - 20}" cy="${y + h / 2}" r="29" fill="${c.fond}"/>` + t(String(i + 1), DR - 20, y + h / 2 + 11, 31, i % 2 ? c.surAutre : c.surLavis, { g: 700 }); });
  }
  return s + pied(c, 61);
};

/** La première page d'An-Naba' : bandeau, basmala, cinq lignes pleines. Où finit chaque ligne : [verset, premier mot, dernier mot exclu], compté dans le texte du Moushaf. */
const NABA: [number, number, number][][] = [[[1, 0, 2], [2, 0, 1]], [[2, 1, 3], [3, 0, 1]], [[3, 1, 4]], [[4, 0, 2]], [[5, 0, 3]]];
const coran = (st: Style, c: Theme) => {
  const S = DONNEES.coran.find((x) => x.s === 78)!, V = S.v.map((v) => v.split(" ")), em = (DR - G) / 6.62, large = (DR - G) / em; let s = "";
  const lignes = NABA.map((l) => remplir(l.flatMap(([v, a, b]): Marque[] => [...V[v - 1].slice(a, b).map((mot) => ({ mot, v })), ...(b === V[v - 1].length ? [{ w: 0.9, pres: true, v }] : [])]), large, 4).P as (Place & { v: number })[]);
  const cartouche = (y: number, h: number) => bandeau(c, y, h, t(`سُورَةُ ${S.titre}`, 500, y + h * 0.66, h * 0.62, c.surLavis, { f: ARABE })), eb = em * 0.86, bas = (y: number) => posee(remplir(S.basmala.split(" ").map((mot) => ({ mot })), (DR - G) / eb, 6).P, G, y, eb, c, () => 0), droite = `سُورَةُ ${S.titre} ${enArabe(1)} - ${enArabe(5)}`, gauche = "الجزء ٣٠";
  const y0 = st === "bandes" ? 414 : 432, h = 231, base = (i: number) => y0 + i * h + h * 0.625;
  if (st === "cahier") { s += cadre(c, true) + reperes(c, gauche, droite, true, 78) + cartouche(108, 118) + bas(344); for (let i = 0; i <= 5; i++) s += trait(G, y0 + i * h, DR, y0 + i * h, c.filet); lignes.forEach((P, i) => { s += posee(P, G, base(i), em, c, (p) => (p as Marque).v!); }); }
  else if (st === "tableau") {
    s += cadre(c, true) + reperes(c, gauche, droite, true, 78) + cartouche(108, 118) + bas(344) + rect(G - 14, y0, DR - G + 28, 5 * h, c.fond);
    for (let i = 1; i < 5; i += 2) s += rect(G - 14, y0 + i * h, DR - G + 28, h, c.bande); for (let i = 1; i < 5; i++) s += trait(G - 14, y0 + i * h, DR + 14, y0 + i * h, c.filet, 2.4); s += `<rect x="${G - 14}" y="${y0}" width="${DR - G + 28}" height="${5 * h}" fill="none" stroke="${c.violet}" stroke-width="3"/>`;
    lignes.forEach((P, i) => { s += posee(P, G, base(i), em, c, (p) => (p as Marque).v!); });
  } else {
    // Un verset sur deux sur un fond violet, l'autre sur un fond crème : on voit où chacun commence et finit. La bande, elle, garde la même longueur.
    s += rect(0, 0, 1000, 190, c.fort) + t(droite, DR, 60, 34, c.douxFort, { f: ARABE, a: "start" }) + t(gauche, G, 60, 34, c.douxFort, { f: ARABE, a: "end" }) + t(`سُورَةُ ${S.titre}`, 500, 146, 84, c.surFort, { f: ARABE }) + ornement(G + 28, 124, 70, c.douxFort) + ornement(DR - 28, 124, 70, c.douxFort) + bas(328);
    lignes.forEach((P, i) => {
      const y = y0 + i * h, H = h - 14, id = `b${i}`; s += `<clipPath id="${id}"><rect x="${G - 20}" y="${y}" width="${DR - G + 40}" height="${H}" rx="30"/></clipPath><g clip-path="url(#${id})">`; let x = DR + 20;
      P.forEach((p, k) => { const q = P[k + 1]; if (q && q.v === p.v) return; const fin = q ? G + ((p.x - p.large + q.x) / 2) * em : G - 20; s += rect(fin, y, x - fin, H, p.v % 2 ? c.bande : c.autre); x = fin; }); s += `</g>${posee(P, G, base(i) - 8, em, c, (p) => (p as Marque).v!)}`;
    });
  }
  return s + pied(c, 1);
};

/** Au réveil : le dessin, la parole sur des lignes de même longueur, sa lecture et son sens. */
const invocation = (st: Style, c: Theme) => {
  const Q = DONNEES.classe.illustres.paroles["inv-9"], M = Q.ar.split(" "), L = [M.slice(0, 4).join(" "), M.slice(4).join(" ")], image = (x: number, y: number, l: number, h: number) => { const m = imageDe("reveil", { femme: false, enfant: true }).replace("<svg ", `<svg x="${x}" y="${y}" width="${l}" height="${h}" `); return m; }; let s = "";
  const arche = (y: number, h: number, l = DR - G, r = 200) => `<path d="M${500 - l / 2} ${y + h}V${y + r}a${r} ${r} 0 0 1 ${r} -${r}H${500 + l / 2 - r}a${r} ${r} 0 0 1 ${r} ${r}V${y + h}Z" fill="${c.lavis}"/>`;
  if (st === "cahier") {
    const em = taillePour(L, DR - G, 124), y1 = 868, h = 212; s += cadre(c, false) + reperes(c, "Les invocations", "Au lever et au coucher") + arche(104, 620) + image(G, 104, DR - G, 620) + t("Au réveil, on dit :", 500, 806, 44, c.encre, { f: TITRE, g: 600 });
    L.forEach((l, i) => { s += trait(G, y1 + i * h - 18, DR, y1 + i * h - 18, c.filet) + parole(l, G, DR, milieu(y1 - 18 + i * h, h, em, l.split(" ")), em, c); }); s += trait(G, y1 + 2 * h - 18, DR, y1 + 2 * h - 18, c.filet);
    const lit = phrase(Q.lit, 500, y1 + 2 * h + 46, 860, 36, c.accent, { g: 600 }); s += lit.svg + phrase(Q.fr, 500, y1 + 2 * h + 46 + lit.n * 49 + 12, 860, 33, c.doux, { g: 500 }).svg;
  } else if (st === "tableau") {
    const y0 = 108, T = 88, I = 548, em = taillePour(L, DR - G - 44, 122), h = 214, y1 = y0 + I, y2 = y1 + T + 2 * h, B = 1592, m = 500; s += cadre(c, true) + reperes(c, "Les invocations", "Au lever et au coucher", false, 82);
    const id = "im"; s += `<clipPath id="${id}"><rect x="${G}" y="${y0}" width="${DR - G}" height="${B - y0}" rx="16"/></clipPath><g clip-path="url(#${id})">` + rect(G, y0, DR - G, B - y0, c.fond) + rect(G, y0, DR - G, I, c.lavis) + image(G + 10, y0 + 6, DR - G - 20, I - 6) + rect(G, y1, DR - G, T, c.fort) + t("Au réveil, on dit", 500, y1 + 56, 42, c.surFort, { f: TITRE, g: 700 });
    L.forEach((l, i) => { s += (i ? trait(G, y1 + T + i * h, DR, y1 + T + i * h, c.filet, 2.4) : "") + parole(l, G + 22, DR - 22, milieu(y1 + T + i * h, h, em, l.split(" ")), em, c); });
    s += rect(G, y2, DR - G, 58, c.lavis) + t("Lecture", (G + m) / 2, y2 + 40, 29, c.surLavis, { g: 700 }) + t("Sens", (m + DR) / 2, y2 + 40, 29, c.surLavis, { g: 700 }) + trait(m, y2, m, B, c.filet, 2.4) + phrase(Q.lit, G + 28, y2 + 120, m - G - 50, 40, c.accent, { a: "start", g: 600 }).svg + phrase(Q.fr, m + 28, y2 + 120, DR - m - 50, 38, c.encre, { a: "start", g: 500 }).svg + "</g>";
    s += `<rect x="${G}" y="${y0}" width="${DR - G}" height="${B - y0}" rx="16" fill="none" stroke="${c.violet}" stroke-width="3"/>`;
  } else {
    const em = taillePour(L, DR - G - 20, 122), y0 = 186, I = 604, y1 = y0 + I + 14, h = 212, y2 = y1 + 2 * (h + 14); s += tete(c, "Au réveil, on dit :", "Les invocations"); s += rect(G - 20, y0, DR - G + 40, I, c.lavis, 34) + image(G, y0 + 10, DR - G, I - 10);
    L.forEach((l, i) => { const y = y1 + i * (h + 14); s += rect(G - 20, y, DR - G + 40, h, c.bande, 30) + parole(l, G + 10, DR - 10, milieu(y, h, em, l.split(" ")), em, c); });
    s += rect(G - 20, y2, DR - G + 40, 1596 - y2, c.autre, 30); const lit = phrase(Q.lit, 500, y2 + 72, 840, 38, c.accent, { g: 600 }); s += lit.svg + phrase(Q.fr, 500, y2 + 72 + lit.n * 51 + 14, 840, 36, c.encre, { g: 500 }).svg;
  }
  return s + pied(c, 9);
};

const PAGES: Record<Nom, (st: Style, c: Theme) => string> = { alphabet, lettres, voyelles, coran, invocation };
let pret = false;
export const page = (st: Style, n: Nom, theme: keyof typeof THEMES) => { if (!pret) { preparer(); ajouterPoints(DONNEES.classe.formes.points, DONNEES.classe.formes.descend); pret = true; } const c = THEMES[theme]; return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1700" role="img">${rect(0, 0, 1000, 1700, c.fond)}${PAGES[n](st, c)}</svg>`; };
