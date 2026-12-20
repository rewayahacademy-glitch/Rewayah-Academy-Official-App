/**
 * « Que voit un parent ? » : version verticale, entièrement dessinée en code (directeur, 20/12/2026 : « Tu crées
 * tout par du code. Sans les captures, sans les vidéos »). Ni capture, ni enregistrement d'écran, ni Praxis.
 *
 * Ce qui la distingue des versions précédentes (recherche du 20/12/2026, consignée dans
 * docs/current/marque/VIDEOS-PUBLICITAIRES-2026-12-19.md) :
 * - un seul fond, clair, du début à la fin ; une seule couleur d'accent, le violet ;
 * - les écrans de l'application refaits en grand, simplifiés à ce dont la voix parle (jamais un écran
 *   d'ordinateur entier rapetissé) ;
 * - une seule courbe de mouvement, un seul délai entre éléments, partout ;
 * - une phrase courte à l'écran, la même que la voix, au moment où elle la dit (pas de sous-titres en boîte) ;
 * - un présentateur unique, l'ustadh, toujours au même endroit, sous la zone de lecture ;
 * - une voix posée, grave, sans effet.
 *
 * Mise en page (1080 × 1920) : la phrase entre 300 et 560 ; l'écran recréé entre 600 et 1240 ; l'ustadh en
 * bas, dans les 35 % du bas où aucun texte n'est lu. Le découpage se calcule à partir de la durée de chaque
 * réplique (DUREES) : changer une voix, c'est changer un nombre.
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { Grain } from "../composants/Grain";
import { Icone } from "../composants/ecrans/Icone";
import { Ustadh } from "../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../marque/jetons";
import { s, Son } from "./commun";

// ---------- Le texte ----------
type Scene = "intro" | "profils" | "ouenest" | "enseignants" | "coran" | "fin";
type Ligne = { id: string; scene: Scene; texte: string; apres?: number };
const LIGNES: Ligne[] = [
  { id: "a1", scene: "intro", texte: "Rewayah Academy. L'école de Coran en ligne." },
  { id: "a2", scene: "intro", texte: "Que voit un parent, dans l'application ?", apres: 0.3 },
  { id: "b1", scene: "profils", texte: "Tous vos enfants, au même endroit." },
  { id: "b2", scene: "profils", texte: "Un geste, et vous passez de l'un à l'autre.", apres: 1.2 },
  { id: "c1", scene: "ouenest", texte: "Où en est votre enfant ?" },
  { id: "c2", scene: "ouenest", texte: "Son étape. Les sourates validées. La page où la classe s'est arrêtée.", apres: 1.0 },
  { id: "d1", scene: "enseignants", texte: "Vous voyez nos enseignants." },
  { id: "d2", scene: "enseignants", texte: "Leur pays, et les langues qu'ils parlent.", apres: 1.0 },
  { id: "e1", scene: "coran", texte: "Pendant le cours, l'enseignant ouvre le Coran." },
  { id: "e2", scene: "coran", texte: "La page s'affiche chez chaque élève.", apres: 1.4 },
  { id: "f1", scene: "fin", texte: "Rewayah Academy. Découvrez nos classes." },
];
/** Durée de chaque fichier de voix (public/audio/parent/<id>.wav), en secondes. */
export const DUREES: Record<string, number> = { a1: 3.2, a2: 2.9, b1: 2.6, b2: 3.0, c1: 1.9, c2: 5.2, d1: 2.0, d2: 2.9, e1: 3.2, e2: 2.6, f1: 3.0 };
const INTRO = 0.8;
const ECART = 0.45;

const DEBUT: Record<string, number> = {};
let curseur = INTRO;
for (const l of LIGNES) {
  DEBUT[l.id] = curseur;
  curseur += DUREES[l.id] + ECART + (l.apres ?? 0);
}
const T_TOTAL = curseur + 2.4;
export const DUREE_QUE_VOIT_UN_PARENT = s(T_TOTAL);

