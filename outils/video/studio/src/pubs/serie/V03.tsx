/**
 * V03 · « Pas le temps d'apprendre ? » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V03.md).
 *
 * Le savoir : la constance (Sahih al-Bukhari 6464, texte arabe de sunnah.com en Uthman Taha Naskh, sens en français) et
 * quatre gestes concrets. Le calcul est exact : 5 × 365 = 1 825 minutes, soit plus de 30 heures.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, libelle, Ligne, MARGE, Mobile, Pastille, Plan, Pose, TitreVoix, Video, vient } from "./moteur";
import { VOIX } from "./voix-v03";

const LIGNES: Ligne[] = [
  { id: "d1", texte: "Pas le temps d'apprendre ? Vous avez cinq minutes.", sansSousTitre: true },
  { id: "d2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Calculons.", apres: 0.1 },
  { id: "d3", texte: "Cinq minutes par jour, trois cent soixante-cinq jours." },
  { id: "d4", texte: "Plus de trente heures de Coran par an.", apres: 0.3 },
  { id: "d5", texte: "Le Prophète, paix et salut sur lui, a dit :", sansSousTitre: true },
  { id: "d6", texte: "Les actes les plus aimés d'Allah sont les plus constants, même s'ils sont peu de chose.", sansSousTitre: true, apres: 0.4 },
  { id: "d7", texte: "La méthode : toujours au même moment." },
  { id: "d8", texte: "Un passage court, lu à voix haute." },
  { id: "d9", texte: "Et vous marquez où vous vous arrêtez.", apres: 0.2 },
  { id: "d10", texte: "À Rewayah, trois séances par semaine. Entre deux, vos cinq minutes." },
  { id: "d11", texte: "Enregistrez cette vidéo, et commencez ce soir.", sansSousTitre: true },
  { id: "d12", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M03 = creerMoteur(LIGNES, VOIX, 1.4);

/** Sahih al-Bukhari 6464, fin du hadith (sunnah.com). */
const HADITH = "وَأَنَّ أَحَبَّ الأَعْمَالِ أَدْوَمُهَا إِلَى اللَّهِ، وَإِنْ قَلَّ";

/** d1 : « Pas le temps ? » énorme ; le sablier se retourne ; « 5 minutes ». */
const PlanD1: Plan = ({ t, m }) => {
  const fin = m.finPlan("d1");
  const cinq = m.quand("d1", "Vous avez") - 0.05;
  const r = 180 * courbe((t - (cinq - 0.35)) / 0.4);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280 }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 140, lineHeight: 0.95, letterSpacing: -5, color: C.texteSombre, whiteSpace: "nowrap" }}>Pas le <span style={{ color: C.lavande }}>temps</span> ?</div>
      </div>
      <div style={{ position: "absolute", left: MARGE, top: 450, display: "flex", alignItems: "center", gap: 30, ...vient(t, cinq - 0.4, 0, fin, "gauche") }}>
        <div style={{ transform: `rotate(${r}deg)` }}><Pastille nom="sablier" taille={170} fond={C.lavande} couleur={C.encre} /></div>
        <div style={{ opacity: courbe((t - cinq) / 0.25) }}>
          <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 150, letterSpacing: -5, lineHeight: 0.9, color: C.texteSombre }}>5 min</div>
          <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 48, color: C.douxSombre }}>par jour</div>
        </div>
      </div>
    </div>
  );
};

