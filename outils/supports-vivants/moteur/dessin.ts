/**
 * Le trait des pages de classe : des couleurs, des textes, des cadres, une ligne pleine. Une page est un dessin de 1000 sur 1700, le même sur tous les écrans ; l'application la redessine telle quelle
 * (outils/supports-classe/decrire.js), dans les couleurs claires ou sombres du téléphone.
 *
 * Tout texte est posé par son milieu : le navigateur et l'application n'ont pas tout à fait les mêmes largeurs, un milieu ne bouge pas.
 */
import { derniere, Ecriture, Element, mesurer, Place, preparer as preparerLignes, ramasser, Traits } from "./ligne";
import { arabeRond } from "./scene";
import { arabe, autre, coupees, dire, droit, langue, place, retourner, serrees, source, tourne } from "./langue";

/** Les couleurs de l'application (`app_palette.dart`) : sur une page claire, sur une page sombre. `filet` : assez visible pour guider l'œil, assez pâle pour ne pas gêner la lecture. `second` : l'autre moitié d'un dessin en deux temps. */
export const COULEURS = {
  fond: ["#FFFFFF", "#272734"], encre: ["#110E20", "#F5F2FA"], doux: ["#655E70", "#AEB1CE"], accent: ["#6538E4", "#C9AEFF"], violet: ["#8652E6", "#BA98FB"], lavis: ["#EEE6FA", "#3A2C4D"], surLavis: ["#4E2983", "#E8D8FF"],
  filet: ["#D9CFEA", "#4A4860"], bande: ["#F2ECFD", "#343346"], autre: ["#FBF4E4", "#433259"], surAutre: ["#755200", "#E8D8FF"], fort: ["#4E2983", "#3A2360"], surFort: ["#FFFFFF", "#F5F2FA"], douxFort: ["#DCCAFD", "#C9AEFF"],
  regle: ["#D3BDFB", "#6A50A8"], long: ["#98D4AE", "#1F6A4C"], eau: ["#2F86C5", "#86D0FF"], second: ["#E3D6F8", "#48375F"],
  pale: ["#8D849E", "#9A97B4"], // plus clair que l'encre, encore assez foncé pour se lire en grand : le début d'une suite, rappelé en haut de la page
} satisfies Record<string, [string, string]>;
export type Role = keyof typeof COULEURS;
/** Une couleur, par son rôle : la page la prend dans son style (`style`), l'application dans sa table claire ou sombre. */
export const c = Object.fromEntries(Object.keys(COULEURS).map((k) => [k, `var(--p-${k})`])) as Record<Role, string>;
export const styleDe = (sombre = false) => Object.entries(COULEURS).map(([k, v]) => `--p-${k}:${v[sombre ? 1 : 0]}`).join(";");

/** Les polices. Pour l'arabe : l'écriture du Moushaf, pour le Coran et nos lettres ; l'écriture courante, avec les deux points du yâ final, pour tout ce qui n'est pas du Coran (pilote, 24/12/2026). */
export const TEXTE = "'Plus Jakarta Sans'", TITRE = "'DM Sans'", ARABE = "UthmanicHafs", COURANTE = "Taha", LARGE = 1000, HAUT = 1700;
/** Nos phrases en arabe ont la même écriture courante que nos mots, avec leurs voyelles (directeur, 02/01/2027 : « tu n'utilises pas la bonne police arabe ni les voyelles harakat »). Son trait est plus petit que celui d'une lettre latine de même taille, et ses signes prennent de la hauteur : `NASKH`, `SAUT_NASKH`. */
const NASKH = 1.24, SAUT_NASKH = 1.72;
const enArabique = (f: string) => f === ARABE || f === COURANTE;
/** Les deux bords de l'écriture, et les deux bords des bandes : sur toutes les pages, tout s'y aligne. */
export const G = 50, DR = 950, BG = 30, BD = 970;
/** Là où finit le corps de la page ; la ligne d'écriture du numéro est dessous. */
export const BAS = 1594;
export const ORNEMENT = "M228.502 0C354.698 0 457 102.213 457 228.299V698.096C408.62 720.609 356.414 736.289 301.62 743.89V237.916L38.32 192.029L220.509 296.623V642.457L0 704.176V228.299C0 212.619 -.114 187.909 5.705 173.305C32.073 75.739 122.912 0 228.502 0Z";
export const enArabe = (n: number | string) => String(n).replace(/\d/g, (x) => "٠١٢٣٤٥٦٧٨٩"[Number(x)]);

