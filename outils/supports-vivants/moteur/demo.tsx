/**
 * « Du cours à la maison » : la démonstration que le directeur joue lui-même. Il est l'enseignant (il montre, il avance, il termine), puis
 * l'élève chez lui (la leçon s'ouvre à l'endroit exact), puis l'enseignant au cours suivant. Rien n'est enregistré nulle part : c'est un exemple.
 *
 * Ce qu'elle montre, règle par règle (docs/current/pedagogie : CHARTE partie 5, SCENARIOS-ELEVES partie 4, REGLAGES) :
 *  - la dernière étape montrée devient l'arrêt de la classe ; l'enseignant confirme, ou corrige d'un toucher ;
 *  - présent : « Réviser » ; absent, ou parti avant la fin : « Rattraper ce cours », depuis l'étape qu'il a manquée ;
 *  - le ton vient de l'âge ; avant 10 ans, un parent le fait avec l'enfant ;
 *  - au cours suivant, l'enseignant voit une marque discrète et reprend juste après l'arrêt.
 */
import { render } from "preact";
import { useEffect, useRef, useState } from "preact/hooks";
import { Demande, MOMENTS } from "./lecon";
import { AIDES, Planche } from "./planche";
import { Ton } from "./scene";

type Ouvrir = (ton: Ton, d: Demande, fini: () => void) => void;
const CLASSES: { v: Ton; t: string }[] = [{ v: "enfant", t: "Enfants" }, { v: "adolescent", t: "Adolescents" }, { v: "adulte", t: "Adultes" }];
const ACTES = ["En classe", "Fin du cours", "À la maison", "Cours suivant"];
const AGES: Record<Ton, [number, number, number]> = { enfant: [8, 9, 11], adolescent: [15, 16, 14], adulte: [34, 41, 27] };
const heure = () => { const h = new Date(); return `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`; };
const Coche = () => <svg viewBox="0 0 24 24" class="coche" aria-hidden="true"><path d="m5 12.5 4.6 4.6L19 7.6" /></svg>;
/** Les huit étapes d'une leçon ; en plein, celles qu'on fait. */
const Etapes = ({ de, a, choisir }: { de: number; a: number; choisir?: (i: number) => void }) => <span class={`etapes ${choisir ? "agit" : ""}`}>{MOMENTS.map((n, i) => choisir ? <button type="button" class={i >= de && i <= a ? "oui" : ""} aria-pressed={i === a} aria-label={`Étape ${i + 1} : ${n}`} onClick={() => choisir(i)}>{i + 1}</button> : <i class={i >= de && i <= a ? "oui" : ""} />)}</span>;

const Classe = ({ i, mot, avance, recule, finit }: { i: number; mot: string; avance: () => void; recule: () => void; finit: () => void }) => {
  const prof = useRef<HTMLDivElement>(null), eleve = useRef<HTMLDivElement>(null), P = useRef<Planche[]>([]);
  useEffect(() => { const agir = (c: string) => P.current.forEach((p) => p.jouer(c)); P.current = [new Planche(prof.current!, true, agir, mot), new Planche(eleve.current!, false, agir, mot)]; return () => { P.current.forEach((p) => p.fermer()); P.current = []; }; }, []);
  useEffect(() => { P.current.forEach((p) => p.montrer(i)); }, [i]);
  return <div class="acte cote">
    <p class="role">Vous êtes l'enseignant. Avancez jusqu'où vous voulez.</p>
    <div class="ecrans">
      <figure class="ecran prof"><figcaption>Votre écran</figcaption><div class="cadre"><div class="planche" ref={prof} /><div class="pied"><b>{MOMENTS[i]}</b><span>étape {i + 1} sur 8</span></div></div></figure>
      <figure class="ecran eleve"><figcaption>Chaque élève</figcaption><div class="cadre"><div class="planche" ref={eleve} /></div></figure>
    </div>
    <div class="conduite"><p class="aide">{AIDES[i]}</p>
    <div class="gestes"><button type="button" class="b rond" disabled={i === 0} aria-label="Étape précédente" onClick={recule}><svg viewBox="0 0 24 24"><path d="m14.5 5-7 7 7 7" /></svg></button><button type="button" class="b fort" disabled={i === 7} onClick={avance}>Étape suivante</button><button type="button" class="b" onClick={finit}>Terminer le cours</button></div>
    <p class="note-auto" aria-live="polite"><Coche />L'application a noté toute seule : <b>leçon 2, étape {i + 1}</b>.</p></div>
  </div>;
};

