/**
 * V02 · « Prononcez-vous bien ces lettres ? » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V02.md).
 *
 * Le savoir : d'où sortent quatre lettres de la Fatiha (règle du programme « Le point de sortie des lettres »), montré sur
 * une tête de profil dessinée. Aucun son de lettre : la voix de synthèse ne prononce jamais l'arabe. Les mots sont ceux
 * de l'application (Tanzil, migration 0013), en UthmanicHafs ; les lettres seules en Uthman Taha Naskh.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { Lieu, LIEUX, TeteProfil } from "../../composants/TeteProfil";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, Ligne, MARGE, Ordinateur, Pastille, Plan, Pose, TitreVoix, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v02";

const LIGNES: Ligne[] = [
  { id: "c1", texte: "Vous lisez le Coran. Mais prononcez-vous bien ces lettres ?", sansSousTitre: true },
  { id: "c2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Faisons le test.", apres: 0.1 },
  { id: "c3", texte: "Vous récitez la Fatiha au moins 17 fois par jour.", dit: "Vous récitez la Fatiha au moins dix-sept fois par jour.", sansSousTitre: true },
  { id: "c4", texte: "Dans les prières obligatoires. Chaque lettre compte.", apres: 0.2 },
  { id: "c5", texte: "Cette lettre sort du milieu de la gorge.", apres: 0.3 },
  { id: "c6", texte: "Celle-ci, au même endroit, mais avec la voix.", apres: 0.3 },
  { id: "c7", texte: "Celle-ci part du fond de la langue, près de la luette.", apres: 0.3 },
  { id: "c8", texte: "Et celle-ci, du bord de la langue, contre les molaires.", apres: 0.3 },
  { id: "c9", texte: "À Rewayah, chacun est écouté à son tour, à chaque séance." },
  { id: "c10", texte: "Laquelle vous donne du mal ? Écrivez-la en commentaire.", sansSousTitre: true, apres: 0.2 },
  { id: "c11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M02 = creerMoteur(LIGNES, VOIX, 1.4);

/** Les quatre lettres, et le mot de la Fatiha (Tanzil) coupé autour de la lettre, pour la colorer. */
const LETTRES: { l: string; mot: [string, string, string]; ref: string; lieu: Lieu; ou: string; id: string }[] = [
  { l: "ح", mot: ["ٱلْ", "حَ", "مْدُ"], ref: "1:2", lieu: "gorge", ou: "Milieu de la gorge", id: "c5" },
  { l: "ع", mot: ["ٱلْ", "عَٰ", "لَمِينَ"], ref: "1:2", lieu: "gorge", ou: "Même endroit, avec la voix", id: "c6" },
  { l: "ق", mot: ["ٱلْمُسْتَ", "قِ", "يمَ"], ref: "1:6", lieu: "luette", ou: "Fond de la langue", id: "c7" },
  { l: "ض", mot: ["ٱل", "ضَّ", "آلِّينَ"], ref: "1:7", lieu: "pointe", ou: "Bord de la langue, molaires", id: "c8" },
];
const TETE = { x: 30, y: 330, taille: 640 };
const surTete = (p: { x: number; y: number }) => ({ x: TETE.x + (p.x * TETE.taille) / 600, y: TETE.y + (p.y * TETE.taille) / 600 });
const MOLAIRE = surTete({ x: 330 + 44, y: 40 + 125 });

const PlanC1: Plan = ({ t, m }) => {
  const fin = m.finPlan("c1");
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300 }}>
        <TitreVoix t={t} m={m} id="c1" de={5} taille={104} accent={["prononcez-vous", "bien"]} />
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 600, display: "flex", justifyContent: "space-between", direction: "rtl" }}>
        {LETTRES.map((x, i) => {
          const a = 0.1 + i * 0.12;
          const e = courbe((t - a) / 0.35);
          return <div key={x.l} style={{ fontFamily: P.arabe, fontSize: 170, color: C.lavande, opacity: e, transform: `translateY(${(1 - e) * -260}px) rotate(${(1 - e) * (i % 2 ? 30 : -30)}deg)` }}>{x.l}</div>;
        })}
      </div>
    </div>
  );
};

