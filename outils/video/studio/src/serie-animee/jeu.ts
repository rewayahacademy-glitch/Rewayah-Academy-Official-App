/**
 * Mini-série animée : le jeu des acteurs. On écrit des poses et des instants ; des ressorts font le chemin (élan, dépassement, retard du tissu).
 * Les yeux partent les premiers, puis la tête, puis le corps ; le vêtement arrive après.
 */
import { CHAT, chat, EtatChat } from "./objets";
import { DEBOUT, Etat, GENS, Nom, personnage, sensCoude } from "./gens";
import { Humeur, HUMEURS } from "./humeurs";
import { MAINS, mainEnNombres, nombresEnMain, NomMain } from "./mains";
import { borne, Dyn, hasard, lisse, mix } from "./maths";
import { Bouche, MUET, Visage } from "./tete";

export const IPS = 30;
const SOUS = 8, DT = 1 / (IPS * SOUS), PRE = 0.8;

type Nombres = "x" | "y" | "k" | "bas" | "saut" | "etire" | "face" | "penche" | "dos" | "ep" | "tourneCorps" | "lacet" | "tangage" | "roulis" | "tx" | "ty" | "gx" | "gy" | "ga" | "gc" | "dx" | "dy" | "da" | "dc" | "gex" | "gey" | "gek" | "dex" | "dey" | "dek" | "pgx" | "pgy" | "pga" | "pdx" | "pdy" | "pda" | "lunettes" | "brille";
/** Les moteurs du corps : rire, trembler (le rire qu'on avale), marcher (pas par seconde), hauteur du pas, bras qui balancent, pointe des pieds, sanglot. */
type Modes = "rit" | "tremble" | "cadence" | "leve" | "balance" | "pointe" | "sanglote" | "foulee";
export type Cle = Partial<Record<Nombres | Modes, number>> & {
  t: number;
  /** Plus vif (2) ou plus lent (0,5) à partir d'ici, pour tout le corps. */
  vif?: number;
  /** Le trajet (x, y) se fait à vitesse égale pendant ce nombre de secondes, au lieu d'un élan. */
  trajet?: number;
  humeur?: Humeur; v?: Partial<Visage>; regard?: [number, number];
  mainG?: NomMain; mainD?: NomMain; coudeG?: [number, number] | null; coudeD?: [number, number] | null; coudes?: "bas" | "haut";
  gm?: number; dm?: number; gz?: number; dz?: number; tientG?: string; tientD?: string; sansPantoufle?: number; reflet?: string; travers?: number; dort?: number; sansLunettes?: boolean; rondes?: boolean; couche?: "corps" | "bras";
};

