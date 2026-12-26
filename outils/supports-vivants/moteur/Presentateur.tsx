/**
 * Sayyid Bilal et Sayyida Khadija, dessinés en code. COPIE du dessin des vidéos (`outils/video/studio/src/composants/Presentateur.tsx`,
 * 22/12/2026) : on ne change pas les personnes. Seul ajout des leçons : `langue`, le bout de la langue entre les dents (pour ث).
 *
 * Une seule tête par personnage, en « 2,5 D » : la tête est un empilement de tranches (largeur, profondeur) qu'on
 * tourne vraiment (`lacet`, `tangage`). Le contour, les yeux, les sourcils, le nez, la bouche, la barbe, les lunettes,
 * la calotte et le khimar sont des points posés sur cette surface : ils glissent, se resserrent du côté lointain et
 * s'élargissent du côté proche. Aucun fondu entre deux têtes : un demi-tour est continu.
 *
 * La bouche suit `bouche` (voix mesurée) par-dessus l'expression (`visage`, la bibliothèque `EXPRESSIONS` d'`Ustadh`).
 * La vie vient de `t` : clignements irréguliers mais toujours les mêmes pour un même instant, petits mouvements des
 * yeux, respiration, accents de tête selon `force`, hochements lents quand `ecoute` vaut 1.
 *
 * Gestes (`geste`) : les bras tournent autour de l'épaule et du coude (jamais de glissement en ligne droite), les mains
 * restent dans la largeur de l'arche ; la baguette sert quand `cible` est donnée. Fonction pure des props.
 * Planche et film d'essai : `pubs/serie2/ApercuPresentateurs.tsx`.
 */
import React from "react";
import { borne, C, lisse, rgba } from "./base";
import type { Bouche, Etat, NomGeste, Visage } from "./visages";

const PEAU = "#8A5A3F";
const PEAU_OMBRE = "#6E432D";
const PEAU_LUMIERE = "#A06C4E";
const PAUME = "#B58467";
const SOMBRE = "#2E2834";
const BARBE = "#2B2220";
const BARBE_LISERE = "#5A3E31";
const BARBE_GRIS = "#6B6472";
const CALOTTE = "#F7F5FA";
const CALOTTE_OMBRE = "#DCD6E4";
const BLANC_OEIL = "#FBF8FF";
const GOSIER = "#3A171C";
const LANGUE = "#A4525C";
const LANGUE_VIVE = "#D2727C";
const LEVRE_HAUT = "#74403A";
const LEVRE_BAS = "#99594E";
const KHIMAR = "#4A2490";
const KHIMAR_FOND = "#391A75";
const KHIMAR_BORD = "#6F45C6";
const LIVRE = "#3A1F63";
const TENUES = {
  b: { base: "#EEEAF4", ombre: "#C9C0D8", lumiere: "#FFFFFF", trait: "#B9AECB", broderie: C.violet },
  k: { base: "#E2D5FC", ombre: "#B9A0EE", lumiere: "#F4EEFF", trait: "#A88BE6", broderie: C.violet },
};

const RAD = Math.PI / 180;
/** Angle de la tête pour `lacet` = 1 et `tangage` = 1, en degrés. */
const LACET_MAX = 30, TANGAGE_MAX = 12;
/** Le centre de la tête (hauteur des oreilles) dans le dessin de 600 × 760, et le bas du cou autour duquel elle penche. */
const TX = 300, TY = 322, COU = 186;
const HAUT = -160, BAS = 172, LARGE = 112;

type Pt = { x: number; y: number };
const mix = (a: number, b: number, k: number) => a + (b - a) * k;
const entre = (a: Pt, b: Pt, k: number): Pt => ({ x: mix(a.x, b.x, k), y: mix(a.y, b.y, k) });
const n1 = (v: number) => Math.round(v * 10) / 10;

/** Une courbe lisse (Catmull-Rom) par des points. `suite` : sans le « M » du début, pour continuer un tracé. */
const courbe = (p: Pt[], ferme = false, suite = false): string => {
  const n = p.length;
  const a = (i: number) => (ferme ? p[(i + n) % n] : p[Math.max(0, Math.min(n - 1, i))]);
  let d = suite ? "" : `M${n1(p[0].x)} ${n1(p[0].y)}`;
  for (let i = 0; i < (ferme ? n : n - 1); i++) {
    const p0 = a(i - 1), p1 = a(i), p2 = a(i + 1), p3 = a(i + 2);
    d += ` C ${n1(p1.x + (p2.x - p0.x) / 6)} ${n1(p1.y + (p2.y - p0.y) / 6)}, ${n1(p2.x - (p3.x - p1.x) / 6)} ${n1(p2.y - (p3.y - p1.y) / 6)}, ${n1(p2.x)} ${n1(p2.y)}`;
  }
  return ferme ? d + " Z" : d;
};
/** Une forme fermée entre deux bords qui se rejoignent aux deux bouts (lèvre, œil, sourcil). */
const lentille = (haut: Pt[], bas: Pt[]) => `${courbe(haut)} L ${n1(bas[bas.length - 1].x)} ${n1(bas[bas.length - 1].y)}${courbe([...bas].reverse(), false, true)} Z`;

/** Une valeur lue dans une table, lissée entre les nœuds. */
const table = (noeuds: [number, number][]) => (y: number): number => {
  const n = noeuds.length;
  if (y <= noeuds[0][0]) return noeuds[0][1];
  if (y >= noeuds[n - 1][0]) return noeuds[n - 1][1];
  let i = 0;
  while (noeuds[i + 1][0] < y) i++;
  const [x1, v1] = noeuds[i], [x2, v2] = noeuds[i + 1];
  const [x0, v0] = noeuds[Math.max(0, i - 1)], [x3, v3] = noeuds[Math.min(n - 1, i + 2)];
  const m1 = i === 0 ? (v2 - v1) / (x2 - x1) : (v2 - v0) / (x2 - x0);
  const m2 = i + 2 > n - 1 ? (v2 - v1) / (x2 - x1) : (v3 - v1) / (x3 - x1);
  const h = x2 - x1, s = (y - x1) / h, s2 = s * s, s3 = s2 * s;
  return (2 * s3 - 3 * s2 + 1) * v1 + (s3 - 2 * s2 + s) * h * m1 + (-2 * s3 + 3 * s2) * v2 + (s3 - s2) * h * m2;
};
/** Le centre de chaque tranche de la tête, d'avant en arrière : le crâne est centré, la mâchoire avance. */
const CENTRE = table([[-160, -8], [-28, -8], [30, -2], [70, 22], [100, 42], [140, 50], [172, 54]]);
/** La profondeur d'une tranche, en part de sa largeur. */
const PROFOND = table([[-160, 0.95], [-28, 0.93], [30, 0.9], [70, 0.68], [100, 0.56], [140, 0.45], [172, 0.4]]);

