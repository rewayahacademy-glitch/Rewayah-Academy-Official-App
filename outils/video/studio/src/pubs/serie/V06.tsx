/**
 * V06 · « Répéter une sourate ne suffit pas toujours » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V06.md).
 *
 * Le savoir : une erreur répétée s'apprend ; le remède est d'être écouté. Al-Muzzammil 73:4 (Tanzil, migration 0013, en
 * UthmanicHafs) ; Sahih al-Bukhari 4998 (sunnah.com, première phrase, en Uthman Taha Naskh). Sens écrits « Sens ».
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, Ligne, MARGE, Ordinateur, Pastille, Plan, Pose, TitreVoix, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v06";

const LIGNES: Ligne[] = [
  { id: "g1", texte: "Répéter une sourate ne suffit pas toujours.", sansSousTitre: true },
  { id: "g2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Voici pourquoi.", apres: 0.1 },
  { id: "g3", texte: "Si vous répétez une erreur, vous apprenez l'erreur.", apres: 0.2 },
  { id: "g4", texte: "Le sens de ce verset : récite le Coran lentement, distinctement.", sansSousTitre: true, apres: 0.3 },
  { id: "g5", texte: "Chaque année, l'ange Jibril revoyait le Coran avec le Prophète, paix et salut sur lui.", sansSousTitre: true, apres: 0.3 },
  { id: "g6", texte: "La récitation se revoit à deux." },
  { id: "g7", texte: "Le remède : être écouté par quelqu'un qui sait.", apres: 0.1 },
  { id: "g8", texte: "À Rewayah, à chaque séance, chacun est écouté à son tour." },
  { id: "g9", texte: "Votre erreur est entendue tôt, avant de s'installer.", apres: 0.2 },
  { id: "g10", texte: "Et vous, qui vous écoute réciter ? Dites-le en commentaire.", sansSousTitre: true },
  { id: "g11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M06 = creerMoteur(LIGNES, VOIX, 1.4);

const VERSET = "أَوْ زِدْ عَلَيْهِ وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا";
const HADITH = "كَانَ يَعْرِضُ عَلَى النَّبِيِّ صلى الله عليه وسلم الْقُرْآنَ كُلَّ عَامٍ مَرَّةً";

/** Une page de lecture dessinée : des traits flous ; un mot marqué (l'erreur). */
const MOTS = [[150, 90, 120, 170], [110, 160, 90, 140, 100], [130, 80, 190, 120]];
const Page: React.FC<{ marque: number; corrige?: number; style?: React.CSSProperties }> = ({ marque, corrige = 0, style }) => (
  <div style={{ padding: "34px 34px", borderRadius: 40, backgroundColor: C.carte, display: "flex", flexDirection: "column", gap: 26, direction: "rtl", ...style }}>
    {MOTS.map((l, i) => (
      <div key={i} style={{ display: "flex", gap: 18 }}>
        {l.map((w, k) => {
          const err = i === 1 && k === 2;
          const c = err ? (corrige > 0.5 ? C.lilasPale : C.lavande) : C.creux;
          return (
            <div key={k} style={{ position: "relative", width: w, height: 30, borderRadius: 15, backgroundColor: err ? rgba(c, 0.55) : c }}>
              {err && <div style={{ position: "absolute", left: -6, right: -6, bottom: -10 - marque * 4, height: 6 + marque * 7, borderRadius: 8, backgroundColor: corrige > 0.5 ? C.violet : C.lavande, opacity: marque > 0 ? 1 : 0 }} />}
            </div>
          );
        })}
      </div>
    ))}
  </div>
);

const PlanG1: Plan = ({ t, m }) => {
  const fin = m.finPlan("g1");
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 270 }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 120, lineHeight: 0.98, letterSpacing: -4, color: C.texteSombre }}>Répéter<br />ne suffit <span style={{ color: C.lavande }}>pas toujours</span></div>
      </div>
      <div style={{ position: "absolute", right: MARGE, top: 300, transform: `rotate(${-t * 160}deg)`, ...vient(t, 0.2, 0, fin, "loin") }}>
        <Pastille nom="historique" taille={150} fond={C.lavande} couleur={C.encre} />
      </div>
    </div>
  );
};