/** La seconde où un mot est prononcé, estimée à sa place dans la phrase. */
const quand = (id: string, mot: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  const i = l.texte.indexOf(mot);
  return DEBUT[id] + (DUREES[id] * Math.max(i, 0)) / l.texte.length;
};
const debutScene = (sc: Scene) => DEBUT[LIGNES.find((l) => l.scene === sc)!.id];
const SCENES: Scene[] = ["intro", "profils", "ouenest", "enseignants", "coran", "fin"];
const finScene = (sc: Scene) => {
  const i = SCENES.indexOf(sc);
  return i + 1 < SCENES.length ? debutScene(SCENES[i + 1]) - 0.15 : T_TOTAL + 1;
};

// ---------- Le mouvement : une seule courbe, un seul délai ----------
const DUREE_ENTREE = 0.6;
const PAS = 0.07;
/** Sortie rapide puis douce (cubique), la seule courbe de la vidéo. */
export const courbe = (v: number) => 1 - Math.pow(1 - borne(v), 3);
/** Entrée d'un élément à l'instant `a` (rang `i` dans sa cascade), sortie à `fin`. */
const apparition = (t: number, a: number, i = 0, fin = Infinity) => {
  const e = courbe((t - a - i * PAS) / DUREE_ENTREE);
  const so = courbe((t - fin) / 0.4);
  return { opacity: e * (1 - so), transform: `translateY(${(1 - e) * 48 - so * 36}px)` } as React.CSSProperties;
};

// ---------- Mise en page ----------
const W = FORMAT.largeur;
const MARGE = 80;
const ZONE_PHRASE = { haut: 300, bas: 580 };
const ZONE_ECRAN = { haut: 620, bas: 1240 };

export const carte: React.CSSProperties = {
  position: "absolute",
  left: MARGE,
  width: W - 2 * MARGE,
  backgroundColor: C.carte,
  borderRadius: 36,
  boxShadow: `0 1px 0 ${rgba(C.filet, 1)}, 0 30px 80px ${rgba(C.lavisTexte, 0.12)}, 0 8px 24px ${rgba(C.lavisTexte, 0.06)}`,
};
export const libelle: React.CSSProperties = { fontFamily: P.texte, fontSize: 26, fontWeight: 600, color: C.doux, letterSpacing: 0.4 };
export const valeur: React.CSSProperties = { fontFamily: P.titre, fontSize: 40, fontWeight: 600, color: C.encre, letterSpacing: -0.6 };

// ---------- La phrase à l'écran : la même que la voix, mot par mot ----------
const Phrase: React.FC<{ t: number }> = ({ t }) => {
  const l = [...LIGNES].reverse().find((x) => t >= DEBUT[x.id] - 0.1);
  if (!l || l.scene === "fin") return null;
  const suivante = LIGNES[LIGNES.indexOf(l) + 1];
  const fin = suivante ? DEBUT[suivante.id] - 0.18 : Infinity;
  const mots = l.texte.split(" ");
  const long = l.texte.length > 46;
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: ZONE_PHRASE.haut, height: ZONE_PHRASE.bas - ZONE_PHRASE.haut, display: "flex", alignItems: "flex-end" }}>
      <div style={{ fontFamily: P.titre, fontWeight: 600, fontSize: long ? 62 : 76, lineHeight: 1.08, letterSpacing: -1.6, color: C.encre }}>
        {mots.map((m, i) => {
          // Chaque mot arrive quand la voix le dit (estimé), avec la même courbe que tout le reste.
          const a = DEBUT[l.id] - 0.08 + (DUREES[l.id] * l.texte.indexOf(mots.slice(0, i).join(" ") + (i ? " " : ""))) / l.texte.length;
          const e = courbe((t - a) / 0.35);
          const so = courbe((t - fin) / 0.25);
          const accent = /Coran|enfants|enseignants|élève|parent/.test(m);
          return (
            <span key={i} style={{ display: "inline-block", marginRight: "0.24em", opacity: Math.max(0.12, e) * (1 - so), transform: `translateY(${(1 - e) * 18 - so * 14}px)`, color: accent ? C.violet : C.encre }}>
              {m}
            </span>
          );
        })}
      </div>
    </div>
  );
};

