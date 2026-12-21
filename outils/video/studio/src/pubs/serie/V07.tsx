/**
 * V07 · « Qu'est-ce que vous laisserez à vos enfants ? » (masterplan du 20/12/2026,
 * dossier : docs/current/marque/masterplan-videos/V07.md). Présentatrice : Sayyida Khadija.
 *
 * Deux hadiths (Muslim 1631, Bukhari 5027 ; texte de sunnah.com), dits en français, écrits en arabe vocalisé avec leur
 * référence. La valeur d'abord (directeur, 21/12/2026), l'appel à la fin. Sujet grave : texte posé, aucun jeu.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, Ligne, MARGE, Ordinateur, Pastille, Plan, Pose, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v07";

const LIGNES: Ligne[] = [
  { id: "h1", texte: "Qu'est-ce que vous laisserez à vos enfants ?", sansSousTitre: true },
  { id: "h2", texte: "Je suis Sayyida Khadija, de Rewayah Academy. Écoutez ceci.", apres: 0.1 },
  { id: "h3", texte: "Le Prophète, paix et salut sur lui, a dit :" },
  { id: "h4", texte: "Quand l'homme meurt, ses œuvres s'arrêtent, sauf trois.", apres: 0.1 },
  { id: "h5", texte: "Une aumône qui dure, un savoir utile, ou un enfant pieux qui prie pour lui.", apres: 0.3 },
  { id: "h6", texte: "Il a dit aussi :" },
  { id: "h7", texte: "Le meilleur d'entre vous est celui qui apprend le Coran et l'enseigne.", apres: 0.3 },
  { id: "h8", texte: "Un savoir que vous transmettez peut continuer après vous.", apres: 0.1 },
  { id: "h9", texte: "On peut commencer dès six ans, avec un bon enseignant, en petite classe." },
  { id: "h10", texte: "Partagez-la à un parent que vous aimez.", sansSousTitre: true },
  { id: "h11", texte: "Quand vous serez prêts : rewayahacademy.com.", dit: "Quand vous serez prêts : Rewayah academy point com.", sansSousTitre: true },
];
export const M07 = creerMoteur(LIGNES, VOIX, 1.4);

const arabe: React.CSSProperties = { fontFamily: P.arabe, color: C.blanc, direction: "rtl", textAlign: "center", lineHeight: 1.6 };
const ref: React.CSSProperties = { fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: rgba(C.blanc, 0.8), textAlign: "center" };

/** Une goutte : l'eau qui coule, l'aumône qui dure. */
const Goutte: React.FC<{ taille: number }> = ({ taille }) => (
  <svg width={taille} height={taille} viewBox="0 0 100 100"><path d="M50 8 C50 8 18 48 18 66 A32 32 0 0 0 82 66 C82 48 50 8 50 8 Z" fill={C.violet} /></svg>
);

const PlanH1: Plan = ({ t, m }) => {
  const fin = m.finPlan("h1");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 88, color: C.texteSombre, letterSpacing: -2, ...vient(t, 0.05) }}>Que laisserez-vous</div>
      <div style={{ marginTop: 14, ...vient(t, m.quand("h1", "enfants") - 0.2, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 120, letterSpacing: -4, color: C.encre, backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 18 }}>à vos enfants ?</span>
      </div>
    </div>
  );
};

const PlanH2: Plan = ({ t, m }) => {
  const a = m.debutPlan("h2"), fin = m.finPlan("h2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 290, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 640, height: 178 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 520, display: "flex", justifyContent: "center", ...vient(t, m.quand("h2", "Sayyida") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="K" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyida Khadija</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignante</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 720, display: "flex", justifyContent: "center", gap: 40, opacity: 1 - 0.7 * courbe((t - m.quand("h2", "Écoutez")) / 0.5) }}>
        <div style={vient(t, a + 0.4, 0, fin, "loin")}><Pastille nom="maison" taille={120} /></div>
        <div style={vient(t, a + 0.4, 1, fin, "loin")}><Pastille nom="foyer" taille={120} /></div>
      </div>
    </>
  );
};