/** La tête tournée : tout ce qui s'y dessine passe par `p` (un point de la surface) ou `p3` (un point de l'espace). */
const creerTete = (theta: number, sp: number, machoire: number, menton: number) => {
  const c = Math.cos(theta), s = Math.sin(theta);
  const demi = (Y: number) => {
    const y = borne(Y, HAUT, BAS);
    return y < -10 ? LARGE * Math.pow(Math.max(0, 1 - Math.pow((-10 - y) / 150, 2.5)), 0.4) : LARGE * Math.pow(Math.max(0, 1 - Math.pow((y + 10) / 182, menton)), 1 / menton);
  };
  const descend = (Y: number) => (Y > 60 ? machoire * 9 * Math.min(1, (Y - 60) / 100) : 0);
  const fond = (Y: number) => PROFOND(Y) * demi(Y);
  const bord = (Y: number, cote: number) => {
    const a = demi(Y), d = fond(Y);
    return CENTRE(Y) * s + cote * Math.sqrt(a * a * c * c + d * d * s * s);
  };
  const yTranche = (Y: number) => Y + descend(Y) - (CENTRE(Y) + 0.35 * fond(Y)) * sp;
  const p3 = (X: number, Y: number, Z: number): Pt => ({ x: X * c + Z * s, y: Y + descend(Y) - Z * sp });
  const z = (X: number, Y: number) => {
    const r = borne(X / Math.max(1, demi(Y)), -1, 1);
    return CENTRE(Y) + fond(Y) * Math.sqrt(1 - r * r);
  };
  const p = (X: number, Y: number, leve = 0): Pt => p3(X, Y, z(X, Y) + leve);
  /** Comme `p`, mais un point passé derrière l'horizon de la tête s'arrête sur son contour (bord de barbe, de khimar, bout de sourcil). */
  const pv = (X: number, Y: number, leve = 0): Pt => {
    const a = Math.max(1, demi(Y)), q = (c * a) / Math.max(0.001, Math.abs(s) * fond(Y)), h = (a * q) / Math.sqrt(1 + q * q);
    const passe = s >= 0 ? X > h : X < -h;
    // Passé l'horizon, le bord se pose juste hors du contour : c'est le contour du visage qu'on voit, bien lisse.
    return p(s >= 0 ? Math.min(X, h) : Math.max(X, -h), Y, leve + (passe ? 4 + Math.min(10, Math.abs(Math.abs(X) - h) * 0.6) : 0));
  };
  /** Le resserrement horizontal d'un petit dessin posé en (X, Y). */
  const ech = (X: number, Y: number) => {
    const a = Math.max(1, demi(Y)), r = borne(X / a, -0.97, 0.97);
    return Math.max(0.3, c - (s * fond(Y) * r) / (a * Math.sqrt(1 - r * r)));
  };
  const N = 30;
  const droite: (Pt & { Y: number })[] = [], gauche: (Pt & { Y: number })[] = [];
  for (let i = 0; i <= N; i++) {
    const Y = (HAUT + BAS) / 2 - ((BAS - HAUT) / 2) * Math.cos((Math.PI * i) / N);
    droite.push({ x: bord(Y, 1), y: yTranche(Y), Y });
    gauche.push({ x: bord(Y, -1), y: yTranche(Y), Y });
  }
  const contour = courbe([...droite, ...gauche.slice(1, N).reverse()], true);
  return { c, s, sp, p, pv, p3, ech, bord, yTranche, contour, droite, gauche, demi };
};
type Tete = ReturnType<typeof creerTete>;

// ───────────────────────── La vie : hasard figé, clignements, regard, hochements ─────────────────────────

/** Un nombre entre 0 et 1, toujours le même pour le même rang et la même graine. */
const hasard = (n: number, graine: number) => {
  const v = Math.sin(n * 127.1 + graine * 311.7) * 43758.5453;
  return v - Math.floor(v);
};
const battement = (dt: number, lent: number) => {
  const f = 0.07 * (1 + lent * 0.7), tenu = 0.035 + lent * 0.03, o = 0.15 * (1 + lent * 0.9);
  if (dt < 0 || dt > f + tenu + o) return 0;
  if (dt < f) return lisse(dt / f);
  return dt < f + tenu ? 1 : 1 - lisse((dt - f - tenu) / o);
};
/** 0 ouvert … 1 fermé : un clignement toutes les 2 à 5 s, parfois double. */
const clignement = (t: number, graine: number, lent: number) => {
  let a = 0.7 + hasard(0, graine) * 1.8, v = 0;
  for (let i = 1; a < t + 0.1 && i < 600; i++) {
    const double = hasard(i, graine + 7) < 0.2;
    v = Math.max(v, battement(t - a, lent), double ? battement(t - a - 0.34, lent) : 0);
    a += 2 + hasard(i, graine + 3) * 3;
  }
  return v;
};
/** Les petits déplacements du regard : une cible tenue 1 à 2,6 s, rejointe en un dixième de seconde. */
const saccade = (t: number, graine: number): Pt => {
  const cible = (i: number): Pt => (i <= 0 || hasard(i, graine + 19) < 0.4 ? { x: 0, y: 0 } : { x: (hasard(i, graine + 13) - 0.5) * 0.3, y: (hasard(i, graine + 17) - 0.5) * 0.14 });
  let a = 0, i = 0;
  for (; i < 2000; i++) {
    const d = 1 + hasard(i, graine + 11) * 1.6;
    if (a + d > t) break;
    a += d;
  }
  return entre(cible(i - 1), cible(i), lisse((t - a) / 0.1));
};
/** Un hochement double, lent, de temps en temps : 0 … -1 (la tête descend). */
const hochement = (t: number, graine: number) => {
  const periode = 3.9, u = t + graine * 1.3, n = Math.floor(u / periode), tau = u - n * periode;
  const duree = 1.5 + hasard(n, graine + 23) * 0.4;
  if (hasard(n, graine + 29) < 0.25 || tau > duree) return 0;
  return -Math.pow(Math.sin((Math.PI * tau) / duree), 2) * (0.5 - 0.5 * Math.cos((4 * Math.PI * tau) / duree));
};

// ───────────────────────── Le visage ─────────────────────────

const Oeil: React.FC<{ T: Tete; cote: number; v: Visage; ferme: number; regard: Pt; femme: boolean; id: string }> = ({ T, cote, v, ferme, regard, femme, id }) => {
  const X = cote * 44, Y = -27;
  const o = T.p(X, Y, 1);
  const sx = T.ech(X, Y);
  const l = femme ? 23.5 : 22;
  const clos = mix(3.5, -2, v.rieurs);
  const hu = mix((femme ? 15 : 14) * v.yeux, -clos, ferme);
  const hl = mix((femme ? 9.6 : 9.2) * Math.min(v.yeux, 1.2) * (1 - 0.7 * v.rieurs), clos, ferme);
  const pas = [-1, -0.82, -0.6, -0.34, 0, 0.34, 0.6, 0.82, 1];
  const penche = (s: number) => -cote * s * 1.6;
  const haut = pas.map((s) => ({ x: s * l, y: -hu * Math.pow(1 - s * s, 0.85) + penche(s) }));
  const bas = pas.map((s) => ({ x: s * l, y: hl * Math.pow(1 - s * s, 0.9) + penche(s) }));
  const ouverture = lentille(haut, bas);
  const ix = borne(regard.x, -1.3, 1.3) * 7, iy = -borne(regard.y, -1.3, 1.3) * 4.2 + (1 - Math.min(1, v.yeux)) * 2;
  const cil = femme ? [...haut, { x: cote * (l + 3.2), y: haut[cote > 0 ? 8 : 0].y - 1.2 }].sort((a, b) => a.x - b.x) : haut;
  const pli = (v.yeux - 1) * 9 + 11;
  return (
    <g transform={`translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(sx * 100) / 100} 1)`}>
      <clipPath id={`p-o-${id}`}><path d={ouverture} /></clipPath>
      {ferme < 0.97 && (
        <g clipPath={`url(#p-o-${id})`}>
          <path d={ouverture} fill={BLANC_OEIL} />
          <circle cx={ix} cy={iy} r={femme ? 11.6 : 11} fill={SOMBRE} />
          <circle cx={ix + 4} cy={iy - 4.8} r={3.6} fill="#FFFFFF" />
          <path d={courbe(haut.map((q) => ({ x: q.x, y: q.y + 2.2 })))} stroke={rgba(SOMBRE, 0.22)} strokeWidth={5} fill="none" />
        </g>
      )}
      {/* Le pli de la paupière, puis le bord des cils : une seule ligne nette, jamais de cils en épis. */}
      <path d={`M${-l + 3} ${n1(-pli + penche(-1) + 3)} Q 0 ${n1(-pli - 8 * Math.min(1.2, v.yeux))} ${l - 3} ${n1(-pli + penche(1) + 3)}`}
        stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.75 * (1 - ferme * 0.6)} />
      <path d={courbe(cil)} stroke={SOMBRE} strokeWidth={femme ? 5 : 3.6} strokeLinecap="round" strokeLinejoin="round" fill="none" />
    </g>
  );
};

