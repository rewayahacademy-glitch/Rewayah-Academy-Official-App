/**
 * Le son d'une leçon : un seul fichier de voix par ton (on n'en charge qu'un), un petit fichier de bruits, et les mesures de chaque
 * réplique (mots, lèvres, force). Sans son (coupé, bloqué, pas chargé), Bilal et Khadija avancent au même rythme, en silence, avec leur texte.
 * La voix d'un vrai lecteur, elle, ne s'avance jamais en silence : `sonOuvert` avant chaque phrase, `veiller` pendant, et `SonFerme` s'il se ferme.
 */
import { chaque, maintenant } from "./base";
import { decoder as decoderSans, passages, prendre } from "./passage";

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
export type Lecture = { id: string; debut: number; de: number; duree: number; temps: () => number; fin: Promise<void>; arreter: (dans?: number, fondu?: number) => void; volume: (v: number) => void; /** En attente : la voix s'est tue pour laisser la lettre se dire. */ attend: boolean; suspendre: (au: number) => void; reprendre: () => void };

let ctx: AudioContext | null = null, gain: GainNode | null = null, /** Les bruits passent par ici : ils s'effacent quand le lecteur parle. */ bruits_: GainNode | null = null;
const tampons = new Map<string, AudioBuffer>(), decalages = new Map<string, number>();
/** Le repère de voix/rassembler.py : un clic posé à 0,10 s. Là où on le retrouve, on sait de combien l'appareil a décalé le fichier. */
const REPERE = 0.1;
const decalageDe = (t: AudioBuffer) => { const d = t.getChannelData(0), n = Math.min(d.length, Math.round(0.3 * t.sampleRate)); for (let i = 0; i < n; i++) if (Math.abs(d[i]) > 0.3) return i / t.sampleRate - REPERE; return 0; };
export const son = { coupe: false, /** La planche de la classe ne fait aucun bruit : c'est l'enseignant qui parle. */ planche: false };

/** Le son est-il ouvert ? Un appel, une alarme, un assistant vocal peuvent le fermer à tout moment, et la page, elle, reste à l'écran. */
export const sonOuvert = () => ctx?.state === "running";
/**
 * iPhone et iPad : le son sort même quand le bouton « silencieux » est mis, comme une vidéo. Ce réglage vaut pour toute la page, l'application qui nous porte
 * comprise, et Safari refuse alors le micro : quand elle dit que le micro sert (la salle est ouverte), on n'y touche pas. Dans un cadre qu'on ne peut pas lire non plus.
 */
const enSilencieux = () => { try { const s = (navigator as any).audioSession; if (s && !(window.parent as any).rewayahMicroPris && s.type !== "playback") s.type = "playback"; } catch { /* rien à régler */ } };
/** À appeler dans un toucher : les téléphones n'autorisent le son qu'après un geste. Un son que l'appareil a fermé pour de bon s'ouvre à neuf ; ce qui est déjà chargé sert encore. */
export const reveiller = () => {
  enSilencieux(); if (sonOuvert()) return;
  try {
    if (!ctx || ctx.state === "closed") { const A = window.AudioContext || (window as any).webkitAudioContext; if (!A) return; ctx = new A(); gain = ctx.createGain(); gain.gain.value = son.coupe ? 0 : 1; gain.connect(ctx.destination); bruits_ = ctx.createGain(); bruits_.connect(gain); }
    if (ctx.state !== "running") void (ctx.resume() as Promise<void> | undefined)?.catch(() => {});
    const s = ctx.createBufferSource(); s.buffer = ctx.createBuffer(1, 1, 22050); s.connect(ctx.destination); s.start();
  } catch { /* pas de son : la leçon marche en silence */ }
};
/** Le premier toucher vient d'ouvrir le son : un téléphone met un instant à le donner. On l'attend (une seconde et demie au plus), pour ne jamais dire un verset en silence. */
export const sonPret = async () => { reveiller(); for (let i = 0; i < 100 && ctx && !sonOuvert(); i++) await new Promise((r) => setTimeout(r, 15)); return sonOuvert(); };
/** L'heure du son : elle s'arrête quand il se tait. Les mots d'un lecteur s'allument à cette heure-là, pas à celle de la page. */
export const heureDuSon = () => ctx?.currentTime ?? 0;
/** Le son s'est fermé : rien ne s'allume plus, et on le dit. Jamais un verset, ni une parole, en silence. */
export class SonFerme extends Error {}
/** La voix d'un lecteur n'arrive pas (pas de réseau, un site qui ne répond pas). Rien ne s'allume et rien ne se compte : on n'a pas entendu. */
export class SonAbsent extends Error {}
/**
 * À poser quand la voix d'un vrai lecteur part : `ferme` est appelée, une fois, dès que le son se ferme ; ou dès que son horloge ne bouge plus depuis
 * une seconde, car un appareil peut dire « ouvert » un son que plus personne n'entend. Rend de quoi ne plus surveiller.
 */