// ---------- Les écrans recréés ----------
const ENFANTS = [
  { initiale: "I", nom: "Ibrahim", classe: "Al-Fajr", enseignant: "Sayyid Moussa", teinte: "#CDB6FA" },
  { initiale: "M", nom: "Mariam", classe: "An-Nour", enseignant: "Sayyida Khadija", teinte: "#E6D8FD" },
  { initiale: "Y", nom: "Youssouf", classe: "Ar-Rayyan", enseignant: "Sayyid Amadou", teinte: "#B79BF0" },
];
export const Avatar: React.FC<{ lettre: string; teinte: string; taille: number; anneau?: number }> = ({ lettre, teinte, taille, anneau = 0 }) => (
  <div style={{ position: "relative", width: taille, height: taille }}>
    <div style={{ position: "absolute", inset: -10, borderRadius: 999, border: `5px solid ${C.violet}`, opacity: anneau, transform: `scale(${0.9 + 0.1 * anneau})` }} />
    <div style={{ width: taille, height: taille, borderRadius: 999, backgroundColor: teinte, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 600, fontSize: taille * 0.42, color: C.lavisTexte }}>{lettre}</div>
  </div>
);

const Profils: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("profils") - 0.2;
  const fin = finScene("profils");
  // Les gestes : Mariam, puis Youssouf, puis retour à Ibrahim, pendant « Un geste… ».
  const g1 = quand("b2", "Un geste") + 0.2;
  const choix = [{ t: 0, i: 0 }, { t: g1, i: 1 }, { t: g1 + 1.4, i: 2 }, { t: g1 + 2.8, i: 0 }];
  const actuel = [...choix].reverse().find((c) => t >= c.t)!;
  const precedent = choix[Math.max(0, choix.indexOf(actuel) - 1)];
  const k = courbe((t - actuel.t) / 0.45);
  const enfant = ENFANTS[actuel.i];
  const ancien = ENFANTS[precedent.i];
  const appuis = choix.slice(1).map((c) => c.t);
  return (
    <>
      <div style={{ ...carte, top: ZONE_ECRAN.haut, height: 300, ...apparition(t, a, 0, fin) }}>
        <div style={{ position: "absolute", left: 56, top: 44, ...libelle }}>Mes enfants</div>
        <div style={{ position: "absolute", left: 56, top: 104, display: "flex", gap: 54 }}>
          {ENFANTS.map((e, i) => {
            const actif = i === actuel.i ? k : i === precedent.i && precedent !== actuel ? 1 - k : 0;
            return (
              <div key={e.nom} style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 18, ...apparition(t, a, i + 1, fin) }}>
                <Avatar lettre={e.initiale} teinte={e.teinte} taille={112} anneau={actif} />
                <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 28, color: actif > 0.5 ? C.encre : C.doux }}>{e.nom}</div>
              </div>
            );
          })}
        </div>
        {/* Le doigt : un appui sur le profil choisi. */}
        {appuis.map((ta, n) => {
          const u = t - ta;
          if (u < -0.3 || u > 0.6) return null;
          const i = choix[n + 1].i;
          const cx = 56 + 56 + i * (112 + 54);
          const appui = u < 0 ? 1 + u / 0.3 : 1 - borne(u / 0.3);
          return <div key={n} style={{ position: "absolute", left: cx - 40, top: 104 + 56 - 40, width: 80, height: 80, borderRadius: 99, backgroundColor: rgba(C.violet, 0.16 * appui), border: `3px solid ${rgba(C.violet, 0.5 * appui)}`, transform: `scale(${1 + borne(u / 0.6) * 0.5})` }} />;
        })}
      </div>
      <div style={{ ...carte, top: ZONE_ECRAN.haut + 340, height: 260, ...apparition(t, a, 4, fin) }}>
        {[ancien, enfant].map((e, j) => {
          const v = j === 1 ? k : 1 - k;
          if (v <= 0.01 || (j === 0 && ancien === enfant)) return null;
          return (
            <div key={j} style={{ position: "absolute", inset: 0, padding: "48px 56px", opacity: v, transform: `translateX(${(1 - v) * (j === 1 ? 40 : -40)}px)` }}>
              <div style={{ display: "flex", alignItems: "center", gap: 28 }}>
                <Avatar lettre={e.initiale} teinte={e.teinte} taille={84} />
                <div>
                  <div style={{ ...valeur, fontSize: 46 }}>{e.nom}</div>
                  <div style={{ ...libelle, marginTop: 6 }}>Classe {e.classe} · {e.enseignant}</div>
                </div>
              </div>
              <div style={{ marginTop: 34, display: "flex", alignItems: "center", gap: 14, padding: "16px 22px", borderRadius: 18, backgroundColor: C.lilasPale, width: "fit-content" }}>
                <Icone nom="calendrier" taille={30} couleur={C.accent} />
                <span style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 26, color: C.lavisTexte }}>Prochain cours, cette semaine</span>
              </div>
            </div>
          );
        })}
      </div>
    </>
  );
};