const Sourcil: React.FC<{ T: Tete; cote: number; v: Visage; femme: boolean; force: number }> = ({ T, cote, v, femme, force }) => {
  const leve = (v.sourcils + force * 0.12) * 20 - cote * v.arriere * 12;
  const fronce = Math.max(0, -v.sourcils);
  const base: [number, number][] = femme ? [[20, -66], [38, -74], [58, -74.5], [78, -66]] : [[18, -67], [37, -74], [58, -73.5], [78, -64]];
  const ep = femme ? 6.4 : 10.5;
  const haut: Pt[] = [], bas: Pt[] = [];
  base.forEach(([bx, by], i) => {
    const u = i / 3;
    const Y = by - leve - v.inquiet * 11 * Math.pow(1 - u, 1.3) + v.inquiet * 5 * u + fronce * 9 * (1 - u) - fronce * 3 * u;
    const X = cote * (bx - fronce * 3 * (1 - u));
    const h = (ep / 2) * (1 - 0.55 * Math.pow(u, 1.4)) * (i === 0 ? 0.82 : 1);
    haut.push(T.pv(X, Y - h, 2));
    bas.push(T.pv(X, Y + h, 2));
  });
  const d = lentille(haut, bas);
  return <path d={d} fill={SOMBRE} stroke={SOMBRE} strokeWidth={2.6} strokeLinejoin="round" />;
};

const Nez: React.FC<{ T: Tete; lacetDeg: number; femme: boolean }> = ({ T, lacetDeg, femme }) => {
  const l = femme ? 18.5 : 22;
  // De face, l'arête se lit à gauche (côté de l'ombre) ; elle passe du côté lointain quand la tête tourne.
  const sn = Math.tanh((lacetDeg - 7) / 8);
  const ailes = [T.p(-l, 38, 4), T.p(-l * 0.72, 48, 9), T.p(0, 52, 19), T.p(l * 0.72, 48, 9), T.p(l, 38, 4)];
  const arete = [T.p(sn * 4, -12, 3), T.p(sn * 7, 10, 9), T.p(sn * l * 0.74, 31, 9)];
  return (
    <g fill="none" stroke={PEAU_OMBRE} strokeWidth={4} strokeLinecap="round" strokeLinejoin="round">
      <path d={courbe(ailes)} />
      <path d={courbe(arete)} opacity={0.5 + 0.5 * Math.abs(sn)} />
    </g>
  );
};

/** L'ouverture de la bouche : un sourire ou un visage neutre restent lèvres jointes ; la voix ouvre. */
const ouverture = (v: Visage, b: Bouche) => {
  const e = Math.max(0, v.ouvre - 0.15) / 0.85;
  return borne((e + b.ouvre * (1 - 0.6 * e)) * (1 - b.ferme));
};
/** La bouche : les lèvres, le gosier, les dents du haut, la langue ; tout se mélange sans saut. */
const dessinBouche = (T: Tete, v: Visage, b: Bouche, femme: boolean) => {
  const Ym = 101;
  const rond = borne((1 - b.large * Math.min(1, v.large)) / 0.6);
  const w = borne(40 * v.large * b.large, 15, 52);
  const ouvre = ouverture(v, b);
  /** Les dents sur la lèvre (f, v) : la bouche reste à peine ouverte et les dents remplissent l'ouverture. */
  const fv = b.ferme * borne(b.ouvre * 5);
  const c = v.courbe * (1 - 0.6 * rond);
  const yc = -c * 10.5 + ouvre * 2;
  const y0 = c * 3 - ouvre * 4;
  const vide = ouvre * 36 + fv * 5;
  const serre = 1 - 0.35 * b.ferme * (1 - fv);
  const eh = (femme ? 8.6 : 6.2) * serre * (1 + 0.25 * rond), eb = (femme ? 12.5 : 9.6) * serre * (1 + 0.2 * rond);
  const pas = [-1, -0.9, -0.72, -0.5, -0.25, 0, 0.25, 0.5, 0.72, 0.9, 1];
  const bordure = (milieu: number, e: number, arc = 0) => pas.map((s) => T.p(s * w, Ym + yc + (milieu - yc) * Math.pow(1 - s * s, e) + arc * Math.exp(-(s * s) / 0.03), 2));
  const dessus = bordure(y0 - eh, 0.72, 2);
  const interHaut = bordure(y0, 0.9);
  const interBas = bordure(y0 + vide, 0.8 - 0.25 * ouvre);
  const dessous = bordure(y0 + vide + eb, 0.6);
  const dents = borne(Math.max(v.dents, borne(b.ouvre * 3) * borne((b.large - 0.6) * 4) * 0.9, fv));
  const hDents = mix(Math.min(vide * 0.55, 9) * borne((vide - 5) / 7), vide + 3, fv) * dents;
  const bDents = pas.map((s) => T.p(s * w, Ym + yc + (y0 - yc) * Math.pow(1 - s * s, 0.9) + hDents * Math.pow(1 - s * s, 0.25), 2));
  const hLangue = Math.max(0, vide - 13) * 0.5;
  const langue = pas.map((s) => T.p(s * w * 0.78, Ym + yc + (y0 + vide - yc) * Math.pow(1 - s * s * 0.61, 0.8 - 0.25 * ouvre) - hLangue * (1 - s * s), 2));
  const coins = [T.p(-w - 3, Ym + yc - 1, 1), T.p(w + 3, Ym + yc - 1, 1)];
  return { dessus, interHaut, interBas, dessous, bDents, langue, vide, hDents, hLangue, coins, c, yc, w, Ym };
};

const BoucheDessin: React.FC<{ T: Tete; v: Visage; b: Bouche; femme: boolean; id: string; langue: number }> = ({ T, v, b, femme, id, langue }) => {
  const m = dessinBouche(T, v, b, femme);
  // Le bout de la langue, posé sur la lèvre du bas, juste sous les dents du haut.
  const bout = langue > 0.02 && (() => {
    const l = 27 * langue, o = T.p(0, m.Ym + 5, 6), h = 8 + 20 * langue;
    return <path d={`M${n1(o.x - l)} ${n1(o.y)} C ${n1(o.x - l)} ${n1(o.y + h * 1.25)}, ${n1(o.x + l)} ${n1(o.y + h * 1.25)}, ${n1(o.x + l)} ${n1(o.y)} Z`} fill={LANGUE_VIVE} stroke={LANGUE} strokeWidth={2} />;
  })();
  const trou = lentille(m.interHaut, m.interBas);
  return (
    <g>
      <path d={lentille(m.dessus, m.dessous)} fill={LEVRE_BAS} />
      <path d={lentille(m.dessus, m.interHaut)} fill={LEVRE_HAUT} stroke={LEVRE_HAUT} strokeWidth={1.5} strokeLinejoin="round" />
      {m.vide > 0.6 && (
        <>
          <clipPath id={`p-b-${id}`}><path d={trou} /></clipPath>
          <path d={trou} fill={GOSIER} />
          <g clipPath={`url(#p-b-${id})`}>
            {m.hLangue > 0.5 && <path d={`${courbe(m.langue)} L ${n1(m.langue[10].x)} ${n1(m.langue[10].y + 60)} L ${n1(m.langue[0].x)} ${n1(m.langue[0].y + 60)} Z`} fill={LANGUE} />}
            {m.hDents > 0.5 && <path d={lentille(m.interHaut, m.bDents)} fill={BLANC_OEIL} />}
          </g>
        </>
      )}
      {bout}
      <path d={courbe(m.interHaut)} stroke={GOSIER} strokeWidth={m.vide > 0.6 ? 1.2 : 2.6} strokeLinecap="round" fill="none" opacity={0.85} />
      {m.c > 0.35 && m.coins.map((q, i) => (
        <path key={i} d={`M${n1(q.x)} ${n1(q.y - 5)} q ${(i ? 1 : -1) * 4 * T.ech(i ? m.w : -m.w, m.Ym)} 5 0 11`} stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" fill="none" opacity={(m.c - 0.35) * (femme ? 0.75 : 0.5)} />
      ))}
    </g>
  );
};

