/**
 * Jetons de marque Rewayah Academy pour les vidéos.
 * Copie de lecture de `lib/core/theme/app_palette.dart` et de
 * `docs/current/marque/CAHIER-DES-CHARGES-VISUEL.md` (A.4). En cas d'écart, le dépôt gagne.
 * Jamais de vert, d'or, de crème ni de lueur dorée dans une vidéo.
 */
export const C = {
  violet: "#8652E6",
  lavande: "#BA98FB",
  lilas: "#DCCAFD",
  lilasPale: "#EEE6FA",
  blanc: "#FFFFFF",
  encre: "#110E20",
  encreLogo: "#17141F",
  nuit: "#16161E",
  nuitViolette: "#25113F",
  // Thème clair de l'application (écrans recréés).
  toile: "#F8F7FA",
  carte: "#FFFFFF",
  creux: "#F0EDF4",
  doux: "#655E70",
  accent: "#6538E4",
  filet: "#E3DEE9",
  lavisTexte: "#4E2983",
  // Thème sombre.
  texteSombre: "#F5F2FA",
  douxSombre: "#AEB1CE",
  // États de l'application (indicateurs seulement, jamais décoratifs).
  succes: "#199C55",
  succesPale: "#E4F4EB",
  succesTexte: "#175D3A",
  alertePale: "#FCE8ED",
  alerteTexte: "#8E1230",
  corail: "#E0375A",
} as const;

export const P = {
  titre: "'DM Sans'",
  texte: "'Plus Jakarta Sans'",
  /** Tout texte arabe d'une vidéo (directeur, 19/12/2026 : « utilise la police du Coran […] Ousmani »). */
  arabe: "'Uthman Taha Naskh'",
  /** Le texte du Coran seulement (charte : UthmanicHafs). */
  coran: "'UthmanicHafs'",
  /** Arabe d'interface dans un écran d'application recopié, comme dans l'application. */
  arabeInterface: "'Noto Sans Arabic'",
  icones: "'Phosphor'",
  iconesPleines: "'Phosphor Fill'",
} as const;

/** Format unique des publicités verticales. */
export const FORMAT = { largeur: 1080, hauteur: 1920, ips: 30 } as const;

/**
 * Zones masquées par l'interface des plateformes (Reels, TikTok, Shorts), en part de la hauteur.
 * Aucun texte à lire dans les 14 % du haut ni dans les 35 % du bas.
 */
export const ZONE = { haut: 0.14, bas: 0.35 } as const;

export const borne = (v: number, a = 0, b = 1) => (v < a ? a : v > b ? b : v);
/** Pas lissé (smoothstep), comme `lisse` du dessin de référence de Praxis. */
export const lisse = (v: number) => {
  const t = borne(v);
  return t * t * (3 - 2 * t);
};
export const lisse2 = (a: number, b: number, v: number) => lisse((v - a) / (b - a));
/** Sortie douce (cubique). */
export const sortieDouce = (v: number) => 1 - Math.pow(1 - borne(v), 3);
/** Progression 0 → 1 entre deux instants (secondes). */
export const entre = (t: number, debut: number, fin: number) => borne((t - debut) / (fin - debut));

const hex = (c: string) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
/** Mélange de deux couleurs hexadécimales (0 = a, 1 = b). */
export const melange = (a: string, b: string, t: number) => {
  const x = hex(a), y = hex(b), k = borne(t);
  return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * k).toString(16).padStart(2, "0")).join("");
};
export const rgba = (c: string, alpha: number) => {
  const [r, g, b] = hex(c);
  return `rgba(${r},${g},${b},${Math.round(borne(alpha) * 1000) / 1000})`;
};
/**
 * Un halo continu : un seul dégradé radial à bord gaussien, sans anneau.
 * (Règle de la lumière de Praxis : « un halo fluide qui ne se casse pas en anneaux ».)
 */
export const halo = (couleur: string, alpha = 1, sigma = 0.42, forme = "closest-side") => {
  const n = 28, arrets: string[] = [];
  for (let i = 0; i <= n; i++) {
    const r = i / n;
    const a = alpha * (Math.exp(-(r * r) / (2 * sigma * sigma)) - Math.exp(-1 / (2 * sigma * sigma))) / (1 - Math.exp(-1 / (2 * sigma * sigma)));
    arrets.push(`${rgba(couleur, Math.max(0, a))} ${(r * 100).toFixed(1)}%`);
  }
  return `radial-gradient(${forme}, ${arrets.join(", ")})`;
};
