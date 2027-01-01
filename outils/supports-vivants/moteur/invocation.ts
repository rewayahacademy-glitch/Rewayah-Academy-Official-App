/**
 * Une parole à apprendre (directeur, 22/12/2026 : « il doit pouvoir les relire plusieurs fois […] comme on fait avec les lettres, l'alphabet, pour
 * qu'il puisse les apprendre et les mémoriser »). La carte ne disparaît jamais toute seule : c'est l'élève qui la quitte.
 *
 * Trois temps, dans l'ordre qu'il veut, autant de fois qu'il veut :
 *   écouter      le lecteur la dit, chaque mot s'allume quand il le dit ; un mot touché se dit seul ;
 *   répéter      le lecteur, puis la place de l'élève, au même rythme ; une longue parole s'apprend morceau par morceau ;
 *   de mémoire   les mots se cachent ; un mot touché revient ; puis le lecteur la redit et les mots se découvrent : l'élève vérifie lui-même.
 * L'application ne juge pas sa voix : elle retient seulement combien de mots il a dû regarder. Avant : un seul bouton est plein, c'est la suite
 * conseillée. Pendant : on voit qui parle, le lecteur ou lui. Après : ce qu'il a fait reste écrit, et il peut toujours recommencer.
 * Une parole dont la voix n'est pas encore enregistrée le dit sur sa carte : elle se lit, et s'apprend de mémoire ; aucun bouton ne propose de l'écouter.
 * Si le son se ferme (un appel, une alarme), la carte s'arrête là et le dit : aucun mot ne s'allume sans la voix du lecteur.
 */
import { calme, chaque, el, Etape, maintenant, promesse, Saut } from "./base";
import { icone, NomIcone } from "./icones";
import { NomParole, Parole, PAROLES } from "./paroles";
import { lecteur } from "./sons";
import { bruit, heureDuSon, SonAbsent, SonFerme, sonPret, veiller } from "./voix";

/** La négation et son exception se lisent d'un trait : « lâ ilâha illa-llâh » ne se coupe jamais au bout d'une ligne. */
const TRAIT = "لَا إِلَٰهَ إِلَّا اللَّهُ";
/** Un texte arabe à l'écran : la police du Coran n'a pas de virgule, la virgule prend donc une autre police ; `TRAIT` reste sur une ligne. Le texte ne change pas. */
export const arabeEcrit = (t: string) => { const a = el("span", "ar"); a.lang = "ar"; a.dir = "rtl"; t.split(new RegExp(`(،|${TRAIT})`)).forEach((x) => a.append(x === "،" ? el("span", "virgule", x) : x === TRAIT ? el("span", "d-un-trait", x) : x)); return a; };

export type Temps = "ecoute" | "repete" | "memoire";
/** Ce que la carte demande à la leçon qui l'ouvre. */
export type Hote = {
  e: Etape; mains: HTMLElement; vous: boolean;
  /** Les personnages se taisent, sans couper un mot. */ taire: () => void;
  /** Une phrase de Khadija ou de Bilal ; chacune ne se dit qu'une fois par leçon. Se tient quand elle est dite. */ dit: (quoi: "ecoute" | "repete" | "memoire" | "longue" | "sue") => Promise<void>;
  consigne: (tu: string | null, vous?: string | null, ecoute?: boolean) => void;
  /** La main montre ce bouton si l'élève reste sans rien faire. */ montre: (cible: (() => HTMLElement | null) | null, apres?: number) => void;
  avouer: (id: string) => void;
};
export type Bilan = { /** Combien de fois il l'a dite. */ dites: number; /** Il a essayé de mémoire. */ essaye: boolean; /** Dite de mémoire, sans regarder (ou presque). */ sue: boolean };
type Reglage = { fois: number; /** En révision, on interroge d'abord : la carte s'ouvre les mots cachés. */ interroge?: boolean; /** Déjà rencontrée dans cette leçon : on commence par répéter. */ connue?: boolean; /** Le mot du bouton pour quitter la carte. */ fin?: string; /** On quitte la carte quand on l'a dite de mémoire (un travail à préparer, ou « Les paroles »). */ parCoeur?: boolean; /** Le geste pendant lequel on la dit, dessiné. */ image?: string };

