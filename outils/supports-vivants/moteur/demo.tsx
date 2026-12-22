/**
 * L'élève et l'enseignant (directeur, 22/12/2026 : « quand le prof donne un devoir, ou que l'élève manque une leçon, ça doit bien communiquer ;
 * en un clic ou deux, il voit ce qu'il a raté et il travaille »). Le directeur joue les deux rôles ici, ou chaque rôle sur son appareil :
 *  - la dernière étape montrée devient l'arrêt de la classe ; l'enseignant confirme d'un toucher, et donne un devoir d'un autre ;
 *  - présent : « Réviser » ; absent, ou parti avant la fin : « Rattraper ce cours », depuis l'étape manquée ; un seul toucher pour commencer ;
 *  - ce que l'élève a fait, et ce qu'il doit renforcer, remonte aussitôt chez l'enseignant, qui sait par quoi commencer.
 */
import { render } from "preact";
import { useEffect, useRef, useState } from "preact/hooks";
import { LISTE, NomSupport, SUPPORTS } from "../supports";
import { direct, Tache, vierge } from "./direct";
import { Planche } from "./planche";
import type { Ton } from "./scene";
import type { Demande, Donnees, Retour } from "./support";

type Ouvrir = (s: NomSupport, ton: Ton, d: Demande, fini: (r: Retour) => void) => void;
type Role = "deux" | "prof" | "eleve";
const CLASSES: { v: Ton; t: string }[] = [{ v: "enfant", t: "Enfants" }, { v: "adolescent", t: "Adolescents" }, { v: "adulte", t: "Adultes" }];
const ACTES = ["En classe", "Fin du cours", "À la maison", "Cours suivant"], AGES: Record<Ton, [number, number, number]> = { enfant: [8, 9, 11], adolescent: [15, 16, 14], adulte: [34, 41, 27] };
const heure = () => { const h = new Date(); return `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`; }, suite = (a: number, b: number) => Array.from({ length: Math.max(1, b - a + 1) }, (_, k) => a + k);
const Coche = () => <svg viewBox="0 0 24 24" class="coche" aria-hidden="true"><path d="m5 12.5 4.6 4.6L19 7.6" /></svg>;
/** Les étapes d'une leçon ; en plein, celles qu'on fait. */
const Etapes = ({ M, de, a, seules, choisir }: { M: readonly string[]; de: number; a: number; seules?: number[]; choisir?: (i: number) => void }) => <span class="etapes" style={{ gridTemplateColumns: `repeat(${M.length}, minmax(0, 1fr))` }}>{M.map((n, i) => { const oui = seules ? seules.includes(i) : i >= de && i <= a; return choisir ? <button type="button" class={oui ? "oui" : ""} aria-pressed={i === a} aria-label={`Étape ${i + 1} : ${n}`} onClick={() => choisir(i)}>{i + 1}</button> : <i class={oui ? "oui" : ""} />; })}</span>;

/** Une planche vivante. Elle suit l'état partagé ; chez l'enseignant, elle y écrit ses gestes. */
const Tableau = ({ D, meneur }: { D: Donnees; meneur: boolean }) => {
  const h = useRef<HTMLDivElement>(null), P = useRef<Planche | null>(null), vu = useRef(direct.etat.geste.n), c = direct.etat, F = SUPPORTS[c.support];
  useEffect(() => { P.current = new Planche(h.current!, meneur, (cle) => { const g = direct.etat.geste; direct.changer({ geste: { n: g.n + 1, cle } }); }, F.planche(D, c.ton), F.decorPlanche); P.current.montrer(direct.etat.i); vu.current = direct.etat.geste.n; return () => { P.current?.fermer(); P.current = null; }; }, [c.support, c.ton]);
  useEffect(() => { P.current?.montrer(c.i); vu.current = direct.etat.geste.n; }, [c.i]);
  useEffect(() => direct.quand(() => { const g = direct.etat.geste; if (g.n > vu.current) { vu.current = g.n; P.current?.jouer(g.cle); } else vu.current = g.n; }), []);
  return <div class={`planche s-${c.support}`} ref={h} />;
};

