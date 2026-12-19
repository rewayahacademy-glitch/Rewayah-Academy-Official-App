/**
 * Praxis, le personnage de Rewayah Academy, en SVG.
 *
 * Portage fidèle du dessin de référence
 * `.claude/skills/praxis-rewayah/reference/source/entree_praxis.dart.txt` (fonction `peindrePraxis`) :
 * mêmes mesures (boîte de 200 unités, sol en (100, 206)), mêmes dégradés de volume et de contre-jour,
 * même toque construite en trois dimensions puis projetée. Lire la compétence `praxis-rewayah` avant
 * de toucher à ce fichier.
 *
 * Règles qui ne se discutent pas :
 * - les yeux (ovales d'encre 26 × 36, pupille blanche de rayon 6, centres (84, 128) et (122, 128))
 *   ne changent ni de forme, ni de taille, ni de place : ils clignent, c'est tout ;
 * - la toque ne descend jamais dans le visage ;
 * - couleurs : lilas, blanc, violet, encre. Rien d'autre.
 *
 * Ce que ce portage ne fait pas (par rapport au code Flutter) : la marche, le demi-tour, la position
 * assise, les accessoires, les joues et la bouche ouverte. Gestes disponibles : repos (respiration,
 * clignement, pompon qui balance) et salut de la main.
 *
 * Props :
 * - `x`, `y` : le point du sol entre ses deux pieds, en pixels de la composition ;
 * - `largeur` : largeur de la boîte de 200 unités, en pixels (le corps fait 86 % de cette largeur) ;
 * - `temps` : horloge en secondes (par défaut : l'image courante de la séquence) ;
 * - `salutA` : seconde où commence le salut de la main (il dure 2,3 s) ; absent = pas de salut ;
 * - `sourire` : 0 à 1 (0,9 par défaut, l'expression « sourire » de la référence) ;
 * - `regard` : où vont les pupilles, de -1 à 1 sur chaque axe (5,5 unités au plus) ;
 * - `lumiere` : la source (couleur, direction à l'écran, force du contre-jour, surexposition :
 *   1 = silhouette de lumière, comme dans la porte) ;
 * - `opacite`, `fige` (aucun mouvement continu).
 */
import React, { useId } from "react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { borne, C, lisse, lisse2, melange, rgba } from "../marque/jetons";

export type LumierePraxis = {
  /** Couleur de la lumière : blanc, ou blanc lavande sur fond sombre. */
  couleur?: string;
  /** Vers la source, à l'écran (y vers le bas). Par défaut au-dessus : [0, -1]. */
  dir?: [number, number];
  /** Force du liseré de contre-jour (0,75 pour le portrait de référence). */
  contre?: number;
  /** 1 = silhouette de lumière ; 0 = ses couleurs. */
  surex?: number;
};

export type PraxisProps = {
  x: number;
  y: number;
  largeur: number;
  temps?: number;
  salutA?: number;
  sourire?: number;
  regard?: [number, number];
  lumiere?: LumierePraxis;
  opacite?: number;
  fige?: boolean;
};

const CTR = { x: 100, y: 108 };
const RT = 86;
type Pt = { x: number; y: number };

/** Les instants de clignement : toujours les mêmes d'un rendu à l'autre. */
const CLINS: number[] = (() => {
  const l: number[] = [];
  let t = 1.8, g = 7;
  while (t < 120) {
    l.push(t);
    g = (g * 16807) % 2147483647;
    t += 2.2 + (g / 2147483647) * 2.6;
  }
  return l;
})();

/** Arrêts du contre-jour : un seul dégradé décentré à l'opposé de la source (référence `_contreJour`). */
const arretsContreJour = (lumiere: string, ombre: string, force: number, epais: number) => {
  const n = 22, t0 = 0.74, debut = 1 - epais;
  const arrets = [<stop key="a" offset={0} stopColor={lumiere} stopOpacity={0} />, <stop key="b" offset={t0} stopColor={ombre} stopOpacity={0} />];
  for (let i = 1; i <= n; i++) {
    const t = t0 + ((1 - t0) * i) / n;
    const bande = Math.sin(Math.PI * borne((t - t0) / (debut + 0.03 - t0))) * 0.34 * Math.min(1, force);
    const lis = Math.pow(lisse2(debut, 1.0, t), 1.25) * borne(force);
    const al = bande * (1 - lis) + lis;
    const teinte = al < 0.001 ? ombre : melange(ombre, lumiere, borne(lis / al));
    arrets.push(<stop key={i} offset={t} stopColor={teinte} stopOpacity={borne(al)} />);
  }
  return arrets;
};