const NOMS: Record<Temps, [string, NomIcone]> = { ecoute: ["Écouter", "ecoute"], repete: ["Répéter", "repete"], memoire: ["Par cœur", "memoire"] };
export const enDeux = (t: string) => t.split("|").map((x) => x.trim());

export const apprendre = (H: Hote, nom: NomParole, o: Reglage): Promise<Bilan> => {
  const P: Parole = PAROLES[nom], id = `p-${nom}`, { e } = H, mots = P.ar.split(" "), n = mots.length, fin = n - 1, coupe = mots.findIndex((m) => m.endsWith("،")), longue = coupe >= 0, TR = enDeux(P.tr), FR = enDeux(P.fr);
  const { p, ok } = promesse<Bilan>(), d = el("section", `invoc${longue ? " longue" : ""}`), choix = el("div", "temps"), feuille = el("div", "feuille-i"), dedans = el("div", "dedans-i"), ar = el("p", "ar"), tr = el("p", "tr"), fr = el("p", "fr"), quand = el("p", "quand-i"), pied = el("div", "fois-i"), points = el("span", "points-i"), dit = el("span", "dit-i"), actions = el("div", "actions-i"), sortie = el("button", "sortie-i");
  /** Répéter : trois fois au moins ; une longue parole, chaque moitié deux fois, puis le tout. */
  const suite: [number, number][] = longue ? [[0, coupe], [0, coupe], [coupe + 1, fin], [coupe + 1, fin], [0, fin]] : Array.from({ length: Math.max(3, o.fois) }, () => [0, fin] as [number, number]);
  const muette = !lecteur.attendu(id); if (!muette) void lecteur.preparer(id);
  let ici: Temps = o.interroge ? "memoire" : o.connue || muette ? "repete" : "ecoute", f = new Etape(), joue = false, entendue = 0, dites = 0, rang = 0, repetee = false, regardes = 0, verifiee = false, essaye = false, /** Sue au moins une fois ; et cette fois-ci. */ sue = false, juste = false, clos = false;
  // ───────── La feuille : l'arabe en grand, comment ça se lit, ce que ça veut dire ─────────
  ar.lang = "ar"; ar.dir = "rtl"; const M = mots.map((m, k) => { const b = el("button", "mot-i"), s = el("span"); b.type = "button"; m.split(/(،)/).forEach((x) => (x === "،" ? s.append(el("span", "virgule", "،")) : s.append(x))); b.append(s); b.addEventListener("click", () => toucher(k)); ar.append(b, " "); return b; });
  const trait = mots.findIndex((_, k) => mots.slice(k, k + 4).join(" ") === TRAIT); if (trait >= 0) { const g = el("span", "d-un-trait"); M[trait].before(g); M.slice(trait, trait + 4).forEach((b) => g.append(b, " ")); }
  const ecrire = (z: HTMLElement, L: string[]) => { z.textContent = ""; L.forEach((x, k) => z.append(el("span", `part-${k}`, x), " ")); }; ecrire(tr, TR); ecrire(fr, FR);
  const T = (Object.keys(NOMS) as Temps[]).reduce((R, k) => { const b = el("button", "un-temps"); b.type = "button"; b.innerHTML = icone(NOMS[k][1]); b.append(el("span", "", NOMS[k][0])); b.addEventListener("click", () => { bruit("appui-1"); aller(k); }); choix.append(b); R[k] = b; return R; }, {} as Record<Temps, HTMLButtonElement>);
  if (muette) { T.ecoute.hidden = true; T.repete.querySelector("span")!.textContent = "Lire"; }
  choix.setAttribute("role", "group"); choix.setAttribute("aria-label", "Comment l'apprendre"); suite.forEach(() => points.append(el("i"))); pied.append(points, dit); dedans.append(ar, tr, fr); feuille.append(dedans); sortie.type = "button"; sortie.append(el("span", "", o.fin ?? "Continuer")); sortie.insertAdjacentHTML("beforeend", icone("suite"));
  quand.append(el("span", "", P.quand)); if (muette) quand.append(el("span", "sans-voix-i", "La voix du lecteur n'est pas encore enregistrée.")); d.append(choix, feuille, quand, pied, actions, sortie); H.mains.append(d);
  if (o.image) { quand.insertAdjacentHTML("afterbegin", `<svg viewBox="0 0 1000 1000" aria-hidden="true"><g>${o.image}</g></svg>`); const v = quand.querySelector("svg")!, b = v.querySelector("g")!.getBBox(); if (b.width) { v.setAttribute("viewBox", `${b.x - 8} ${b.y - 8} ${b.width + 16} ${b.height + 16}`); v.style.aspectRatio = `${b.width + 16} / ${b.height + 16}`; } }
  // ───────── Ce qui s'allume ─────────
  const allume = (classe: string, k: number | null) => M.forEach((b, j) => b.classList.toggle(classe, j === k)), eteindre = () => M.forEach((b) => b.classList.remove("dit", "aussi"));
  /** Une moitié d'une longue parole : elle seule, en plus grand. */
  const partie = (x: [number, number] | null) => { const tout = !x || (x[0] === 0 && x[1] === fin); d.classList.toggle("en-partie", !tout); d.dataset.part = tout ? "" : x![0] ? "1" : "0"; M.forEach((b, j) => b.classList.toggle("loin", !tout && (j < x![0] || j > x![1]))); if (longue) ajuster(); };
  /** La taille des mots : la plus grande qui tient dans la feuille. L'arabe d'abord : sur un très petit écran, le sens d'une longue parole laisse sa place (il revient avec chaque moitié), puis la lecture. */
  const ajuster = () => {
    if (!feuille.clientHeight) return; const tient = (k: number) => { dedans.style.setProperty("--t", k.toFixed(3)); return dedans.scrollHeight <= feuille.clientHeight + 1 && dedans.scrollWidth <= feuille.clientWidth + 1; }, cale = () => { let a = 0.4, b = 1.7; if (tient(b)) return; for (let i = 0; i < 8; i++) { const k = (a + b) / 2; if (tient(k)) a = k; else b = k; } tient(a); };
    d.classList.remove("serre", "serre-2"); cale(); for (const c of ["serre", "serre-2"]) if (parseFloat(getComputedStyle(ar).fontSize) < 25) { d.classList.add(c); cale(); }
  };
  const taille = new ResizeObserver(ajuster); taille.observe(feuille); void document.fonts?.load("40px UthmanicHafs", "ب").then(ajuster).catch(() => {});
  // ───────── La voix du lecteur, et la place de l'élève ─────────
  const couper = () => { f.finir(); f = new Etape(); joue = false; lecteur.taire(); eteindre(); partie(null); d.classList.remove("a-toi"); };
  const suit = (g: Etape, temps: number[], de: number, classe: string, k = 1, a?: (j: number) => void, heure = maintenant) => { const t0 = heure(); let vu = -1; const stop = chaque(() => { const t = (heure() - t0) / k; let x = -1; for (let j = 0; j < temps.length && temps[j] <= t + 0.03; j++) x = j; if (x !== vu) { for (let j = vu + 1; j <= x; j++) a?.(de + j); vu = x; allume(classe, de + x); } }); g.apres(stop); return stop; };
  /** Le lecteur dit les mots `i` à `j`. Faux si sa voix n'est pas encore enregistrée ; `SonAbsent` si elle n'arrive pas ; `SonFerme` si le son est fermé, ou se ferme avant qu'il ait fini. */
  const lis = async (g: Etape, i: number, j: number, a?: (k: number) => void) => {
    if (muette) return false; if (!(await g.attend(sonPret()))) throw new SonFerme(); let s = lecteur.dire(id, i, j, mots);
    // Pas encore arrivée : on la demande et on l'attend. Un seul toucher suffit, même quand le réseau vient de revenir.
    if (!s && lecteur.dehors) { etat("Le son arrive", "Le son arrive"); await g.attend(lecteur.preparer(id)); etat("Écoute", "Écoutez"); s = lecteur.dire(id, i, j, mots); if (!s) throw new SonAbsent(); }
    if (!s) { H.avouer(id); return false; } H.taire(); let ferme = false;
    const stop = suit(g, s.mots, s.de, "dit", 1, a, heureDuSon), { p, ok } = promesse(), garde = veiller(() => { ferme = true; stop(); lecteur.taire(); ok(); }); g.apres(garde); await g.attend(Promise.race([p, g.pause(s.d + 0.03)])); garde(); stop(); allume("dit", null); if (ferme) throw new SonFerme(); return true;
  };
  /** À toi : la même parole, au même rythme, un peu plus lent ; le bouton se remplit pendant ce temps. */
  const aToi = async (g: Etape, i: number, j: number) => { const r = lecteur.rythme(id, i, j, mots), k = H.vous ? 1.18 : 1.36, long = r.d * k + 0.45; d.classList.add("a-toi"); etat("À toi", "À vous", long); const stop = suit(g, r.mots, i, "aussi", k); await g.pause(long); stop(); allume("aussi", null); d.classList.remove("a-toi"); };
  /** Lance un moment qu'un geste peut couper. */
  const jouer = (x: (g: Etape) => Promise<void>) => { couper(); const g = f; joue = true; H.montre(null); peindre(); void x(g).then(() => { if (g !== f) return; joue = false; eteindre(); partie(null); peindre(); }).catch((x) => { if (x instanceof SonFerme || x instanceof SonAbsent) { if (g === f) muet(false, x instanceof SonAbsent); } else if (!(x instanceof Saut)) console.error(x); }); };
  /** Le son s'est fermé, ou n'arrive pas : la carte s'arrête où elle en est, sans rien compter, et dit quoi toucher. `mot` : c'est un mot qu'on avait touché. */
  const muet = (mot = false, absent = false) => { couper(); peindre(); const b = mot ? "le mot" : `« ${actions.querySelector(".fort span")?.textContent ?? "Écouter"} »`; if (absent) H.consigne(`Le son n'arrive pas. Dans un instant, touche encore ${b}.`, `Le son n'arrive pas. Dans un instant, touchez encore ${b}.`); else H.consigne(`Le son ne s'est pas ouvert. Touche encore ${b}.`, `Le son ne s'est pas ouvert. Touchez encore ${b}.`); };
  const ecouter = () => jouer(async (g) => { etat("Écoute", "Écoutez"); await lis(g, 0, fin); entendue++; });
  const repeter = () => { if (rang >= suite.length) { rang = 0; compter(); } jouer(async (g) => { if (!rang && !muette) await g.attend(H.dit(longue ? "longue" : "repete")); for (; rang < suite.length; ) { const x = suite[rang]; partie(x); if (!muette) { etat("Écoute", "Écoutez"); if (await lis(g, x[0], x[1])) await g.pause(0.22); } await aToi(g, x[0], x[1]); rang++; dites++; compter(); bruit("pose-2", 0.9); await g.pause(0.4); } repetee = true; }); };
  /** Il vérifie : le lecteur la redit, et chaque mot se découvre quand il le dit. */
  const verifier = () => jouer(async (g) => { etat("Écoute", "Écoutez"); const vus = regardes; if (!(await lis(g, 0, fin, (k) => { essaye = true; montrer(k); }))) M.forEach((_, k) => montrer(k)); essaye = true; await g.pause(0.15); M.forEach((_, k) => montrer(k)); dites++; compter(); verifiee = true; juste = vus <= (longue ? 2 : n > 2 ? 1 : 0); if (juste) { sue = true; d.classList.add("sue"); ajuster(); bruit("bulle-2", 1.3); void H.dit("sue"); } });
  const cacher = () => { couper(); regardes = 0; verifiee = false; d.classList.remove("sue"); ajuster(); M.forEach((b, k) => { b.classList.remove("vu"); const g = f; if (calme) b.classList.add("cache"); else void g.pause(k * 0.05).then(() => b.classList.add("cache")).catch(() => {}); }); }, montrer = (k: number) => { M[k]?.classList.remove("cache"); };
  /** Un mot touché se dit seul ; caché, il se montre aussi : c'est une aide, on la compte sans la reprocher. */
  const toucher = (k: number) => { const cache = M[k].classList.contains("cache"); if (cache) { regardes++; montrer(k); M[k].classList.add("vu"); } const suivait = joue && ici === "repete"; couper(); const g = f; H.montre(null); if (!suivait) peindre(); void lis(g, k, k).then(async () => { if (g !== f) return; eteindre(); /* Il répétait : après ce mot, on reprend où l'on en était. */ if (suivait) { await g.pause(0.45); repeter(); } else peindre(); }).catch((x) => { if ((x instanceof SonFerme || x instanceof SonAbsent) && g === f) muet(!suivait, x instanceof SonAbsent); }); };
  // ───────── Les boutons : un seul est plein, c'est la suite conseillée ─────────
  const compter = () => { [...points.children].forEach((x, k) => x.classList.toggle("plein", k < rang)); dit.textContent = dites ? `${H.vous ? "Dite" : "Tu l'as dite"} ${dites} fois` : ""; };
  let barre: HTMLButtonElement | null = null; const etat = (tu: string, vous: string, duree = 0) => { if (!barre) return; barre.querySelector("span")!.textContent = H.vous ? vous : tu; barre.classList.toggle("moi", !!duree); barre.style.setProperty("--d", `${duree}s`); barre.classList.remove("remplit"); if (duree) { void barre.offsetWidth; barre.classList.add("remplit"); } };
  const bouton = (t: string, i: NomIcone, fort: boolean, a: () => void) => { const b = el("button", `choix ${fort ? "fort" : ""}`); b.type = "button"; b.innerHTML = icone(i); b.append(el("span", "", t)); b.addEventListener("click", () => { bruit("appui-1"); a(); }); actions.append(b); return b; };
  const partir = () => { if (clos) return; clos = true; couper(); ok({ dites, essaye, sue }); };
  /** Peut-on lui conseiller de passer à la suite ? */
  const pret = () => (o.parCoeur ? sue : repetee || sue || !!o.connue);
  const peindre = () => {
    (Object.keys(T) as Temps[]).forEach((k) => { T[k].setAttribute("aria-pressed", String(k === ici)); T[k].classList.toggle("fait", k === "ecoute" ? entendue > 0 : k === "repete" ? repetee : sue); }); actions.textContent = ""; barre = null; const autre = d.dataset.temps !== ici; d.dataset.temps = ici; let phrase: [string, string] | null = null;
    if (joue) { barre = bouton("", "pause", true, () => { couper(); peindre(); }); barre.classList.add("en-cours"); barre.setAttribute("aria-label", "Arrêter"); }
    else if (ici === "ecoute") { if (!entendue) { bouton("Écouter", "ecoute", true, ecouter); phrase = ["Touche pour écouter la parole.", "Touchez pour écouter la parole."]; } else { bouton("Encore", "encore", false, ecouter); bouton("Répéter", "repete", true, () => aller("repete")); phrase = ["Écoute-la encore, ou répète-la.", "Écoutez-la encore, ou répétez-la."]; } }
    else if (ici === "repete") {
      if (rang >= suite.length) { bouton("Encore", "encore", false, repeter); if (!o.parCoeur && o.connue) bouton(o.fin ?? "Continuer", "suite", true, partir); else bouton("Par cœur", "memoire", true, () => aller("memoire")); phrase = ["Encore une fois, ou par cœur ?", "Encore une fois, ou par cœur ?"]; }
      else { bouton(rang ? "Reprendre" : muette ? "Lire" : "Répéter", rang ? "joue" : "repete", true, repeter); phrase = muette ? ["Lis-la à voix haute.", "Lisez-la à voix haute."] : ["Écoute, puis répète à voix haute.", "Écoutez, puis répétez à voix haute."]; }
    }
    else if (!verifiee) { bouton("Vérifier", "ecoute", true, verifier); phrase = ["Dis-la à voix haute. Un mot t'échappe ? Touche-le.", "Dites-la à voix haute. Un mot vous échappe ? Touchez-le."]; }
    else if (juste) { bouton("Encore", "encore", false, () => aller("memoire")); bouton(o.fin ?? "Continuer", "suite", true, partir); phrase = ["Dite de mémoire.", "Dite de mémoire."]; }
    else { bouton(muette ? "Relire" : "Réécouter", muette ? "repete" : "ecoute", false, () => aller(muette ? "repete" : "ecoute")); bouton("Encore une fois", "encore", true, () => aller("memoire")); const x = regardes > 1 ? `${regardes} mots regardés.` : "Un mot regardé."; phrase = [`${x} On la refait ?`, `${x} Recommencer ?`]; }
    const plein = [...actions.children].some((b) => b.textContent === (o.fin ?? "Continuer")); sortie.classList.toggle("absent", plein || joue); sortie.classList.toggle("prete", pret() && !plein); H.consigne(phrase?.[0] ?? null, phrase?.[1] ?? null); if (autre) ajuster(); if (!joue) H.montre(() => actions.querySelector<HTMLElement>(".fort"), entendue || rang ? 5 : 2.6);
  };
  const aller = (k: Temps) => { couper(); M.forEach((_, j) => montrer(j)); M.forEach((b) => b.classList.remove("vu")); ici = k; if (k !== "memoire") d.classList.remove("sue"); if (k === "ecoute") ecouter(); else if (k === "repete") repeter(); else { cacher(); void H.dit("memoire"); peindre(); } };
  sortie.addEventListener("click", () => { bruit("appui-1"); partir(); }); compter(); if (o.interroge) { cacher(); void H.dit("memoire"); } peindre(); ajuster(); if (!o.connue && !o.interroge && !muette) void H.dit("ecoute");
  // L'écran s'éteint, un appel arrive : on s'arrête là, sans perdre sa place.
  e.ecoute(document, "visibilitychange", () => { if (document.hidden && joue) { couper(); peindre(); } });
  e.apres(() => { f.finir(); taille.disconnect(); d.remove(); }); return e.attend(p).then(async (r) => { H.montre(null); H.consigne(null); d.classList.add("part"); await e.pause(0.2); taille.disconnect(); d.remove(); return r; });
};