type Eleve = { nom: string; age: number; la: string; titre: string; d: Demande; dit: string; marque: string };
const eleves = (M: readonly string[]): Eleve[] => {
  const { ton, arret } = direct.etat, a = AGES[ton], dep = Math.floor(arret / 2); return [
    { nom: "Awa", age: a[0], la: "présente", titre: "Réviser", d: { mode: "reviser", etapes: suite(0, arret) }, dit: "On l'interroge. On explique seulement si elle se trompe.", marque: "révisé" },
    { nom: "Bachir", age: a[1], la: "absent", titre: "Rattraper ce cours", d: { mode: "rattraper", etapes: suite(0, arret) }, dit: "On lui explique tout ce que la classe a vu, puis on l'interroge.", marque: "rattrapé" },
    { nom: "Mariam", age: a[2], la: dep ? `partie à l'étape ${dep + 1}` : "partie au début", titre: "Rattraper ce cours", d: { mode: "rattraper", etapes: suite(dep, arret) }, dit: dep ? `On commence à « ${M[dep]} », là où elle est partie.` : "Elle reprend tout : elle est partie au début.", marque: "rattrapé" },
  ];
};
const cle = (k: number, devoir: boolean) => `${k}${devoir ? "d" : ""}`;

/** Ce que voit l'élève en ouvrant l'application : ce qui l'attend, et un seul toucher pour commencer. */
const Carte = ({ x, k, ouvrir, M, large }: { x: Eleve; k: number; ouvrir: Ouvrir; M: readonly string[]; large?: boolean }) => {
  const c = direct.etat, fini = (devoir: boolean) => (r: Retour) => direct.changer({ fait: { ...direct.etat.fait, [cle(k, devoir)]: { h: heure(), renforcer: r.renforcer, quoi: r.quoi ?? null, buts: r.buts, sur: r.surButs } } }), va = (d: Demande, devoir: boolean) => ouvrir(c.support, c.ton, d, fini(devoir));
  const Ligne = ({ t, sous, d, devoir }: { t: string; sous: string; d: Demande; devoir: boolean }) => { const f = c.fait[cle(k, devoir)]; return <div class={`a-faire ${devoir ? "devoir" : ""}`}><div><b>{t}</b><span>{sous}</span>{!devoir && <Etapes M={M} de={0} a={0} seules={d.etapes} />}</div>{f ? <p class="fait"><Coche />Fait à {f.h}, envoyé. <button type="button" onClick={() => va(d, devoir)}>Refaire</button></p> : <button type="button" class="b fort" onClick={() => va(d, devoir)}>Commencer</button>}</div>; };
  return <article class={`eleve-carte ${large ? "large-c" : ""}`}><header><span class="rondi">{x.nom[0]}</span><b>{x.nom}, {x.age} ans</b><span>{x.la}</span></header>
    {c.relances[k] && !c.fait[cle(k, false)] && <p class="rappel">{c.ton === "adulte" ? "Votre enseignant vous le rappelle : le prochain cours approche." : "Ton enseignant te le rappelle : le prochain cours approche."}</p>}
    <Ligne t={x.titre} sous={x.dit} d={x.d} devoir={false} />
    {c.devoir && <Ligne t={`Travail à préparer : ${c.devoir.t.toLowerCase()}`} sous={c.ton === "adulte" ? "Donné par votre enseignant." : "Donné par ton enseignant."} d={{ mode: "devoir", etapes: c.devoir.etapes }} devoir />}
    {c.ton === "enfant" && x.age < 10 && <p class="parent">Un parent reste à côté.</p>}
  </article>;
};