const PlanD2: Plan = ({ t, m }) => {
  const a = m.debutPlan("d2"), fin = m.finPlan("d2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("d2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** d3 et d4 : la calculatrice dans le téléphone ; le résultat sort en grand. */
const TOUCHES = ["7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ",", "=", "÷"];
const PlanD3: Plan = ({ t, m }) => {
  const a = m.debutPlan("d3"), fin = m.finPlan("d4");
  const t5 = m.quand("d3", "Cinq"), tx = m.quand("d3", "par jour"), t365 = m.quand("d3", "trois cent"), teg = m.quand("d4", "Plus") - 0.25;
  const saisie = (t >= t5 ? "5" : "") + (t >= tx ? " × " : "") + (t >= t365 ? "365" : "");
  const res = t >= teg;
  const appuie = (k: string) => (k === "5" && t >= t5 && t < t5 + 0.2) || (k === "×" && t >= tx && t < tx + 0.2) || (k === "=" && res && t < teg + 0.2) || (["3", "6"].includes(k) && t >= t365 && t < t365 + 0.3);
  const gros = courbe((t - teg - 0.15) / 0.35);
  return (
    <>
      <Mobile style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
          <Icone nom="calendrier" taille={30} couleur={C.violet} />
          <span style={libelle}>Une année</span>
        </div>
        <div style={{ marginTop: 18, padding: "26px 22px", borderRadius: 26, backgroundColor: C.creux, textAlign: "right" }}>
          <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 40, color: C.doux, minHeight: 48 }}>{saisie || " "}</div>
          <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, letterSpacing: -1.5, color: res ? C.violet : C.encre, minHeight: 74 }}>{res ? "1 825 min" : " "}</div>
        </div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 12, marginTop: 22 }}>
          {TOUCHES.map((k) => (
            <div key={k} style={{ height: 76, borderRadius: 22, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 700, fontSize: 36, color: "×−+=÷".includes(k) ? C.blanc : C.encre, backgroundColor: appuie(k) ? C.lavande : "×−+=÷".includes(k) ? C.violet : C.carte, boxShadow: `inset 0 0 0 2px ${C.creux}`, transform: `scale(${appuie(k) ? 0.92 : 1})` }}>{k}</div>
          ))}
        </div>
      </Mobile>
      <div style={{ position: "absolute", left: 0, right: 0, top: 300, display: "flex", justifyContent: "center", opacity: gros * (1 - courbe((t - fin) / 0.2)), transform: `scale(${0.6 + 0.4 * gros})` }}>
        <div style={{ padding: "34px 56px", borderRadius: 48, backgroundColor: C.lavande, textAlign: "center", boxShadow: `0 30px 80px ${rgba("#000000", 0.45)}` }}>
          <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 150, letterSpacing: -5, lineHeight: 0.95, color: C.encre }}>+ de 30 h</div>
          <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 50, color: C.nuitViolette }}>de Coran par an</div>
        </div>
      </div>
    </>
  );
};

/** d5 et d6 : le hadith. */
const PlanD5: Plan = ({ t, m }) => {
  const a = m.debutPlan("d5"), fin = m.finPlan("d6");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 400, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ display: "flex", alignItems: "center", gap: 20, ...vient(t, a) }}>
        <Pastille nom="livreOuvert" taille={96} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 60, color: C.texteSombre }}>Le Prophète <span style={{ fontFamily: P.arabe, fontWeight: 400, fontSize: 84, lineHeight: 0.8 }}>ﷺ</span> a dit :</span>
      </div>
      <div style={{ marginTop: 60, fontFamily: P.arabe, fontSize: 68, lineHeight: 1.65, color: C.texteSombre, direction: "rtl", textAlign: "center", ...vient(t, m.DEBUT.d6 - 0.1, 0, Infinity, "loin") }}>{HADITH}</div>
      <div style={{ marginTop: 40 }}>
        <TitreVoix t={t} m={m} id="d6" taille={58} accent={["constants,"]} style={{ textAlign: "center", lineHeight: 1.14 }} />
      </div>
      <div style={{ marginTop: 26, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 28, color: C.douxSombre, ...vient(t, m.quand("d6", "constants")) }}>Sahih al-Bukhari 6464 · sens en français</div>
    </div>
  );
};

/** d7 à d9 : la méthode en trois cartes, une par phrase. */
const ETAPES: { id: string; icones: React.ComponentProps<typeof Icone>["nom"][]; titre: string; mot: string }[] = [
  { id: "d7", icones: ["horloge"], titre: "Toujours au même moment", mot: "même moment" },
  { id: "d8", icones: ["livreOuvert", "son"], titre: "Court, à voix haute", mot: "court" },
  { id: "d9", icones: ["signet"], titre: "Marquer l'arrêt", mot: "marquez" },
];
const PlanD7: Plan = ({ t, m }) => {
  const fin = m.finPlan("d9");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 290, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.texteSombre, marginBottom: 28, ...vient(t, m.debutPlan("d7")) }}>La méthode</div>
      {ETAPES.map((e, i) => {
        const a = m.quand(e.id, e.mot) - 0.15;
        const actif = t >= a && (i === 2 || t < m.debutPlan(ETAPES[i + 1].id));
        return (
          <div key={e.id} style={{ display: "flex", alignItems: "center", gap: 26, padding: "24px 28px", marginBottom: 20, borderRadius: 36, backgroundColor: actif ? C.carte : rgba(C.carte, 0.14), ...vient(t, a, 0, Infinity, "gauche") }}>
            <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: actif ? C.violet : C.lavande, width: 40 }}>{i + 1}</span>
            <div style={{ display: "flex", gap: 12 }}>
              {e.icones.map((n) => <Pastille key={n} nom={n} taille={96} fond={actif ? C.lilasPale : rgba(C.lilas, 0.25)} couleur={C.violet} />)}
            </div>
            <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, lineHeight: 1.05, color: actif ? C.encre : C.texteSombre }}>{e.titre}</span>
          </div>
        );
      })}
    </div>
  );
};