const PlanC2: Plan = ({ t, m }) => {
  const a = m.debutPlan("c2"), fin = m.finPlan("c2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("c2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** c3 : le tapis de prière plié ; le compteur monte jusqu'à 17. */
const PlanC3: Plan = ({ t, m }) => {
  const a = m.debutPlan("c3"), fin = m.finPlan("c3");
  const n0 = m.quand("c3", "au moins") - 0.2;
  const n = Math.max(1, Math.min(17, Math.round(1 + 16 * courbe((t - n0) / 1.1))));
  return (
    <>
      <div style={{ position: "absolute", left: 110, top: 360, width: 380, height: 300, ...vient(t, a, 0, fin, "gauche") }}>
        {[0, 1, 2].map((k) => (
          <div key={k} style={{ position: "absolute", left: k * 14, top: 160 - k * 70, width: 340, height: 120, borderRadius: 18, backgroundColor: [C.nuitViolette, "#4A2490", C.violet][k], boxShadow: `inset 0 0 0 6px ${rgba(C.lilas, 0.45)}, 0 20px 40px ${rgba("#000000", 0.35)}`, transform: "perspective(800px) rotateX(38deg)" }}>
            <div style={{ position: "absolute", inset: 22, borderRadius: 10, border: `3px dashed ${rgba(C.lilas, 0.5)}` }} />
          </div>
        ))}
      </div>
      <div style={{ position: "absolute", right: MARGE, top: 330, textAlign: "right", ...vient(t, n0 - 0.2, 0, fin, "droite") }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 300, letterSpacing: -12, lineHeight: 0.9, color: C.texteSombre }}>{n}</div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.lavande }}>fois par jour</div>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 40, color: C.douxSombre, marginTop: 8 }}>au moins</div>
      </div>
    </>
  );
};

/** c4 : les cinq prières obligatoires ; chaque lettre compte. */
const PlanC4: Plan = ({ t, m }) => {
  const a = m.debutPlan("c4"), fin = m.finPlan("c4");
  const cible = m.quand("c4", "Chaque") - 0.1;
  return (
    <>
      <div style={{ position: "absolute", left: 60, right: 60, top: 330, display: "flex", justifyContent: "space-between", opacity: 1 - courbe((t - cible) / 0.3) * 0.6 }}>
        {[0, 1, 2, 3, 4].map((i) => <div key={i} style={vient(t, a + 0.1, i, fin, "haut")}><Pastille nom="horloge" taille={160} /></div>)}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 560, display: "flex", justifyContent: "center", ...vient(t, cible, 0, fin, "loin") }}>
        <Pastille nom="cible" taille={220} fond={C.lavande} couleur={C.encre} />
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 830, textAlign: "center", ...vient(t, cible + 0.1, 0, fin) }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 84, color: C.texteSombre, letterSpacing: -2 }}>Chaque lettre <span style={{ color: C.lavande }}>compte</span></span>
      </div>
    </>
  );
};

/** c5 à c8 : la tête de profil ; un lieu s'allume par lettre ; la lettre, son mot de la Fatiha, le lieu. */
const PlanTete: Plan = ({ t, m }) => {
  const a = m.debutPlan("c5"), fin = m.finPlan("c8");
  const i = Math.max(0, LETTRES.reduce((acc, x, k) => (t >= m.debutPlan(x.id) ? k : acc), 0));
  const x = LETTRES[i];
  const e = courbe((t - m.debutPlan(x.id)) / 0.35);
  const points = LETTRES.map((y, k) => ({ lieu: y.lieu, force: k === i && i < 3 ? e : 0, ondes: k === 1 && i === 1 ? 1 : 0 }));
  return (
    <div style={{ position: "absolute", inset: 0, ...vient(t, a, 0, fin, "bas") }}>
      <TeteProfil {...TETE} temps={t} points={points} machoire={i === 3 ? e : 0} opacite={1} />
      <div style={{ position: "absolute", left: 640, right: 40, top: 320, textAlign: "center", opacity: e, transform: `scale(${0.8 + 0.2 * e})` }}>
        <div style={{ fontFamily: P.arabe, fontSize: 230, lineHeight: 1.1, color: C.lavande }}>{x.l}</div>
        <div style={{ fontFamily: P.coran, fontSize: 84, color: C.texteSombre, direction: "rtl", marginTop: 10 }}>
          {x.mot[0]}<span style={{ color: C.lavande }}>{x.mot[1]}</span>{x.mot[2]}
        </div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: C.douxSombre, marginTop: 6 }}>Al-Fatiha · {x.ref}</div>
        <div style={{ display: "inline-flex", alignItems: "center", gap: 12, marginTop: 30, padding: "14px 24px", borderRadius: 999, backgroundColor: C.carte }}>
          <Icone nom={i === 1 ? "son" : "cible"} taille={34} couleur={C.violet} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 32, color: C.encre }}>{x.ou}</span>
        </div>
      </div>
    </div>
  );
};