const LIGNES_OU_EN_EST = [
  { icone: "chemin", titre: "Étape du programme", texte: "Les sourates courtes, d'Al-Masad à Az-Zalzalah", mot: "Son étape" },
  { icone: "coche", titre: "Sourates des bases validées", texte: "7 sur 17", mot: "Les sourates", barre: 7 / 17 },
  { icone: "livreOuvert", titre: "Où la classe s'est arrêtée", texte: "Page 602 du Mushaf", mot: "La page" },
] as const;

const OuEnEst: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("ouenest") - 0.2;
  const fin = finScene("ouenest");
  return (
    <div style={{ ...carte, top: ZONE_ECRAN.haut - 20, padding: "40px 44px", boxSizing: "border-box", ...apparition(t, a, 0, fin) }}>
      <div style={{ display: "flex", alignItems: "center", gap: 20, ...apparition(t, a, 1, fin) }}>
        <Avatar lettre="I" teinte={ENFANTS[0].teinte} taille={64} />
        <div style={{ ...valeur, fontSize: 38 }}>Où en est Ibrahim</div>
      </div>
      <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 12 }}>
        {LIGNES_OU_EN_EST.map((r, i) => {
          const am = quand("c2", r.mot);
          const allume = courbe((t - am + 0.1) / 0.4);
          const barre = "barre" in r ? courbe((t - am) / 1.2) * r.barre : 0;
          return (
            <div key={r.titre} style={{ position: "relative", borderRadius: 24, padding: "24px 28px", display: "flex", gap: 24, alignItems: "flex-start", backgroundColor: allume > 0 ? rgba(C.lilasPale, allume) : "transparent", boxShadow: `inset 0 0 0 ${3 * allume}px ${rgba(C.lavande, allume)}`, ...apparition(t, a, i + 2, fin) }}>
              <div style={{ width: 60, height: 60, borderRadius: 18, backgroundColor: allume > 0.5 ? C.violet : C.creux, display: "flex", alignItems: "center", justifyContent: "center", flexShrink: 0 }}>
                <Icone nom={r.icone} taille={32} couleur={allume > 0.5 ? C.blanc : C.lavisTexte} />
              </div>
              <div style={{ flex: 1 }}>
                <div style={libelle}>{r.titre}</div>
                <div style={{ ...valeur, fontSize: 34, marginTop: 6 }}>{r.texte}</div>
                {"barre" in r && (
                  <div style={{ marginTop: 14, height: 14, borderRadius: 7, backgroundColor: C.creux, overflow: "hidden" }}>
                    <div style={{ width: `${barre * 100}%`, height: "100%", borderRadius: 7, backgroundColor: C.violet }} />
                  </div>
                )}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
};

const ENSEIGNANTS = [
  { initiale: "M", nom: "Moussa K.", pays: "Sénégal", drapeau: "sn", langues: ["Arabe", "Français", "Wolof"] },
  { initiale: "K", nom: "Khadija B.", pays: "Maroc", drapeau: "ma", langues: ["Arabe", "Français"] },
  { initiale: "H", nom: "Hawa C.", pays: "Guinée", drapeau: "gn", langues: ["Français", "Poular", "Arabe"] },
  { initiale: "M", nom: "Mahmoud A.", pays: "Égypte", drapeau: "eg", langues: ["Arabe", "Anglais"] },
  { initiale: "Z", nom: "Zainab B.", pays: "Nigéria", drapeau: "ng", langues: ["Anglais", "Haoussa", "Arabe"] },
];

const Enseignants: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("enseignants") - 0.2;
  const fin = finScene("enseignants");
  const aPays = quand("d2", "Leur pays");
  const aLangues = quand("d2", "les langues");
  const pays = courbe((t - aPays) / 0.4);
  const langues = courbe((t - aLangues) / 0.4);
  return (
    <div style={{ ...carte, top: ZONE_ECRAN.haut, height: 600, padding: "40px 44px", boxSizing: "border-box", ...apparition(t, a, 0, fin) }}>
      <div style={{ ...valeur, fontSize: 38, ...apparition(t, a, 1, fin) }}>Nos enseignants</div>
      <div style={{ marginTop: 22, display: "flex", flexDirection: "column" }}>
        {ENSEIGNANTS.map((e, i) => (
          <div key={e.nom} style={{ display: "flex", alignItems: "center", gap: 20, height: 94, borderTop: i ? `2px solid ${C.filet}` : "none", ...apparition(t, a, i + 2, fin) }}>
            <Avatar lettre={e.initiale} teinte={C.lilasPale} taille={56} />
            <div style={{ width: 210, fontFamily: P.texte, fontWeight: 700, fontSize: 28, color: C.encre }}>{e.nom}</div>
            <div style={{ width: 190, display: "flex", alignItems: "center", gap: 12, padding: "8px 12px", borderRadius: 14, backgroundColor: rgba(C.lilasPale, pays), boxShadow: `inset 0 0 0 ${2 * pays}px ${rgba(C.lavande, pays)}` }}>
              <Img src={staticFile(`drapeaux/${e.drapeau}.png`)} style={{ width: 34, height: 25, borderRadius: 4 }} />
              <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 25, color: C.encre }}>{e.pays}</span>
            </div>
            <div style={{ flex: 1, display: "flex", gap: 8, flexWrap: "nowrap" }}>
              {e.langues.map((l, j) => {
                const v = courbe((t - aLangues - j * PAS - i * 0.04) / 0.4);
                return (
                  <span key={l} style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 21, padding: "7px 12px", borderRadius: 999, color: langues > 0.5 ? C.lavisTexte : C.doux, backgroundColor: rgba(C.lilas, 0.25 + 0.75 * v), transform: `scale(${1 + 0.06 * Math.sin(Math.PI * v)})` }}>{l}</span>
                );
              })}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
};

// La sourate Quraysh, page 602 du Mushaf, recopiée telle quelle du texte de Tanzil (Uthmani 1.1, CC BY 3.0),
// celui que lit l'application (livre « tanzil », page 602). Jamais retapée à la main.
const BASMALA = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ";
const QURAYSH = ["لِإِيلَٰفِ قُرَيْشٍ", "إِۦلَٰفِهِمْ رِحْلَةَ ٱلشِّتَآءِ وَٱلصَّيْفِ", "فَلْيَعْبُدُوا۟ رَبَّ هَٰذَا ٱلْبَيْتِ", "ٱلَّذِىٓ أَطْعَمَهُم مِّن جُوعٍ وَءَامَنَهُم مِّنْ خَوْفٍۭ"];
const CHIFFRES = ["١", "٢", "٣", "٤"];

export const PageMushaf: React.FC<{ echelle: number; v: number }> = ({ echelle, v }) => (
  <div style={{ position: "absolute", inset: 0, backgroundColor: "#FFFFFF", opacity: v, display: "flex", flexDirection: "column", alignItems: "center", padding: `${28 * echelle}px ${22 * echelle}px`, boxSizing: "border-box", gap: 14 * echelle }}>
    <div style={{ width: "100%", padding: `${8 * echelle}px 0`, borderRadius: 10 * echelle, backgroundColor: C.lilasPale, boxShadow: `inset 0 0 0 ${2 * echelle}px ${C.lavande}`, textAlign: "center", fontFamily: P.arabe, fontSize: 30 * echelle, color: C.lavisTexte, direction: "rtl" }}>سُورَةُ قُرَيْشٍ</div>
    <div style={{ fontFamily: P.arabe, fontSize: 30 * echelle, color: C.encre, direction: "rtl" }}>{BASMALA}</div>
    <div style={{ fontFamily: P.arabe, fontSize: 32 * echelle, lineHeight: 2.0, color: C.encre, direction: "rtl", textAlign: "center" }}>
      {QURAYSH.map((a, i) => (
        <span key={i}>{a} <span style={{ color: C.violet }}>﴿{CHIFFRES[i]}﴾</span> </span>
      ))}
    </div>
  </div>
);

const Appareil: React.FC<{ left: number; top: number; l: number; h: number; rayon: number; titre: string; v: number; echelle: number; style?: React.CSSProperties }> = ({ left, top, l, h, rayon, titre, v, echelle, style }) => (
  <div style={{ position: "absolute", left, top, width: l, height: h, borderRadius: rayon, backgroundColor: "#15121F", padding: 12, boxSizing: "border-box", boxShadow: `0 40px 90px ${rgba(C.lavisTexte, 0.22)}`, ...style }}>
    <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: rayon - 10, overflow: "hidden", backgroundColor: C.toile }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: 0, height: 64 * echelle, display: "flex", alignItems: "center", padding: `0 ${22 * echelle}px`, gap: 10, borderBottom: `2px solid ${C.filet}`, backgroundColor: C.carte }}>
        <div style={{ width: 12 * echelle, height: 12 * echelle, borderRadius: 99, backgroundColor: C.corail }} />
        <span style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 22 * echelle, color: C.encre }}>{titre}</span>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 64 * echelle, bottom: 0 }}>
        <div style={{ position: "absolute", inset: 0, display: "flex", alignItems: "center", justifyContent: "center", opacity: 1 - v }}>
          <span style={{ fontFamily: P.texte, fontSize: 22 * echelle, color: C.doux }}>En attente de la page…</span>
        </div>
        <PageMushaf echelle={echelle} v={v} />
      </div>
    </div>
  </div>
);

