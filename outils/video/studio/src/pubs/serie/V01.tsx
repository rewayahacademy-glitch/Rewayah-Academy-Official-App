/**
 * V01 · « Trop vieux pour apprendre le Coran ? » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V01.md).
 *
 * Tout en dessin (directeur, 20/12/2026 : « C'est bon, tu peux commencer la production » ; « utilise des illustrations
 * […] tout ce qui est écran doit être dans un Phone ou ordinateur […] Ajoute des icônes […] les gens ne vont pas lire trop
 * de texte »). Le savoir : le hadith des deux récompenses (Sahih Muslim 798), texte arabe de sunnah.com en Uthman Taha
 * Naskh. Les versets du livre ouvert sont ceux de l'application (Tanzil, migration 0013), en UthmanicHafs.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, Ligne, MARGE, Mobile, Ordinateur, Pastille, Plan, Pose, TitreVoix, valeur, libelle, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v01";

const LIGNES: Ligne[] = [
  { id: "b1", texte: "Trop vieux pour apprendre le Coran ?", sansSousTitre: true },
  { id: "b2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Écoutez bien.", apres: 0.1 },
  { id: "b3", texte: "Vous butez sur un mot. Vous recommencez.", sansSousTitre: true },
  { id: "b4", texte: "Et vous vous dites : c'est trop tard pour moi.", apres: 0.2 },
  { id: "b5", texte: "Le Prophète ﷺ a dit :", dit: "Le Prophète, paix et salut sur lui, a dit :", sansSousTitre: true },
  { id: "b6", texte: "Celui qui lit le Coran en butant, avec peine, a deux récompenses.", sansSousTitre: true, apres: 0.3 },
  { id: "b7", texte: "Deux. Votre peine compte.", sansSousTitre: true, apres: 0.2 },
  { id: "b8", texte: "Cherchez des adultes qui apprennent comme vous, en petite classe : on ose lire." },
  { id: "b9", texte: "Trois fois par semaine, avec le même enseignant : c'est ce qui fait avancer." },
  { id: "b10", texte: "Commencer tard, c'est quand même commencer.", sansSousTitre: true, apres: 0.2 },
  { id: "b11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M01 = creerMoteur(LIGNES, VOIX, 1.4);

// Al-Fatiha 1:2 à 1:4, texte Tanzil tel que l'application le charge (supabase/migrations/0013_corpus_coranique.sql).
const VERSETS = [["ٱلْحَمْدُ", "لِلَّهِ", "رَبِّ", "ٱلْعَٰلَمِينَ"], ["ٱلرَّحْمَٰنِ", "ٱلرَّحِيمِ"], ["مَٰلِكِ", "يَوْمِ", "ٱلدِّينِ"]];
// Sahih Muslim 798, sunnah.com : la seconde moitié du hadith.
const HADITH = "وَالَّذِي يَقْرَأُ الْقُرْآنَ وَيَتَتَعْتَعُ فِيهِ وَهُوَ عَلَيْهِ شَاقٌّ لَهُ أَجْرَانِ";

const PlanB1: Plan = ({ t, m }) => (
  <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: 1 - courbe((t - m.finPlan("b1")) / 0.2) }}>
    <TitreVoix t={Math.max(t, m.quand("b1", "Trop") + 0.01)} m={m} id="b1" a={2} taille={170} accent={["Trop", "vieux"]} />
    <TitreVoix t={t} m={m} id="b1" de={2} taille={84} style={{ marginTop: 18 }} />
  </div>
);

/** b2 : il se présente ; le logo, son nom. */
const PlanB2: Plan = ({ t, m }) => {
  const a = m.debutPlan("b2"), fin = m.finPlan("b2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("b2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** Le livre ouvert ; le lecteur avance mot à mot, bute, revient au début. */
const Livre: React.FC<{ t: number; m: Moteur01; ferme: number }> = ({ t, m, ferme }) => {
  const a = m.quand("b3", "Vous butez") - 0.2;
  const bute = m.quand("b3", "un mot");
  const recommence = m.quand("b3", "Vous recommencez");
  // Avancée en mots sur la première ligne : trois mots, il bute sur le quatrième, puis revient.
  const avance = t < recommence ? Math.min(3, Math.floor((t - a) / 0.35)) : Math.min(3, Math.floor((t - recommence - 0.3) / 0.3));
  const secoue = t > bute && t < recommence ? Math.sin(t * 40) * 6 : 0;
  const retour = courbe((t - recommence + 0.1) / 0.2) * (1 - courbe((t - recommence - 0.4) / 0.2));
  const page = (cote: 1 | -1, children: React.ReactNode) => (
    <div style={{ flex: 1, height: 560, backgroundColor: "#FBF7EE", borderRadius: cote > 0 ? "10px 30px 30px 10px" : "30px 10px 10px 30px", boxShadow: `inset ${cote * 30}px 0 40px ${rgba("#8B7A5A", 0.18)}`, padding: "50px 34px", boxSizing: "border-box", direction: "rtl", display: "flex", flexDirection: "column", gap: 34 }}>
      {children}
    </div>
  );
  return (
    <div style={{ position: "absolute", left: 90, right: 90, top: 300, display: "flex", gap: 6, transform: `perspective(1600px) rotateX(18deg) scaleX(${1 - ferme * 0.55})`, opacity: 1 - ferme }}>
      {page(-1, <div style={{ fontFamily: P.coran, fontSize: 46, color: rgba(C.encre, 0.25), lineHeight: 1.6 }}>{VERSETS[2].join(" ")}</div>)}
      {page(1, VERSETS.slice(0, 2).map((l, n) => (
        <div key={n} style={{ display: "flex", flexWrap: "wrap", gap: "0 14px", fontFamily: P.coran, fontSize: 64, lineHeight: 1.7, color: C.encre }}>
          {l.map((w, i) => {
            const lu = n === 0 && i < avance;
            const coince = n === 0 && i === 3 && t > bute - 0.1 && t < recommence;
            return (
              <span key={i} style={{ borderRadius: 12, padding: "0 6px", backgroundColor: coince ? rgba(C.lilas, 0.45) : lu ? rgba(C.lilas, 0.5) : "transparent", display: "inline-block", transform: coince ? `translateX(${secoue}px)` : undefined }}>{w}</span>
            );
          })}
        </div>
      )))}
      {/* Revenir au début : la flèche. */}
      <div style={{ position: "absolute", right: -20, top: 40, opacity: retour, transform: `scale(${0.6 + 0.4 * retour})` }}>
        <Pastille nom="historique" taille={110} fond={C.violet} couleur={C.blanc} />
      </div>
    </div>
  );
};
type Moteur01 = typeof M01;

const PlanB3: Plan = ({ t, m }) => (
  <>
    <div style={{ position: "absolute", inset: 0, ...vient(t, m.debutPlan("b3"), 0, m.finPlan("b4"), "bas") }}>
      <Livre t={t} m={m} ferme={courbe((t - m.quand("b4", "trop tard") + 0.3) / 0.4)} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 900, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: C.douxSombre, opacity: 1 - courbe((t - m.quand("b4", "trop tard") + 0.3) / 0.3) }}>Al-Fatiha · 1:2 à 1:4</div>
    </div>
    <PlanB4 t={t} m={m} />
  </>
);

