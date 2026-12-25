/**
 * Une vidéo entière décrite dans un seul fichier : `textes/<nom>.json`. Rien d'autre à écrire.
 *
 * Par phrase, en plus de `id`, `qui`, `texte`, `dit`, `en` (tout est facultatif, un défaut existe) :
 *   c     le cadre : gros, duo, moyen, bas, sortis (défaut : gros pour la première, bas sous une image, duo à deux ;
 *         gros et moyen en alternance quand on est seul)
 *   s, e  le visage de celui qui parle (s) et de celui qui écoute (e) : « surpris encore:rire » (au début, puis sur un mot)
 *   g, ge les mains de celui qui parle et de celui qui écoute : « coeur », « Tu:ouvertes encore:rien »
 *   v     vrai : la phrase s'adresse à la personne qui regarde
 *   accent, taille : les mots posés sur une puce, la taille du grand texte
 * En haut du fichier : `images` (voir images.tsx), `mention`, `serie` (« La page de maman · 2 »), `fin`.
 *
 * Le jeu automatique suit ce que le directeur a approuvé dans la vidéo 6 (22/12/2026) : celui qui écoute réagit sur le
 * dernier mot de l'autre, juste avant de répondre ; les bustes se rapprochent ; une parole religieuse rend les visages calmes.
 */
import React from "react";
import { AUTOS } from "./autos";
import { inst, sonsDe, Spec, VUES } from "./images";
import { Bruit, Cadre, creerMoteur, Jeu, Moteur, Plan, Role, Video2 } from "./moteur2";
import { EXPRESSIONS, NomExpression } from "../../composants/Ustadh";
import type { Ligne, Mesure, NomGeste, Qui } from "./types";

type LigneA = Ligne & { c?: Cadre; cote?: "g" | "d"; s?: string; e?: string; g?: string; ge?: string; v?: boolean; accent?: string[]; taille?: number };
export type Texte2 = { video: string; titre: string; famille?: string; lignes: LigneA[]; images?: Spec[]; mention?: string; serie?: string; fin?: number };

type Cle = [string | 0, string];
const lire = (x: string): Cle[] => x.split(" ").filter(Boolean).map((y) => { const i = y.lastIndexOf(":"); return i < 0 ? [0, y] : [y.slice(0, i).replace(/_/g, " "), y.slice(i + 1)]; });
const visages = (x: string): [string | 0, NomExpression][] => lire(x).map(([w, v]) => { if (!(v in EXPRESSIONS)) throw new Error(`visage inconnu : ${v}`); return [w, v as NomExpression]; });
const gestes = (x: string): [string | 0, NomGeste | null][] => lire(x).map(([w, v]) => [w, v === "rien" ? null : (v as NomGeste)]);
const mots = (t: string) => t.replace(/ ([?!:;»…])/g, "$1").split(" ");
const sacre = (t: string) => /ﷺ|a dit :|Allah dit/.test(t);

const visageParDefaut = (l: LigneA): string => {
  const n = mots(l.texte).length;
  if (sacre(l.texte)) return "grave";
  if (/\?$/.test(l.texte.trim())) return n <= 3 ? "surpris" : "invite";
  if (/!$/.test(l.texte.trim())) return n <= 4 ? "enthousiaste" : "sourire";
  if (/…/.test(l.texte)) return "reflexion";
  return "tendre";
};

/** Les images de la vidéo, dans l'ordre ; la première phrase couverte et la dernière. */
const couvre = (v: Texte2, i: number) => (v.images ?? []).find((p) => { const ids = v.lignes.map((l) => l.id), a = ids.indexOf(p.de), b = ids.indexOf(p.a ?? p.de); if (a < 0 || b < a) throw new Error(`${v.video} : image « ${p.type} » mal placée`); return i >= a && i <= b; });

