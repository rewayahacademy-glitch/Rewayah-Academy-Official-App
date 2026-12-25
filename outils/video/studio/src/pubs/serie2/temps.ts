/**
 * Le temps et le mouvement de la deuxième série : quand chaque mot est dit, où en est la bouche, les ressorts.
 * Rien n'est dessiné ici.
 */
import { borne, FORMAT } from "../../marque/jetons";
import { s } from "../commun";
import type { Bouche, Ligne, Mesure, Qui } from "./types";

// ---------- Ressorts ----------
export type Ressort = { vitesse: number; amorti: number };
export const DOUX: Ressort = { vitesse: 13, amorti: 0.95 };
export const VIF: Ressort = { vitesse: 19, amorti: 0.78 };
export const REBOND: Ressort = { vitesse: 21, amorti: 0.58 };
export const LENT: Ressort = { vitesse: 7, amorti: 1 };

/** De 0 à 1 à partir de l'instant `a`, comme un ressort (formule fermée : même image, même résultat). */
export const ressort = (t: number, a: number, r: Ressort = VIF) => {
  const u = t - a;
  if (u <= 0) return 0;
  const { vitesse: w, amorti: z } = r;
  if (z >= 1) return 1 - Math.exp(-w * u) * (1 + w * u);
  const wd = w * Math.sqrt(1 - z * z);
  return 1 - Math.exp(-z * w * u) * (Math.cos(wd * u) + ((z * w) / wd) * Math.sin(wd * u));
};
/** Une valeur qui va de clé en clé ; chaque changement est un ressort qui s'ajoute, donc jamais de cassure. */
export const piste = (cles: [number, number][], t: number, r: Ressort = DOUX) => {
  let v = cles[0][1];
  for (let i = 1; i < cles.length; i++) {
    if (t <= cles[i][0]) break;
    v += (cles[i][1] - cles[i - 1][1]) * ressort(t, cles[i][0], r);
  }
  return v;
};
export const mix = (a: number, b: number, k: number) => a + (b - a) * k;
/** Accélère puis freine, entre deux instants. */
export const glisse = (t: number, a: number, b: number) => {
  const k = borne((t - a) / Math.max(1e-6, b - a));
  return k * k * k * (k * (6 * k - 15) + 10);
};

// ---------- Les mots ----------
/** Les mots tels qu'ils s'affichent (même découpe que caler2.py) : la ponctuation double reste collée au mot. */
export const jetons = (t: string) => t.replace(/ ([?!:;»…])/g, "\u00a0$1").replace(/« /g, "«\u00a0").split(" ");
const nu = (m: string) => m.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9ﷺ]/g, "");

/** `tu` : écrit, mais pas dit. */
export type Mot = { m: string; a: number; b: number; tu?: boolean };
export type Moteur = ReturnType<typeof creerMoteur>;