const Coran: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("coran") - 0.2;
  const fin = finScene("coran");
  const ouvre = quand("e1", "ouvre le Coran");
  const chezEleve = quand("e2", "s'affiche") ;
  const vProf = courbe((t - ouvre) / 0.5);
  const vEleve = courbe((t - chezEleve) / 0.5);
  // Le fil entre les deux écrans : une onde part de la tablette vers le téléphone.
  const onde = borne((t - chezEleve + 0.6) / 0.6);
  return (
    <div style={{ position: "absolute", inset: 0, ...apparition(t, a, 0, fin) }}>
      <Appareil left={MARGE} top={ZONE_ECRAN.haut - 10} l={640} h={500} rayon={34} titre="Classe Al-Fajr · l'enseignant" v={vProf} echelle={1} />
      <Appareil left={W - MARGE - 290} top={ZONE_ECRAN.haut + 90} l={290} h={520} rayon={44} titre="Ibrahim" v={vEleve} echelle={0.62} style={apparition(t, a, 2, fin)} />
      {onde > 0 && onde < 1 && (
        <div style={{ position: "absolute", left: MARGE + 560, top: ZONE_ECRAN.haut + 330, width: 160, height: 8, borderRadius: 4, background: `linear-gradient(90deg, transparent ${onde * 100 - 40}%, ${C.violet} ${onde * 100}%, transparent ${onde * 100 + 10}%)` }} />
      )}
    </div>
  );
};