/** b4 : la bulle de pensée « trop tard ? », un sablier. */
const PlanB4: Plan = ({ t, m }) => {
  const a = m.quand("b4", "trop tard") - 0.2, fin = m.finPlan("b4");
  return (
    <div style={{ position: "absolute", left: 0, right: 0, top: 380, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
      <div style={{ position: "relative", display: "flex", alignItems: "center", gap: 26, padding: "34px 50px", borderRadius: 80, backgroundColor: C.carte, boxShadow: `0 40px 90px ${rgba("#000000", 0.45)}` }}>
        <Icone nom="sablier" taille={84} couleur={C.violet} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 92, color: C.encre, letterSpacing: -2 }}>Trop tard ?</span>
        {[[40, 60], [20, 100]].map(([r, d], i) => <div key={i} style={{ position: "absolute", left: 120 - i * 40, bottom: -d, width: r, height: r, borderRadius: 99, backgroundColor: C.carte }} />)}
      </div>
    </div>
  );
};

/** b5-b6 : le hadith, l'arabe puis le sens, les deux récompenses en lavande. */
const PlanB5: Plan = ({ t, m }) => {
  const a = m.debutPlan("b5"), fin = m.finPlan("b6");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 420, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ display: "flex", alignItems: "center", gap: 20, ...vient(t, a) }}>
        <Pastille nom="livreOuvert" taille={96} />
        <TitreVoix t={t} m={m} id="b5" taille={64} />
      </div>
      <div style={{ marginTop: 50, fontFamily: P.arabe, fontSize: 64, lineHeight: 1.65, color: C.texteSombre, direction: "rtl", textAlign: "center", ...vient(t, m.DEBUT.b6 - 0.1, 0, Infinity, "loin") }}>{HADITH}</div>
      <div style={{ marginTop: 34 }}>
        <TitreVoix t={t} m={m} id="b6" taille={56} accent={["deux", "récompenses"]} style={{ textAlign: "center", lineHeight: 1.12 }} />
      </div>
      <div style={{ marginTop: 26, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 28, color: C.douxSombre, ...vient(t, m.quand("b6", "deux")) }}>Sahih Muslim 798 · sens en français</div>
    </div>
  );
};

