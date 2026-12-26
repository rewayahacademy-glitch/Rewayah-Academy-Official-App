/**
 * Un passage d'une longue lecture, lu là où elle est publiée : on demande au site les octets de ce passage seulement. Le fichier n'est ni copié, ni
 * coupé, ni changé, et un téléphone ne charge qu'un verset à la fois (environ cent trente mille octets, au lieu de plusieurs millions).
 *
 * Ces lectures ont un débit constant (vérifié image par image, voix/coran/entiers.py) : l'octet dit l'instant, au dix-millième de seconde. Si le fichier
 * a changé de poids, ses repères ne valent plus : le son est refusé, plutôt que d'allumer un mot pour un autre.
 */
/** `u` l'adresse, `o` le poids entier, `h` l'octet de la première image, `d` le débit (bits par seconde), `e` les échantillons par seconde, `n` par image.
 *  `tout` : un petit fichier (une parole) se demande entier, d'une demande simple, puis on y prend le passage. */
export type Entier = { u: string; o: number; h: number; d: number; e: number; n: number; tout?: boolean };
export type Passage = { f: Entier; a: number; b: number };
export const passages = new Map<string, Passage>();
/** Range un passage sous un nom, que `charger` et `lire` (voix.ts) emploient comme l'adresse d'un fichier. */
export const nommer = (nom: string, p: Passage) => { passages.set(nom, p); return nom; };

const MARGE = 0.35, DELAI = 15000;
let muet: BaseAudioContext | null = null;
/** Décoder ne demande aucun geste : un contexte qui ne joue jamais suffit, et le premier « Écouter » part aussitôt. */
export const decoder = (brut: ArrayBuffer, c: BaseAudioContext | null) => new Promise<AudioBuffer>((ok, non) => {
  if (!c) { const O = (window as any).OfflineAudioContext || (window as any).webkitOfflineAudioContext; muet ??= new O(1, 1, 44100) as BaseAudioContext; }
  const p = (c ?? muet!).decodeAudioData(brut, ok, non); if (p && (p as any).catch) (p as any).catch(non);
});

/** Les `n` premiers octets d'une réponse : on s'arrête là, le reste ne se charge pas. */
const premiers = async (r: Response, n: number) => { const L = r.body?.getReader(); if (!L) return new Uint8Array(await r.arrayBuffer()).slice(0, n); const x = new Uint8Array(n); let k = 0; while (k < n) { const { done, value } = await L.read(); if (done || !value) break; const v = value.subarray(0, n - k); x.set(v, k); k += v.length; } void L.cancel().catch(() => {}); return x.slice(0, k); };
/**
 * Un navigateur ancien (un iPhone d'avant iOS 16) demande d'abord au site s'il peut ne prendre qu'un passage, et tous les sites ne répondent pas à cette
 * question : il prend alors le fichier depuis le début, et s'arrête au dernier passage dont la page a besoin. Les autres s'y trouvent déjà.
 */
const debuts = new Map<string, Uint8Array>(), PEU = 2e6;

/** Le son du passage, et l'instant de son début dans la lecture entière. */
export const prendre = async ({ f, a, b }: Passage, contexte: BaseAudioContext | null): Promise<{ son: AudioBuffer; t0: number }> => {
  const parSeconde = f.d / 8, image = (f.n * parSeconde) / f.e, de = f.h + Math.max(0, Math.floor((a - MARGE) * parSeconde)), au = Math.min(f.o - 1, f.h + Math.ceil((b + MARGE) * parSeconde));
  const stop = typeof AbortController === "function" ? new AbortController() : null, demande = (plus: RequestInit = {}) => fetch(f.u, { ...plus, ...(stop ? { signal: stop.signal } : {}) }); let garde = setTimeout(() => stop?.abort(), DELAI);
  try {
    let x = debuts.get(f.u), debut = de; if (x && x.length > au) x = x.slice(de, au + 1); else {
      const r = f.tout ? await demande() : await demande({ headers: { Range: `bytes=${de}-${au}` } }).catch((e) => { if (stop?.signal.aborted) throw e; clearTimeout(garde); garde = setTimeout(() => stop?.abort(), 3 * DELAI); return demande(); }); if (!r.ok) throw new Error(String(r.status));
      const total = r.headers.get("Content-Range")?.split("/")[1]; if (r.status === 206 && total && Number(total) !== f.o) throw new Error("la lecture a changé");
      if (r.status === 206 || f.tout) { x = new Uint8Array(await r.arrayBuffer()); if (r.status !== 206) { if (x.length !== f.o) throw new Error("la lecture a changé"); x = x.slice(de, au + 1); } }
      else { const long = r.headers.get("Content-Length"); if (long && Number(long) !== f.o) throw new Error("la lecture a changé"); const loin = Math.max(...[...passages.values()].filter((p) => p.f.u === f.u).map((p) => f.h + Math.ceil((p.b + MARGE) * parSeconde))); const T = await premiers(r, 1 + (loin < PEU ? Math.max(au, loin) : au)); debuts.set(f.u, T); x = T.slice(de, au + 1); }
    }
    // Le début d'une image : son repère, et un autre juste une image plus loin.
    const la = (i: number) => x[i] === 0xff && (x[i + 1] & 0xe0) === 0xe0 && (x[i + 1] & 0x06) === 0x02, long = (i: number) => Math.floor(image) + ((x[i + 2] >> 1) & 1); let i = 0; while (i < x.length - 4 && !(la(i) && la(i + long(i)))) i++; if (i >= x.length - 4) throw new Error("aucun son dans ce passage");
    const rang = Math.round((debut + i - f.h) / image), combien = Math.floor((x.length - i) / image), son = await decoder(x.slice(i).buffer, contexte);
    // Un appareil peut ne pas rendre la toute première image (elle a besoin de celle d'avant) : le son commence alors un peu plus tard.
    const perdu = Math.round((combien - (son.duration * f.e) / f.n) / 1); return { son, t0: ((rang + Math.max(0, Math.min(3, perdu))) * f.n) / f.e };
  } finally { clearTimeout(garde); }
};