export const Praxis: React.FC<PraxisProps> = ({ x, y, largeur, temps, salutA, sourire = 0.9, regard = [0, 0], lumiere, opacite = 1, fige = false }) => {
  const image = useCurrentFrame();
  const { fps } = useVideoConfig();
  const id = useId().replace(/[^a-zA-Z0-9]/g, "");
  const t = fige ? 0 : (temps ?? image / fps);
  const u = largeur / 200;

  // ───── La lumière et les couleurs (référence : lilas et encre, fondues vers la lumière) ─────
  const cLum = lumiere?.couleur ?? C.blanc;
  const [dx, dy] = lumiere?.dir ?? [0, -1];
  const surex = borne(lumiere?.surex ?? 0);
  const force = (lumiere?.contre ?? 0.75) * (1 - surex * 0.5);
  const m = (c: string) => melange(c, cLum, surex);
  const lilas = C.lilas;
  const cClair = m(melange(lilas, C.blanc, 0.34));
  const cBase = m(lilas);
  const cMi = m(melange(lilas, C.encre, 0.1));
  const cOmbre = m(melange(lilas, C.encre, 0.24));
  const nuit = m(C.encre), blanc = m(C.blanc);
  const angle = Math.atan2(dy, dx);
  const cj = { cx: 0.5 - (Math.cos(angle) * 0.1) / 2, cy: 0.5 - (Math.sin(angle) * 0.1) / 2, r: 1.1 / 2 };

  // ───── Le mouvement ─────
  const souffle = fige ? 0 : Math.sin(t * 2.1) * 2.5;
  const respire = fige ? 1 : 1 + Math.sin(t * 2.1) * 0.012;
  let clin = 0;
  if (!fige) {
    for (const tc of CLINS) {
      const c = 1 - (t - tc) * 7.5;
      if (c > 0 && c <= 1) clin = Math.sin(c * Math.PI);
    }
  }
  const ouv = Math.max(0.085, 1 - clin * 0.93);
  const tg = salutA === undefined ? -1 : t - salutA;
  const kSalut = tg < 0 ? 0 : lisse(tg / 0.32) * (1 - lisse((tg - 2.3) / 0.4));
  const penche = kSalut * -0.035;
  const pend = fige ? 0 : Math.sin(t * 1.7) * 0.045 + kSalut * Math.sin(tg * 9.5) * 0.06;
  const mainG = { x: -92, y: 54 + souffle, z: 14 };
  const mainD = {
    x: 92 + (86 + Math.sin(Math.max(0, tg) * 9.5) * 15 - 92) * kSalut,
    y: 54 + souffle + (-60 - 54 - souffle) * kSalut,
    z: 14 + 6 * kSalut,
  };

  // ───── La toque, en trois dimensions (repère de la tête : x à droite, y en haut, z vers nous) ─────
  const elev = 0.27, ce = Math.cos(elev), se = Math.sin(elev);
  const vue = (px: number, py: number, pz: number): [number, number, number] => [px, py * ce - pz * se, py * se + pz * ce];
  const inc = -0.1;
  const an = Math.sqrt(inc * inc + 1 + 0.05 * 0.05);
  const axx = inc / an, axy = 1 / an, axz = -0.05 / an;
  const un = Math.sqrt(axx * axx + axy * axy);
  const ux = axy / un, uy = -axx / un;
  const wx = -axz * uy, wy = axz * ux, wz = axx * uy - axy * ux;
  const sensW = wz < 0 ? -1 : 1;
  const ecran = (px: number, py: number, pz: number): Pt => {
    const [a, b] = vue(px, py, pz);
    return { x: CTR.x + a, y: CTR.y - b };
  };
  const h0 = RT * 0.54, rc = Math.sqrt(RT * RT - h0 * h0), nb = 44;
  const bx: number[] = [], by: number[] = [], bz: number[] = [];
  for (let i = 0; i < nb; i++) {
    const a = (i / nb) * 2 * Math.PI, cu = Math.cos(a) * rc, cw = Math.sin(a) * rc * sensW;
    const [p, q, d] = vue(axx * h0 + ux * cu + wx * cw, axy * h0 + uy * cu + wy * cw, axz * h0 + wz * cw);
    bx.push(p);
    by.push(-q);
    bz.push(d);
  }
  const hp = RT + 1, demi = 68, psi = 0.2;
  const coins: Pt[] = [], coinsZ: number[] = [];
  for (let k = 0; k < 4; k++) {
    const a = psi + (k * Math.PI) / 2, cu = Math.cos(a) * demi, cw = Math.sin(a) * demi * sensW;
    const px = axx * hp + ux * cu + wx * cw, py = axy * hp + uy * cu + wy * cw, pz = axz * hp + wz * cw;
    coins.push(ecran(px, py, pz));
    coinsZ.push(vue(px, py, pz)[2]);
  }
  const sommet = ecran(axx * hp, axy * hp, axz * hp);
  const bas = ecran(axx * (hp - 6), axy * (hp - 6), axz * (hp - 6));
  const epaisseur = { x: bas.x - sommet.x, y: bas.y - sommet.y };
  const attache = coins[0];
  let loin = 0, pres = 0;
  for (let k = 1; k < 4; k++) {
    if (coinsZ[k] < coinsZ[loin]) loin = k;
    if (coinsZ[k] > coinsZ[pres]) pres = k;
  }

  // La calotte : le demi-cercle visible du bord, puis retour par la silhouette de la tête.
  let entree = -1, sortie = -1;
  for (let i = 0; i < nb; i++) {
    const j = (i + 1) % nb;
    if (bz[i] < 0 && bz[j] >= 0) entree = i;
    if (bz[i] >= 0 && bz[j] < 0) sortie = i;
  }
  const axeE = ecran(axx * 100, axy * 100, axz * 100);
  const axeVu = { x: axeE.x - CTR.x, y: axeE.y - CTR.y };
  const ptsCalotte: Pt[] = [];
  if (entree < 0 || sortie < 0) {
    for (let i = 0; i < nb; i++) ptsCalotte.push({ x: CTR.x + bx[i], y: CTR.y + by[i] });
  } else {
    const croise = (i: number): Pt => {
      const j = (i + 1) % nb, k = bz[i] / (bz[i] - bz[j]);
      return { x: bx[i] + (bx[j] - bx[i]) * k, y: by[i] + (by[j] - by[i]) * k };
    };
    const pa = croise(entree), pb = croise(sortie);
    ptsCalotte.push({ x: CTR.x + pa.x, y: CTR.y + pa.y });
    for (let i = (entree + 1) % nb; ; i = (i + 1) % nb) {
      ptsCalotte.push({ x: CTR.x + bx[i], y: CTR.y + by[i] });
      if (i === sortie) break;
    }
    ptsCalotte.push({ x: CTR.x + pb.x, y: CTR.y + pb.y });
    const mod = (v: number) => ((v % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI);
    const angB = Math.atan2(pb.y, pb.x), angA = Math.atan2(pa.y, pa.x), angT = Math.atan2(axeVu.y, axeVu.x);
    const d1 = mod(angA - angB), dT = mod(angT - angB);
    const balayage = dT < d1 ? d1 : d1 - 2 * Math.PI;
    for (let i = 1; i <= 40; i++) {
      const a = angB + (balayage * i) / 40;
      ptsCalotte.push({ x: CTR.x + Math.cos(a) * (RT + 1.5), y: CTR.y + Math.sin(a) * (RT + 1.5) });
    }
  }
  const calotte = "M" + ptsCalotte.map((p) => `${p.x.toFixed(2)} ${p.y.toFixed(2)}`).join("L") + "Z";
  const cb = ecran(axx * h0, axy * h0, axz * h0);
  const petit = rc * Math.max(0.12, Math.abs(vue(axx, axy, axz)[2]));
  const angleFront = (Math.atan2(axeVu.x, -axeVu.y) * 180) / Math.PI;

  // ───── Le visage (de face : les centres du dessin d'origine) ─────
  const yeux: Pt[] = [{ x: CTR.x - 16, y: CTR.y + 20 }, { x: CTR.x + 22, y: CTR.y + 20 }];
  const vuP = lisse2(0.42, 0.62, ouv);
  const pup = { x: borne(regard[0], -1, 1) * 5.5, y: (borne(regard[1], -1, 1) * 5.5 - (sourire > 0.6 ? 0.25 : 0) * 4.5) * ouv };
  const lw = 28 * (sourire > 0.6 ? 1.1 : 1), sm = sourire * 7;

  const poly = (pts: Pt[], d: Pt = { x: 0, y: 0 }) => pts.map((p) => `${(p.x + d.x).toFixed(2)},${(p.y + d.y).toFixed(2)}`).join(" ");
  const mix = (a: Pt, b: Pt, k: number): Pt => ({ x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k });
  const trait = { stroke: nuit, strokeWidth: 4, strokeLinejoin: "round" as const, strokeLinecap: "round" as const, fill: "none" };

  const boule = (cx: number, cy: number, rx: number, ry: number, genre: "corps" | "main" | "pied", cle: string) => (
    <g key={cle}>
      <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill={`url(#${id}${genre === "pied" ? "ve" : "vl"})`} />
      {force > 0.02 && <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill={`url(#${id}c${genre})`} />}
    </g>
  );
  const main = (o: { x: number; y: number; z: number }, cle: string) => {
    const r = 19 * (1 + borne(o.z, -60, 100) / 520);
    return boule(CTR.x + o.x, CTR.y + o.y, r, r, "main", cle);
  };
  const pompon = (
    <g transform={`translate(${attache.x} ${attache.y}) rotate(${(pend * 180) / Math.PI})`}>
      <line x1={0} y1={0} x2={0} y2={29} {...trait} />
      <rect x={-6} y={27} width={12} height={19} rx={2.5} fill={nuit} />
      {force > 0.05 && (
        <g stroke={rgba(cLum, 0.62 * borne(force))} strokeWidth={1.5} strokeLinecap="round">
          <line x1={-2.6} y1={4} x2={-2.6} y2={26} />
          <line x1={-5} y1={27.6} x2={5} y2={27.6} />
        </g>
      )}
    </g>
  );
  const arete = (a: Pt, b: Pt, cle: string) => {
    const p = mix(a, b, 0.06), q = mix(a, b, 0.94);
    return <line key={cle} x1={p.x} y1={p.y - 2.6} x2={q.x} y2={q.y - 2.6} stroke={rgba(cLum, 0.9 * borne(force))} strokeWidth={2.1} strokeLinecap="round" />;
  };
  const volume = (clair: string, base: string, mi: string, ombre: string) =>
    [clair, melange(clair, base, 0.6), base, melange(base, mi, 0.6), mi, ombre].map((c, i) => <stop key={i} offset={[0, 0.2, 0.4, 0.58, 0.76, 1][i]} stopColor={c} />);

  return (
    <svg
      viewBox="-60 -30 320 250"
      width={320 * u}
      height={250 * u}
      style={{ position: "absolute", left: x - 160 * u, top: y - 236 * u, opacity: opacite, overflow: "visible" }}
    >
      <defs>
        {/* Le volume d'une boule : éclairée par une ambiance douce venue d'en haut (référence `_volume`). */}
        <radialGradient id={`${id}vl`} cx={0.38} cy={0.3} r={0.89} fx={0.38} fy={0.3}>
          {volume(cClair, cBase, cMi, cOmbre)}
        </radialGradient>
        <radialGradient id={`${id}ve`} cx={0.38} cy={0.3} r={0.89} fx={0.38} fy={0.3}>
          {volume(m(melange(C.encre, C.lilas, 0.22)), nuit, nuit, nuit)}
        </radialGradient>
        <radialGradient id={`${id}ccorps`} {...cj}>{arretsContreJour(cLum, cOmbre, force, 0.085)}</radialGradient>
        <radialGradient id={`${id}cmain`} {...cj}>{arretsContreJour(cLum, cOmbre, force, 0.16)}</radialGradient>
        <radialGradient id={`${id}cpied`} {...cj}>{arretsContreJour(cLum, nuit, force * 0.8, 0.2)}</radialGradient>
        <radialGradient id={`${id}ccalotte`} {...cj}>{arretsContreJour(cLum, nuit, force * 1.25, 0.1)}</radialGradient>
        <radialGradient id={`${id}front`}>
          {Array.from({ length: 25 }, (_, i) => (
            <stop key={i} offset={i / 24} stopColor={nuit} stopOpacity={0.42 * Math.exp(-Math.pow((i / 24 - 0.735) / 0.085, 2)) * (1 - surex)} />
          ))}
        </radialGradient>
        <linearGradient id={`${id}plateau`} gradientUnits="userSpaceOnUse" x1={coins[loin].x} y1={coins[loin].y} x2={coins[pres].x} y2={coins[pres].y}>
          <stop offset={0} stopColor={melange(cBase, cLum, 0.55 * borne(force))} />
          <stop offset={0.55} stopColor={cBase} />
          <stop offset={1} stopColor={melange(cBase, cMi, 0.7)} />
        </linearGradient>
        <clipPath id={`${id}disque`}><circle cx={CTR.x} cy={CTR.y} r={RT} /></clipPath>
        <clipPath id={`${id}calotte`}><path d={calotte} /></clipPath>
        <clipPath id={`${id}demi`}><rect x={-rc * 1.3} y={0} width={rc * 2.6} height={petit * 1.8} /></clipPath>
      </defs>

      {/* Les pieds : deux ovales d'encre, posés. */}
      {boule(75, 199, 19.5, 8.8, "pied", "pg")}
      {boule(125, 199, 19.5, 8.8, "pied", "pd")}

      {/* Le corps : une seule boule, qui respire depuis ses pieds. */}
      <g transform={`translate(100 194) rotate(${(penche * 180) / Math.PI}) scale(1 ${respire}) translate(-100 -194)`}>
        {boule(CTR.x, CTR.y, RT, RT, "corps", "corps")}
        <g clipPath={`url(#${id}disque)`}>
          {/* Les yeux : le dessin d'origine, trait pour trait. Ils clignent le long de leur propre forme. */}
          {yeux.map((o, i) => (
            <g key={i} transform={`translate(${o.x} ${o.y})`}>
              <ellipse cx={0} cy={0} rx={13} ry={18 * ouv} fill={nuit} />
              {vuP > 0.01 && <circle cx={pup.x} cy={pup.y} r={6 * Math.min(1, 0.55 + 0.45 * vuP)} fill={blanc} opacity={vuP} />}
            </g>
          ))}
          {/* La bouche : un trait d'encre courbé par le sourire. */}
          <path d={`M${CTR.x + 3 - lw / 2} ${CTR.y + 58 - sm * 0.6} Q${CTR.x + 3} ${CTR.y + 58 + sm * 1.5} ${CTR.x + 3 + lw / 2} ${CTR.y + 58 - sm * 0.6}`} {...trait} />
          {/* L'ombre propre sous la toque, sur le front : un seul dégradé. */}
          <g transform={`translate(${cb.x} ${cb.y}) rotate(${angleFront})`}>
            <g clipPath={`url(#${id}demi)`}>
              <ellipse cx={0} cy={0} rx={rc * 1.36} ry={petit * 1.36} fill={`url(#${id}front)`} />
            </g>
          </g>
          {/* La calotte : elle épouse le haut du crâne et s'arrête au-dessus des yeux. */}
          <path d={calotte} fill={nuit} />
          {force > 0.02 && (
            <g clipPath={`url(#${id}calotte)`}>
              <circle cx={CTR.x} cy={CTR.y} r={RT + 1.5} fill={`url(#${id}ccalotte)`} />
            </g>
          )}
        </g>
        {/* Le plateau : la tranche d'encre, puis le dessus lilas, plus clair vers la lumière. */}
        <polygon points={poly(coins, epaisseur)} fill={nuit} stroke={nuit} strokeWidth={4} strokeLinejoin="round" />
        <polygon points={poly(coins)} fill={`url(#${id}plateau)`} stroke={nuit} strokeWidth={4} strokeLinejoin="round" />
        {force > 0.05 && [arete(coins[loin], coins[(loin + 1) % 4], "a1"), arete(coins[loin], coins[(loin + 3) % 4], "a2")]}
        <line x1={sommet.x} y1={sommet.y} x2={mix(sommet, attache, 0.94).x} y2={mix(sommet, attache, 0.94).y} {...trait} />
        <circle cx={sommet.x} cy={sommet.y} r={4.2} fill={nuit} />
        {pompon}
      </g>

      {/* Les mains : deux boules lilas, sans bras. */}
      {main(mainG, "mg")}
      {main(mainD, "md")}
    </svg>
  );
};