/** b7 : « ×2 », énorme. */
const PlanB7: Plan = ({ t, m }) => {
  const a = m.quand("b7", "Deux") - 0.05, fin = m.finPlan("b7");
  return (
    <>
      <Gros t={t} a={a} fin={fin} taille={420} top={250} couleur={C.lilas}>×2</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 720, display: "flex", justifyContent: "center", gap: 40 }}>
        {[0, 1].map((i) => <div key={i} style={vient(t, a + 0.25 + i * 0.15, 0, fin, "loin")}><Pastille nom="coche" taille={130} fond={C.lilas} couleur={C.encre} /></div>)}
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 900, textAlign: "center" }}>
        <TitreVoix t={t} m={m} id="b7" de={1} taille={72} accent={["peine"]} />
      </div>
    </>
  );
};

/** b8 : la classe d'adultes en visio, dans l'ordinateur. */
const ELEVES = [{ l: "F", n: "Fatou", c: "#CDB6FA" }, { l: "K", n: "Karim", c: "#E6D8FD" }, { l: "A", n: "Aminata", c: "#B79BF0" }, { l: "V", n: "Vous", c: "#DCCAFD" }];
const PlanB8: Plan = ({ t, m }) => {
  const a = m.debutPlan("b8"), fin = m.finPlan("b8");
  const k = (t - m.quand("b8", "en petite")) ;
  return (
    <Ordinateur navigateur={false} style={vient(t, a, 0, fin, "bas")}>
      <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
        <Vignette lettre="B" nom="Sayyid Bilal" teinte={C.lilas} parle={m.parle(t) > 0 && k < 0} />
        {ELEVES.map((e, i) => (
          <div key={e.n} style={vient(t, a + 0.3 + i * 0.12)}>
            <Vignette lettre={e.l} nom={e.n} teinte={e.c} parle={i === 3 && k > 0} style={{ height: "100%" }} />
          </div>
        ))}
        <div style={{ borderRadius: 22, backgroundColor: rgba(C.violet, 0.35), display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 10, ...vient(t, m.quand("b8", "en petite") - 0.1) }}>
          <Icone nom="personne" taille={60} couleur={C.blanc} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 32, color: C.blanc }}>Petite classe</span>
        </div>
      </div>
    </Ordinateur>
  );
};

