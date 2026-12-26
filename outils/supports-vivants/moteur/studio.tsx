/**
 * Le studio du lecteur : on enregistre les vrais sons depuis la page, un par un ou toute une liste d'une traite, et ils s'entendent aussitôt
 * dans toutes les leçons. Le son est coupé au plus juste (les silences partent), mis à la même force que les autres, et gardé avec la page.
 * Rien ne part dans le dépôt, qui est public. Jamais une voix de synthèse, jamais une voix clonée.
 */
import { render } from "preact";
import { useEffect, useRef, useState } from "preact/hooks";
import { PAROLES } from "./paroles";
import { lecteur, SONS } from "./sons";
import type { Donnees } from "./support";
import { contexte, decoder, reveiller } from "./voix";
import { IMAGES } from "../supports/lettres/images";

type Son = { id: string; ar: string; dit: string };
type Liste = { id: string; titre: string; sons: Son[]; petit?: boolean };
const listes = (D: Donnees): Liste[] => [
  { id: "lettres", titre: "Les 28 lettres", sons: Object.entries(SONS).map(([ar, id]) => ({ id, ar, dit: "Dites le son de cette lettre, une fois." })) },
  { id: "mots", titre: "Les mots", sons: IMAGES.map((i) => ({ id: `m-${i.id}`, ar: i.ar, dit: `Lisez ce mot (${i.fr}).` })) },
  { id: "paroles", titre: "Ablutions et prière", petit: true, sons: Object.entries(PAROLES).map(([n, p]) => ({ id: `p-${n}`, ar: p.ar, dit: "Dites cette parole, posément." })) },
  { id: "fatiha", titre: "Al-Fatiha", petit: true, sons: D.fatiha.map((ar, i) => ({ id: `v-1-${i + 1}`, ar, dit: `Récitez le verset ${i + 1}.` })) },
];

// ───────── Le travail du son ─────────
/** Les moments où quelqu'un parle : [début, fin] en échantillons. Deux morceaux séparés par moins de `trou` secondes n'en font qu'un. */
const paroles = (x: Float32Array, sr: number, trou = 0.3): [number, number][] => {
  const p = Math.round(sr * 0.01), n = Math.floor(x.length / p), f = new Float32Array(n); for (let i = 0; i < n; i++) { let s = 0; for (let k = 0; k < p; k++) s += x[i * p + k] ** 2; f[i] = Math.sqrt(s / p); }
  const t = [...f].sort((a, b) => a - b), sol = t[Math.floor(n * 0.2)] ?? 0, haut = t[Math.floor(n * 0.985)] ?? 0, seuil = Math.max(sol * 3, haut * 0.055, 0.0015), L: [number, number][] = [];
  for (let i = 0; i < n; i++) if (f[i] > seuil) { const d = L[L.length - 1]; if (d && i - d[1] < trou * 100) d[1] = i; else L.push([i, i]); }
  return L.filter(([a, b]) => b - a >= 6).map(([a, b]) => [Math.max(0, (a - 4) * p), Math.min(x.length, (b + 13) * p)]);
};
const mono = (t: AudioBuffer) => { const x = new Float32Array(t.length); for (let c = 0; c < t.numberOfChannels; c++) { const d = t.getChannelData(c); for (let i = 0; i < x.length; i++) x[i] += d[i] / t.numberOfChannels; } return x; };
/** La même force pour tous, sans saturer, et des bords doux. */
const propre = (x: Float32Array, sr: number) => { let s = 0, m = 0; for (const v of x) { s += v * v; m = Math.max(m, Math.abs(v)); } const g = Math.min(0.13 / Math.max(1e-5, Math.sqrt(s / x.length)), 0.86 / Math.max(1e-5, m)), y = new Float32Array(x.length), a = sr * 0.006, z = sr * 0.05; for (let i = 0; i < x.length; i++) y[i] = x[i] * g * Math.min(1, i / a) * Math.min(1, (x.length - i) / z); return y; };
const reduire = async (x: Float32Array, sr: number, vers: number) => { const o = new OfflineAudioContext(1, Math.max(1, Math.ceil((x.length * vers) / sr)), vers), b = o.createBuffer(1, x.length, sr); b.getChannelData(0).set(x); const s = o.createBufferSource(); s.buffer = b; s.connect(o.destination); s.start(); return (await o.startRendering()).getChannelData(0); };
const wav = (x: Float32Array, sr: number) => { const b = new ArrayBuffer(44 + x.length * 2), v = new DataView(b), t = (o: number, s: string) => [...s].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0))); t(0, "RIFF"); v.setUint32(4, 36 + x.length * 2, true); t(8, "WAVEfmt "); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true); v.setUint32(24, sr, true); v.setUint32(28, sr * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true); t(36, "data"); v.setUint32(40, x.length * 2, true); for (let i = 0; i < x.length; i++) v.setInt16(44 + i * 2, Math.max(-1, Math.min(1, x[i])) * 32767, true); return b; };
const enTexte = (b: ArrayBuffer) => { const u = new Uint8Array(b); let s = ""; for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode(...u.subarray(i, i + 0x8000)); return btoa(s); }, enOctets = (s: string) => { const b = atob(s), u = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) u[i] = b.charCodeAt(i); return u.buffer; };