export const Demo = ({ ouvrir, mot }: { ouvrir: Ouvrir; mot: string }) => {
  const [ton, setTon] = useState<Ton>("enfant"), [acte, setActe] = useState(0), [i, setI] = useState(0), [loin, setLoin] = useState(0), [arret, setArret] = useState(0), [fait, setFait] = useState<Record<number, string>>({}), haut = useRef<HTMLDivElement>(null);
  const va = (n: number) => { setActe(n); requestAnimationFrame(() => haut.current?.scrollIntoView({ block: "nearest", behavior: "smooth" })); };
  const classe = (v: Ton) => { setTon(v); setFait({}); };
  const depart = Math.floor(arret / 2), ages = AGES[ton], sg = ton === "enfant";
  const E = [
    { nom: "Awa", age: ages[0], la: "présente", titre: "Réviser", d: { mode: "reviser", etapes: suite(0, arret) } as Demande, dit: "On l'interroge d'abord. On explique seulement si elle se trompe.", marque: "a révisé" },
    { nom: "Bachir", age: ages[1], la: "absent", titre: "Rattraper ce cours", d: { mode: "rattraper", etapes: suite(0, arret) } as Demande, dit: "On lui explique tout ce que la classe a vu, puis on l'interroge.", marque: "a rattrapé" },
    { nom: "Mariam", age: ages[2], la: depart ? `partie à l'étape ${depart + 1}` : "partie au début", titre: "Rattraper ce cours", d: { mode: "rattraper", etapes: suite(depart, arret) } as Demande, dit: depart ? `On commence à l'étape ${depart + 1}, là où elle est partie.` : "Elle reprend tout : elle est partie au début.", marque: "a rattrapé" },
  ];
  return <div class="demo" ref={haut}>
    <div class="classes" role="group" aria-label="La classe">{CLASSES.map((c) => <button type="button" aria-pressed={c.v === ton} onClick={() => classe(c.v)}>{c.t}</button>)}</div>
    <p class="classe-dit">{acte < 2 ? "La planche est la même pour toutes les classes. C'est à la maison que le ton change." : ton === "enfant" ? "Le ton enfant : une histoire, un jeu." : ton === "adolescent" ? "Le ton adolescent : un défi." : "Le ton adulte : droit au but, relié à la prière."}</p>
    <ol class="fil-actes">{ACTES.map((t, k) => <li class={k === acte ? "ici" : k < acte ? "vu" : ""}><button type="button" disabled={k > acte} onClick={() => va(k)}>{t}</button></li>)}</ol>
    {acte === 0 && <Classe i={i} mot={mot} avance={() => { const n = Math.min(7, i + 1); setI(n); setLoin(Math.max(loin, n)); }} recule={() => setI(Math.max(0, i - 1))} finit={() => { setArret(Math.max(loin, i)); setFait({}); va(1); }} />}
    {acte === 1 && <div class="acte cote">
      <p class="role">Le cours est fini. L'enseignant voit ceci. Rien à remplir.</p>
      <div class="fiche"><h3>La classe s'est arrêtée ici</h3><Etapes de={0} a={arret} choisir={setArret} /><p class="nom-etape"><b>{MOMENTS[arret]}</b> Pas tout à fait ? Touchez la bonne étape.</p>
        <ul class="eleves">{E.map((x) => <li><span class="rondi">{x.nom[0]}</span><b>{x.nom}</b><span>{x.la}</span></li>)}</ul>
        <button type="button" class="b fort plein" onClick={() => va(2)}>C'est ça</button></div>
      <p class="aide conduite">La présence est déjà connue : l'application voit qui entre, qui sort, et à quel moment.</p>
    </div>}
    {acte === 2 && <div class="acte">
      <p class="role">Le soir. Trois élèves ouvrent l'application, chacun trouve autre chose.</p>
      <div class="maison">{E.map((x, k) => <article class="eleve-carte"><header><span class="rondi">{x.nom[0]}</span><b>{x.nom}, {x.age} ans</b><span>{x.la}</span></header><h3>{x.titre}</h3><Etapes de={x.d.etapes[0]} a={x.d.etapes[x.d.etapes.length - 1]} /><p>{x.dit}{sg && x.age < 10 ? " Un parent reste à côté." : ""}</p>{fait[k] ? <p class="fait"><Coche />{x.nom} {x.marque} à {fait[k]}. <button type="button" onClick={() => ouvrir(ton, x.d, () => setFait((f) => ({ ...f, [k]: heure() })))}>Refaire</button></p> : <button type="button" class="b fort plein" onClick={() => ouvrir(ton, x.d, () => setFait((f) => ({ ...f, [k]: heure() })))}>Ouvrir sa leçon</button>}</article>)}</div>
      <div class="gestes"><button type="button" class="b" onClick={() => va(3)}>Voir le cours suivant</button></div>
    </div>}
    {acte === 3 && <div class="acte cote">
      <p class="role">Au cours suivant, l'enseignant sait où reprendre, et qui a travaillé.</p>
      <div class="fiche"><h3>{arret < 7 ? "On reprend ici" : "Leçon 2 terminée"}</h3><Etapes de={arret < 7 ? arret + 1 : 0} a={arret < 7 ? arret + 1 : 7} /><p class="nom-etape"><b>{arret < 7 ? MOMENTS[arret + 1] : "On révise les leçons 1 et 2"}</b> {arret < 7 ? `étape ${arret + 2} de la leçon 2` : "puis la leçon 3, comme le prévoit le programme"}</p>
        <ul class="eleves">{E.map((x, k) => <li><span class="rondi">{x.nom[0]}</span><b>{x.nom}</b>{fait[k] ? <span class="ok"><Coche />{x.marque}</span> : <span>pas encore fait</span>}</li>)}</ul></div>
      <div class="gestes"><button type="button" class="b" onClick={() => { setI(0); setLoin(0); setArret(0); setFait({}); va(0); }}>Recommencer</button></div>
    </div>}
  </div>;
};
const suite = (a: number, b: number) => Array.from({ length: Math.max(1, b - a + 1) }, (_, k) => a + k);
export const poserDemo = (hote: HTMLElement, ouvrir: Ouvrir, mot: string) => render(<Demo ouvrir={ouvrir} mot={mot} />, hote);