export const veiller = (ferme: () => void) => {
  let t = -1, vu = 0; const stop = chaque(() => {
    const c = ctx, ici = maintenant(); if (c && c.state === "running") { if (c.currentTime !== t) { t = c.currentTime; vu = ici; return; } if (ici - vu < 1) return; ctx = null; void c.close().catch(() => {}); }
    stop(); ferme();
  }); return stop;
};
export const couper = (oui: boolean) => { son.coupe = oui; if (gain && ctx) gain.gain.setTargetAtTime(oui ? 0 : 1, ctx.currentTime, 0.03); };
document.addEventListener("visibilitychange", () => { if (ctx && !document.hidden && ctx.state === "suspended") void ctx.resume().catch(() => {}); });

/** Les passages d'une longue lecture (passage.ts) : les derniers versets entendus (« 112:1 ») restent en mémoire, les autres s'en vont ; une parole, elle, reste. Un passage demandé deux fois ne se prend qu'une. */
const GARDES = 8, recents: string[] = [], enRoute = new Map<string, Promise<boolean>>();
const passage = (nom: string): Promise<boolean> => {
  const i = recents.indexOf(nom); if (i >= 0) recents.splice(i, 1); if (nom.includes(":")) recents.push(nom); if (tampons.has(nom)) return Promise.resolve(true);
  if (!enRoute.has(nom)) enRoute.set(nom, prendre(passages.get(nom)!, ctx).then(({ son: s, t0 }) => { tampons.set(nom, s); decalages.set(nom, -t0); while (recents.length > GARDES) { const x = recents.shift()!; tampons.delete(x); decalages.delete(x); } return true; }).catch((e) => { console.warn("son absent :", nom, e); return false; }).finally(() => enRoute.delete(nom)));
  return enRoute.get(nom)!;
};

/** Charge un fichier de son en montrant où il en est (0 à 1). Rend faux si le son ne vient pas. */
export const charger = async (url: string, poids: number, avance: (k: number) => void = () => {}): Promise<boolean> => {
  if (passages.has(url)) return passage(url);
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
    const t = await decoderSans(brut, ctx);
    tampons.set(url, t); decalages.set(url, decalageDe(t)); avance(1); return true;
  } catch (e) { console.warn("son absent :", url, e); avance(1); return false; }
};

/**
 * Joue un morceau d'un fichier, tout de suite ou dans `retard` secondes ; rend de quoi suivre le temps, baisser la voix, l'arrêter, ou la mettre
 * en attente (`suspendre`) puis la reprendre là où on veut : c'est ce que fait un personnage quand la lettre se dit.
 */