// ───────── Garder les sons avec la page ─────────
let db: any = null; const MORCEAU = 180_000;
/** Relit les sons déjà enregistrés, et les tient prêts. */
export const relierSons = async (base: any) => { db = base; if (!db) return; try { const q = await db.collection("sons").get(), M = new Map<string, string[]>(), n = new Map<string, number>(); q.docs.forEach((d: any) => { const [id, k] = String(d.id).split("~"), x = d.data(); if (!M.has(id)) M.set(id, []); M.get(id)![Number(k ?? 0)] = x.b64; if (x.n) n.set(id, x.n); }); for (const [id, L] of M) if (L.filter(Boolean).length >= (n.get(id) ?? 1)) await lecteur.poser(id, enOctets(L.join(""))).catch(() => {}); } catch { /* sans la base, la page marche */ } };
const garder = async (id: string, b: ArrayBuffer) => { if (!db) return false; const t = enTexte(b), L = Array.from({ length: Math.ceil(t.length / MORCEAU) }, (_, i) => t.slice(i * MORCEAU, (i + 1) * MORCEAU)); for (let i = L.length - 1; i >= 0; i--) await db.doc(`sons/${id}${i ? `~${i}` : ""}`).set({ b64: L[i], ...(i ? {} : { n: L.length, le: new Date().toISOString() }) }); return true; };
const poser = async (id: string, x: Float32Array, sr: number) => { const vers = x.length / sr > 6 ? 16000 : 24000, b = wav(await reduire(propre(x, sr), sr, vers), vers); await lecteur.poser(id, b); return garder(id, b).catch(() => false); };

