/**
 * Le son d'une leçon : un seul fichier de voix par ton (on n'en charge qu'un), un petit fichier de bruits, et les mesures de chaque
 * réplique (mots, lèvres, force). Sans son (coupé, bloqué, pas chargé), tout avance au même rythme, en silence, avec le texte.
 */
import { maintenant } from "./base";

export type Mesure = {
  /** Début dans le fichier et durée, en secondes. */
  a: number; d: number;
  /** [début, fin] de chaque mot, depuis le début de la réplique. */
  m: [number, number][];
  /** Les lèvres (une lettre) et la force (0 à 9), à 30 images par seconde. */
  l: string; f: string;
};
export type Piste = { fichier: string; repliques: Record<string, Mesure> };
/** Une voix en train de se dire. `arreter(dans, fondu)` : on la laisse finir son mot, puis elle s'efface ; `volume` : elle se fait plus basse. */
export type Lecture = { id: string; debut: number; de: number; duree: number; temps: () => number; fin: Promise<void>; arreter: (dans?: number, fondu?: number) => void; volume: (v: number) => void };

let ctx: AudioContext | null = null, gain: GainNode | null = null;
const tampons = new Map<string, AudioBuffer>(), decalages = new Map<string, number>();
/** Le repère de voix/rassembler.py : un clic posé à 0,10 s. Là où on le retrouve, on sait de combien l'appareil a décalé le fichier. */
const REPERE = 0.1;
const decalageDe = (t: AudioBuffer) => { const d = t.getChannelData(0), n = Math.min(d.length, Math.round(0.3 * t.sampleRate)); for (let i = 0; i < n; i++) if (Math.abs(d[i]) > 0.3) return i / t.sampleRate - REPERE; return 0; };
export const son = { coupe: false, /** La planche de la classe ne fait aucun bruit : c'est l'enseignant qui parle. */ planche: false };

/** À appeler dans un toucher : les téléphones n'autorisent le son qu'après un geste. */
export const reveiller = () => {
  try {
    // iPhone : le son doit sortir même quand le bouton « silencieux » est mis, comme une vidéo.
    const nav = navigator as any; if (nav.audioSession) nav.audioSession.type = "playback";
    if (!ctx) { const A = window.AudioContext || (window as any).webkitAudioContext; if (!A) return; ctx = new A(); gain = ctx.createGain(); gain.connect(ctx.destination); }
    if (ctx.state !== "running") void ctx.resume();
    const s = ctx.createBufferSource(); s.buffer = ctx.createBuffer(1, 1, 22050); s.connect(ctx.destination); s.start();
  } catch { /* pas de son : la leçon marche en silence */ }
};
export const couper = (oui: boolean) => { son.coupe = oui; if (gain && ctx) gain.gain.setTargetAtTime(oui ? 0 : 1, ctx.currentTime, 0.03); };
document.addEventListener("visibilitychange", () => { if (ctx && !document.hidden && ctx.state === "suspended") void ctx.resume(); });

/** Charge un fichier de son en montrant où il en est (0 à 1). Rend faux si le son ne vient pas. */
export const charger = async (url: string, poids: number, avance: (k: number) => void = () => {}): Promise<boolean> => {
  if (tampons.has(url)) { avance(1); return true; }
  const lis = async (frais?: boolean) => {
    const r = await fetch(url, frais ? { cache: "reload" } : undefined); if (!r.ok) throw new Error(String(r.status));
    let brut: ArrayBuffer;
    if (r.body && (r.body as any).getReader) {
      const lecteur = r.body.getReader(), bouts: Uint8Array[] = []; let n = 0;
      for (;;) { const { done, value } = await lecteur.read(); if (done) break; bouts.push(value); n += value.length; avance(Math.min(0.97, n / Math.max(1, poids))); }
      const tout = new Uint8Array(n); let i = 0; bouts.forEach((b) => { tout.set(b, i); i += b.length; }); brut = tout.buffer;
    } else brut = await r.arrayBuffer();
    return brut;
  };
  try {
    // Un son qui n'a pas le poids annoncé vient d'une ancienne version, restée dans la mémoire du téléphone : on le redemande.
    let brut = await lis(); if (poids && brut.byteLength !== poids) brut = await lis(true);
    if (!ctx) return false;
    const c = ctx, t = await new Promise<AudioBuffer>((ok, non) => { const p = c.decodeAudioData(brut, ok, non); if (p && (p as any).catch) (p as any).catch(non); });
    tampons.set(url, t); decalages.set(url, decalageDe(t)); avance(1); return true;
  } catch (e) { console.warn("son absent :", url, e); avance(1); return false; }
};