/** `mots` : du premier au dernier mot, dans la réplique ; c'est ce que le journal retient, sans les silences autour. */
export const lire = (url: string, id: string, a: number, de: number, duree: number, volume = 1, retard = 0, mots?: [number, number]): Lecture => {
  let fini = false, /** On lui a dit de se taire : elle ne reprendra plus. */ close = false, ok!: () => void; const fin = new Promise<void>((r) => (ok = r)), t0 = maintenant() + retard, tampon = tampons.get(url), bout = de + duree;
  let src: AudioBufferSourceNode | null = null, g: GainNode | null = null, horloge = () => 0, minuterie: ReturnType<typeof setTimeout> | undefined, debutVoix: ReturnType<typeof setTimeout> | undefined; const moi = {}, /** Cette voix s'entend, ou ne s'entend plus : les bruits suivent ; sous le lecteur, c'est lui qui décide. */ entend = (oui: boolean) => { clearTimeout(debutVoix); if (oui) parlent.add(moi); else if (!parlent.delete(moi)) return; if (finLecteur <= maintenant()) doser(); }; let attente: number | null = null, note: Note | null = null; const clore = () => { fini = true; entend(false); ok(); };
  const partir = (depuis: number, dans: number, doux: boolean) => {
    if (ctx && gain && tampon && ctx.state === "running") {
      const c = ctx, d0 = c.currentTime + 0.008 + dans; src = c.createBufferSource(); src.buffer = tampon; g = c.createGain(); if (doux) { g.gain.setValueAtTime(0, d0); g.gain.linearRampToValueAtTime(volume, d0 + 0.03); } else g.gain.value = volume; src.connect(g); g.connect(gain); src.start(d0, Math.max(0, a + depuis + (decalages.get(url) ?? 0)), Math.max(0.02, bout - depuis));
      clearTimeout(debutVoix); debutVoix = setTimeout(() => entend(true), dans * 1000); const latence = Math.min(0.2, (c as any).outputLatency || c.baseLatency || 0); horloge = () => c.currentTime - d0 - latence + depuis;
    } else { const t = maintenant() + dans; horloge = () => maintenant() - t + depuis; }
    clearTimeout(minuterie); minuterie = setTimeout(clore, (dans + bout - depuis) * 1000 + 30); if (!/^[vm]-\d/.test(id)) note = noter("voix", id, dans + (mots ? Math.max(0, mots[0] - depuis) : 0), dans + (mots ? Math.max(0, Math.min(bout, mots[1]) - depuis) : bout - depuis)); if (note && !url) note.muette = true;
  };
  partir(de, retard, false);
  const eteindre = (dans: number, fondu: number) => { if (src && g && ctx) { const t = ctx.currentTime + dans; g.gain.cancelScheduledValues(t); g.gain.setTargetAtTime(0, t, fondu / 3); try { src.stop(t + fondu * 1.6); } catch { /* déjà fini */ } } couperNote(note, dans + fondu); };
  return {
    id, debut: t0, de, duree, fin, temps: () => attente ?? horloge(), get attend() { return attente != null; },
    arreter: (dans = 0, fondu = 0.09) => { if (fini) return; close = true; clearTimeout(minuterie); if (attente == null) eteindre(dans, fondu); if (dans + fondu < 0.02) clore(); else minuterie = setTimeout(clore, (dans + fondu * 0.5) * 1000); },
    volume: (v) => { if (g && ctx) g.gain.setTargetAtTime(v * volume, ctx.currentTime, 0.05); },
    suspendre: (au) => { if (fini || close) return; clearTimeout(minuterie); if (attente == null) eteindre(0, 0.06); entend(false); attente = Math.max(de, Math.min(au, bout - 0.05)); },
    reprendre: () => { if (fini || close || attente == null) return; const x = attente; attente = null; partir(x, 0, true); },
  };
};

/**
 * La règle du directeur (22/12/2026) : « quand la lettre parle, les personnages doivent attendre ». Le son du lecteur passe avant tout : les
 * personnages se taisent, les petits bruits aussi, et rien ne reprend avant qu'il ait fini, plus un souffle.
 */