const D = (f: number, z: number, r = 0): Dyn => ({ f, z, r });
const DYN: Record<string, Dyn & { apres?: number }> = {
  x: D(1.7, 1), y: D(2.2, 1), k: D(3, 1), bas: D(3.2, 0.62), saut: D(7, 0.9, 1), etire: D(6.5, 0.38, 1),
  face: { ...D(2.7, 0.9), apres: 0.09 }, penche: { ...D(2.9, 0.56, -0.4), apres: 0.08 }, dos: { ...D(2.6, 0.75), apres: 0.08 }, ep: D(4.5, 0.5), tourneCorps: { ...D(2.8, 0.6), apres: 0.08 },
  lacet: { ...D(3.9, 0.72, -0.18), apres: 0.045 }, tangage: { ...D(4.1, 0.6), apres: 0.045 }, roulis: { ...D(3.2, 0.5), apres: 0.06 }, tx: { ...D(3.6, 0.6), apres: 0.04 }, ty: { ...D(4, 0.55), apres: 0.04 },
  gx: D(3.5, 0.66, -0.3), gy: D(3.5, 0.62, -0.3), ga: D(4.2, 0.52), gc: D(5, 1), dx: D(3.5, 0.66, -0.3), dy: D(3.5, 0.62, -0.3), da: D(4.2, 0.52), dc: D(5, 1),
  gex: D(3.4, 0.8), gey: D(3.4, 0.8), gek: D(4, 1), dex: D(3.4, 0.8), dey: D(3.4, 0.8), dek: D(4, 1),
  pgx: D(4.5, 0.95), pgy: D(6, 0.9), pga: D(6, 0.8), pdx: D(4.5, 0.95), pdy: D(6, 0.9), pda: D(6, 0.8), lunettes: D(5, 0.65), brille: D(3, 1),
  rit: D(5, 1), tremble: D(5, 1), cadence: D(4, 1), leve: D(4, 1), balance: D(4, 1), pointe: D(5, 1), sanglote: D(4, 1), foulee: D(4, 1),
  oeil: D(9, 0.75, 1), oeilD: D(8, 0.9), rieur: D(6.5, 0.9), lourd: D(6, 0.9), coin: D(6, 0.9), iris: D(8, 0.8), rx: D(12, 0.95, 1), ry: D(12, 0.95, 1),
  sg: D(7, 0.5, 0.6), sd: D(6.4, 0.5, 0.6), fronce: D(7, 0.8), inquiet: D(6, 0.8), c: D(6.5, 0.7), o: D(8.5, 0.62), l: D(7.5, 0.62), dents: D(12, 1), dentsB: D(12, 1), dec: D(6, 0.7), joue: D(7, 0.45, 0.5), rouge: D(1.6, 1), larme: D(1.2, 1), sueur: D(6, 1),
  main: D(7.5, 0.85),
};
/** Un ressort dont la vivacité change en route. */
const integre = (cible: (t: number) => number, d: Dyn & { apres?: number }, vif: (t: number) => number, images: number): Float32Array => {
  const s = new Float32Array(images), ap = d.apres ?? 0;
  let y = cible(-PRE), v = 0, xp = y;
  for (let i = -Math.round(PRE * IPS) * SOUS; i <= (images - 1) * SOUS; i++) {
    const t = i * DT, f = d.f * vif(t), k1 = d.z / (Math.PI * f), k2 = 1 / (2 * Math.PI * f) ** 2, k3 = (d.r * d.z) / (2 * Math.PI * f), x = cible(t - ap), xd = (x - xp) / DT;
    xp = x;
    y += DT * v; v += (DT * (x + k3 * xd - y - k1 * v)) / Math.max(k2, (DT * DT) / 2 + (DT * k1) / 2, DT * k1);
    if (i >= 0 && i % SOUS === 0) s[i / SOUS] = y;
  }
  return s;
};

export type Acteur = { nom: Nom; etat: (f: number) => Etat; dessine: (f: number, id: string) => string; x: Float32Array };
export type Parole = (nom: Nom, t: number) => { b: Bouche; force: number };
export const SILENCE: Parole = () => ({ b: MUET, force: 0 });