/** b9 : le même enseignant, trois séances, dans le téléphone. */
const PlanB9: Plan = ({ t, m }) => {
  const a = m.debutPlan("b9"), fin = m.finPlan("b9");
  const lp = courbe((t - m.quand("b9", "même enseignant") + 0.1) / 0.3);
  return (
    <Mobile onglet={1} style={vient(t, a, 0, fin, "droite")}>
      <div style={libelle}>Votre classe</div>
      <div style={{ display: "flex", alignItems: "center", gap: 22, marginTop: 24, padding: 16, borderRadius: 28, backgroundColor: rgba(C.lilasPale, lp), boxShadow: `inset 0 0 0 ${3 * lp}px ${rgba(C.lilas, lp)}` }}>
        <Avatar lettre="B" teinte="#CDB6FA" taille={84} />
        <div>
          <div style={valeur}>Sayyid Bilal</div>
          <div style={{ ...libelle, marginTop: 4 }}>Toujours le même</div>
        </div>
      </div>
      <div style={{ display: "flex", gap: 18, marginTop: 34 }}>
        {["Lun.", "Mer.", "Ven."].map((j, i) => {
          const on = t > m.quand("b9", "Trois") + i * 0.15;
          return (
            <div key={j} style={{ flex: 1, padding: "22px 0", borderRadius: 26, textAlign: "center", backgroundColor: on ? C.violet : C.creux }}>
              <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 40, color: on ? C.blanc : C.encre }}>{j}</div>
              <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: on ? C.lilas : C.doux, marginTop: 4 }}>19 h</div>
            </div>
          );
        })}
      </div>
    </Mobile>
  );
};

const PlanB10: Plan = ({ t, m }) => (
  <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 320, opacity: 1 - courbe((t - m.finPlan("b10")) / 0.2) }}>
    <TitreVoix t={t} m={m} id="b10" a={2} taille={110} />
    <TitreVoix t={t} m={m} id="b10" de={2} taille={110} accent={["commencer"]} style={{ marginTop: 10 }} />
  </div>
);

const PLANS: Record<string, Plan> = { b1: PlanB1, b2: PlanB2, b3: PlanB3, b5: PlanB5, b7: PlanB7, b8: PlanB8, b9: PlanB9, b10: PlanB10 };

const BOOK: { x: number; y: number } = { x: 560, y: 470 };
const POSES: Record<string, Pose> = {
  b1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["Coran", "etonne"]] },
  b2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["Écoutez", "complice"]], main: "salut", geste: [[0, 1]] },
  b3: { x: 870, y: 2080, taille: 880, sens: -1, visages: [[0, "reflexion"], ["recommencez", "gene"]], montre: [["butez", BOOK, 0.9]] },
  b4: { x: 860, y: 2080, taille: 880, sens: -1, visages: [[0, "gene"], ["trop tard", "reflexion"]], main: "menton", geste: [[0, 0], ["trop tard", 1]] },
  b5: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  b6: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  b7: { x: 540, y: 2120, taille: 1000, sens: 1, face: 1, visages: [[0, "enthousiaste"], ["peine", "sourire"]] },
  b8: { x: 870, y: 2080, taille: 900, sens: -1, visages: [[0, "sourire"]], montre: [["adultes", { x: 540, y: 520 }, 0.9], ["petite classe", { x: 850, y: 680 }, 1]] },
  b9: { x: 210, y: 2080, taille: 900, sens: 1, visages: [[0, "neutre"], ["même", "sourire"]], montre: [["Trois", { x: 540, y: 463 }, 0.95], ["même enseignant", { x: 408, y: 332 }, 1]] },
  b10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "neutre"], ["quand même", "complice"]] },
  b11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  b1: { s: [1.0, 1.06] }, b2: { s: [1.06, 1] }, b3: { s: [1, 1.05], r: [-0.5, 0.3] }, b4: { s: [1.04, 1] },
  b5: { s: [1, 1.04] }, b6: { s: [1.02, 1.06] }, b7: { s: [1.1, 1] }, b8: { s: [1, 1.04], y: [20, 0] }, b9: { s: [1.04, 1] }, b10: { s: [1, 1.06] }, b11: { s: [1, 1] },
};

export const V01: React.FC = () => (
  <Video m={M01} serie="v01" plans={PLANS} poses={POSES} cams={CAMS} etend={{ b3: "b4", b5: "b6" }}
    mention={(id) => (["b8", "b9"].includes(id) ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/toc.wav" a={m.quand("b3", "un mot")} volume={0.6} />
        <Son fichier="inscrire/toc.wav" a={m.quand("b7", "Deux") - 0.05} volume={0.7} />
        <Son fichier="inscrire/appui.wav" a={m.quand("b8", "en petite")} volume={0.6} />
      </>
    )} />
);