let finLecteur = 0, noteLecteur: Note | null = null; const quandLecteur = new Set<(reste: number) => void>(); const SOUFFLE = 0.22;
/** Combien de temps encore avant de pouvoir parler (0 : personne ne lit). */
export const lecteurReste = () => Math.max(0, finLecteur + SOUFFLE - maintenant());
export const ecouterLecteur = (f: (reste: number) => void) => { quandLecteur.add(f); return () => void quandLecteur.delete(f); };
/** À appeler à l'instant où un son du lecteur part, pour `d` secondes. */
export const lecteurParle = (id: string, d: number) => { finLecteur = maintenant() + d; if (ctx && bruits_) { const t = ctx.currentTime; bruits_.gain.cancelScheduledValues(t); bruits_.gain.setTargetAtTime(0, t, 0.012); doser(d + 0.1, 0.03); } couperNote(noteLecteur, 0); noteLecteur = noter("lecteur", id, 0, d); quandLecteur.forEach((f) => f(d + SOUFFLE)); };
export const lecteurSeTait = () => { if (finLecteur <= maintenant()) return; finLecteur = maintenant(); if (ctx && bruits_) { const t = ctx.currentTime; bruits_.gain.cancelScheduledValues(t); doser(0, 0.03); } couperNote(noteLecteur, 0); quandLecteur.forEach((f) => f(SOUFFLE)); };
/** Ce qui s'est entendu, et quand : pour vérifier que jamais deux sons ne se couvrent (essais/robot.js, PARLE=1). */
/** Combien de personnages parlent : les bruits baissent sous leur voix, et se taisent sous celle du lecteur (directeur, 02/01/2027 : « le chevauchement entre les paroles des 2 personnages et les effets sonores »). */
const parlent = new Set<object>(); const SOUS_LA_VOIX = 0.22;
const doser = (quand = 0, doux = 0.05) => { if (ctx && bruits_) bruits_.gain.setTargetAtTime(parlent.size ? SOUS_LA_VOIX : 1, ctx.currentTime + quand, doux); };
type Note = { quoi: string; id: string; de: number; a: number; /** Quand elle aurait fini, si rien ne la coupait. */ prevu: number; /** Écrite, sans voix. */ muette?: boolean };
export const journal: Note[] = [];
const noter = (quoi: string, id: string, dans: number, jusque: number): Note => { const t = maintenant(), n: Note = { quoi, id, de: t + dans, a: t + jusque, prevu: t + jusque }; journal.push(n); if (journal.length > 900) journal.splice(0, 300); return n; };
/** Une consigne écrite qui n'a pas de voix : le robot la compte. */
export const avouerMuette = (t: string) => { const n = noter("consigne", t, 0, 0); n.muette = true; };
const couperNote = (n: Note | null, dans: number) => { const t = maintenant() + dans; if (n && n.a > t) n.a = Math.max(n.de, t); };

// ───────── Les sons du lecteur : gardés prêts en mémoire, joués à l'instant du toucher ─────────
export const decoder = (brut: ArrayBuffer): Promise<AudioBuffer> => { reveiller(); if (!ctx) return Promise.reject(new Error("pas de son")); const c = ctx; return new Promise((ok, non) => { const p = c.decodeAudioData(brut.slice(0), ok, non); if (p && (p as any).catch) (p as any).catch(non); }); };
let lecteurSrc: AudioBufferSourceNode | null = null;
/** Un morceau coupé au milieu d'une phrase commence et finit en douceur : pas de claquement. */
const bords = (g: GainNode, c: AudioContext, d: number, volume: number, doux: boolean) => { if (!doux) { g.gain.value = volume; return; } const t = c.currentTime; g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(volume, t + 0.014); g.gain.setValueAtTime(volume, t + Math.max(0.02, d - 0.05)); g.gain.linearRampToValueAtTime(0, t + d); };
/** Joue un son du lecteur sur-le-champ (celui d'avant s'arrête) ; rend sa durée, ou 0 si rien ne peut sortir. */
export const jouerTampon = (t: AudioBuffer, volume = 1): number => {
  if (!ctx || !gain || ctx.state !== "running") return 0; try { lecteurSrc?.stop(); } catch { /* déjà fini */ }
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; g.gain.value = volume; s.connect(g); g.connect(gain); s.start(); lecteurSrc = s; s.onended = () => { if (lecteurSrc === s) lecteurSrc = null; }; lecteurParle("lecteur", t.duration); return t.duration;
};
/** Le même geste, pour un son rangé dans un fichier déjà chargé : `a` son début, `d` sa durée. */
export const pret = (url: string) => tampons.has(url);
/** `aigus` : de combien les aigus sont relevés (en décibels), pour une voix publiée trop sourde ; le fichier, lui, ne change pas. */
export const jouerExtrait = (url: string, a: number, d: number, volume = 1, doux = false, aigus = 0): number => {
  const t = tampons.get(url); if (!t || !ctx || !gain || ctx.state !== "running") return 0; try { lecteurSrc?.stop(); } catch { /* déjà fini */ }
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; bords(g, ctx, d, volume, doux); if (aigus) { const f = ctx.createBiquadFilter(); f.type = "highshelf"; f.frequency.value = 2200; f.gain.value = aigus; s.connect(f); f.connect(g); } else s.connect(g); g.connect(gain); s.start(0, Math.max(0, a + (decalages.get(url) ?? 0)), d); lecteurSrc = s; s.onended = () => { if (lecteurSrc === s) lecteurSrc = null; }; lecteurParle("lecteur", d); return d;
};
export const taireLecteur = () => { if (!lecteurSrc) return; try { lecteurSrc.stop(); } catch { /* déjà fini */ } lecteurSrc = null; lecteurSeTait(); };
export const contexte = () => ctx;
/**
 * Un passage d'un son déjà là, dit plus lentement ou plus vite, **sans changer la hauteur de la voix** : on recolle de courts morceaux là où ils se
 * ressemblent. Rend l'adresse du passage ainsi fait (il commence à zéro). À la vitesse normale, on ne s'en sert pas : le son reste celui du lecteur.
 */