/** ﷺ est un mot entier dans un seul signe : il se grossit pour se lire à côté du français. */
const SALLA = 1.4;
/** Les morceaux d'une phrase : ce qui n'est pas dans sa police a la sienne. ﷺ et une lettre arabe, l'écriture courante ; ۩, le signe de la prosternation, celle du Moushaf. */
const SIGNES = /([\uFDFA\u06E9])/, LETTRES = /([\uFDFA\u06E9\u0621-\u064a])/;
const morceau = (m: string, k: number, f: string): [string, number] => (m === "\u06E9" ? [ARABE, k * 1.5] : m === "\uFDFA" || (!enArabique(f) && /[\u0621-\u064a]/.test(m)) ? [COURANTE, k * SALLA] : [f, k]);
const toile = document.createElement("canvas").getContext("2d")!;
export const r2 = (v: number) => Math.round(v * 100) / 100;
/** Les polices dont une page a besoin : elle se mesure avant de se dessiner. */
const POLICES: [string, string][] = [["400 40px UthmanicHafs", "ب"], ["400 40px Taha", "ب"], ["700 40px 'DM Sans'", "a"], ["500 40px 'Plus Jakarta Sans'", "a"], ["600 40px 'Plus Jakarta Sans'", "a"], ["700 40px 'Plus Jakarta Sans'", "a"]];
let pretes: Promise<void> | null = null;
/** À attendre avant de dessiner la première page. */
export const polices = () => (pretes ??= Promise.all(POLICES.map(([f, x]) => document.fonts.load(f, x))).then(() => preparerLignes()));