const jeuxDe = (v: Texte2): Record<string, Jeu> => {
  const L = v.lignes, seul = new Set(L.map((l) => l.qui)).size === 1, J: Record<string, Jeu> = {};
  let nImg = 0, avantImg: unknown = null, nLibre = 0;
  // Un ou deux gros plans au milieu d'un dialogue : le visage de celui qui réagit (leçon des références : champ, contrechamp).
  const gros = new Set<number>();
  if (!seul) L.forEach((l, i) => {
    const dernierGros = Math.max(0, ...gros);
    if (i < 2 || i > L.length - 4 || gros.size > 1 || i - dernierGros < 4 || l.c || l.v || l.g || l.texte.length > 46 || couvre(v, i)) return;
    if (/^(touche|surpris|gene|rire)/.test(l.s ?? "")) gros.add(i);
  });
  L.forEach((l, i) => {
    const img = couvre(v, i), suiv = L[i + 1], dernier = i === L.length - 1, autre: Qui = l.qui === "k" ? "b" : "k";
    if (img && img !== avantImg) nImg++;
    avantImg = img;
    const cadre: Cadre = l.c ?? (img ? "bas" : i === 0 || gros.has(i) ? "gros" : seul ? (nLibre % 2 ? "gros" : "moyen") : "duo");
    if (!img && i) nLibre++;
    // Quand la voix se tait, ils lisent : deux visages calmes, qui ne bougent plus jusqu'à la fin.
    const s = visages(l.s ?? (l.muet ? "grave" : visageParDefaut(l))), ms = mots(l.texte), fin = ms.length > 2 ? ms.length - 1 : 0;
    const motFin = fin ? ms[fin].replace(/[.?!…,»]+$/, "") : 0, nFin = fin ? ms.slice(0, fin).filter((x) => x.replace(/[.?!…,»]+$/, "") === motFin).length : 0;
    // « mot » répété dans la phrase : on ne vise que la première fois, donc on renonce au repère de fin.
    const F: string | 0 = nFin || l.muet ? 0 : motFin, sens = l.qui === "k" ? 1 : -1, grave = s[0][1] === "grave";
    const imageGrave = img?.type === "citation";
    // Celui qui parle.
    const p: Role = { visages: s, geste: l.g ? gestes(l.g) : [[0, null]] };
    if (cadre === "duo") {
      p.lacet = l.v ? [[0, 0.3 * sens], ...(F ? [[F, 0] as [string, number]] : [])] : [[0, 0.62 * sens]];
      p.roulis = [[0, i % 2 ? 1 : 0], ...(F ? [[F, (i % 3 ? 3.5 : -3) * 1] as [string, number]] : [])];
      p.elan = [[0, 0.3], ...(F ? [[F, 0.85] as [string, number]] : [])];
      p.tangage = [[0, 0], ...(F && !/\?$/.test(l.texte) ? [[F, -0.24] as [string, number]] : [])];
    } else if (cadre === "bas") {
      p.lacet = seul ? undefined : [[0, l.v ? 0 : 0.35 * sens], ...(F ? [[F, l.v ? 0 : 0.5 * sens] as [string, number]] : [])];
      p.tangage = [[0, imageGrave ? 0.42 : 0.12], ...(F ? [[F, imageGrave ? 0.42 : 0] as [string, number]] : [])];
    } else {
      p.roulis = [[0, 0], ...(F ? [[F, i % 2 ? -3 : 3] as [string, number]] : [])];
      p.tangage = [[0, 0], ...(F ? [[F, grave ? -0.1 : 0.1] as [string, number]] : [])];
    }
    // Celui qui écoute : il réagit sur le dernier mot, juste avant de répondre.
    const e: Role = { geste: l.ge ? gestes(l.ge) : [[0, null]] };
    if (l.e) e.visages = visages(l.e);
    else {
      const calme: NomExpression = grave || imageGrave ? "grave" : /\?$/.test(l.texte) ? "tendre" : s[0][1] === "touche" ? "touche" : "sourire";
      const reponse = suiv && suiv.qui === autre ? visages(suiv.s ?? visageParDefaut(suiv))[0][1] : dernier ? "sourire" : calme;
      e.visages = F && reponse !== calme ? [[0, calme], [F, reponse]] : [[0, calme]];
    }
    e.lacet = cadre === "bas" ? [[0, -0.42 * sens], ...(F ? [[F, -0.55 * sens] as [string, number]] : [])] : [[0, -0.6 * sens], ...(l.v && F ? [[F, -0.15 * sens] as [string, number]] : [])];
    e.tangage = cadre === "bas" ? [[0, 0.4], ...(F ? [[F, 0] as [string, number]] : [])] : [[0, 0], ...(F ? [[F, -0.22] as [string, number]] : [])];
    e.elan = [[0, 0.6], ...(F ? [[F, 0.85] as [string, number]] : [])];
    J[l.id] = { cadre, cote: l.cote ?? (nImg % 2 ? "g" : "d"), accent: l.accent, taille: l.taille, [l.qui]: p, ...(seul ? {} : { [autre]: e }) };
  });
  return J;
};