/** c9 : la classe dans l'ordinateur ; « Vous » s'allume : votre tour. */
const PlanC9: Plan = ({ t, m }) => {
  const a = m.debutPlan("c9"), fin = m.finPlan("c9");
  const tour = m.quand("c9", "à son tour") - 0.1;
  const on = t > tour;
  return (
    <Ordinateur navigateur={false} style={vient(t, a, 0, fin, "bas")}>
      <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
        <Vignette lettre="B" nom="Sayyid Bilal" teinte={C.lavande} parle={!on} />
        {[{ l: "F", n: "Fatou", c: "#CDB6FA" }, { l: "K", n: "Karim", c: "#E6D8FD" }, { l: "A", n: "Aminata", c: "#B79BF0" }, { l: "Y", n: "Youssouf", c: "#DCCAFD" }].map((e) => (
          <Vignette key={e.n} lettre={e.l} nom={e.n} teinte={e.c} />
        ))}
        <div style={{ position: "relative" }}>
          <Vignette lettre="V" nom="Vous" teinte={C.lilas} parle={on} style={{ height: "100%" }} />
          <div style={{ position: "absolute", left: 0, right: 0, top: 12, display: "flex", justifyContent: "center", ...vient(t, tour, 0, Infinity, "loin") }}>
            <span style={{ display: "flex", alignItems: "center", gap: 8, padding: "8px 16px", borderRadius: 999, backgroundColor: C.lavande, fontFamily: P.titre, fontWeight: 800, fontSize: 24, color: C.encre }}>
              <Icone nom="son" taille={24} couleur={C.encre} />À votre tour
            </span>
          </div>
        </div>
      </div>
    </Ordinateur>
  );
};

/** c10 : les quatre lettres alignées ; laquelle ? */
const PlanC10: Plan = ({ t, m }) => {
  const a = m.debutPlan("c10"), fin = m.finPlan("c10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={130} top={300}>Laquelle ?</Gros>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 500, display: "flex", justifyContent: "space-between", direction: "rtl" }}>
        {LETTRES.map((x, i) => (
          <div key={x.l} style={{ width: 200, height: 220, borderRadius: 40, backgroundColor: C.carte, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.arabe, fontSize: 140, color: C.violet, ...vient(t, a + 0.25, i, fin, "loin") }}>{x.l}</div>
        ))}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 800, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, m.quand("c10", "Écrivez") - 0.1, 0, fin) }}>
        <Pastille nom="plus" taille={90} fond={C.lavande} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En commentaire</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { c1: PlanC1, c2: PlanC2, c3: PlanC3, c4: PlanC4, c5: PlanTete, c9: PlanC9, c10: PlanC10 };

const pt = (l: Lieu) => surTete(LIEUX[l]);
const POSES: Record<string, Pose> = {
  c1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["lettres", "etonne"]] },
  c2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["test", "complice"]], main: "salut", geste: [[0, 1]] },
  c3: { x: 870, y: 2090, taille: 880, sens: -1, visages: [[0, "neutre"], ["dix-sept", "surpris"]] },
  c4: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "reflexion"], ["compte", "sourire"]], main: "presente", geste: [[0, 0], ["Chaque", 1]] },
  c5: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"]], montre: [["lettre", pt("gorge"), 0.9]] },
  c6: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], montre: [["même", pt("gorge"), 0.9]] },
  c7: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"]], montre: [["fond", pt("luette"), 0.9]] },
  c8: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"], ["molaires", "sourire"]], montre: [["bord", MOLAIRE, 0.9]] },
  c9: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "sourire"]], montre: [["chacun", { x: 840, y: 700 }, 1]] },
  c10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "interroge"], ["Écrivez", "complice"]] },
  c11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  c1: { s: [1.0, 1.06] }, c2: { s: [1.06, 1] }, c3: { s: [1, 1.05] }, c4: { s: [1.04, 1] }, c5: { s: [1, 1.03] }, c6: { s: [1.03, 1.05] },
  c7: { s: [1.05, 1.07], x: [0, 10] }, c8: { s: [1.07, 1.03] }, c9: { s: [1, 1.04], y: [20, 0] }, c10: { s: [1.08, 1] }, c11: { s: [1, 1] },
};

export const V02: React.FC = () => (
  <Video m={M02} serie="v02" plans={PLANS} poses={POSES} cams={CAMS} etend={{ c5: "c8" }}
    mention={(id) => (id === "c9" ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/toc.wav" a={m.quand("c3", "fois") + 0.3} volume={0.6} />
        {["c5", "c6", "c7", "c8"].map((id) => <Son key={id} fichier="inscrire/toc.wav" a={m.debutPlan(id) + 0.05} volume={0.45} />)}
        <Son fichier="inscrire/appui.wav" a={m.quand("c9", "à son tour")} volume={0.6} />
      </>
    )} />
);