const PlanG2: Plan = ({ t, m }) => {
  const a = m.debutPlan("g2"), fin = m.finPlan("g2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("g2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** g3 : la page repasse trois fois ; la marque de l'erreur s'épaissit. */
const PlanG3: Plan = ({ t, m }) => {
  const a = m.debutPlan("g3"), fin = m.finPlan("g3");
  const d = m.quand("g3", "répétez"), e = m.quand("g3", "apprenez");
  const tours = Math.min(3, Math.max(0, Math.floor(1 + (t - d) / ((e - d) / 2))));
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, ...vient(t, a) }}>
        <Page marque={tours} />
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 610, display: "flex", alignItems: "center", gap: 24 }}>
        <div style={{ transform: `rotate(${-t * 200}deg)`, ...vient(t, d - 0.2) }}><Pastille nom="historique" taille={110} /></div>
        {[1, 2, 3].map((k) => (
          <span key={k} style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 70, color: tours >= k ? C.lavande : rgba(C.lilas, 0.25) }}>×{k}</span>
        ))}
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 770, ...vient(t, e - 0.1) }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 66, color: C.texteSombre }}>= erreur <span style={{ color: C.lavande }}>apprise</span></span>
      </div>
    </div>
  );
};

/** g4 : le verset ; g5 : le hadith. Le présentateur sort du cadre. */
const Source: React.FC<{ t: number; m: Parameters<Plan>[0]["m"]; id: string; arabe: string; police: string; taille: number; de: number; accent: string[]; ref: string; icone: "livreOuvert" | "calendrier" }> = ({ t, m, id, arabe, police, taille, de, accent, ref, icone }) => {
  const a = m.debutPlan(id), fin = m.finPlan(id);
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 360, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ display: "flex", justifyContent: "center", ...vient(t, a, 0, Infinity, "loin") }}><Pastille nom={icone} taille={110} /></div>
      <div style={{ marginTop: 40, fontFamily: police, fontSize: taille, lineHeight: 1.7, color: C.texteSombre, direction: "rtl", textAlign: "center", ...vient(t, a + 0.15, 0, Infinity, "loin") }}>{arabe}</div>
      <div style={{ marginTop: 34, display: "flex", justifyContent: "center", gap: 14, alignItems: "baseline", flexWrap: "wrap" }}>
        <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 40, color: C.douxSombre, ...vient(t, a + 0.3) }}>Sens :</span>
      </div>
      <TitreVoix t={t} m={m} id={id} de={de} taille={58} accent={accent} style={{ textAlign: "center", lineHeight: 1.14, marginTop: 6 }} />
      <div style={{ marginTop: 26, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 28, color: C.douxSombre, ...vient(t, a + 0.6) }}>{ref}</div>
    </div>
  );
};
const PlanG4: Plan = ({ t, m }) => <Source t={t} m={m} id="g4" arabe={VERSET} police={P.coran} taille={76} de={6} accent={["lentement,", "distinctement."]} ref="Al-Muzzammil · 73:4" icone="livreOuvert" />;
const PlanG5: Plan = ({ t, m }) => <Source t={t} m={m} id="g5" arabe={HADITH} police={P.arabe} taille={60} de={0} accent={["Chaque", "année,"]} ref="Sahih al-Bukhari 4998 · sens en français" icone="calendrier" />;

/** g6 : à deux ; la voix passe de l'un à l'autre. */
const PlanG6: Plan = ({ t, m }) => {
  const a = m.debutPlan("g6"), fin = m.finPlan("g6");
  const va = (Math.sin((t - a) * 4) + 1) / 2;
  return (
    <>
      <div style={{ position: "absolute", left: 140, right: 140, top: 360, display: "flex", justifyContent: "space-between", alignItems: "center" }}>
        <div style={vient(t, a, 0, fin, "gauche")}><Pastille nom="personne" taille={190} /></div>
        <div style={vient(t, a, 0, fin, "droite")}><Pastille nom="personne" taille={190} fond={C.lavande} couleur={C.encre} /></div>
      </div>
      <div style={{ position: "absolute", left: 300 + va * 380, top: 410, opacity: courbe((t - a - 0.3) / 0.2) * (1 - courbe((t - fin) / 0.2)) }}>
        <Pastille nom="son" taille={90} fond={C.lilasPale} />
      </div>
      <Gros t={t} a={m.quand("g6", "à deux") - 0.1} fin={fin} taille={150} top={630}>À deux</Gros>
    </>
  );
};

/** g7 : le remède. */
const PlanG7: Plan = ({ t, m }) => {
  const a = m.debutPlan("g7"), fin = m.finPlan("g7");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 300, display: "flex", justifyContent: "center", gap: 30 }}>
        <div style={vient(t, a, 0, fin, "loin")}><Pastille nom="son" taille={170} /></div>
        <div style={vient(t, m.quand("g7", "qui sait") - 0.2, 0, fin, "loin")}><Pastille nom="coche" taille={170} fond={C.lavande} couleur={C.encre} /></div>
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 540, textAlign: "center", ...vient(t, a + 0.1, 0, fin) }}>
        <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 52, color: C.douxSombre }}>Le remède :</div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 110, letterSpacing: -3, color: C.texteSombre }}>être <span style={{ color: C.lavande }}>écouté</span></div>
      </div>
    </>
  );
};