const Fin: React.FC<{ t: number }> = ({ t }) => {
  const a = DEBUT.f1 - 0.3;
  return (
    <div style={{ position: "absolute", left: 0, right: 0, top: 360, display: "flex", flexDirection: "column", alignItems: "center", gap: 30 }}>
      <Img src={staticFile("logo/logo-vertical-violet.svg")} style={{ height: 300, ...apparition(t, a, 0) }} />
      <div style={{ fontFamily: P.titre, fontWeight: 600, fontSize: 76, letterSpacing: -1.6, color: C.encre, ...apparition(t, a, 2) }}>Découvrez nos classes</div>
      <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: C.violet, ...apparition(t, a, 3) }}>rewayahacademy.com</div>
    </div>
  );
};

/** Ce qui est dit de l'image : écrans de démonstration, voix de synthèse. */
const Mentions: React.FC<{ t: number }> = ({ t }) => {
  const demo = t > debutScene("profils") && t < finScene("coran");
  return (
    <div style={{ position: "absolute", left: 0, right: 0, top: ZONE_ECRAN.bas + 14, textAlign: "center", fontFamily: P.texte, fontSize: 22, fontWeight: 600, color: rgba(C.doux, 0.8), opacity: demo ? 1 : t > DEBUT.f1 ? 1 : 0 }}>
      {t > DEBUT.f1 ? "Voix de synthèse créée avec l'IA" : "Écrans de démonstration · prénoms fictifs"}
    </div>
  );
};