type Ancre = "start" | "middle" | "end";
type Options = { a?: Ancre; f?: string; g?: number };
/** DM Sans change de forme avec sa taille, de 9 à 40 points. L'application dessine un titre dans la forme de sa taille (`opszPour`, lib/core/theme/app_typography.dart) : la page fait de même, et le mesure ainsi. Sinon, un titre posé à gauche se décalait dans l'application. */
const forme = (taille: number) => r2(Math.max(9, Math.min(40, taille)));
/** La largeur d'un texte. */
export const largeur = (s: string, taille: number, f = TEXTE, g = 600) => { const k = f === TITRE ? forme(taille) : 200; toile.font = `${enArabique(f) ? 400 : g} ${k}px ${f}`; toile.direction = enArabique(f) ? "rtl" : "ltr"; toile.textAlign = "left"; return (toile.measureText(s).width / k) * taille; };
const texte = (s: string, x: number, y: number, taille: number, couleur: string, f: string, g: number, plus = "") => `<text x="${r2(x)}" y="${r2(y)}" font-family="${f}" font-size="${r2(taille)}" font-weight="${enArabique(f) ? 400 : g}" text-anchor="middle" fill="${couleur}"${enArabique(f) ? ' direction="rtl"' : ""}${f === TITRE ? ` style="font-variation-settings:'opsz' ${forme(taille)}"` : ""}${plus}>${s}</text>`;
/** Un texte sur une ligne. `a` : ce que `x` désigne, dans le sens de lecture : le début, le milieu ou la fin. La formule ﷺ est un seul signe, dans une autre police, comme une lettre arabe dans une phrase en français : le texte se pose alors en morceaux. */
export const t = (s: string, x: number, y: number, taille: number, couleur: string, o: Options = {}): string => {
  const { a = "middle", f = TEXTE, g = 600 } = o; if (autre() && !enArabique(f)) return bloc([s], s, largeur(s, taille, f, g) * AISE, x, y, taille, couleur, o, 1.34);
  if (tourne()) { const l = s.split(/(\uFDFA)/).filter(Boolean).reduce((n, m) => n + largeur(m, m === "\uFDFA" ? taille * SALLA : taille, m === "\uFDFA" ? COURANTE : f, g), 0), g0 = place(a === "start" ? x - l : a === "middle" ? x - l / 2 : x, l); return droit(() => t(s, g0 + l, y, taille, couleur, { ...o, a: "start" })); }
  const X = s.split(enArabique(f) ? SIGNES : LETTRES).filter(Boolean).map((m): [string, string, number, number] => { const [p, k] = morceau(m, taille, f), x = m.replace(/^ | $/g, "\u00a0"); return [x, p, k, largeur(x, k, p, g)]; }), l = X.reduce((n, x) => n + x[3], 0), sens = enArabique(f) ? -1 : 1;
  let ici = x - sens * (a === "start" ? 0 : a === "middle" ? l / 2 : l); return X.map(([m, p, k, w]) => { const z = texte(m, ici + (sens * w) / 2, y, k, couleur, p, g); ici += sens * w; return z; }).join("");
};
/** Un seul mot, une ligne déjà posée : dans une autre langue, ils peuvent dépasser un peu le français ; et jusqu'où une phrase rétrécit avant que les programmes s'arrêtent. */
const AISE = 1.16, MOINDRE = 0.7;
/** Une phrase dans une autre langue, à la place exacte de la française : `L`, ses lignes ; `s`, la phrase entière ; `l`, la largeur qu'elle avait. La taille baisse tant qu'elle dépasse. Un début de phrase reste en face de sa puce ; un titre, et un texte au milieu, restent au milieu de leur place. */
const bloc = (L: string[], s: string, l: number, x: number, y: number, taille: number, coul: string, o: Options, saut: number): string => {
  const d = dire(s); if (!d) return ""; const { a = "middle", g = 600 } = o, lettres = arabe() && /[\u0621-\u064a]/.test(d), haute = lettres ? 1.5 : 1.3, f = lettres ? COURANTE : (o.f ?? TEXTE), pas = lettres ? Math.max(saut, SAUT_NASKH) : saut, haut = (L.length - 1) * saut * taille + taille * haute;
  let k = taille, M = couper(d, l, k, f, g); while ((M.some((m) => mesure(m, k, f, g) > l + 0.5) || (M.length - 1) * pas * k + k * haute > haut + 1) && k > taille * MOINDRE) { k -= taille * 0.02; M = couper(d, l, k, f, g); } if (k <= taille * MOINDRE) serrees.set(`${langue()} | ${d}`, `${L.length} ligne(s) de ${Math.round(l)}, en ${Math.round(taille)}`);
  const y0 = y - taille * 0.35 + k * 0.35 + (a === "start" && o.f !== TITRE ? 0 : (((L.length - 1) * saut * taille - (M.length - 1) * pas * k) / 2));
  return M.map((m, i) => { const w = mesure(m, k, f, g), X = place(a === "start" ? x : a === "middle" ? x - w / 2 : x - w, w); return morceaux(m, X, y0 + i * pas * k, k, coul, f, g); }).join("");
};
/** Une ligne en morceaux, dans le sens de la langue : ﷺ, et dans une phrase anglaise une lettre arabe, ont leur écriture. `X` : le bord gauche. */
const enMorceaux = (s: string, k: number, f: string): [string, string, number][] => s.split(enArabique(f) ? SIGNES : LETTRES).filter(Boolean).map((m) => { const [p, z] = morceau(m, k, f); return [m.replace(/^ | $/g, "\u00a0"), p, p === f && enArabique(f) ? z * NASKH : z]; });
const mesure = (s: string, k: number, f: string, g: number) => enMorceaux(s, k, f).reduce((n, [m, p, z]) => n + largeur(m, z, p, g), 0);
const morceaux = (s: string, X: number, y: number, k: number, coul: string, f: string, g: number) => { const P = enMorceaux(s, k, f); let ici = X; return (enArabique(f) ? P.reverse() : P).map(([m, p, z]) => { const w = largeur(m, z, p, g), q = texte(m, ici + w / 2, y, z, coul, p, g); ici += w; return q; }).join(""); };
/** Où une phrase va à la ligne : le moins de lignes possible, puis des lignes de même longueur. */
const couper = (s: string, l: number, k: number, f: string, g: number) => { const M = s.split(" "), a = (z: number) => { const L: string[] = []; for (const m of M) { const e = L.length ? `${L[L.length - 1]} ${m}` : m; if (L.length && mesure(e, k, f, g) <= z) L[L.length - 1] = e; else L.push(m); } return L; }; const n = a(l).length; if (n === 1) return [s]; let bas = 0, haut = l; for (let i = 0; i < 12; i++) { const z = (bas + haut) / 2, L = a(z); if (L.length <= n && L.every((m) => mesure(m, k, f, g) <= z)) haut = z; else bas = z; } return a(haut); };
export const rect = (x: number, y: number, l: number, h: number, fond: string, r = 0, plus = "") => `<rect x="${r2(place(x, l))}" y="${r2(y)}" width="${r2(l)}" height="${r2(h)}" rx="${r}" fill="${fond}" ${plus}/>`;
type Coins = [number, number, number, number];
const sens = ([a, b, d, e]: Coins): Coins => (tourne() ? [b, a, e, d] : [a, b, d, e]);
const bord = (x0: number, y: number, l: number, h: number, C: Coins) => { const x = place(x0, l), [a, b, d, e] = sens(C), arc = (r: number, u: number, v: number) => (r ? `a${r} ${r} 0 0 1 ${u} ${v}` : ""); return `M${r2(x + a)} ${r2(y)}H${r2(x + l - b)}${arc(b, b, b)}V${r2(y + h - d)}${arc(d, -d, d)}H${r2(x + e)}${arc(e, -e, -e)}V${r2(y + a)}${arc(a, a, -a)}Z`; };
/** Un rectangle dont chaque coin a son rayon : haut gauche, haut droit, bas droit, bas gauche. */
export const coins = (x: number, y: number, l: number, h: number, C: Coins, fond: string) => `<path data-r="${[...[place(x, l), y, l, h].map(r2), ...sens(C)].join(" ")}" fill="${fond}" d="${bord(x, y, l, h, C)}"/>`;
let cadres = 0;
/** Un cadre de couleur, et ce qu'il porte : rien n'en sort. */
export const fenetre = (x: number, y: number, l: number, h: number, C: Coins, fond: string, dedans: string) => { const id = `fe${++cadres}`; return `${coins(x, y, l, h, C, fond)}<clipPath id="${id}"><path d="${bord(x, y, l, h, C)}"/></clipPath><g clip-path="url(#${id})">${dedans}</g>`; };
export const trait = (x1: number, y1: number, x2: number, y2: number, coul: string, e = 2) => `<path d="M${r2(place(x1))} ${r2(y1)}L${r2(place(x2))} ${r2(y2)}" stroke="${coul}" stroke-width="${e}" fill="none"/>`;
export const rond = (cx: number, cy: number, r: number, fond: string) => `<circle cx="${r2(place(cx))}" cy="${r2(cy)}" r="${r2(r)}" fill="${fond}"/>`;
export const ornement = (cx: number, cy: number, h: number, coul: string, creux = false) => `<g transform="translate(${r2(place(cx) - (h * 457) / 744 / 2)} ${r2(cy - h / 2)}) scale(${(h / 744).toFixed(4)})"><path d="${ORNEMENT}" ${creux ? `fill="none" stroke="${coul}" stroke-width="44"` : `fill="${coul}"`}/></g>`;