/** Un acteur pour un plan : ses poses, dans l'ordre. `duree` en secondes. `parole` : la voix mesurée (bouche et force). `t0` : l'instant du plan dans l'épisode. */
export const acteur = (nom: Nom, cles: Cle[], duree: number, parole: Parole = SILENCE, t0 = 0): Acteur => {
  const images = Math.ceil(duree * IPS) + 2, etats: { t: number; e: Etat; v: Visage; m: Record<Modes, number>; vif: number; trajet: number }[] = [];
  let e = DEBOUT(nom), v: Visage = HUMEURS.neutre, m: Record<Modes, number> = { rit: 0, tremble: 0, cadence: 0, leve: 60, balance: 0, pointe: 0, sanglote: 0, foulee: 0 }, vif = 1;
  for (const c of cles) {
    const { t, vif: vf, trajet, humeur, v: vis, regard, mainG, mainD, coudeG, coudeD, coudes, rit, tremble, cadence, leve, balance, pointe, sanglote, foulee, ...reste } = c;
    e = { ...e, ...reste };
    if (mainG) e.mainG = MAINS[mainG];
    if (mainD) e.mainD = MAINS[mainD];
    if (coudeG !== undefined) { e.gek = coudeG ? 1 : 0; if (coudeG) [e.gex, e.gey] = coudeG; }
    if (coudeD !== undefined) { e.dek = coudeD ? 1 : 0; if (coudeD) [e.dex, e.dey] = coudeD; }
    if (reste.gc === undefined && (reste.gx !== undefined || reste.gy !== undefined || coudes)) e.gc = sensCoude(nom, e, -1, coudes === "haut");
    if (reste.dc === undefined && (reste.dx !== undefined || reste.dy !== undefined || coudes)) e.dc = sensCoude(nom, e, 1, coudes === "haut");
    if (humeur) v = HUMEURS[humeur];
    if (vis) v = { ...v, ...vis };
    if (regard) v = { ...v, rx: regard[0], ry: regard[1] };
    m = { ...m, ...Object.fromEntries(Object.entries({ rit, tremble, cadence, leve, balance, pointe, sanglote, foulee }).filter(([, q]) => q !== undefined)) } as Record<Modes, number>;
    if (vf !== undefined) vif = vf;
    etats.push({ t, e, v, m, vif, trajet: trajet ?? 0 });
  }
  const a = (t: number) => { let i = 0; while (i + 1 < etats.length && etats[i + 1].t <= t) i++; return etats[i]; };
  const vf = (t: number) => a(t).vif, P: Record<string, Float32Array> = {};
  const piste = (n: string, lit: (q: (typeof etats)[number]) => number) => { const fixe = etats.every((q) => lit(q) === lit(etats[0])); P[n] = fixe ? new Float32Array(images).fill(lit(etats[0])) : integre((t) => lit(a(t)), DYN[n] ?? DYN.main, vf, images); };
  (Object.keys(DYN) as string[]).forEach((n) => {
    if (n === "main") return;
    if (n in HUMEURS.neutre) piste(n, (q) => q.v[n as keyof Visage]);
    else if (n in m) piste(n, (q) => q.m[n as Modes]);
    else if (n === "x" || n === "y") P[n] = etats.every((q) => q.e[n] === etats[0].e[n]) ? new Float32Array(images).fill(etats[0].e[n]) : integre((t) => { let i = 0; while (i + 1 < etats.length && etats[i + 1].t <= t) i++; const q = etats[i], d = q.trajet, avant = i ? etats[i - 1].e[n] : q.e[n]; return d ? mix(avant, q.e[n], borne((t - q.t) / d)) : q.e[n]; }, etats.some((q) => q.trajet) ? D(3.2, 1) : DYN[n], vf, images);
    else piste(n, (q) => q.e[n as Nombres]);
  });
  const mains = (["mainG", "mainD"] as const).map((c) => Array.from({ length: 24 }, (_, i) => { const lit = (q: (typeof etats)[number]) => mainEnNombres(q.e[c])[i]; return etats.every((q) => lit(q) === lit(etats[0])) ? new Float32Array(images).fill(lit(etats[0])) : integre((t) => lit(a(t)), DYN.main, vf, images); }));
  // Le tissu suit le corps avec retard : on lui donne la vitesse du bassin et celle de la tête.
  const der = (s: Float32Array, i: number) => (s[Math.min(images - 1, i + 1)] - s[Math.max(0, i - 1)]) * (IPS / 2);
  const lit = (s: number[]) => (t: number) => { const f = borne(t * IPS, 0, images - 1), i = Math.floor(f); return mix(s[i], s[Math.min(images - 1, i + 1)], f - i); };
  const vb = Array.from({ length: images }, (_, i) => borne(-der(P.x, i) * 0.085 - der(P.penche, i) * 0.16, -74, 74)), vh = Array.from({ length: images }, (_, i) => borne(-der(P.x, i) * 0.06 - der(P.lacet, i) * 0.07 - der(P.penche, i) * 0.22 - der(P.roulis, i) * 0.12, -56, 56));
  P.vx = integre(lit(vb), D(1.9, 0.32, 0.2), () => 1, images); P.vv = integre(lit(vh), D(2.6, 0.3, 0.2), () => 1, images);
  // La marche : la foulée se déduit de la vitesse, les pieds ne glissent pas.
  const phase = new Float32Array(images);
  for (let i = 1; i < images; i++) phase[i] = phase[i - 1] + (P.cadence[i] * Math.PI) / IPS;
  const g = GENS[nom], graine = g.epaule * 0.71;
  const etat = (f: number): Etat => {
    const i = Math.max(0, Math.min(images - 1, Math.round(f))), t = i / IPS, base = a(t).e, r: Etat = { ...base }, vi = { ...HUMEURS.neutre };
    (Object.keys(DYN) as string[]).forEach((n) => { if (n === "main") return; if (n in vi) (vi as Record<string, number>)[n] = P[n][i]; else if (!(n in m)) (r as unknown as Record<string, number>)[n] = P[n][i]; });
    r.mainG = nombresEnMain(mains[0].map((q) => q[i])); r.mainD = nombresEnMain(mains[1].map((q) => q[i]));
    r.vx = P.vx[i]; r.vv = P.vv[i]; r.t = t + t0; r.v = vi;
    const rit = P.rit[i], tr = P.tremble[i], sg = P.sanglote[i], cad = P.cadence[i];
    // Le rire secoue les épaules par vagues ; le rire avalé fait trembler ; le sanglot soulève et retient.
    if (rit > 0.01) { const w = t * 2 * Math.PI * 4.7, env = 0.72 + 0.28 * Math.sin(t * 2.3 + graine), s = Math.max(0, Math.sin(w)); r.ep += rit * env * s * 20; r.ty += rit * env * (s * -9 + 2); r.tangage += rit * env * (Math.sin(w + 0.6) * 4 - 2); r.etire += rit * env * Math.sin(w) * 0.035; r.penche += rit * Math.sin(t * 2.9) * 2.4; r.bas += rit * env * (1 - s) * 5; r.gy += rit * s * -6; r.dy += rit * s * -6; vi.o += rit * env * Math.sin(w) * 0.12; }
    if (tr > 0.01) { const env = 0.55 + 0.45 * Math.sin(t * 3.1 + graine); r.tx += tr * env * Math.sin(t * 2 * Math.PI * 12.5) * 3.2; r.ep += tr * (7 + env * Math.abs(Math.sin(t * 2 * Math.PI * 6)) * 9); r.ty += tr * env * Math.sin(t * 2 * Math.PI * 11) * 2; vi.joue += tr * env * Math.sin(t * 2 * Math.PI * 5.4) * 0.16; }
    if (sg > 0.01) { const s = Math.pow(Math.max(0, Math.sin(t * 2 * Math.PI * 1.15 + graine)), 3); r.ep += sg * s * 17; r.ty -= sg * s * 7; r.tangage += sg * s * 3; }
    if (cad > 0.05) {
      const vit = der(P.x, i), dir = Math.abs(vit) > 6 ? Math.sign(vit) : Math.sign(r.face) || 1, F = Math.max(P.foulee[i], Math.min(g.bassin * 0.62, Math.abs(vit) / (2 * Math.max(0.5, cad)))), H = P.leve[i], ph = phase[i], k = borne(cad / 1.2);
      const pas = (u0: number) => { const u = (((u0 % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI)) / Math.PI; return u < 1 ? { x: mix(-F, F, lisse(u)), y: -H * Math.sin(u * Math.PI), a: mix(34, -16, lisse(u)) } : { x: mix(F, -F, u - 1), y: 0, a: mix(-6, 22, Math.pow(u - 1, 3)) }; };
      const p1 = pas(ph), p2 = pas(ph + Math.PI);
      r.pgx = mix(r.pgx, dir * p1.x - 10, k); r.pgy = mix(r.pgy, p1.y, k); r.pga = mix(r.pga, dir * p1.a, k);
      r.pdx = mix(r.pdx, dir * p2.x + 10, k); r.pdy = mix(r.pdy, p2.y, k); r.pda = mix(r.pda, dir * p2.a, k);
      r.saut += k * (H * 0.16) * Math.abs(Math.sin(ph)); r.bas += k * 9; r.roulis += k * Math.sin(ph) * 2.2; r.penche += k * Math.sin(ph) * 1.4; r.tourneCorps += k * Math.sin(ph) * 4;
      const b = P.balance[i] * k; if (b > 0) { r.gx += dir * b * Math.cos(ph) * -70; r.gy += b * (Math.abs(Math.cos(ph)) * -26); r.dx += dir * b * Math.cos(ph) * 70; r.dy += b * (Math.abs(Math.cos(ph)) * -26); }
    }
    if (P.pointe[i] > 0.01) { const q = P.pointe[i], d = Math.sign(r.face) || 1; r.saut += q * 16; r.pga += d * q * 38; r.pda += d * q * 38; r.pgy -= q * 8; r.pdy -= q * 8; }
    // La respiration, et le regard qui bouge un peu quand rien ne se passe.
    r.ep += Math.sin(t * 1.55 + graine) * 1.3; const sac = Math.floor((t + t0) / 1.3 + graine); vi.rx += (hasard(sac, graine) - 0.5) * 0.1; vi.ry += (hasard(sac, graine + 5) - 0.5) * 0.06;
    const pa = parole(nom, t + t0); r.b = pa.b; r.force = pa.force;
    if (pa.force > 0.02) { r.ty += pa.force * 2.4; r.roulis += Math.sin(t * 2.2 + graine) * 1.3 * pa.force; }
    return r;
  };
  return { nom, etat, dessine: (f, id) => personnage(nom, etat(f), id), x: P.x };
};

/** Une valeur simple qui va de cible en cible, avec du ressort : caméra, objet qu'on pose, porte. */
export const piste = (cles: [number, number, number?][], duree: number, d: Dyn = D(2, 1)): Float32Array => {
  const images = Math.ceil(duree * IPS) + 2, a = (t: number) => { let i = 0; while (i + 1 < cles.length && cles[i + 1][0] <= t) i++; return i; };
  return integre((t) => cles[a(t)][1], d, (t) => cles[a(t)][2] ?? 1, images);
};
/** Une chute : part de `y0` avec la vitesse `v0`, tombe, rebondit (`rebond` : ce qui reste de la vitesse). Rend la hauteur, image par image. */
export const chute = (y0: number, sol: number, v0: number, t0: number, duree: number, rebond = 0.36, g = 5200): Float32Array => {
  const images = Math.ceil(duree * IPS) + 2, s = new Float32Array(images);
  let y = y0, v = v0;
  for (let i = 0; i < images; i++) { s[i] = y; for (let k = 0; k < SOUS; k++) { if ((i + k / SOUS) / IPS < t0) continue; v += g * DT; y += v * DT; if (y > sol) { y = sol; v = -v * rebond; if (Math.abs(v) < 60) v = 0; } } }
  return s;
};

export type CleChat = Partial<EtatChat> & { t: number; vif?: number };
export const acteurChat = (cles: CleChat[], duree: number, t0 = 0) => {
  const images = Math.ceil(duree * IPS) + 2, etats: { t: number; e: EtatChat; vif: number }[] = [];
  let e = CHAT, vif = 1;
  for (const c of cles) { const { t, vif: q, ...r } = c; e = { ...e, ...r }; if (q !== undefined) vif = q; etats.push({ t, e, vif }); }
  const a = (t: number) => { let i = 0; while (i + 1 < etats.length && etats[i + 1].t <= t) i++; return etats[i]; };
  const dy: Record<string, Dyn> = { x: D(2, 1), y: D(4, 0.8), k: D(3, 1), lacet: D(2.6, 0.9), tangage: D(3, 0.8), roulis: D(3, 0.7), yeux: D(5, 0.9), rx: D(9, 1), ry: D(9, 1), oreilles: D(8, 0.5), queue: D(1.6, 0.6), assis: D(3, 0.9), patte: D(6, 0.8) };
  const P = Object.fromEntries(Object.entries(dy).map(([n, d]) => [n, integre((t) => a(t).e[n as keyof EtatChat], d, (t) => a(t).vif, images)]));
  return (f: number) => { const i = Math.max(0, Math.min(images - 1, Math.round(f))), r = { ...a(i / IPS).e } as unknown as Record<string, number>; Object.keys(P).forEach((n) => { r[n] = P[n][i]; }); const q = Math.sin((i / IPS + t0) * 0.55) > 0.985 ? 0 : 1; r.yeux *= q; r.t = i / IPS + t0; return chat(r as unknown as EtatChat); };
};