/** d10 : la semaine de la classe ; trois séances violettes, les cinq minutes entre elles. */
const JOURS = ["Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam.", "Dim."];
const PlanD10: Plan = ({ t, m }) => {
  const a = m.debutPlan("d10"), fin = m.finPlan("d10");
  const tS = m.quand("d10", "trois"), tE = m.quand("d10", "Entre deux");
  return (
    <Mobile onglet={1} style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
      <div style={libelle}>Votre classe · cette semaine</div>
      <div style={{ marginTop: 22, display: "flex", flexDirection: "column", gap: 12 }}>
        {JOURS.map((j, i) => {
          const seance = i % 2 === 0 && i < 6;
          const on = seance ? t > tS + (i / 2) * 0.15 : t > tE + i * 0.08;
          return (
            <div key={j} style={{ display: "flex", alignItems: "center", gap: 18, padding: "14px 20px", borderRadius: 22, backgroundColor: seance && on ? C.violet : C.creux }}>
              <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 34, width: 90, color: seance && on ? C.blanc : C.encre }}>{j}</span>
              {seance ? (
                <span style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 28, color: on ? C.lilas : C.doux }}>Séance · 19 h</span>
              ) : (
                <span style={{ display: "flex", alignItems: "center", gap: 10, opacity: on ? 1 : 0, fontFamily: P.texte, fontWeight: 700, fontSize: 28, color: C.violet }}>
                  <Icone nom="horloge" taille={28} couleur={C.violet} />5 min
                </span>
              )}
            </div>
          );
        })}
      </div>
    </Mobile>
  );
};

/** d11 : « Ce soir. » et le signet qui bat. */
const PlanD11: Plan = ({ t, m }) => {
  const a = m.debutPlan("d11"), fin = m.finPlan("d11");
  const bat = 1 + 0.06 * Math.sin(t * 7);
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 300, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <div style={{ transform: `scale(${bat})` }}><Pastille nom="signet" taille={190} fond={C.lavande} couleur={C.encre} /></div>
      </div>
      <Gros t={t} a={a + 0.25} fin={fin} taille={190} top={540}>Ce soir.</Gros>
    </>
  );
};

const PLANS: Record<string, Plan> = { d1: PlanD1, d2: PlanD2, d3: PlanD3, d5: PlanD5, d7: PlanD7, d10: PlanD10, d11: PlanD11 };

const POSES: Record<string, Pose> = {
  d1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["Vous avez", "complice"]] },
  d2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["Calculons", "complice"]], main: "salut", geste: [[0, 1]] },
  d3: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "reflexion"]], montre: [["Cinq", { x: 600, y: 330 }, 0.9]] },
  d4: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "etonne"], ["par an", "sourire"]], montre: [["Plus", { x: 540, y: 520 }, 1]] },
  d5: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  d6: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  d7: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"]], main: "presente", geste: [[0, 1]] },
  d8: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], main: "presente", geste: [[0, 1]] },
  d9: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "complice"]], montre: [["marquez", { x: 330, y: 780 }, 0.9]] },
  d10: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "sourire"]], montre: [["trois", { x: 540, y: 430 }, 0.95]] },
  d11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"], ["ce soir", "complice"]] },
  d12: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  d1: { s: [1.0, 1.06] }, d2: { s: [1.06, 1] }, d3: { s: [1, 1.04] }, d4: { s: [1.04, 1.08] }, d5: { s: [1, 1.03] }, d6: { s: [1.03, 1.06] },
  d7: { s: [1, 1.02] }, d8: { s: [1.02, 1.04] }, d9: { s: [1.04, 1.02] }, d10: { s: [1, 1.04], y: [20, 0] }, d11: { s: [1.08, 1] }, d12: { s: [1, 1] },
};

export const V03: React.FC = () => (
  <Video m={M03} serie="v03" plans={PLANS} poses={POSES} cams={CAMS} etend={{ d3: "d4", d5: "d6", d7: "d9" }}
    mention={(id) => (["d3", "d4", "d10"].includes(id) ? "Écrans de démonstration · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/toc.wav" a={m.quand("d3", "Cinq")} volume={0.5} />
        <Son fichier="inscrire/toc.wav" a={m.quand("d3", "trois cent")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("d4", "Plus") - 0.1} volume={0.7} />
        {["d7", "d8", "d9"].map((id, i) => <Son key={id} fichier="inscrire/toc.wav" a={m.quand(id, ["même moment", "court", "marquez"][i]) - 0.15} volume={0.45} />)}
        <Son fichier="inscrire/appui.wav" a={m.quand("d10", "trois")} volume={0.5} />
      </>
    )} />
);