const etires: string[] = [];
export const aLaVitesse = (url: string, a: number, b: number, vitesse: number): string => {
  const nom = `${url}|${a.toFixed(2)}|${b.toFixed(2)}|${vitesse}`, t = tampons.get(url); if (!t || !ctx || tampons.has(nom)) return nom;
  const sr = t.sampleRate, de = Math.max(0, Math.round((a + (decalages.get(url) ?? 0)) * sr)), x = t.getChannelData(0).subarray(de, Math.min(t.length, de + Math.round((b - a) * sr))), H = Math.round(sr * 0.02), S = Math.round(sr * 0.01), n = Math.ceil(x.length / vitesse), y = new Float32Array(n + 2 * H), F = Float32Array.from({ length: 2 * H }, (_, i) => 0.5 - 0.5 * Math.cos((Math.PI * i) / H));
  for (let k = 0, naturel = 0; k * H < n; k++) {
    const vise = Math.round(k * H * vitesse); let ici = vise;
    if (k) { let mieux = -Infinity; for (let d = -S; d <= S; d += 4) { const o = vise + d; if (o < 0) continue; let c = 0; for (let i = 0; i < H; i += 4) c += (x[o + i] ?? 0) * (x[naturel + i] ?? 0); if (c > mieux) { mieux = c; ici = o; } } }
    for (let i = 0; i < 2 * H; i++) y[k * H + i] += (x[ici + i] ?? 0) * (k || i >= H ? F[i] : 1); naturel = ici + H;
  }
  const T = ctx.createBuffer(1, n, sr); T.getChannelData(0).set(y.subarray(0, n)); tampons.set(nom, T); decalages.set(nom, 0); etires.push(nom); while (etires.length > 6) { const v = etires.shift()!; tampons.delete(v); decalages.delete(v); } return nom;
};

// ───────── Les bruits ─────────
export type Bruits = { fichier: string; poids: number; b: Record<string, [number, number, number]> };
let bruits: Bruits | null = null;
export const chargerBruits = (b: Bruits) => { bruits = b; return charger(b.fichier, b.poids); };
export const bruit = (nom: string, plus = 1, retard = 0) => {
  const b = bruits?.b[nom]; if (son.planche || !b || !ctx || !gain || !bruits || ctx.state !== "running") return;
  const t = tampons.get(bruits.fichier); if (!t) return;
  const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = t; g.gain.value = b[2] * plus; s.connect(g); g.connect(bruits_!); s.start(ctx.currentTime + retard, Math.max(0, b[0] + (decalages.get(bruits.fichier) ?? 0)), b[1]);
};
/** Trois petits bruits d'eau et de vent, fabriqués sur place : aucune note de musique. */
export const eau = (force = 1) => {
  if (son.planche || !ctx || !gain || ctx.state !== "running") return;
  const c = ctx, t = c.currentTime, o = c.createOscillator(), g = c.createGain(); o.type = "sine"; o.frequency.setValueAtTime(420, t); o.frequency.exponentialRampToValueAtTime(130, t + 0.13);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.16 * force, t + 0.012); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.2); o.connect(g); g.connect(bruits_!); o.start(t); o.stop(t + 0.22);
  souffle(0.09 * force, 0.22, 900, 300);
};
export const souffle = (force = 0.2, duree = 0.8, de = 500, a = 1600) => {
  if (son.planche || !ctx || !gain || ctx.state !== "running") return;
  const c = ctx, n = Math.ceil(c.sampleRate * duree), b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  const s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain(), t = c.currentTime; s.buffer = b; f.type = "bandpass"; f.Q.value = 0.7; f.frequency.setValueAtTime(de, t); f.frequency.linearRampToValueAtTime(a, t + duree * 0.5); f.frequency.linearRampToValueAtTime(de, t + duree);
  g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(force, t + duree * 0.25); g.gain.linearRampToValueAtTime(0.0001, t + duree); s.connect(f); f.connect(g); g.connect(bruits_!); s.start(t);
};
