/**
 * Les vraies voix trouvées, à écouter depuis la page : qui parle, d'où elle vient (la source doit toujours être citée), et ce qui reste à redire.
 * Le Coran s'affiche pendant la lecture, et chaque mot s'allume quand il est dit.
 */
import { render } from "preact";
import { useEffect, useRef, useState } from "preact/hooks";
import { Etape, Saut } from "./base";
import { PAROLES } from "./paroles";
import { Recitation, taireRecitation } from "./recitation";
import { lecteur } from "./sons";
import type { Donnees } from "./support";
import { reveiller, sonPret } from "./voix";

type Ligne = { s: string; titre: string; note?: string; ids: string[] };
const LIGNES: Ligne[] = [
  { s: "minshawi", titre: "Le Coran", ids: [], note: "Al-Fatiha et toute la partie 'Amma. La sourate 86 vient de mp3quran.net : c'est la même lecture." },
  { s: "hisn", titre: "Les paroles des ablutions et de la prière", ids: ["p-bismillah", "p-attestation", "p-takbir", "p-ruku", "p-leve", "p-louange", "p-sujud", "p-pardon"], note: "Le même lecteur, dans un enregistrement plus net, dont j'ai baissé le souffle et l'écho. Je n'ai pas trouvé de voix plus claire qu'on ait le droit de reprendre." },
  { s: "livret", titre: "Le salut", ids: ["p-salut"], note: "La moins claire des neuf paroles : c'est la première à refaire avec votre lecteur." },
  { s: "bitar", titre: "Les trois lettres", ids: ["l-ba", "l-ta", "l-tha"], note: "Une voix nette, enregistrée de près. C'est une femme. Si vous préférez une autre voix, je la remplace." },
];
const ECRIT: Record<string, string> = { "l-ba": "ب", "l-ta": "ت", "l-tha": "ث", ...Object.fromEntries(Object.entries(PAROLES).map(([k, p]) => [`p-${k}`, p.ar])) };

const Trouvees = ({ D }: { D: Donnees }) => {
  const [joue, setJoue] = useState<string | null>(null), [mots, setMots] = useState<string[]>([]), [ici, setIci] = useState<[number, string]>([-1, ""]), e = useRef<Etape | null>(null), S = lecteur.sources();
  const arreter = () => { e.current?.finir(); e.current = null; lecteur.taire(); taireRecitation(); setJoue(null); setMots([]); setIci([-1, ""]); };
  useEffect(() => arreter, []);
  const ecouter = async (l: Ligne) => {
    const meme = joue === l.s; arreter(); if (meme) return; reveiller(); const x = (e.current = new Etape()); setJoue(l.s);
    try {
      if (!(await x.attend(sonPret()))) { arreter(); return; }
      if (l.s === "minshawi") {
        const R = await x.attend(Recitation.de(112)), V = [1, 2, 3, 4]; if (!R || !(await x.attend(R.preparer(V)))) { arreter(); return; } const s = D.coran.find((c) => c.s === 112)!;
        for (const v of V) { setMots(s.v[v - 1].split(" ")); for (const p of R.phrases(v)) { await R.cheikh(x, v, p, (k) => setIci([k ?? -1, "dit"])); await R.enfants(x, v, p, (k) => setIci([k ?? -1, "aussi"])); } }
      } else { await x.attend(lecteur.preparer()); for (const id of l.ids) { setMots([ECRIT[id]]); setIci([-1, ""]); const d = lecteur.jouer(id); await x.pause(d ? d + 0.7 : 0.2); } }
      arreter();
    } catch (y) { /* on a arrêté, ou le son s'est fermé */ if (!(y instanceof Saut)) arreter(); }
  };
  return <ul class="trouvees">{LIGNES.filter((l) => S[l.s]).map((l) => <li class={joue === l.s ? "joue" : ""}>
    <button type="button" class="b rond fort" aria-label={joue === l.s ? "Arrêter" : `Écouter : ${l.titre}`} onClick={() => void ecouter(l)}><svg viewBox="0 0 24 24">{joue === l.s ? <path d="M8 6v12M16 6v12" /> : <path d="M8.5 5.5v13l10-6.5Z" />}</svg></button>
    <div><b>{l.titre}</b><span>{S[l.s].qui}. {S[l.s].quoi}. <a href={S[l.s].url.includes("api3") ? "https://islamhouse.com" : S[l.s].url} target="_blank" rel="noopener">{S[l.s].ou}</a></span>{l.note && <span class="n">{l.note}</span>}
      {joue === l.s && mots.length > 0 && <p class="lu-g" lang="ar" dir="rtl">{mots.map((m, i) => <><span class={i === ici[0] ? ici[1] : ""}>{m}</span>{" "}</>)}</p>}</div>
  </li>)}</ul>;
};
export const poserTrouvees = (hote: HTMLElement, D: Donnees) => render(<Trouvees D={D} />, hote);