/** « Les paroles », sans les gestes : la liste, et ce que chacune est devenue. Rend celle que l'élève choisit. */
export const liste = (H: Pick<Hote, "e" | "mains">, noms: NomParole[], titre: string, etats: Record<string, "sue" | "renforcer">, plus: { t: string; sous: string; v: string }[] = []): Promise<NomParole | string> => {
  const { p, ok } = promesse<NomParole | string>(), d = el("section", "liste-i"), l = el("ul"); d.setAttribute("aria-label", titre); d.append(el("p", "", document.body.dataset.ton === "adulte" ? "Touchez une parole : écoutez-la, répétez-la, puis dites-la par cœur." : "Touche une parole : écoute-la, répète-la, puis dis-la par cœur."), l);
  noms.forEach((n) => { const P: Parole = PAROLES[n], b = el("button", "ligne-i"), li = el("li"); b.type = "button"; b.append(arabeEcrit(P.ar), el("span", "fr", enDeux(P.fr).join(" ")), el("span", "quand-i", P.quand)); const s = etats[n]; if (s) b.append(el("span", `etat-i ${s}`, s === "sue" ? "Acquis" : "À renforcer")); b.addEventListener("click", () => { bruit("appui-1"); ok(n); }); li.append(b); l.append(li); });
  plus.forEach((x) => { const b = el("button", "ligne-i"), li = el("li"); b.type = "button"; b.append(el("span", "fr", x.t), el("span", "quand-i", x.sous)); b.addEventListener("click", () => { bruit("appui-1"); ok(x.v); }); li.append(b); l.append(li); });
  H.mains.append(d); H.e.apres(() => d.remove()); return H.e.attend(p).then((x) => { d.remove(); return x; });
};