const Studio = ({ D }: { D: Donnees }) => {
  const L = listes(D), [n, setN] = useState(0), [k, setK] = useState(0), [etat, setEtat] = useState<"calme" | "ecoute" | "travail">("calme"), [mot, setMot] = useState(""), [, dessine] = useState(0), rec = useRef<{ m: MediaRecorder; flux: MediaStream; tout: boolean; h: number } | null>(null), choix = useRef<HTMLInputElement>(null), pour = useRef(false); useEffect(() => lecteur.quand(() => dessine((v) => v + 1)), []);
  const l = L[n], s = l.sons[k], faits = l.sons.filter((x) => lecteur.maison(x.id)).length;
  const prochain = () => { const j = l.sons.findIndex((x, i) => i > k && !lecteur.maison(x.id)), i = j >= 0 ? j : l.sons.findIndex((x) => !lecteur.maison(x.id)); if (i >= 0) setK(i); };
  const travaille = async (brut: ArrayBuffer, tout: boolean) => {
    setEtat("travail"); setMot(tout ? "Je découpe…" : "Je prépare le son…"); try {
      const t = await decoder(brut), x = mono(t), sr = t.sampleRate, P = paroles(x, sr, tout ? 0.42 : 0.6); if (!P.length) { setMot("Je n'entends rien. Rapprochez-vous du téléphone et recommencez."); setEtat("calme"); return; }
      if (!tout) { const bien = await poser(s.id, x.slice(P[0][0], P[P.length - 1][1]), sr); lecteur.jouer(s.id); setMot(bien ? "Gardé. Il s'entend déjà dans les leçons." : "Il s'entend dans les leçons, sur cet appareil seulement."); setTimeout(prochain, 900); }
      else if (P.length !== l.sons.length) setMot(`J'ai trouvé ${P.length} sons au lieu de ${l.sons.length}. Recommencez, avec une vraie pause entre chacun.`);
      else { for (let i = 0; i < P.length; i++) { setMot(`Je range les sons : ${i + 1} sur ${P.length}`); await poser(l.sons[i].id, x.slice(P[i][0], P[i][1]), sr); } setMot("Tout est rangé. Touchez une case pour écouter, et refaites seulement ce qui ne va pas."); }
    } catch { setMot("Ce fichier ne contient pas de son que je sache lire."); } setEtat("calme");
  };
  const arreter = () => { const r = rec.current; if (r && r.m.state !== "inactive") r.m.stop(); };
  const enregistrer = async (tout: boolean) => {
    reveiller(); setMot("Un instant, j'ouvre le micro…"); try {
      const flux = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } }), m = new MediaRecorder(flux), B: Blob[] = []; m.ondataavailable = (e) => { if (e.data.size) B.push(e.data); };
      m.onstop = async () => { flux.getTracks().forEach((t) => t.stop()); clearTimeout(rec.current?.h); rec.current = null; await travaille(await new Blob(B, { type: m.mimeType }).arrayBuffer(), tout); }; m.start(); rec.current = { m, flux, tout, h: window.setTimeout(arreter, tout ? 240e3 : 25e3) }; setEtat("ecoute"); setMot(tout ? "J'écoute. Lisez toute la liste, dans l'ordre, avec une pause entre chacun." : "J'écoute. " + s.dit);
    } catch (e: any) { setMot(e?.name === "NotFoundError" ? "Aucun micro ici. Choisissez plutôt un fichier." : "Le micro n'est pas ouvert ici. Si la page vient de se recharger, touchez encore une fois. Sinon, choisissez un fichier : une note vocale convient."); setEtat("calme"); }
  };
  void contexte;
  return <div class="studio">
    <div class="listes" role="group" aria-label="Ce qu'on enregistre">{L.map((x, i) => <button type="button" aria-pressed={i === n} disabled={etat !== "calme"} onClick={() => { setN(i); setK(0); setMot(""); }}>{x.titre}</button>)}</div>
    <p class="zero">{faits ? `${faits} sur ${l.sons.length} ${faits > 1 ? "enregistrés" : "enregistré"}.` : `Aujourd'hui : 0 son sur ${l.sons.length}.`}</p>
    <div class={`cases ${l.petit ? "longues" : ""}`}>{l.sons.map((x, i) => <button type="button" lang="ar" class={`${lecteur.maison(x.id) ? "plein" : lecteur.a(x.id) ? "trouve" : ""} ${i === k ? "choisi" : ""}`} disabled={etat === "ecoute"} onClick={() => { setK(i); reveiller(); void lecteur.preparer().then(() => { const o = lecteur.source(x.id); if (lecteur.jouer(x.id)) setMot(o ? `Voix trouvée : ${o.qui}, ${o.ou}. Enregistrez la vôtre pour la remplacer.` : ""); else setMot("Cette place attend un lecteur."); }); }}>{x.ar}</button>)}</div>
    <div class="poste"><span class={`ar signe ${l.petit ? "petit" : ""}`} lang="ar">{s.ar}</span>
      <div class="gestes">{etat === "ecoute" ? <button type="button" class="b stop" onClick={arreter}><i />Arrêter</button> : <><button type="button" class="b fort" disabled={etat === "travail"} onClick={() => void enregistrer(false)}>{lecteur.maison(s.id) ? "Refaire" : "Enregistrer"}</button><button type="button" class="b" disabled={etat === "travail"} onClick={() => { pour.current = false; choix.current?.click(); }}>Choisir un fichier</button>{l.sons.length > 1 && <button type="button" class="b" disabled={etat === "travail"} onClick={() => void enregistrer(true)}>Toute la liste d'une traite</button>}{l.sons.length > 1 && <button type="button" class="b" disabled={etat === "travail"} onClick={() => { pour.current = true; choix.current?.click(); }}>Un fichier pour toute la liste</button>}</>}</div>
      <p class="mot-s" aria-live="polite">{mot || s.dit}</p>
      <input ref={choix} type="file" accept="audio/*,video/mp4" hidden onChange={async (e) => { const f = (e.target as HTMLInputElement).files?.[0]; (e.target as HTMLInputElement).value = ""; if (f) { reveiller(); await travaille(await f.arrayBuffer(), pour.current); } }} /></div>
  </div>;
};
export const poserStudio = (hote: HTMLElement, D: Donnees) => render(<Studio D={D} />, hote);