/** La moustache de Sayyid Bilal, en deux moitiés, qui suit la lèvre du haut. */
const moustache = (T: Tete, v: Visage, b: Bouche) => {
  const m = dessinBouche(T, v, b, false);
  const pas = [-1, -0.75, -0.42, -0.12, 0, 0.12, 0.42, 0.75, 1];
  const leve = m.c * 3;
  const haut = pas.map((s) => T.p(s * 59, m.Ym - 30 - 8 * Math.sin(Math.PI * Math.min(1, Math.abs(s) * 1.25)) + 21 * Math.pow(Math.abs(s), 2.6) - leve * Math.abs(s) + 3 * Math.exp(-(s * s) / 0.01), 3));
  const bas = pas.map((s) => T.p(s * 59, m.Ym - 11 + 5 * Math.sin(Math.PI * Math.abs(s)) - leve * Math.abs(s) + m.yc * 0.3 * Math.abs(s) - 4 * borne(m.vide / 30) * (1 - s * s), 3));
  return lentille(haut, bas);
};

// ───────────────────────── Les mains ─────────────────────────
// Toutes dessinées le poignet en (0, 0), les doigts vers +x.

/** Une main ouverte de côté, paume vers le haut (présenter, expliquer) ou dos visible (la main sur le cœur). */
const MainOuverte: React.FC<{ dos?: boolean }> = ({ dos }) => (
  <g>
    <path d="M-8 -23 C 14 -30, 42 -30, 62 -26 L 118 -21 C 135 -19, 136 0, 120 4 L 74 13 C 54 27, 20 29, -8 23 Z" fill={dos ? PEAU : PAUME} />
    <path d="M14 -25 C 18 -46, 34 -62, 52 -66 C 64 -68, 68 -56, 60 -49 C 50 -42, 45 -34, 44 -24 Z" fill={dos ? PEAU_LUMIERE : PAUME} />
    <path d="M16 -24 C 26 -18, 36 -18, 44 -22" stroke={PEAU_OMBRE} strokeWidth={2.6} strokeLinecap="round" fill="none" opacity={0.45} />
    <path d="M70 -11 L 122 -9 M72 0 L 118 2" stroke={PEAU_OMBRE} strokeWidth={2.6} strokeLinecap="round" opacity={dos ? 0.5 : 0.35} />
    {dos && <path d="M62 -18 q 4 6 2 14 M64 -4 q 4 6 0 12" stroke={PEAU_OMBRE} strokeWidth={2.4} strokeLinecap="round" fill="none" opacity={0.4} />}
  </g>
);
/** La paume levée face à nous (salut) : quatre doigts serrés, le pouce écarté du côté `pouce`. */
const PaumeFace: React.FC<{ pouce: number }> = ({ pouce }) => {
  const doigts: [number, number][] = [[-27, 46], [-9, 58], [9, 55], [27, 42]];
  return (
    <g transform={`rotate(90) scale(${pouce} 1)`}>
      <ellipse cx={-43} cy={-40} rx={12.5} ry={29} transform="rotate(-36 -43 -40)" fill={PAUME} />
      {doigts.map(([fx, h]) => <rect key={fx} x={fx - 9} y={-68 - h} width={18} height={h + 16} rx={9} fill={PAUME} />)}
      <path d="M-36 -74 C -39 -42, -34 -12, -24 3 L 24 3 C 33 -12, 38 -42, 36 -74 Z" fill={PAUME} />
      {[-18, 0, 18].map((fx, i) => <path key={fx} d={`M${fx} -74 L ${fx} ${-104 - (i === 0 ? 0 : i === 1 ? 8 : -2)}`} stroke={PEAU_OMBRE} strokeWidth={2.4} strokeLinecap="round" opacity={0.4} />)}
      <path d="M-22 -40 C -8 -30, 10 -30, 22 -42 M-26 -22 C -18 -30, -14 -40, -14 -50" stroke={PEAU_OMBRE} strokeWidth={2.6} strokeLinecap="round" fill="none" opacity={0.4} />
    </g>
  );
};
/** Un poing fermé ; `index` : l'index dressé (on enseigne, on ne gronde pas : le poing reste souple, le pouce posé). */
const Poing: React.FC<{ index?: boolean; pouce: number }> = ({ index, pouce }) => (
  <g transform={`scale(1 ${pouce})`}>
    {index && <rect x={52} y={-33} width={78} height={19} rx={9.5} fill={PEAU} />}
    <path d="M-8 -30 C 18 -36, 54 -34, 68 -18 C 76 -4, 74 18, 62 29 C 44 38, 8 36, -8 28 Z" fill={PEAU} />
    <path d="M22 -31 C 34 -40, 54 -38, 62 -24" stroke={PEAU_LUMIERE} strokeWidth={8} strokeLinecap="round" fill="none" />
    {index && <path d="M58 -24 L 122 -24" stroke={PEAU_LUMIERE} strokeWidth={6} strokeLinecap="round" opacity={0.7} />}
    <path d={index ? "M46 -4 L 68 -2 M42 10 L 64 12 M36 22 L 54 24" : "M40 -12 L 68 -10 M38 2 L 68 4 M34 16 L 60 18"} stroke={PEAU_OMBRE} strokeWidth={2.8} strokeLinecap="round" opacity={0.5} />
    <path d="M6 -8 C 20 -16, 40 -12, 46 0 C 48 10, 38 16, 28 12 C 20 8, 12 6, 2 8 Z" fill={PEAU_LUMIERE} />
  </g>
);

// ───────────────────────── Les gestes ─────────────────────────

type TypeMain = "plate" | "face" | "poing" | "index" | "dos" | "livre";
/**
 * Une pose : le coude et le poignet (écart vers l'extérieur depuis le milieu, hauteur), la main et son angle
 * (0 = vers l'extérieur, -90 = vers le haut). Le bras vient vers nous : ses longueurs raccourcissent, le coude reste bas.
 */
type Pose = { c: [number, number]; w: [number, number]; main: TypeMain; angle: number; deux?: boolean; epaules?: number };
const POSES: Record<NomGeste, Pose> = {
  presente: { c: [196, 772], w: [152, 642], main: "plate", angle: -38 },
  salut: { c: [202, 774], w: [190, 626], main: "face", angle: -86 },
  menton: { c: [128, 772], w: [40, 584], main: "poing", angle: -104 },
  haussement: { c: [196, 760], w: [158, 678], main: "plate", angle: -24, deux: true, epaules: 15 },
  index: { c: [200, 774], w: [182, 632], main: "index", angle: -88 },
  ouvertes: { c: [190, 772], w: [138, 660], main: "plate", angle: -40, deux: true },
  coeur: { c: [172, 792], w: [28, 702], main: "dos", angle: -152 },
  livre: { c: [178, 792], w: [84, 718], main: "livre", angle: -90, deux: true },
};
const REPOS = { c: [172, 804] as [number, number], w: [160, 980] as [number, number] };
const polaire = (o: Pt, q: [number, number]) => ({ a: Math.atan2(q[1] - o.y, q[0] - o.x) / RAD, l: Math.hypot(q[0] - o.x, q[1] - o.y) });
/**
 * Le bras entre le repos et la pose : le coude tourne autour de l'épaule, le poignet autour du coude (des arcs, jamais
 * une ligne droite). L'avant-bras monte en passant devant le corps, jamais par l'extérieur de l'arche.
 */
