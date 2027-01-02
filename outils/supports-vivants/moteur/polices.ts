/**
 * L'écriture arabe d'une page servie par l'application. Règle (directeur, 31/12/2026) : jamais un mot du Coran dans une autre écriture. Une écriture de
 * secours perd des lettres (« بسم » sans son sin). Alors : on attend, sans rien montrer ; si elle n'arrive pas, on le dit, avec « Réessayer ».
 * Les deux écritures ne sont PAS déclarées dans le style de la page : elles n'existent qu'une fois arrivées, ici, et seulement ici.
 */
import { el } from "./base";
import { icone } from "./icones";
import { demandee } from "./mots";

export type Arabe = "UthmanicHafs" | "Taha";
const FICHIERS: Record<Arabe, string> = { UthmanicHafs: "UthmanicHafs-v-3.0.ttf", Taha: "UthmanTahaNaskh-Regular.otf" }, OU = "../assets/assets/fonts/", prets = new Set<Arabe>();
/** Une demande : douze secondes au plus. `essai` : une demande qui a échoué ne se relit pas dans la mémoire du navigateur. */
const prendre = async (nom: Arabe, essai: number) => {
  if (prets.has(nom)) return true; const arret = new AbortController(), t = setTimeout(() => arret.abort(), 12000);
  try {
    const r = await fetch(OU + FICHIERS[nom], { signal: arret.signal, ...(essai ? { cache: "reload" as RequestCache } : {}) }); if (!r.ok) return false;
    const octets = await r.arrayBuffer(), f = new FontFace(nom, octets.slice(0)); await f.load(); document.fonts.add(f);
    // Une page entière en arabe : les lettres du Taha sont petites à côté des latines ; la même écriture, un tiers plus grande, pour les boutons et les bulles.
    if (nom === "Taha" && demandee() === "ar") { const g = new FontFace("TahaPage", octets, { sizeAdjust: "130%" } as FontFaceDescriptors); await g.load(); document.fonts.add(g); } if (prets.has(nom)) return true; prets.add(nom); return true;
  } catch { return false; } finally { clearTimeout(t); }
};
/** `attente` : l'écran d'attente de la page. Se termine quand toutes les écritures sont là : la page ne s'ouvre pas avant. */
export const ecritures = async (noms: Arabe[], attente: HTMLElement, vous: boolean): Promise<void> => {
  for (let essai = 0; ; essai++) {
    const lent = setTimeout(() => attente.classList.add("lente"), 4000), R = await Promise.all(noms.map((n) => prendre(n, essai))); clearTimeout(lent); attente.classList.remove("lente"); if (R.every(Boolean)) return;
    if (!essai) continue; // une seconde demande, sans rien dire : un réseau qui hésite revient souvent tout de suite
    const d = el("div", "pas-la"), b = el("button", "reessayer"); d.setAttribute("role", "alert"); b.type = "button"; b.innerHTML = icone("encore"); b.append(el("span", "", "Réessayer"));
    d.append(el("b", "", navigator.onLine === false ? "Pas de réseau" : "L'écriture n'est pas arrivée"), el("p", "", vous ? "Le texte arabe attend sa vraie écriture. Vérifiez le réseau, puis réessayez." : "Le texte arabe attend sa vraie écriture. Regarde le réseau, puis réessaie."), b);
    attente.classList.add("echec"); attente.append(d); await new Promise<void>((ok) => { b.addEventListener("click", () => ok(), { once: true }); addEventListener("online", () => ok(), { once: true }); }); d.remove(); attente.classList.remove("echec");
  }
};