/** Un nombre en chiffres arabes, posé par le milieu de son encre. */
const chiffre = (cx: number, cy: number, k: number, n: number) => { const x = enArabe(n); toile.font = `400 200px ${ARABE}`; toile.textAlign = "center"; toile.direction = "rtl"; const m = toile.measureText(x); return texte(x, cx + ((m.actualBoundingBoxLeft - m.actualBoundingBoxRight) / 400) * k, cy + ((m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 400) * k, k, c.encre, ARABE, 400); };
/** Le numéro de la page : un rond, comme dans le Moushaf de l'application. */
const borne = (cx: number, cy: number, em: number, n: number) => `<circle cx="${r2(cx)}" cy="${r2(cy)}" r="${r2(em * 0.438)}" fill="none" stroke="${c.accent}" stroke-width="${r2(Math.max(1.6, em * 0.024))}"/>${chiffre(cx, cy, em * (n > 99 ? 0.5 : n > 9 ? 0.62 : 0.72), n)}`;
/** Huit lobes, chacun une petite arche : les cotes de `rosace_verset.dart` (le dessin retenu pour le Moushaf, 24/12/2026), pour un rayon de 100 entre deux lobes. */
const LOBES = (() => { const P = Array.from({ length: 9 }, (_, i) => { const a = -Math.PI / 2 + ((2 * i + 1) * Math.PI) / 8; return `${r2(100 * Math.cos(a))} ${r2(100 * Math.sin(a))}`; }); return `M${P[0]}${P.slice(1).map((x) => `A46 46 0 0 1 ${x}`).join("")}Z`; })(), BORD_LOBES = 112.9;
/** Le numéro d'un verset, dans sa rosace. Elle prend la même place que le rond d'avant : aucun mot ne bouge. */
export const rosace = (cx: number, cy: number, em: number, n: number) => { const r = em * 0.438; return `<g data-dessin="1" data-rosace="${[cx, cy, r].map(r2).join(" ")}" transform="translate(${r2(cx)} ${r2(cy)}) scale(${(r / BORD_LOBES).toFixed(4)})"><path d="${LOBES}" fill="none" stroke="${c.accent}" stroke-width="8" stroke-linejoin="round"/></g>${chiffre(cx, cy, em * (n > 99 ? 0.5 : n > 9 ? 0.57 : 0.66), n)}`; };
/** Le bas de la page : son numéro. À la première page d'un livre, une fois pour toutes (pilote, 23/12/2026) : un trait plus long entre deux lettres remplit la ligne, il n'allonge pas le son. `sansPoints` : au début de « Lire dans le Coran », l'élève passe de notre yâ à celui du Mushaf (pilote, 24/12/2026). `encadree` : sur une page à cadre, ces deux lignes montent, pour ne pas passer sur le filet du bas. */
export const pied = (n: number, trait = false, sansPoints = false, encadree = false) => {
  const [haut, pas] = encadree ? [1624, 26] : [1640, 27], deux = (L: string[], x: number, a: Ancre) => phrase(coupees(L, L.join(" "), 330), x, haut, 22, c.doux, { a }, pas / 22);
  return borne(500, 1646, 50, n) + retourner(500, () => (trait ? deux(["Un trait plus long", "ne change pas la lecture."], G, "start") : "") + (sansPoints ? deux(["Dans le Mushaf, en fin de mot,", "le ي s'écrit sans points."], DR, "end") : ""));
};
/** Le numéro d'une ligne, dans un petit rond, à droite. */
export const numero = (n: number, x: number, y: number, coul: string = c.surLavis) => rond(x, y, 28, c.fond) + t(String(n), x, y + 11, 30, coul, { g: 700 });

// ───────── Les bords ─────────
/** Le cadre du Moushaf de l'application : un ornement en haut et en bas, entre deux filets. */
export const cadre = () => {
  const e = 34, y = [e / 2, HAUT - e / 2], h = e * 0.8, l = (h * 457) / 744; let s = "";
  for (const v of y) s += ornement(500, v, h, c.violet) + ornement(500 - l * 1.5, v, h * 0.68, c.violet, true) + ornement(500 + l * 1.5, v, h * 0.68, c.violet, true) + trait(e * 0.5, v, 500 - l * 2.4, v, c.violet, 2.4) + trait(500 + l * 2.4, v, LARGE - e * 0.5, v, c.violet, 2.4);
  return s + trait(e * 0.5, y[0], e * 0.5, y[1], c.violet, 2.4) + trait(LARGE - e * 0.5, y[0], LARGE - e * 0.5, y[1], c.violet, 2.4) + rect(e * 0.95, e * 0.95, LARGE - e * 1.9, HAUT - e * 1.9, "none", 0, `stroke="${c.filet}" stroke-width="1.6"`);
};
/** En haut d'un tableau : le livre à gauche, l'endroit à droite. */
export const reperes = (gauche: string, droite: string) => retourner(500, () => t(gauche, G, 82, 27, c.doux, { a: "start" }) + t(droite, DR, 82, 27, c.doux, { a: "end" }));
/** Le titre français d'une leçon dont la règle reçoit son nom : il garde sa taille, et le nom arabe se pose juste au-dessus. */
const sousLeNom = (titre: string, francais: string) => lignesDe(francais, DR - G - largeur(titre, 52, TITRE, 700) - 44, 28, { g: 700 });
/** La hauteur de l'en-tête : la même partout, sauf quand il porte un nom arabe et un titre français de deux lignes. */
export const hautTete = (titre: string, francais?: string, arabe?: string) => (arabe && francais && sousLeNom(titre, francais).length > 1 ? 212 : 160);
/** L'en-tête des bandes : un aplat, d'un bord à l'autre de la page. `droite` : une ou deux lignes ; `arabe` : le nom arabe d'une règle, à la place de la première, ou au-dessus des deux. */
export const tete = (titre: string, droite: string[], arabe?: string) => retourner(500, () => {
  const l = arabe ? largeur(arabe, 50, COURANTE) : 0, place = DR - G - largeur(titre, 52, TITRE, 700) - 44, longue = !arabe && droite.length > 1 && largeur(droite[0], 30, TEXTE, 700) > place, L = longue ? lignesDe(droite[0], place, 28, { g: 700 }) : [], seule = L.length === 1; // un peu plus petit, le titre tient parfois sur une ligne : il se pose alors comme les autres
  if (arabe && droite.length > 1) { const N = sousLeNom(titre, droite[0]), h = hautTete(titre, droite[0], arabe), y = N.length > 1 ? 112 : 102; return rect(0, 0, LARGE, h, c.fort) + t(titre, G, h / 2 + 20, 52, c.surFort, { a: "start", f: TITRE, g: 700 }) + t(arabe, DR, y - 46, 44, c.surFort, { f: COURANTE, a: "start" }) + phrase(N, DR, y, 28, c.surFort, { a: "end", g: 700 }, 1.25) + t(droite[1], DR, y + 3 + N.length * 35, 25, c.douxFort, { a: "end" }); }
  return rect(0, 0, LARGE, 160, c.fort) + t(titre, G, 100, 52, c.surFort, { a: "start", f: TITRE, g: 700 }) + (arabe ? t(arabe, DR - l, 76, 50, c.douxFort, { f: COURANTE, a: "end" }) + t(droite[0], DR, 128, 27, c.douxFort, { a: "end" })
    : longue ? phrase(L, DR, seule ? 78 : 54, 28, c.surFort, { a: "end", g: 700 }, 1.25) + t(droite[1], DR, seule ? 120 : 130, 25, c.douxFort, { a: "end" }) : droite.length > 1 ? t(droite[0], DR, 78, 30, c.surFort, { a: "end", g: 700 }) + t(droite[1], DR, 120, 25, c.douxFort, { a: "end" }) : t(droite[0], DR, 98, 28, c.douxFort, { a: "end" }));
});
/** Le même, sur les pages qui suivent. */
export const teteFine = (gauche: string, droite: string) => retourner(500, () => rect(0, 0, LARGE, 84, c.fort) + t(gauche, G, 53, 32, c.surFort, { a: "start", f: TITRE, g: 700 }) + t(droite, DR, 52, 25, c.douxFort, { a: "end" }));
/** Le plus long des 114 noms de sourates, en cadratins : celui d'Al-Mursalât (`cadre_ornement.dart`). Le médaillon a cette largeur-là partout. */
export const NOM_LE_PLUS_LONG = 4.76;
/**
 * L'en-tête d'une sourate, sur le dessin retenu pour le Moushaf (directeur, 24/12/2026 : « L'entête de la 3 mais le conteneur du nom doit avoir la même largeur pour toutes les sourates avec n'importe quel nom ») :
 * le nom dans un médaillon d'une seule largeur, deux filets, et la porte de la marque à chaque bord. Ici, sur le bandeau violet que le directeur a choisi pour les pages.
 */
export const enTete = (nom: string, y: number, taille = 80) => {
  const l = (NOM_LE_PLUS_LONG + 1) * taille, h = 144, g0 = 500 - l / 2, a = h * 0.23, e = h / 2 - a, g = g0 + a, d = 500 + l / 2 - a, H = y - h / 2, B = y + h / 2, u = taille, arc = (r: number, s: 0 | 1, X: number, Y: number) => `A${r2(r)} ${r2(r)} 0 0 ${s} ${r2(X)} ${r2(Y)}`;
  // Un panneau dont chaque bout est une arche couchée entre deux épaules.
  const tour = `M${r2(g + e)} ${r2(H)}H${r2(d - e)}${arc(e, 0, d, y - a)}${arc(a, 1, d, y + a)}${arc(e, 0, d - e, B)}H${r2(g + e)}${arc(e, 0, g, y + a)}${arc(a, 1, g, y - a)}${arc(e, 0, g + e, H)}Z`, porte = 78;
  return [porte, LARGE - porte].map((x) => { const s = x < 500 ? -1 : 1, X0 = 500 + s * (l / 2 + u * 0.2), X1 = x - s * u * 0.46; return ornement(x, y, 70, c.douxFort) + [-5, 5].map((k) => trait(X0, y + k, X1, y + k, c.douxFort, 2.2)).join(""); }).join("") + `<path d="${tour}" fill="${c.lavis}" stroke="${c.douxFort}" stroke-width="3.4" stroke-linejoin="round"/>` + t(nom, 500, y + 0.277 * taille, taille, c.surLavis, { f: ARABE });
};
/** « Sourate An-Naba', 1 - 5 », en arabe, depuis le bord droit. Le petit trait se dessine : la police du Moushaf n'en a pas, et l'application n'irait pas en chercher un ailleurs. */
export const versetsDe = (nom: string, v1: number, v2: number, x: number, y: number, taille: number, coul: string) => {
  const d = `${nom} ${enArabe(v1)}`, m = y - taille * 0.2, a = x - largeur(d, taille, ARABE) - taille * 0.24, b = a - taille * 0.3, o: Options = { f: ARABE, a: "start" };
  return t(d, x, y, taille, coul, o) + (v1 === v2 ? "" : trait(a, m, b, m, coul, r2(taille * 0.07)) + t(enArabe(v2), b - taille * 0.24, y, taille, coul, o));
};

// ───────── Des lettres et des syllabes, une par une ─────────
const encre = (x: string, f: Ecriture) => { toile.font = `400 200px ${f}`; toile.direction = "rtl"; toile.textAlign = "center"; const m = toile.measureText(x); return { g: m.actualBoundingBoxLeft / 200, d: m.actualBoundingBoxRight / 200, h: m.actualBoundingBoxAscent / 200, b: m.actualBoundingBoxDescent / 200 }; };
const boites = new Map<string, ReturnType<typeof encre>>();
/** L'encre d'une lettre ou d'un mot, de part et d'autre de son milieu et de sa ligne, en cadratins. */
export const boite = (x: string, f: Ecriture = ARABE) => { const cle = f + x; let b = boites.get(cle); if (!b) boites.set(cle, (b = encre(x, f))); return b; };
/** Ce qu'une case écrit, et son écriture : « =mot », un mot du Moushaf ; « ~mot », l'écriture de tous les jours (« _ » : une espace dans la même case) ; tout le reste, nos lettres et nos syllabes. */
export const ecrite = (x: string): [string, Ecriture] => (x[0] === "~" ? [x.slice(1).replace(/_/g, " "), COURANTE] : [x[0] === "=" ? x.slice(1) : x, ARABE]);
/** Dans une case, l'écriture de tous les jours est plus petite d'un huitième : à la même taille, ses lettres paraissent plus grandes que celles du Moushaf. */
const CORPS = 0.88;
const encreDe = (x: string, f?: Ecriture) => { if (f) return boite(x, f); const b = boite(...ecrite(x)), k = x[0] === "~" ? CORPS : 1; return { h: b.h * k, b: b.b * k, g: b.g * k, d: b.d * k }; };
const sommet = (X: string[], f?: Ecriture) => Math.max(...X.map((x) => encreDe(x, f).h)), fond = (X: string[], f?: Ecriture) => Math.max(...X.map((x) => encreDe(x, f).b));
export const haute = (X: string[], f?: Ecriture) => sommet(X, f) + fond(X, f);
export const large = (x: string) => encreDe(x).g + encreDe(x).d;
/** La ligne d'écriture qui met ces lettres au milieu de leur ligne, pas plus haut ni plus bas. */
export const milieu = (haut: number, h: number, em: number, X: string[], f?: Ecriture) => haut + h / 2 + ((sommet(X, f) - fond(X, f)) / 2) * em;
/** La ligne d'écriture d'une bande de texte du Moushaf, haute de `h`, depuis son milieu : au même endroit partout ; un peu plus bas, pour toute la page, quand un signe haut (une voyelle sur une hamza, un signe d'arrêt) sortirait de sa bande. */
export const assiette = (X: string[], h: number, em: number, f?: Ecriture) => Math.max(0.21, Math.min(sommet(X, f) - h / 2 / em, (sommet(X, f) - fond(X, f)) / 2)) * em;
/** Une lettre, l'encre au milieu de sa case. Un mot du Mushaf, et un mot de tous les jours, gardent leurs points à eux ; ceux de nos lettres sont ronds. */
export const lettre = (x: string, cx: number, y: number, em: number, coul: string = c.encre) => { const mot = "=~".includes(x[0]), [s, f] = ecrite(x), b = encreDe(x), m = cx + ((b.g - b.d) / 2) * em; return mot ? texte(s, m, y, x[0] === "~" ? em * CORPS : em, coul, f, 400, x[0] === "=" ? " data-coran" : "") : arabeRond(s, em, r2(m), r2(y), coul); };

// ───────── Une ligne pleine ─────────
export type Marque = Element & { v?: number; i?: number };
/** Le texte d'une ligne posée : les mots, avec leurs traits, et les marques de fin de verset. `x0` : le bord gauche. */
export const posee = (P: Place[], x0: number, y: number, em: number, f: Ecriture = ARABE) => P.map((p) => (p.mot ? texte(p.texte!, x0 + (p.x - p.large / 2) * em, y, em, c.encre, f, 400, ` data-mot="${p.mot}"${p.T.length ? ` data-traits="${p.T.map((x) => x.join(" ")).join(",")}"` : ""}`) : rosace(x0 + (p.x - p.large / 2) * em, y - em * 0.28, em, (p as Marque).v!))).join("");
/** Une ligne pleine, entre deux bords. Un mot seul ne va pas d'un bord à l'autre sans se déformer : il est au milieu, à peine allongé. `courte` : pour une dernière ligne, le plus grand blanc avant de la poser au milieu. */
export const pleine = (E: Marque[], x0: number, x1: number, em: number, courte = Infinity, f: Ecriture = ARABE, traits: Traits = 3) => { const seul = !E.slice(1).some((e) => !e.pres), r = derniere(E, (x1 - x0) / em, courte, f, traits); if (seul) r.P.forEach((p) => { p.x -= r.blanc / 2; }); return r.P as (Place & Marque)[]; };
/** Une ligne d'une parole : pleine, ou au milieu quand ses deux ou trois mots sont trop courts pour elle. */
export const parole = (s: string, x0: number, x1: number, y: number, em: number, f: Ecriture = COURANTE): string => { if (tourne()) { const g = place(x0, x1 - x0); return droit(() => parole(s, g, g + x1 - x0, y, em, f)); } const E = s.split(" ").map((mot) => ({ mot })); return posee(E.length > 1 ? ramasser(E, (x1 - x0) / em, f).P : pleine(E, x0, x1, em, Infinity, f), x0, y, em, f); };
/** La plus grande taille pour laquelle ces lignes tiennent entre deux bords. */
export const taillePour = (L: string[], place: number, max: number, f: Ecriture = COURANTE) => Math.min(max, ...L.map((l) => { const M = l.split(" ").map((x) => mesurer(x, f)); return place / (M.reduce((a, m) => a + m.w, 0) + (M.length - 1) * 0.24 - M[0].avant - M[M.length - 1].apres); }));

/** Où couper une phrase en français : le moins de lignes possible, puis des lignes de même longueur. On ne coupe qu'à une espace : « Al-Fatiha » et « on dit : » restent entiers. */
export const lignesDe = (s: string, place: number, taille: number, o: Options = {}) => {
  const mots = s.split(" "), w = (x: string) => x.split(SIGNES).reduce((n, m) => { const [p, k] = morceau(m, taille, o.f ?? TEXTE); return n + largeur(m, k, p, o.g); }, 0), couper = (l: number) => { const L: string[] = []; for (const m of mots) { const e = L.length ? `${L[L.length - 1]} ${m}` : m; if (L.length && w(e) <= l) L[L.length - 1] = e; else L.push(m); } return L; };
  const n = couper(place).length; let a = 0, b = place; for (let k = 0; k < 14; k++) { const m = (a + b) / 2, L = couper(m); if (L.length <= n && L.every((x) => w(x) <= m)) b = m; else a = m; } return coupees(couper(b), s, place);
};
export const phrase = (L: string[], x: number, y: number, taille: number, coul: string, o: Options = {}, saut = 1.34) => autre() && source(L) ? bloc(L, source(L)!.s, source(L)!.l, x, y, taille, coul, o, saut) : L.map((l, i) => t(l, x, y + i * taille * saut, taille, coul, o)).join("");