// ---------- La vidéo ----------
export const QueVoitUnParent: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  const parle = LIGNES.some((l) => t >= DEBUT[l.id] && t < DEBUT[l.id] + DUREES[l.id]) ? 1 : 0;
  const scene = [...SCENES].reverse().find((sc) => t >= debutScene(sc) - 0.2) ?? "intro";
  // L'ustadh : grand au début et à la fin, plus petit et sur le côté pendant les écrans.
  const grand = scene === "intro" || scene === "fin";
  const kT = courbe((t - (grand ? (scene === "fin" ? DEBUT.f1 - 0.4 : 0) : debutScene("profils") - 0.4)) / 0.9);
  const taille = grand ? 760 + (1 - kT) * (scene === "fin" ? -300 : 0) : 760 - 300 * kT;
  const x = grand ? (scene === "fin" ? 160 + kT * 380 : 540) : 540 - 360 * kT;
  const entree = courbe((t - 0.1) / 0.9);
  const geste = scene === "intro" ? courbe((t - DEBUT.a2) / 0.6) : grand ? 0 : 0.9;
  return (
    <AbsoluteFill style={{ backgroundColor: C.toile, overflow: "hidden" }}>
      {/* Un seul fond : la toile claire de l'application, une lumière lilas très douce en haut à droite. */}
      <div style={{ position: "absolute", right: -380, top: -420, width: 1300, height: 1300, borderRadius: "50%", background: `radial-gradient(circle, ${rgba(C.lilas, 0.55)}, transparent 65%)` }} />
      <div style={{ position: "absolute", left: -420, bottom: -300, width: 1200, height: 1000, borderRadius: "50%", background: `radial-gradient(circle, ${rgba(C.lilasPale, 0.9)}, transparent 65%)` }} />
      {t < finScene("intro") && (
        <div style={{ position: "absolute", left: MARGE, top: 240, ...libelle, color: C.violet, fontSize: 28, letterSpacing: 3, textTransform: "uppercase", ...apparition(t, 0.3, 0, finScene("intro")) }}>Rewayah Academy</div>
      )}
      {t < finScene("intro") + 0.5 && (
        <div style={{ position: "absolute", left: 0, right: 0, top: ZONE_ECRAN.haut + 40, display: "flex", justifyContent: "center", ...apparition(t, 0.5, 0, finScene("intro")) }}>
          <div style={{ position: "relative", width: 340, height: 340, display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div style={{ position: "absolute", inset: -60, borderRadius: 999, background: `radial-gradient(circle, ${rgba(C.lilas, 0.7)}, transparent 70%)`, transform: `scale(${1 + 0.03 * Math.sin(t * 1.4)})` }} />
            <Img src={staticFile("logo/symbole-violet.svg")} style={{ position: "relative", width: 250 }} />
          </div>
        </div>
      )}
      <Phrase t={t} />
      {t > debutScene("profils") - 0.4 && t < finScene("profils") + 0.5 && <Profils t={t} />}
      {t > debutScene("ouenest") - 0.4 && t < finScene("ouenest") + 0.5 && <OuEnEst t={t} />}
      {t > debutScene("enseignants") - 0.4 && t < finScene("enseignants") + 0.5 && <Enseignants t={t} />}
      {t > debutScene("coran") - 0.4 && t < finScene("coran") + 0.5 && <Coran t={t} />}
      {t > DEBUT.f1 - 0.4 && <Fin t={t} />}
      <Mentions t={t} />
      <div style={{ position: "absolute", inset: 0, opacity: entree, transform: `translateY(${(1 - entree) * 60}px)` }}>
        <Ustadh x={x} y={1920 + 10} taille={taille} temps={t} parle={parle} geste={geste} regard={grand ? 0 : 0.6} />
      </div>
      <Grain force={0.04} />
      {LIGNES.map((l) => (
        <Son key={l.id} fichier={`parent/${l.id}.wav`} a={DEBUT[l.id]} />
      ))}
    </AbsoluteFill>
  );
};