/** Joue un morceau d'un fichier, tout de suite ou dans `retard` secondes ; rend de quoi suivre le temps, baisser la voix et l'arrêter. */
export const lire = (url: string, id: string, a: number, de: number, duree: number, volume = 1, retard = 0): Lecture => {
  let fini = false, ok!: () => void; const fin = new Promise<void>((r) => (ok = r));
  const t0 = maintenant() + retard, tampon = tampons.get(url); let src: AudioBufferSourceNode | null = null, g: GainNode | null = null;
  let horloge = () => maintenant() - t0;
  if (ctx && gain && tampon && ctx.state === "running") {
    const c = ctx, d0 = c.currentTime + 0.008 + retard; src = c.createBufferSource(); src.buffer = tampon; g = c.createGain(); g.gain.value = volume; src.connect(g); g.connect(gain); src.start(d0, Math.max(0, a + de + (decalages.get(url) ?? 0)), duree);
    const latence = Math.min(0.2, (c as any).outputLatency || c.baseLatency || 0); horloge = () => c.currentTime - d0 - latence;
  }
  let minuterie = setTimeout(() => { fini = true; ok(); }, (retard + duree) * 1000 + 30);
  const arreter = (dans = 0, fondu = 0.09) => {
    if (fini) return; clearTimeout(minuterie); if (src && g && ctx) { const t = ctx.currentTime + dans; g.gain.setTargetAtTime(0, t, fondu / 3); try { src.stop(t + fondu * 1.6); } catch { /* déjà fini */ } }
    const clore = () => { fini = true; ok(); }; if (dans + fondu < 0.02) clore(); else minuterie = setTimeout(clore, (dans + fondu * 0.5) * 1000);
  };
  return { id, debut: t0, de, duree, temps: () => de + horloge(), fin, arreter, volume: (v) => { if (g && ctx) g.gain.setTargetAtTime(v * volume, ctx.currentTime, 0.05); } };
};

// ───────── Les sons du lecteur : gardés prêts en mémoire, joués à l'instant du toucher ─────────
export const decoder = (brut: ArrayBuffer): Promise<AudioBuffer> => { reveiller(); if (!ctx) return Promise.reject(new Error("pas de son")); const c = ctx; return new Promise((ok, non) => { const p = c.decodeAudioData(brut.slice(0), ok, non); if (p && (p as any).catch) (p as any).catch(non); }); };
let lecteurSrc: AudioBufferSourceNode | null = null;
/** Joue un son du lecteur sur-le-champ (celui d'avant s'arrête) ; rend sa durée, ou 0 si rien ne peut sortir. */
export const jouerTampon = (t: AudioBuffer, volume = 1): number => {
  if (!ctx || !gain || ctx.state !== "running") return 0; try { lecteurSrc?.stop(); } catch { /* déjà fini */ }
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; g.gain.value = volume; s.connect(g); g.connect(gain); s.start(); lecteurSrc = s; s.onended = () => { if (lecteurSrc === s) lecteurSrc = null; }; return t.duration;
};
/** Le même geste, pour un son rangé dans un fichier déjà chargé : `a` son début, `d` sa durée. */
export const pret = (url: string) => tampons.has(url);
export const jouerExtrait = (url: string, a: number, d: number, volume = 1): number => {
  const t = tampons.get(url); if (!t || !ctx || !gain || ctx.state !== "running") return 0; try { lecteurSrc?.stop(); } catch { /* déjà fini */ }
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; g.gain.value = volume; s.connect(g); g.connect(gain); s.start(0, Math.max(0, a + (decalages.get(url) ?? 0)), d); lecteurSrc = s; s.onended = () => { if (lecteurSrc === s) lecteurSrc = null; }; return d;
};
export const taireLecteur = () => { try { lecteurSrc?.stop(); } catch { /* déjà fini */ } lecteurSrc = null; };
export const contexte = () => ctx;

// ───────── Les bruits ─────────
export type Bruits = { fichier: string; poids: number; b: Record<string, [number, number, number]> };
let bruits: Bruits | null = null;
export const chargerBruits = (b: Bruits) => { bruits = b; return charger(b.fichier, b.poids); };
export const bruit = (nom: string, plus = 1, retard = 0) => {
  const b = bruits?.b[nom]; if (son.planche || !b || !ctx || !gain || !bruits || ctx.state !== "running") return;
  const t = tampons.get(bruits.fichier); if (!t) return;
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; g.gain.value = b[2] * plus; s.connect(g); g.connect(gain); s.start(ctx.currentTime + retard, Math.max(0, b[0] + (decalages.get(bruits.fichier) ?? 0)), b[1]);
};
/** Trois petits bruits d'eau et de vent, fabriqués sur place : aucune note de musique. */
export const eau = (force = 1) => {
  if (son.planche || !ctx || !gain || ctx.state !== "running") return;
  const c = ctx, t = c.currentTime, o = c.createOscillator(), g = c.createGain(); o.type = "sine"; o.frequency.setValueAtTime(420, t); o.frequency.exponentialRampToValueAtTime(130, t + 0.13);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.16 * force, t + 0.012); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.2); o.connect(g); g.connect(gain); o.start(t); o.stop(t + 0.22);
  souffle(0.09 * force, 0.22, 900, 300);
};
export const souffle = (force = 0.2, duree = 0.8, de = 500, a = 1600) => {
  if (son.planche || !ctx || !gain || ctx.state !== "running") return;
  const c = ctx, n = Math.ceil(c.sampleRate * duree), b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  const s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain(), t = c.currentTime; s.buffer = b; f.type = "bandpass"; f.Q.value = 0.7; f.frequency.setValueAtTime(de, t); f.frequency.linearRampToValueAtTime(a, t + duree * 0.5); f.frequency.linearRampToValueAtTime(de, t + duree);
  g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(force, t + duree * 0.25); g.gain.linearRampToValueAtTime(0.0001, t + duree); s.connect(f); f.connect(g); g.connect(gain); s.start(t);
};