/** h3 à h5 : Muslim 1631, puis ses trois œuvres en trois dessins. */
const PlanH3: Plan = ({ t, m }) => {
  const a = m.debutPlan("h3"), fin = m.finPlan("h5");
  const h4 = m.debutPlan("h4"), h5 = m.debutPlan("h5");
  const trois = [m.quand("h5", "aumône"), m.quand("h5", "savoir"), m.quand("h5", "enfant")];
  const sab = courbe((t - m.quand("h4", "s'arrêtent")) / 0.4);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.25) }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: 270, display: "flex", justifyContent: "center", alignItems: "center", gap: 18, ...vient(t, a, 0, Infinity, "loin") }}>
        <Pastille nom="livreOuvert" taille={80} fond={C.lilas} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 50, color: C.texteSombre }}>Le Prophète <span style={{ fontFamily: P.arabe }}>ﷺ</span> a dit :</span>
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 400, ...arabe, fontSize: 62, ...vient(t, h4 - 0.1) }}>إِذَا مَاتَ الإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلاَّ مِنْ ثَلاَثَةٍ</div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 560, ...arabe, fontSize: 54, ...vient(t, h5 - 0.1) }}>إِلاَّ مِنْ صَدَقَةٍ جَارِيَةٍ أَوْ عِلْمٍ يُنْتَفَعُ بِهِ أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ</div>
      <div style={{ position: "absolute", right: MARGE, top: 600, transform: `rotate(${(1 - sab) * 180}deg)`, opacity: t < h5 ? courbe((t - h4) / 0.3) : 0 }}><Pastille nom="sablier" taille={110} /></div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 770, display: "flex", justifyContent: "center", gap: 30 }}>
        {[["Aumône", <Goutte key="g" taille={70} />], ["Savoir", <Icone key="l" nom="livres" taille={66} couleur={C.violet} />], ["Enfant", <Icone key="p" nom="personne" taille={66} couleur={C.violet} />]].map(([nom, ic], i) => (
          <div key={String(nom)} style={{ width: 250, padding: "20px 0", borderRadius: 30, backgroundColor: C.carte, display: "flex", flexDirection: "column", alignItems: "center", gap: 10, ...vient(t, trois[i] - 0.15, 0, Infinity, "loin") }}>
            {ic}
            <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.encre }}>{nom}</span>
          </div>
        ))}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 985, ...ref, ...vient(t, h5, 0, Infinity) }}>Muslim 1631</div>
    </div>
  );
};

/** h6 et h7 : Bukhari 5027 ; apprendre, puis enseigner. */
const PlanH6: Plan = ({ t, m }) => {
  const a = m.debutPlan("h6"), fin = m.finPlan("h7");
  const app = m.quand("h7", "apprend") - 0.1, ens = m.quand("h7", "l'enseigne") - 0.1;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.25) }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: 270, display: "flex", justifyContent: "center", alignItems: "center", gap: 18, ...vient(t, a, 0, Infinity, "loin") }}>
        <Pastille nom="livreOuvert" taille={80} fond={C.lilas} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 50, color: C.texteSombre }}>Il a dit aussi :</span>
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 420, ...arabe, fontSize: 72, ...vient(t, m.debutPlan("h7") - 0.1) }}>خَيْرُكُمْ مَنْ تَعَلَّمَ الْقُرْآنَ وَعَلَّمَهُ</div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 650, display: "flex", justifyContent: "center", alignItems: "center", gap: 26 }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.encre, backgroundColor: C.lilas, padding: "4px 26px", borderRadius: 18, ...vient(t, app, 0, Infinity, "loin") }}>apprend</span>
        <div style={vient(t, ens - 0.1, 0, Infinity, "gauche")}><Icone nom="fleche" taille={70} couleur={C.blanc} /></div>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.encre, backgroundColor: C.lilas, padding: "4px 26px", borderRadius: 18, ...vient(t, ens, 0, Infinity, "loin") }}>enseigne</span>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 800, ...ref, ...vient(t, app, 0, Infinity) }}>Bukhari 5027</div>
    </div>
  );
};

/** h8 : le livre passe d'une main à l'autre ; le chemin continue hors du cadre. */
const PlanH8: Plan = ({ t, m }) => {
  const a = m.debutPlan("h8"), fin = m.finPlan("h8");
  const ch = courbe((t - m.quand("h8", "continuer") + 0.3) / 0.8);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: 140, top: 420, ...vient(t, a, 0, Infinity, "loin") }}><Pastille nom="livreOuvert" taille={200} /></div>
      <svg style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }} width={1080} height={1000}>
        <path d="M 340 520 C 520 400, 640 700, 1120 560" fill="none" stroke={C.lilas} strokeWidth={14} strokeLinecap="round" strokeDasharray="1200" strokeDashoffset={1200 * (1 - ch)} />
      </svg>
      <div style={{ position: "absolute", left: 0, right: 0, top: 760, display: "flex", justifyContent: "center", ...vient(t, m.quand("h8", "continuer") - 0.2, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 66, color: C.texteSombre }}>Un savoir <span style={{ color: C.encre, backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 14 }}>qui continue</span></span>
      </div>
    </div>
  );
};