const Demo = ({ D, ouvrir }: { D: Donnees; ouvrir: Ouvrir }) => {
  const [, dessine] = useState(0), haut = useRef<HTMLDivElement>(null), [role, setRole] = useState<Role>("deux"), [qui, setQui] = useState(1); useEffect(() => direct.quand(() => dessine((n) => n + 1)), []);
  const c = direct.etat, F = SUPPORTS[c.support], M = F.moments(c.ton, D), E = eleves(M), n = M.length, va = (acte: number) => { direct.changer({ acte }); requestAnimationFrame(() => haut.current?.scrollIntoView({ block: "nearest", behavior: "smooth" })); };
  const choisir = (s: NomSupport, t: Ton) => direct.changer({ ...vierge(s, SUPPORTS[s].tons.includes(t) ? t : "enfant") });
  const devoirs = [...F.devoirs.filter((d) => d.etapes.every((e) => e <= c.arret)).slice(0, 2), { t: `Refaire « ${M[Math.min(c.arret, n - 1)]} »`, etapes: [Math.min(c.arret, n - 1)] }];
  const hesite: Record<string, string[]> = {}, precis: Record<string, Set<string>> = {}; E.forEach((x, k) => [c.fait[cle(k, false)], c.fait[cle(k, true)]].forEach((f?: Tache) => f?.renforcer.forEach((r) => { if (!(hesite[r] ??= []).includes(x.nom)) hesite[r].push(x.nom); (f.quoi?.[r] ?? "").split(", ").forEach((q) => q && (precis[r] ??= new Set()).add(q)); }))); const pire = Object.entries(hesite).sort((a, b) => b[1].length - a[1].length)[0];
  const Appareil = <div class="appareil"><span>Cet appareil est</span><div role="group">{([["deux", "les deux"], ["prof", "l'enseignant"], ["eleve", "l'élève"]] as [Role, string][]).map(([v, t]) => <button type="button" aria-pressed={role === v} onClick={() => setRole(v)}>{t}</button>)}</div><span class={`direct ${direct.branche ? "oui" : ""}`}>{direct.branche ? "En direct : ouvrez cette page sur un autre téléphone, il suit." : "Sur cet appareil seulement."}</span></div>;

  if (role === "eleve") return <div class="demo" ref={haut}>{Appareil}
    {c.acte === 0 && <div class="acte"><p class="role">Le cours a lieu. L'élève voit ce que l'enseignant montre.</p><figure class="ecran seul"><div class="cadre"><Tableau D={D} meneur={false} /><div class="pied"><b>{M[c.i]}</b><span>étape {c.i + 1} sur {n}</span></div></div></figure></div>}
    {c.acte === 1 && <div class="acte"><p class="role">Le cours est fini. L'enseignant confirme où la classe s'est arrêtée.</p></div>}
    {c.acte > 1 && <div class="acte"><p class="role">Le soir, chez lui. Qui êtes-vous ?</p><div class="classes qui">{E.map((x, k) => <button type="button" aria-pressed={qui === k} onClick={() => setQui(k)}>{x.nom}</button>)}</div><Carte x={E[qui]} k={qui} ouvrir={ouvrir} M={M} large /></div>}
  </div>;

  return <div class="demo" ref={haut}>{Appareil}
    <div class="choix-s" role="group" aria-label="Le support">{LISTE.map((s) => <button type="button" aria-pressed={s.id === c.support} onClick={() => choisir(s.id, c.ton)}>{s.titre}</button>)}</div>
    <div class="classes" role="group" aria-label="La classe">{CLASSES.filter((x) => F.tons.includes(x.v)).map((x) => <button type="button" aria-pressed={x.v === c.ton} onClick={() => choisir(c.support, x.v)}>{x.t}</button>)}</div>
    <ol class="fil-actes">{ACTES.map((t, k) => <li class={k === c.acte ? "ici" : k < c.acte ? "vu" : ""}><button type="button" disabled={k > c.acte} onClick={() => va(k)}>{t}</button></li>)}</ol>
    {c.acte === 0 && <div class="acte cote">
      <p class="role">Vous êtes l'enseignant. Touchez la planche, avancez jusqu'où vous voulez.</p>
      <div class={`ecrans ${role === "prof" ? "un" : ""}`}>
        <figure class="ecran prof"><figcaption>Votre écran</figcaption><div class="cadre"><Tableau D={D} meneur /><div class="pied"><b>{M[c.i]}</b><span>étape {c.i + 1} sur {n}</span></div></div></figure>
        {role === "deux" && <figure class="ecran eleve"><figcaption>Chaque élève</figcaption><div class="cadre"><Tableau D={D} meneur={false} /></div></figure>}
      </div>
      <div class="conduite"><p class="aide">{F.aide(c.i)}</p>
        <div class="gestes"><button type="button" class="b rond" disabled={c.i === 0} aria-label="Étape précédente" onClick={() => direct.changer({ i: Math.max(0, c.i - 1) })}><svg viewBox="0 0 24 24"><path d="m14.5 5-7 7 7 7" /></svg></button><button type="button" class="b fort" disabled={c.i >= n - 1} onClick={() => { const i = Math.min(n - 1, c.i + 1); direct.changer({ i, loin: Math.max(c.loin, i) }); }}>Étape suivante</button><button type="button" class="b" onClick={() => { direct.changer({ arret: Math.max(c.loin, c.i), fait: {}, devoir: null, relances: {} }); va(1); }}>Terminer le cours</button></div>
        <p class="note-auto" aria-live="polite"><Coche />Noté tout seul : <b>{F.titre.toLowerCase()}, étape {c.i + 1}</b>.</p></div>
    </div>}
    {c.acte === 1 && <div class="acte cote">
      <p class="role">Le cours est fini. Deux touchers, et chaque élève sait quoi faire ce soir.</p>
      <div class="fiche"><h3>La classe s'est arrêtée ici</h3><Etapes M={M} de={0} a={c.arret} choisir={(arret) => direct.changer({ arret, devoir: null })} /><p class="nom-etape"><b>{M[c.arret]}</b> Pas tout à fait ? Touchez la bonne étape.</p>
        <ul class="eleves">{E.map((x) => <li><span class="rondi">{x.nom[0]}</span><b>{x.nom}</b><span>{x.la}</span></li>)}</ul>
        <h3 class="sous-h">Un travail à préparer ?</h3><div class="devoirs">{devoirs.map((d) => <button type="button" aria-pressed={c.devoir?.t === d.t} onClick={() => direct.changer({ devoir: c.devoir?.t === d.t ? null : d })}>{d.t}</button>)}</div>
        <button type="button" class="b fort plein" onClick={() => va(2)}>{c.devoir ? "Envoyer à la classe, avec ce travail" : "Envoyer à la classe"}</button></div>
      <p class="aide conduite">La présence est déjà connue : l'application voit qui entre, qui sort, et à quel moment. L'absent reçoit le cours entier, celui qui est parti reçoit la suite.</p>
    </div>}
    {c.acte === 2 && <div class="acte">
      <p class="role">{role === "prof" ? "Chez eux, chacun a reçu ceci. Leur travail apparaîtra au cours suivant." : "Le soir. Chacun ouvre l'application, et un seul toucher suffit."}</p>
      <div class="maison">{E.map((x, k) => <Carte x={x} k={k} ouvrir={ouvrir} M={M} />)}</div>
      <div class="gestes"><button type="button" class="b" onClick={() => va(3)}>Voir le cours suivant</button></div>
    </div>}
    {c.acte === 3 && <div class="acte cote">
      <p class="role">Au cours suivant, l'enseignant sait où reprendre, qui a travaillé, et par quoi commencer.</p>
      <div class="fiche"><h3>{c.arret < n - 1 ? "On reprend ici" : "Ce support est terminé"}</h3><Etapes M={M} de={c.arret < n - 1 ? c.arret + 1 : 0} a={c.arret < n - 1 ? c.arret + 1 : n - 1} /><p class="nom-etape"><b>{c.arret < n - 1 ? M[c.arret + 1] : "On révise, puis la suite du programme"}</b></p>
        {pire ? <p class="conseil">Commencez par <b class={/[ء-ي]/.test(pire[0]) ? "ar" : ""}>{pire[0]}</b> : {precis[pire[0]] ? `${[...precis[pire[0]]].slice(0, 2).join(", ")}. ` : ""}{pire[1].join(" et ")} {pire[1].length > 1 ? "hésitent" : "hésite"} encore.</p> : Object.keys(c.fait).length ? <p class="conseil">Personne ne bloque sur un point précis.</p> : null}
        <ul class="eleves">{E.map((x, k) => { const f = c.fait[cle(k, false)], dv = c.fait[cle(k, true)]; return <li><span class="rondi">{x.nom[0]}</span><span class="suivi"><b>{x.nom}</b>{f ? <span class="ok"><Coche />{x.marque} à {f.h}{f.sur > 0 ? `, ${f.buts} sur ${f.sur}` : ""}{f.renforcer.length ? <> · à renforcer : <em class={/[ء-ي]/.test(f.renforcer.join("")) ? "ar" : ""}>{f.renforcer.join(" ")}</em></> : null}</span> : <span>pas encore fait</span>}{c.devoir && <span class={dv ? "ok" : ""}>{dv ? <><Coche />travail fait à {dv.h}</> : "travail : pas encore"}</span>}</span>{!f && <button type="button" class="relance" disabled={!!c.relances[k]} onClick={() => direct.changer({ relances: { ...c.relances, [k]: true } })}>{c.relances[k] ? "Rappel envoyé" : "Rappeler"}</button>}</li>; })}</ul></div>
      <div class="gestes"><button type="button" class="b" onClick={() => va(2)}>Revenir chez les élèves</button><button type="button" class="b" onClick={() => direct.changer({ ...vierge(c.support, c.ton) })}>Recommencer</button></div>
    </div>}
  </div>;
};
export const poserDemo = (hote: HTMLElement, D: Donnees, ouvrir: Ouvrir) => render(<Demo D={D} ouvrir={ouvrir} />, hote);