/** `ecart` : le silence normal entre deux phrases. `fin` : ce qui reste après la dernière. */
export const creerMoteur = (lignes: Ligne[], mesures: Record<string, Mesure>, { ecart = 0.12, fin = 1.1, debut = 0.12 } = {}) => {
  const DEBUT: Record<string, number> = {};
  let curseur = debut;
  for (const l of lignes) {
    curseur += l.avant ?? 0;
    DEBUT[l.id] = curseur;
    curseur += (mesures[l.id]?.duree ?? 2) + ecart + (l.apres ?? 0);
  }
  const total = curseur + fin;
  const IDS = lignes.map((l) => l.id);
  const ligne = (id: string) => {
    const l = lignes.find((x) => x.id === id);
    if (!l) throw new Error(`phrase inconnue : ${id}`);
    return l;
  };
  /** Un plan commence juste avant sa phrase : l'image devance un peu le mot. */
  const debutPlan = (id: string) => (id === IDS[0] ? -1 : DEBUT[id] - 0.1);
  const finPlan = (id: string) => {
    const i = IDS.indexOf(id);
    return i + 1 < IDS.length ? debutPlan(IDS[i + 1]) : total + 1;
  };
  const motsDe = (id: string): Mot[] => {
    const js = jetons(ligne(id).texte), me = mesures[id], dits = js.length - (ligne(id).tait ?? 0);
    return js.map((m, i) => ({ ...(i >= dits ? { tu: true } : {}), m, a: DEBUT[id] + (me?.mots[i]?.[0] ?? (i * 2) / js.length), b: DEBUT[id] + (me?.mots[i]?.[1] ?? ((i + 1) * 2) / js.length) }));
  };
  /** L'instant où la voix dit `mot` dans la phrase `id` (sa n-ième fois, à partir de 0). */
  const quand = (id: string, mot: string, n = 0) => {
    const cherche = jetons(mot).map(nu)[0];
    const ms = motsDe(id).filter((x) => nu(x.m) === cherche);
    const ms2 = ms.length > n ? ms : motsDe(id).filter((x) => nu(x.m).startsWith(cherche) || nu(x.m).endsWith(cherche));
    if (!ms2[n]) throw new Error(`« ${mot} » absent de ${id}`);
    return ms2[n].a;
  };
  const planDe = (t: number) => IDS.find((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) : Infinity)) ?? IDS[IDS.length - 1];
  const finVoix = (id: string) => DEBUT[id] + (mesures[id]?.duree ?? 2);

  // ---------- La bouche ----------
  const FORMES: Record<string, Bouche> = {
    X: { ouvre: 0, large: 1, ferme: 0 }, M: { ouvre: 0, large: 0.96, ferme: 1 }, F: { ouvre: 0.12, large: 1.02, ferme: 0.7 },
    A: { ouvre: 0.92, large: 1.02, ferme: 0 }, E: { ouvre: 0.52, large: 1.1, ferme: 0 }, I: { ouvre: 0.28, large: 1.25, ferme: 0 },
    O: { ouvre: 0.62, large: 0.68, ferme: 0 }, U: { ouvre: 0.34, large: 0.46, ferme: 0 }, S: { ouvre: 0.2, large: 1.08, ferme: 0 },
  };
  const phraseDe = (qui: Qui, t: number) => lignes.find((l) => l.qui === qui && t >= DEBUT[l.id] - 0.15 && t < finVoix(l.id) + 0.15);
  const forceBrute = (qui: Qui, t: number) => {
    const l = phraseDe(qui, t);
    if (!l || !mesures[l.id]) return 0;
    const i = Math.floor((t - DEBUT[l.id]) * FORMAT.ips + 1e-6);
    return Number(mesures[l.id].force[i] ?? 0) / 9;
  };
  /** Lissée sur cinq images, pondérées : la bouche passe d'une forme à l'autre sans saut. */
  const boucheDe = (qui: Qui, t: number): Bouche => {
    const l = phraseDe(qui, t);
    const r = { ouvre: 0, large: 0, ferme: 0 };
    if (!l || !mesures[l.id]) return { ouvre: 0, large: 1, ferme: 0 };
    const f0 = (t - DEBUT[l.id]) * FORMAT.ips;
    let somme = 0;
    for (let d = -2; d <= 2; d++) {
      const c = mesures[l.id].levres[Math.round(f0) + d] ?? "X";
      const v = FORMES[c] ?? FORMES.X;
      const p = [0.4, 0.85, 1, 0.85, 0.4][d + 2] * (c === "M" || c === "F" ? 1.7 : 1);
      const vol = c === "M" || c === "X" ? 1 : 0.45 + 0.55 * (Number(mesures[l.id].force[Math.round(f0) + d] ?? 5) / 9);
      r.ouvre += p * v.ouvre * vol; r.large += p * v.large; r.ferme += p * v.ferme; somme += p;
    }
    return { ouvre: r.ouvre / somme, large: r.large / somme, ferme: r.ferme / somme };
  };
  const forceDe = (qui: Qui, t: number) => {
    let v = 0;
    for (let d = -3; d <= 3; d++) v += forceBrute(qui, t + d / FORMAT.ips);
    return v / 7;
  };
  return { lignes, mesures, DEBUT, IDS, total, images: s(total), ligne, debutPlan, finPlan, finVoix, motsDe, quand, planDe, boucheDe, forceDe };
};