/** g8 : la classe ; les vignettes s'allument tour à tour. */
const ELEVES = [{ l: "F", n: "Fatou", c: "#CDB6FA" }, { l: "K", n: "Karim", c: "#E6D8FD" }, { l: "A", n: "Aminata", c: "#B79BF0" }, { l: "Y", n: "Youssouf", c: "#DCCAFD" }, { l: "V", n: "Vous", c: C.lilas }];
const PlanG8: Plan = ({ t, m }) => {
  const a = m.debutPlan("g8"), fin = m.finPlan("g8");
  const tour = Math.floor((t - m.quand("g8", "chacun")) / 0.42);
  return (
    <Ordinateur navigateur={false} style={vient(t, a, 0, fin, "bas")}>
      <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
        <Vignette lettre="B" nom="Sayyid Bilal" teinte={C.lavande} parle={tour < 0} />
        {ELEVES.map((e, i) => <Vignette key={e.n} lettre={e.l} nom={e.n} teinte={e.c} parle={tour >= 0 && tour % ELEVES.length === i} />)}
      </div>
    </Ordinateur>
  );
};

/** g9 : la même page ; l'erreur est corrigée dès le premier tour. */
const PlanG9: Plan = ({ t, m }) => {
  const a = m.debutPlan("g9"), fin = m.finPlan("g9");
  const c = courbe((t - m.quand("g9", "tôt") + 0.2) / 0.3);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, ...vient(t, a) }}><Page marque={1} corrige={c} /></div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 620, display: "flex", alignItems: "center", gap: 24 }}>
        <div style={vient(t, a + 0.2, 0, Infinity, "gauche")}><Pastille nom="fleche" taille={110} /></div>
        <div style={vient(t, m.quand("g9", "tôt") - 0.1, 0, Infinity, "loin")}><Pastille nom="coche" taille={110} fond={C.lavande} couleur={C.encre} /></div>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 70, color: C.texteSombre, ...vient(t, m.quand("g9", "tôt") - 0.1) }}>Corrigée <span style={{ color: C.lavande }}>tôt</span></span>
      </div>
    </div>
  );
};

const PlanG10: Plan = ({ t, m }) => {
  const a = m.debutPlan("g10"), fin = m.finPlan("g10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={110} top={300}>Qui vous écoute ?</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, m.quand("g10", "Dites") - 0.1, 0, fin) }}>
        <Pastille nom="plus" taille={90} fond={C.lavande} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En commentaire</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { g1: PlanG1, g2: PlanG2, g3: PlanG3, g4: PlanG4, g5: PlanG5, g6: PlanG6, g7: PlanG7, g8: PlanG8, g9: PlanG9, g10: PlanG10 };

const POSES: Record<string, Pose> = {
  g1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["pas toujours", "complice"]] },
  g2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["pourquoi", "complice"]], main: "salut", geste: [[0, 1]] },
  g3: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "reflexion"], ["apprenez", "gene"]], montre: [["erreur", { x: 560, y: 380 }, 0.9]] },
  g4: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  g5: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  g6: { x: 540, y: 2120, taille: 1000, sens: 1, face: 1, visages: [[0, "sourire"]] },
  g7: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "neutre"], ["qui sait", "sourire"]], main: "presente", geste: [[0, 1]] },
  g8: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], montre: [["chacun", { x: 540, y: 600 }, 0.95]] },
  g9: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"], ["tôt", "sourire"]], montre: [["erreur", { x: 560, y: 380 }, 0.9]] },
  g10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "interroge"], ["Dites", "complice"]] },
  g11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  g1: { s: [1.0, 1.06] }, g2: { s: [1.06, 1] }, g3: { s: [1, 1.05] }, g4: { s: [1, 1.03] }, g5: { s: [1.03, 1.06] }, g6: { s: [1.06, 1] },
  g7: { s: [1, 1.04] }, g8: { s: [1, 1.04], y: [20, 0] }, g9: { s: [1.04, 1] }, g10: { s: [1.08, 1] }, g11: { s: [1, 1] },
};

export const V06: React.FC = () => (
  <Video m={M06} serie="v06" plans={PLANS} poses={POSES} cams={CAMS}
    mention={(id) => (id === "g8" ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        {[0, 1, 2].map((k) => {
          const d = m.quand("g3", "répétez"), e = m.quand("g3", "apprenez");
          return <Son key={k} fichier="inscrire/toc.wav" a={d + (k * (e - d)) / 2} volume={0.45} />;
        })}
        <Son fichier="inscrire/toc.wav" a={m.quand("g6", "à deux") - 0.1} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("g7", "écouté")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("g8", "chacun")} volume={0.5} />
        <Son fichier="inscrire/toc.wav" a={m.quand("g9", "tôt")} volume={0.5} />
      </>
    )} />
);