const ENFANTS = [{ l: "M", n: "Moussa", c: "#CDB6FA" }, { l: "I", n: "Inès", c: "#E6D8FD" }, { l: "A", n: "Ali", c: "#B79BF0" }, { l: "W", n: "Awa", c: "#D9C6FC" }];
/** h9 : une petite classe d'enfants, dans un ordinateur. */
const PlanH9: Plan = ({ t, m }) => {
  const a = m.debutPlan("h9"), fin = m.finPlan("h9");
  const tour = Math.floor((t - a) / 0.6) % 4;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Ordinateur navigateur={false} style={{ top: 300, ...vient(t, a, 0, Infinity, "bas") }}>
        <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
          <Vignette lettre="K" nom="Sayyida Khadija" teinte={C.lilas} />
          {ENFANTS.map((e, i) => <Vignette key={e.n} lettre={e.l} nom={e.n} teinte={e.c} parle={tour === i} />)}
        </div>
      </Ordinateur>
      <div style={{ position: "absolute", left: 0, right: 0, top: 975, display: "flex", justifyContent: "center", gap: 30 }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 42, color: C.encre, backgroundColor: C.carte, padding: "10px 26px", borderRadius: 999, ...vient(t, m.quand("h9", "six") - 0.2, 0, Infinity, "loin") }}>Dès 6 ans</span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 42, color: C.encre, backgroundColor: C.carte, padding: "10px 26px", borderRadius: 999, ...vient(t, m.quand("h9", "petite") - 0.2, 0, Infinity, "loin") }}>Petite classe</span>
      </div>
    </div>
  );
};

const PlanH10: Plan = ({ t, m }) => {
  const a = m.debutPlan("h10"), fin = m.finPlan("h10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={96} top={300}>Partagez-la</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 470, display: "flex", justifyContent: "center", alignItems: "center", gap: 18, ...vient(t, m.quand("h10", "parent") - 0.2, 0, fin) }}>
        <Pastille nom="fleche" taille={100} fond={C.lilas} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 54, color: C.texteSombre }}>à un parent que vous aimez</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { h1: PlanH1, h2: PlanH2, h3: PlanH3, h6: PlanH6, h8: PlanH8, h9: PlanH9, h10: PlanH10 };

const POSES: Record<string, Pose> = {
  h1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "reflexion"], ["enfants", "interroge"]] },
  h2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["Écoutez", "complice"]], main: "salut", geste: [[0, 1], ["Écoutez", 0]] },
  h3: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  h4: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  h5: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  h6: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  h7: { x: 540, y: 2060, taille: 900, sens: 1, absent: true, visages: [[0, "neutre"]] },
  h8: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], main: "presente", geste: [[0, 1]] },
  h9: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], montre: [["petite", { x: 700, y: 1000 }, 0.9]] },
  h10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "complice"], ["aimez", "sourire"]] },
  h11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  h1: { s: [1.0, 1.06] }, h2: { s: [1.06, 1] }, h3: { s: [1, 1.03] }, h4: { s: [1.03, 1.05] }, h5: { s: [1.05, 1.06] }, h6: { s: [1, 1.03] },
  h7: { s: [1.03, 1.05] }, h8: { s: [1, 1.04] }, h9: { s: [1.04, 1] }, h10: { s: [1.06, 1] }, h11: { s: [1, 1] },
};

export const V07: React.FC = () => (
  <Video m={M07} serie="v07" plans={PLANS} poses={POSES} cams={CAMS} etend={{ h3: "h5", h6: "h7" }} sayyida
    mention={(id) => (id === "h9" ? "Écran de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        {["aumône", "savoir", "enfant"].map((w) => <Son key={w} fichier="inscrire/toc.wav" a={m.quand("h5", w)} volume={0.45} />)}
        <Son fichier="inscrire/appui.wav" a={m.quand("h8", "continuer")} volume={0.45} />
      </>
    )} />
);