const calculBras = (cote: number, epaule: Pt, c1: [number, number], w1: [number, number], k: number) => {
  const ca = polaire(epaule, REPOS.c), cb = polaire(epaule, c1);
  const a1 = mix(ca.a, cb.a, k), l1 = mix(ca.l, cb.l, k);
  const c = { x: epaule.x + Math.cos(a1 * RAD) * l1, y: epaule.y + Math.sin(a1 * RAD) * l1 };
  const wa = polaire({ x: REPOS.c[0], y: REPOS.c[1] }, REPOS.w), wb = polaire({ x: c1[0], y: c1[1] }, w1);
  const fin = wb.a < wa.a - 20 ? wb.a + 360 : wb.a;
  const a2 = mix(wa.a, fin, k), l2 = mix(wa.l, wb.l, k);
  const w = { x: c.x + Math.cos(a2 * RAD) * l2, y: c.y + Math.sin(a2 * RAD) * l2 };
  const sx = (q: Pt): Pt => ({ x: TX + cote * q.x, y: q.y });
  return { e: sx(epaule), c: sx(c), w: sx(w), a2, fin };
};

type Teintes = (typeof TENUES)["b"];
/** Le haut du bras se fond dans le buste (même dégradé) : seul l'avant-bras se détache. */
const HautBras: React.FC<{ e: Pt; c: Pt; teinte: string }> = ({ e, c, teinte }) => (
  <path d={`M${n1(e.x)} ${n1(e.y + 14)} L ${n1(c.x)} ${n1(c.y)}`} stroke={teinte} strokeWidth={58} strokeLinecap="round" />
);
const AvantBras: React.FC<{ c: Pt; w: Pt; T: Teintes; femme: boolean }> = ({ c, w, T, femme }) => {
  const l = Math.max(1, Math.hypot(w.x - c.x, w.y - c.y));
  const u = { x: (w.x - c.x) / l, y: (w.y - c.y) / l }, n = { x: -u.y, y: u.x };
  // La manche de Sayyida descend toujours sur le poignet, un peu évasée.
  const l0 = 28, l1 = femme ? 31 : 24, f = { x: w.x + u.x * (femme ? 20 : 4), y: w.y + u.y * (femme ? 20 : 4) };
  const d = `M${n1(c.x + n.x * l0)} ${n1(c.y + n.y * l0)} L ${n1(f.x + n.x * l1)} ${n1(f.y + n.y * l1)} L ${n1(f.x - n.x * l1)} ${n1(f.y - n.y * l1)} L ${n1(c.x - n.x * l0)} ${n1(c.y - n.y * l0)} Z`;
  return (
    <>
      <circle cx={n1(c.x)} cy={n1(c.y)} r={l0 + 3.5} fill={T.trait} />
      <path d={d} fill={T.base} stroke={T.trait} strokeWidth={7} strokeLinejoin="round" />
      <circle cx={n1(c.x)} cy={n1(c.y)} r={l0} fill={T.base} />
      <path d={d} fill={T.base} />
      <path d={`M${n1(f.x + n.x * (l1 - 1))} ${n1(f.y + n.y * (l1 - 1))} L ${n1(f.x - n.x * (l1 - 1))} ${n1(f.y - n.y * (l1 - 1))}`} stroke={femme ? T.ombre : T.broderie} strokeWidth={femme ? 8 : 7} strokeLinecap="round" />
    </>
  );
};

// ───────────────────────── Le personnage ─────────────────────────