const SITE = "rewayahacademy.com";
/** Le moteur d'une vidéo : sa durée se connaît sans la dessiner. */
export const moteurAuto = (nom: string) => {
  const { texte, mesures } = AUTOS[nom] as unknown as { texte: Texte2; mesures: Record<string, Mesure> };
  const der = texte.lignes[texte.lignes.length - 1], adresse = der.texte.includes(SITE);
  // Une vidéo d'inscription laisse le temps de lire le numéro.
  return creerMoteur(texte.lignes, mesures, { fin: texte.fin ?? (adresse ? (texte.famille === "inscription" ? 2.6 : 1.9) : 3.1) });
};

export const Auto: React.FC<{ nom: string; dossier?: string }> = ({ nom, dossier = nom }) => {
  const v = (AUTOS[nom] as unknown as { texte: Texte2 }).texte;
  const { m, jeux, plans, finApres } = React.useMemo(() => {
    const m0: Moteur = moteurAuto(nom), der = v.lignes[v.lignes.length - 1].id;
    const plans0 = (v.images ?? []).map((s) => {
      const Vue = VUES[s.type];
      if (!Vue) throw new Error(`${nom} : image inconnue « ${s.type} »`);
      const a = Math.max(0, m0.debutPlan(s.de)), b = m0.finPlan(s.a ?? s.de), P: Plan = ({ t, m: mm }) => <Vue t={t} m={mm} s={s} a={a} b={b} />;
      return { de: s.de, a: s.a, plan: P };
    });
    return {
      m: m0, jeux: jeuxDe(v), plans: plans0,
      finApres: (v.lignes[v.lignes.length - 1].texte.includes(SITE) ? m0.quand(der, SITE) - 0.12 : m0.finVoix(der) + 0.1) - (m0.DEBUT[der] - 0.1),
    };
  }, [nom, v]);
  const ecran = (id: string) => { const i = v.lignes.findIndex((l) => l.id === id), p = couvre(v, i); return p?.type === "telephone" || p?.type === "inscription"; };
  const solo = new Set(v.lignes.map((l) => l.qui)).size === 1;
  return (
    <Video2 m={m} dossier={dossier} jeux={jeux} plans={plans} finApres={finApres} promo={v.famille === "inscription"} serie={v.serie}
      mention={(id) => (ecran(id) ? "Écran de démonstration · prénom fictif · voix de synthèse" : v.mention ?? (solo ? "Personnage dessiné · voix de synthèse" : "Personnages dessinés · voix de synthèse"))}
      sons={(mm) => <>{(v.images ?? []).flatMap((s, i) => sonsDe(s, mm).map((x, j) => <Bruit key={`${i}-${j}`} nom={x.nom} a={x.a - 0.02} plus={x.plus} />))}</>} />
  );
};
export { inst };