export const Presentateur: React.FC<Etat> = ({
  qui, x, y, taille, t, lacet, tangage, roulis, regard, visage: v, bouche, force, ecoute, geste, penche = 0, opacite = 1, langue = 0, lunettes = true, calotte = true, joues,
}) => {
  const femme = qui === "k";
  const graine = femme ? 3.7 : 1.3;
  const T0 = TENUES[qui];
  const k = taille / 760;
  // Un nom unique pour les découpes de ce dessin (deux personnages peuvent être au même endroit sur une planche).
  const id = qui + React.useId().replace(/[^a-zA-Z0-9]/g, "");

  // La vie.
  const parle = borne(force * 3);
  const souffle = Math.sin(t * 1.55 + graine);
  const rire = v.rire * Math.sin(t * 19) * 2.4;
  const hoche = ecoute * hochement(t, graine);
  const lac = borne(lacet + Math.sin(t * 0.83 + graine) * 0.03 * parle + Math.sin(t * 0.31 + graine * 2) * 0.012, -1.15, 1.15);
  const tan = borne(tangage - (force - 0.35) * 0.13 * parle + hoche * 0.34 + souffle * 0.012, -1.3, 1.3);
  const roule = roulis + v.tete * 0.7 + Math.sin(t * 1.07 + graine * 2) * 0.7 * parle + Math.sin(t * 0.47 + graine) * 0.35 + ecoute * 1.2 * (femme ? 1 : -1);
  const cligne = clignement(t, graine, ecoute);
  const oeilleres = saccade(t, graine);
  const vue = { x: regard.x + oeilleres.x, y: regard.y + oeilleres.y };
  const g0 = geste ? borne(geste.k) : 0;
  const pose = geste && !geste.cible ? POSES[geste.nom] : undefined;
  const epaules = (pose?.epaules ?? 0) * g0;

  const ouvre = ouverture(v, bouche);
  const T = creerTete(lac * LACET_MAX * RAD, Math.sin(tan * TANGAGE_MAX * RAD), ouvre, femme ? 2.55 : 3);
  const lacetDeg = lac * LACET_MAX;

  // De la tête au buste : elle penche autour du bas du cou, suit un peu le souffle et les épaules.
  const tx = TX + lac * 5, ty = TY + souffle * 1.1 + rire - epaules * 0.45;
  const cr = Math.cos(roule * RAD), sr = Math.sin(roule * RAD);
  const H = (q: Pt): Pt => ({ x: tx + q.x * cr - (q.y - COU) * sr, y: ty + COU + q.x * sr + (q.y - COU) * cr });
  const dyBuste = souffle * 1.6 + rire * 0.5;

  // ── La tête de Sayyid Bilal : oreilles, cheveux ras derrière l'oreille, barbe courte, lunettes, calotte.
  const oreille = (cote: number, dessus: boolean) => {
    const o = T.p3(cote * 113, 6, -8);
    const proche = borne(-cote * lacetDeg / 14 - 0.25);
    if (dessus && proche < 0.02) return null;
    return (
      <g key={`${cote}${dessus}`} opacity={dessus ? proche : 1}>
        <ellipse cx={n1(o.x)} cy={n1(o.y)} rx={16 - 5 * proche} ry={31} fill={dessus ? PEAU : cote < 0 ? PEAU_OMBRE : PEAU} stroke={dessus ? PEAU_OMBRE : "none"} strokeWidth={2.5} />
        <path d={`M${n1(o.x + cote * 3)} ${n1(o.y - 15)} q ${-cote * 9} 14 ${cote * 1} 30`} stroke={PEAU_OMBRE} strokeWidth={3} strokeLinecap="round" fill="none" opacity={dessus ? 0.8 : 0.5} />
      </g>
    );
  };
  // La limite de la barbe, d'une tempe à l'autre en passant sous la lèvre.
  const ligneBarbe: [number, number][] = [[-111.5, 26], [-103, 56], [-84, 80], [-58, 91], [-30, 106], [0, 110], [30, 106], [58, 91], [84, 80], [103, 56], [111.5, 26]];
  const bordBarbe = ligneBarbe.map(([bx, by]) => T.pv(bx, by + ouvre * 2));
  const barbe = `M-260 ${n1(bordBarbe[0].y - 2)} L ${n1(bordBarbe[0].x)} ${n1(bordBarbe[0].y)}${courbe(bordBarbe, false, true)} L 260 ${n1(bordBarbe[10].y - 2)} L 260 320 L -260 320 Z`;
  const cheveux = (cote: number) => {
    if (cote * lacetDeg > -0.5) return null;
    const pts: Pt[] = [];
    for (let Y = -100; Y <= 64; Y += 12) pts.push(T.p3(cote * T.demi(Y) * 0.995, Y, -6 - Math.max(0, Y - 16) * 2.2));
    return <path key={cote} d={`M${cote * 260} ${n1(pts[0].y)} L ${n1(pts[0].x)} ${n1(pts[0].y)}${courbe(pts, false, true)} L ${cote * 260} ${n1(pts[pts.length - 1].y + 6)} Z`} fill={BARBE} />;
  };
  const cyl = (X: number, Y: number, rho = 117): Pt => {
    const a = Math.asin(borne(X / rho, -1, 1)) + lac * LACET_MAX * RAD;
    return { x: rho * Math.sin(a), y: Y - rho * Math.cos(a) * T.sp * 0.9 };
  };
  const verre = (cote: number) => {
    const pts: Pt[] = [];
    const cxv = cote * 47, cyv = -27, lw = 33, lh = 23;
    for (let i = 0; i < 24; i++) {
      const a = (i / 24) * 2 * Math.PI, ca = Math.cos(a), sa = Math.sin(a);
      // Un rectangle très arrondi (superellipse).
      pts.push(cyl(cxv + lw * Math.sign(ca) * Math.pow(Math.abs(ca), 0.55), cyv + lh * Math.sign(sa) * Math.pow(Math.abs(sa), 0.55)));
    }
    return courbe(pts, true);
  };
  const branche = (cote: number) => {
    const a = cyl(cote * 80, -31), o = T.p3(cote * 113, -8, -6);
    return (o.x - a.x) * cote > 1.5 ? `M${n1(a.x)} ${n1(a.y)} L ${n1(o.x)} ${n1(o.y)}` : "";
  };
  // La calotte : un anneau penché autour du crâne, plus haut devant ; ses points de broderie tournent avec la tête.
  const anneau = (psi: number, dy: number, ar = 110): Pt => {
    const Z = -7 + 104 * Math.cos(psi);
    return T.p3(ar * Math.sin(psi), -87 - 0.16 * Z + dy, Z);
  };
  const psi0 = Math.atan2(110 * T.c, 104 * T.s);
  const arc = (dy: number, ar = 110) => Array.from({ length: 21 }, (_, i) => anneau(psi0 - Math.PI + (Math.PI * i) / 20, dy, ar));
  const bandeBas = arc(0), bandeHaut = arc(-18, 109);
  const sommet = { x: -6 * T.s, y: -213 + 18 * T.sp };
  const dome = (pts: Pt[]) => {
    const g = pts[0], d = pts[20];
    return `${courbe(pts)} C ${n1(d.x + 1)} ${n1(d.y - 0.64 * (d.y - sommet.y))}, ${n1(sommet.x + 0.54 * (d.x - sommet.x))} ${n1(sommet.y)}, ${n1(sommet.x)} ${n1(sommet.y)} C ${n1(sommet.x + 0.54 * (g.x - sommet.x))} ${n1(sommet.y)}, ${n1(g.x - 1)} ${n1(g.y - 0.64 * (g.y - sommet.y))}, ${n1(g.x)} ${n1(g.y)} Z`;
  };
  const points: Pt[] = [];
  for (let j = -30; j <= 30; j++) {
    const psi = j * 7.5 * RAD;
    if (psi > psi0 - Math.PI + 0.12 && psi < psi0 - 0.12) points.push(anneau(psi, -9, 110));
  }

  // ── Le khimar de Sayyida Khadija : un capuchon autour de la tête, qui tombe sur les épaules ; le visage dans l'ouverture.
  let khimar: { plein: string; trou: string; pli: string; plis: string[] } | null = null;
  if (femme) {
    const ax = (T.bord(-20, 1) + T.bord(-20, -1)) / 2;
    const gonfle = (q: Pt & { Y: number }): Pt => H({ x: ax + (q.x - ax) * 1.27, y: -20 + (q.y + 20) * 1.36 });
    const capG = T.gauche.filter((q) => q.Y <= 30).map(gonfle).reverse();
    const capD = T.droite.filter((q) => q.Y <= 30).map(gonfle);
    const cap = [...capG, ...capD.slice(1)];
    const bg = cap[0], bd = cap[cap.length - 1];
    const cg = { x: 96, y: 590 }, cd = { x: 504, y: 590 };
    const plein = `M${cg.x} ${cg.y} C ${cg.x + 16} ${cg.y - 90}, ${n1(bg.x - 8)} ${n1(bg.y + 96)}, ${n1(bg.x)} ${n1(bg.y)}${courbe(cap, false, true)} C ${n1(bd.x + 8)} ${n1(bd.y + 96)}, ${cd.x - 16} ${cd.y - 90}, ${cd.x} ${cd.y} C 420 630, 180 630, ${cg.x} ${cg.y} Z`;
    const cote0 = table([[-97, 80], [-76, 95], [-50, 104], [0, 109.5], [40, 110]]);
    const bordV: [number, number][] = [[0, -128], [30, -125.5], [58, -115]];
    for (let Y = -97; Y <= 40.1; Y += 137 / 9) bordV.push([cote0(Y), Y]);
    const ouvertureD = bordV.map(([bx, by]) => H(T.pv(bx, by, 3)));
    const ouvertureG = bordV.slice(1).map(([bx, by]) => H(T.pv(-bx, by, 3))).reverse();
    // Sous les joues, le voile épouse le contour du visage, juste en dehors : le menton reste rond et entier, bouche ouverte comprise.
    const cm = { x: (T.bord(100, 1) + T.bord(100, -1)) / 2, y: T.yTranche(100) };
    const dehors = (q: Pt): Pt => H({ x: cm.x + (q.x - cm.x) * 1.05, y: cm.y + (q.y - cm.y) * 1.04 + 1.5 });
    const sousMenton = [...T.droite.filter((q) => q.Y > 58).map(dehors), ...T.gauche.filter((q) => q.Y > 58 && q.Y < BAS - 0.01).map(dehors).reverse()];
    const trou = courbe([...ouvertureD, ...sousMenton, ...ouvertureG], true);
    // Le pli du bandeau : à mi-chemin entre le visage et le bord du voile, toujours à l'intérieur du voile.
    const haut0 = bordV.map(([bx, by]) => T.pv(bx, by, 3)), n0 = T.droite.filter((q) => q.Y <= 30);
    const milieu = (cote: number) => [0, 1, 2, 3, 4].map((i) => {
      const o = cote > 0 ? haut0[i * 2] : T.pv(-bordV[i * 2][0], bordV[i * 2][1], 3);
      const u = (i / 4) * 0.82, j = Math.round(u * (n0.length - 1));
      const e = gonfle((cote > 0 ? T.droite : T.gauche)[j]);
      const oh = H(o);
      return entre(oh, e, 0.56);
    });
    const pli = courbe([...milieu(-1).reverse(), ...milieu(1).slice(1)]);
    const m1 = H(T.p3(-58, 172, 50)), m2 = H(T.p3(64, 168, 50));
    const plis = [
      `M${n1(m1.x)} ${n1(m1.y)} C ${n1(m1.x - 10)} ${n1(m1.y + 44)}, 214 548, 196 596`,
      `M${n1(m2.x)} ${n1(m2.y)} C ${n1(m2.x + 6)} ${n1(m2.y + 50)}, 384 560, 410 600`,
      `M${n1(bd.x - 16)} ${n1(bd.y + 70)} C ${n1(bd.x - 12)} ${n1(bd.y + 120)}, 462 520, 470 566`,
    ];
    khimar = { plein, trou, pli, plis };
  }

  // ── Les bras.
  const epauleY = 604 - epaules;
  const bras: { cote: number; pts: ReturnType<typeof calculBras>; main: TypeMain; angle: number; k: number }[] = [];
  let baguette: React.ReactNode = null;
  let livre: Pt | null = null;
  if (geste && g0 > 0.004) {
    if (geste.cible) {
      // La baguette : le bras du côté de la cible, le poing à mi-chemin, la baguette jusqu'au point montré.
      const cx = (geste.cible.x - (x - 300 * k)) / k, cy = (geste.cible.y - (y - 760 * k)) / k;
      const cote = cx >= TX ? 1 : -1;
      const e = { x: 150, y: epauleY }, c0 = { x: Math.abs(cx - TX), y: cy };
      const d = Math.max(1, Math.hypot(c0.x - e.x, c0.y - e.y));
      const u = { x: (c0.x - e.x) / d, y: (c0.y - e.y) / d };
      const pts = calculBras(cote, e, [194, 770], [borne(e.x + u.x * 110 + 20, 70, 215), borne(e.y + u.y * 110 + 40, 580, 700)], g0);
      const ang = Math.atan2(cy - pts.w.y, cx - pts.w.x) / RAD;
      const lg = Math.min(Math.hypot(cx - pts.w.x, cy - pts.w.y) - 34, 720) * lisse(g0);
      bras.push({ cote, pts, main: "poing", angle: ang, k: 1 });
      baguette = lg > 4 && (
        <g transform={`translate(${n1(pts.w.x)} ${n1(pts.w.y)}) rotate(${n1(ang)})`}>
          <path d={`M-18 0 L ${n1(34 + lg)} 0`} stroke="#2A1548" strokeWidth={12} strokeLinecap="round" />
          <path d={`M60 -3 L ${n1(28 + lg)} -3`} stroke={rgba(C.lilas, 0.45)} strokeWidth={3} strokeLinecap="round" />
          <circle cx={n1(34 + lg)} cy={0} r={10.5} fill={C.lilasPale} stroke="#2A1548" strokeWidth={3} />
        </g>
      );
    } else if (pose) {
      const cotes = pose.deux ? [-1, 1] : [geste.nom === "coeur" ? -1 : femme ? 1 : -1];
      cotes.forEach((cote) => {
        const pts = calculBras(cote, { x: 150, y: epauleY }, [pose.c[0], pose.c[1] - epaules * 0.5], [pose.w[0], pose.w[1] - epaules * 0.6], g0);
        // La main garde l'axe de l'avant-bras au départ, puis prend son angle.
        const ecart = ((pose.angle - pts.fin + 900) % 360) - 180;
        let ang = pts.a2 + ecart * lisse(g0);
        if (geste.nom === "salut") ang += Math.sin(t * (femme ? 4.2 : 5.2)) * (femme ? 4 : 7) * g0;
        bras.push({ cote, pts, main: pose.main, angle: cote > 0 ? ang : 180 - ang, k: g0 });
      });
      if (pose.main === "livre") livre = { x: (bras[0].pts.w.x + bras[1].pts.w.x) / 2, y: (bras[0].pts.w.y + bras[1].pts.w.y) / 2 - 50 };
    }
  }
  const main = (b: (typeof bras)[number], i: number) => {
    const { w } = b.pts;
    const retourne = b.cote > 0 ? 1 : -1;
    const tr = `translate(${n1(w.x)} ${n1(w.y)}) rotate(${n1(b.angle)})`;
    if (b.main === "livre") return null;
    return (
      <g key={i} transform={tr}>
        {b.main === "plate" && <g transform={`scale(1.06 ${1.06 * retourne})`}><MainOuverte /></g>}
        {b.main === "dos" && <g transform={`scale(1.04 ${-1.04 * retourne})`}><MainOuverte dos /></g>}
        {b.main === "face" && <PaumeFace pouce={-retourne} />}
        {b.main === "poing" && <Poing pouce={geste?.cible ? -retourne : retourne} />}
        {b.main === "index" && <Poing index pouce={-retourne} />}
      </g>
    );
  };

  const gauche = x - 300 * k, haut = y - 760 * k;
  const placket = TX + lac * 7;
  return (
    <svg width={600 * k} height={760 * k} viewBox="0 0 600 760" style={{ position: "absolute", left: gauche, top: haut, overflow: "visible", opacity: opacite }}>
      <defs>
        <linearGradient id={`p-tenue-${qui}`} gradientUnits="userSpaceOnUse" x1="78" x2="522" y1="0" y2="0">
          <stop offset="0" stopColor={T0.ombre} />
          <stop offset="0.55" stopColor={T0.base} />
          <stop offset="1" stopColor={T0.lumiere} />
        </linearGradient>
        <linearGradient id="p-peau" gradientUnits="userSpaceOnUse" x1="-120" x2="120" y1="0" y2="0">
          <stop offset="0" stopColor="#744830" />
          <stop offset="0.55" stopColor={PEAU} />
          <stop offset="1" stopColor="#9C694B" />
        </linearGradient>
        <clipPath id={`p-t-${id}`}><path d={T.contour} /></clipPath>
        <clipPath id={`p-bas-${id}`}><rect x={-1400} y={-2400} width={3400} height={3160} /></clipPath>
      </defs>
      <g transform={`rotate(${n1(penche)} 300 760)`} clipPath={`url(#p-bas-${id})`}>

        {/* Le buste : les épaules tiennent dans l'arche (470 de large). */}
        <g transform={`translate(0 ${n1(dyBuste)})`}>
          <path d={`M78 780 C 84 664, 124 ${574 - epaules}, 220 ${542 - epaules} L 300 ${526 - epaules * 0.5} L 380 ${542 - epaules} C 476 ${574 - epaules}, 516 664, 522 780 Z`}
            fill={`url(#p-tenue-${qui})`} stroke={rgba(C.lilas, femme ? 0.75 : 0.6)} strokeWidth={5} />
          {!femme && (
            <>
              <path d={`M246 ${530 - epaules * 0.7} C 266 572, 334 572, 354 ${530 - epaules * 0.7} L 341 ${521 - epaules * 0.7} C 322 550, 278 550, 259 ${521 - epaules * 0.7} Z`} fill={C.violet} />
              <path d={`M${n1(placket)} 566 L ${n1(placket)} 706`} stroke={T0.broderie} strokeWidth={5} strokeDasharray="3 9" strokeLinecap="round" />
              {[596, 634, 672].map((by) => <circle key={by} cx={n1(placket)} cy={by} r={5.5} fill={T0.broderie} />)}
            </>
          )}
          {femme && (
            <>
              <path d="M300 628 L 300 720" stroke={T0.broderie} strokeWidth={3.5} strokeLinecap="round" opacity={0.8} />
              {[656, 694].map((by) => <circle key={by} cx={300} cy={by} r={4.6} fill={T0.broderie} />)}
            </>
          )}
        </g>
        {femme && bras.map((b, i) => <HautBras key={i} e={b.pts.e} c={b.pts.c} teinte={`url(#p-tenue-${qui})`} />)}

        {/* Le cou : court, large, pris entre la mâchoire et le col. */}
        {!femme && (() => {
          const hg = H({ x: -46 - 11 * T.s, y: 96 }), hd = H({ x: 46 - 11 * T.s, y: 96 });
          const yb = 524 + dyBuste - epaules * 0.6;
          return <path d={`M${n1(hg.x)} ${n1(hg.y)} C ${n1(hg.x + 2)} ${n1(hg.y + 50)}, 256 ${n1(yb - 36)}, 257 ${n1(yb)} Q 300 ${n1(yb + 42)} 343 ${n1(yb)} C 344 ${n1(yb - 36)}, ${n1(hd.x - 2)} ${n1(hd.y + 50)}, ${n1(hd.x)} ${n1(hd.y)} Z`} fill={PEAU_OMBRE} />;
        })()}

        {khimar && <path d={khimar.plein} fill={KHIMAR_FOND} stroke={rgba(C.lilas, 0.5)} strokeWidth={5} strokeLinejoin="round" />}

        {/* La tête. */}
        <g transform={`translate(${n1(tx)} ${n1(ty)}) rotate(${n1(roule)} 0 ${COU})`}>
          {!femme && [oreille(-1, false), oreille(1, false)]}
          <path d={T.contour} fill="url(#p-peau)" stroke={femme ? "none" : rgba(C.lilas, 0.38)} strokeWidth={3} />
          <g clipPath={`url(#p-t-${id})`}>
            {!femme && (
              <>
                {[cheveux(-1), cheveux(1)]}
                <path d={barbe} fill="none" stroke={BARBE_LISERE} strokeWidth={14} strokeLinejoin="round" opacity={0.5} />
                <path d={barbe} fill={BARBE} />
                <path d={courbe([T.p(-34, 158), T.p(0, 164), T.p(34, 158)])} stroke={BARBE_GRIS} strokeWidth={4} strokeLinecap="round" fill="none" opacity={0.55} />
                <path d={courbe([T.p(-92, 96), T.p(-76, 126), T.p(-50, 148)])} stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.4} />
                <path d={courbe([T.p(92, 96), T.p(76, 126), T.p(50, 148)])} stroke={BARBE_GRIS} strokeWidth={3} strokeLinecap="round" fill="none" opacity={0.4} />
              </>
            )}
          </g>
          {!femme && [oreille(-1, true), oreille(1, true)]}
          <BoucheDessin T={T} v={v} b={bouche} femme={femme} id={id} langue={langue} />
          {!femme && <path d={moustache(T, v, bouche)} fill={SOMBRE} />}
          <Nez T={T} lacetDeg={lacetDeg} femme={femme} />
          <g clipPath={`url(#p-t-${id})`}>
            <Oeil T={T} cote={-1} v={v} ferme={cligne} regard={vue} femme={femme} id={`${id}g`} />
            <Oeil T={T} cote={1} v={v} ferme={Math.max(cligne, v.clin)} regard={vue} femme={femme} id={`${id}d`} />
            <Sourcil T={T} cote={-1} v={v} femme={femme} force={force} />
            <Sourcil T={T} cote={1} v={v} femme={femme} force={force} />
          </g>
          {/* Sans calotte : les cheveux ras. */}
          {!femme && !calotte && (() => {
            const L = ([[-112, -30], [-101, -62], [-83, -90], [-46, -103], [0, -107], [46, -103], [83, -90], [101, -62], [112, -30]] as [number, number][]).map(([X, Y]) => T.pv(X, Y));
            return <g clipPath={`url(#p-t-${id})`}><path d={`M-260 ${n1(L[0].y)} L ${n1(L[0].x)} ${n1(L[0].y)}${courbe(L, false, true)} L 260 ${n1(L[8].y)} L 260 -420 L -260 -420 Z`} fill={BARBE} /><path d={courbe([T.p(-52, -132), T.p(-18, -146), T.p(22, -146)])} stroke="#40332E" strokeWidth={8} strokeLinecap="round" fill="none" /></g>;
          })()}
          {joues && joues.k > 0.02 && [-1, 1].map((c) => { const o = T.p(c * 70, 62), f = joues.k * (c === Math.sign(joues.cote) ? 0.45 + 0.55 * Math.abs(joues.cote) : 0.45 - 0.35 * Math.abs(joues.cote)); return <ellipse key={c} cx={n1(o.x + c * 13 * f)} cy={n1(o.y)} rx={n1(33 * f)} ry={n1(30 * f)} fill="#A3714F" />; })}
          {!femme && (
            <>
              {lunettes && <g fill="none" stroke="#4A4458" strokeWidth={3.8} strokeLinecap="round" strokeLinejoin="round">
                <path d={verre(-1)} fill={rgba(C.blanc, 0.06)} />
                <path d={verre(1)} fill={rgba(C.blanc, 0.06)} />
                <path d={courbe([cyl(-14.5, -31), cyl(0, -35.5), cyl(14.5, -31)])} />
                <path d={branche(-1)} />
                <path d={branche(1)} />
              </g>}
              {lunettes && (() => { const a = cyl(22, -43), b = cyl(40, -44); return <path d={`M${n1(a.x)} ${n1(a.y)} L ${n1(b.x)} ${n1(b.y)}`} stroke={rgba(C.blanc, 0.5)} strokeWidth={6} strokeLinecap="round" />; })()}
              {calotte && <>
              <path d={dome(bandeBas)} fill={CALOTTE} />
              <path d={lentille(bandeBas, bandeHaut)} fill={CALOTTE_OMBRE} />
              {points.map((q, i) => <circle key={i} cx={n1(q.x)} cy={n1(q.y)} r={2.5} fill={rgba(C.violet, 0.6)} />)}
              <path d={`M${n1(bandeHaut[2].x + 10)} ${n1(bandeHaut[2].y - 44)} C ${n1(bandeHaut[2].x + 30)} ${n1(sommet.y + 44)}, ${n1(sommet.x - 44)} ${n1(sommet.y + 14)}, ${n1(sommet.x + 14)} ${n1(sommet.y + 12)}`} stroke={CALOTTE_OMBRE} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.85} />
              </>}
            </>
          )}
        </g>

        {khimar && (
          <>
            <path d={`${khimar.plein} ${khimar.trou}`} fillRule="evenodd" fill={KHIMAR} />
            <g fill="none" strokeLinecap="round" strokeLinejoin="round">
              {khimar.plis.map((d, i) => <path key={i} d={d} stroke={KHIMAR_FOND} strokeWidth={4.5} opacity={0.9} />)}
              <path d={khimar.pli} stroke={KHIMAR_BORD} strokeWidth={4} opacity={0.75} />
              <path d={khimar.trou} stroke={KHIMAR_BORD} strokeWidth={5} />
            </g>
          </>
        )}

        {/* Les bras, les mains, la baguette, le livre. */}
        {!femme && bras.map((b, i) => <HautBras key={i} e={b.pts.e} c={b.pts.c} teinte={`url(#p-tenue-${qui})`} />)}
        {bras.map((b, i) => <AvantBras key={i} c={b.pts.c} w={b.pts.w} T={T0} femme={femme} />)}
        {livre && (
          <g transform={`translate(${n1(livre.x)} ${n1(livre.y)})`}>
            {[-1, 1].map((cote) => <ellipse key={cote} cx={cote * 80} cy={44} rx={24} ry={36} fill={PEAU} />)}
            <rect x={-78} y={-100} width={156} height={200} rx={9} fill={LIVRE} />
            <rect x={68} y={-94} width={7} height={188} rx={3} fill={C.lilasPale} />
            <rect x={-78} y={-100} width={15} height={200} rx={7} fill="#2A1548" />
            <rect x={-50} y={-78} width={106} height={156} rx={6} fill="none" stroke={rgba(C.lilas, 0.75)} strokeWidth={3} />
            <rect x={-40} y={-68} width={86} height={136} rx={4} fill="none" stroke={rgba(C.lilas, 0.4)} strokeWidth={2} />
            <path d="M3 -22 C 17 -22, 23 -10, 23 0 L 23 22 L -17 22 L -17 0 C -17 -10, -11 -22, 3 -22 Z" fill="none" stroke={rgba(C.lilas, 0.75)} strokeWidth={3} strokeLinejoin="round" />
            {[-1, 1].map((cote) => (
              <g key={cote} transform={`translate(${cote * 76} 40) scale(${cote} 1)`}>
                <path d="M6 -26 C -14 -30, -34 -22, -38 -8 C -40 2, -30 8, -20 4 C -10 0, -2 0, 8 2 Z" fill={PEAU_LUMIERE} />
                <path d="M-2 -30 C 18 -34, 30 -14, 28 10 C 26 34, 14 44, 0 42 Z" fill={PEAU} />
              </g>
            ))}
          </g>
        )}
        {baguette}
        {bras.map(main)}
      </g>
    </svg>
  );
};
