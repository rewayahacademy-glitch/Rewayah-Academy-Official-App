/**
 * V10 · « Et si toute votre famille apprenait le Coran ensemble ? » (masterplan du 20/12/2026,
 * dossier : docs/current/marque/masterplan-videos/V10.md). Présentatrice : Sayyida Khadija.
 *
 * Chacun sa classe (adultes, femmes avec une enseignante, enfants dès 6 ans), dans trois téléphones ; puis le dîner où
 * le petit corrige papa. L'appel à la fin.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, libelle, Ligne, MARGE, Mobile, Pastille, Plan, Pose, TEL, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v10";

const LIGNES: Ligne[] = [
  { id: "k1", texte: "Et si toute votre famille apprenait le Coran ensemble ?", sansSousTitre: true },
  { id: "k2", texte: "Je suis Sayyida Khadija, de Rewayah Academy. Imaginez votre semaine.", apres: 0.1 },
  { id: "k3", texte: "Papa, dans une classe d'adultes." },
  { id: "k4", texte: "Maman, dans une classe de femmes, avec une enseignante." },
  { id: "k5", texte: "Les enfants, dans leur classe, dès six ans." },
  { id: "k6", texte: "Chacun sa classe, toujours avec le même enseignant.", apres: 0.2 },
  { id: "k7", texte: "Et un soir, au dîner…" },
  { id: "k8", texte: "C'est le petit qui corrige papa, tout doucement." },
  { id: "k9", texte: "Papa, cette lettre sort du milieu de la gorge.", apres: 0.2 },
  { id: "k10", texte: "Toute la maison avance. Chacun à sa place.", sansSousTitre: true },
  { id: "k11", texte: "Inscrivez votre famille sur rewayahacademy.com.", dit: "Inscrivez votre famille sur Rewayah academy point com.", sansSousTitre: true },
];
export const M10 = creerMoteur(LIGNES, VOIX, 1.4);

type Cl = { titre: string; ens: { l: string; n: string }; el: { l: string; n: string }[]; badge: string };
const CLASSES: Cl[] = [
  { titre: "Classe d'adultes", ens: { l: "B", n: "Sayyid Bilal" }, el: [{ l: "P", n: "Papa" }, { l: "O", n: "Omar" }, { l: "S", n: "Saïd" }, { l: "Y", n: "Yacine" }], badge: "Adultes" },
  { titre: "Classe de femmes", ens: { l: "K", n: "Sayyida Khadija" }, el: [{ l: "M", n: "Maman" }, { l: "F", n: "Fatou" }, { l: "N", n: "Nadia" }, { l: "R", n: "Rokia" }], badge: "Femmes" },
  { titre: "Classe d'enfants", ens: { l: "K", n: "Sayyida Khadija" }, el: [{ l: "M", n: "Moussa" }, { l: "I", n: "Inès" }, { l: "A", n: "Ali" }, { l: "W", n: "Awa" }], badge: "Dès 6 ans" },
];
const TEINTES = ["#CDB6FA", "#E6D8FD", "#B79BF0", "#D9C6FC"];

/** Le contenu d'un téléphone : une classe, l'enseignant en premier, l'élève de la famille en lavande. */
const Ecran: React.FC<{ c: Cl; t: number; a: number; tour?: number }> = ({ c, t, a, tour = -1 }) => (
  <>
    <div style={{ height: 84 }} />
    <div style={libelle}>{c.titre}</div>
    <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 10, marginTop: 16, height: 520 }}>
      <Vignette lettre={c.ens.l} nom={c.ens.n} teinte={C.lilas} parle={tour < 0} />
      {c.el.map((e, i) => (
        <div key={e.n} style={vient(t, a, i, Infinity, "loin")}>
          <Vignette lettre={e.l} nom={e.n} teinte={TEINTES[i]} parle={tour === i} style={{ height: "100%", boxShadow: i === 0 ? `inset 0 0 0 5px ${C.violet}` : undefined }} />
        </div>
      ))}
    </div>
    <div style={{ display: "flex", justifyContent: "center", marginTop: 16 }}>
      <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 30, color: C.blanc, backgroundColor: C.violet, padding: "8px 22px", borderRadius: 999 }}>{c.badge}</span>
    </div>
  </>
);

const PlanK1: Plan = ({ t, m }) => {
  const fin = m.finPlan("k1");
  const f = m.quand("k1", "famille") - 0.2;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, ...vient(t, f, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 120, letterSpacing: -4, color: C.encre, backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 18 }}>Toute la famille</span>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 84, color: C.texteSombre, letterSpacing: -2, marginTop: 10 }}>ensemble ?</div>
      </div>
      <div style={{ position: "absolute", right: MARGE, top: 560, display: "flex", alignItems: "flex-end", gap: 18 }}>
        {[120, 110, 80].map((s, i) => <div key={i} style={vient(t, m.quand("k1", "ensemble") - 0.3, i, Infinity, "loin")}><Pastille nom="personne" taille={s} fond={i === 1 ? C.lilas : C.carte} couleur={C.encre} /></div>)}
      </div>
    </div>
  );
};

const PlanK2: Plan = ({ t, m }) => {
  const a = m.debutPlan("k2"), fin = m.finPlan("k2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 290, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 640, height: 178 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 520, display: "flex", justifyContent: "center", ...vient(t, m.quand("k2", "Sayyida") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="K" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyida Khadija</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignante</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 720, display: "flex", justifyContent: "center", ...vient(t, m.quand("k2", "semaine") - 0.3, 0, fin, "loin") }}>
        <Pastille nom="calendrier" taille={150} fond={C.lilas} couleur={C.encre} />
      </div>
    </>
  );
};

/** k3, k4, k5 : un téléphone par classe ; k6 : les trois côte à côte, chacun avec son enseignant. */
const unTel = (i: number, id: string): Plan => ({ t, m }) => {
  const a = m.debutPlan(id), fin = m.finPlan(id);
  return <Mobile onglet={1} style={vient(t, a, 0, fin, i % 2 ? "gauche" : "droite")}><Ecran c={CLASSES[i]} t={t} a={a + 0.2} /></Mobile>;
};

const PlanK6: Plan = ({ t, m }) => {
  const a = m.debutPlan("k6"), fin = m.finPlan("k6");
  const s = 0.62;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      {CLASSES.map((c, i) => (
        <div key={c.titre} style={vient(t, a, i, Infinity, "bas")}>
          <div style={{ position: "absolute", left: 0, top: 0, width: 1080, height: 1920, transform: `translate(${30 + i * 345 - TEL.x}px, ${250 - TEL.y}px) scale(${s})`, transformOrigin: `${TEL.x}px ${TEL.y}px` }}>
            <Mobile onglet={1}><Ecran c={c} t={t} a={-10} /></Mobile>
          </div>
        </div>
      ))}
      <div style={{ position: "absolute", left: 0, right: 0, top: 870, display: "flex", justifyContent: "center", ...vient(t, m.quand("k6", "sa classe") - 0.2, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.texteSombre }}>Chacun <span style={{ color: C.encre, backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 14 }}>sa classe</span></span>
      </div>
    </div>
  );
};

/** k7 à k9 : le dîner ; le père lit, le petit corrige doucement : ح, milieu de la gorge. */
const PlanK7: Plan = ({ t, m }) => {
  const a = m.debutPlan("k7"), fin = m.finPlan("k9");
  const bulle = m.debutPlan("k8"), corr = m.debutPlan("k9");
  const c = courbe((t - corr) / 0.4);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.25) }}>
      <div style={{ position: "absolute", left: MARGE, top: 270, fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.texteSombre, ...vient(t, a, 0, Infinity, "gauche") }}>Un soir, au dîner…</div>
      {/* La table, vue de côté, et deux assiettes. */}
      <div style={{ position: "absolute", left: 90, right: 90, top: 860, height: 26, borderRadius: 13, backgroundColor: C.encre, ...vient(t, a + 0.1, 0, Infinity, "bas") }} />
      {[300, 700].map((x, i) => <div key={x} style={{ position: "absolute", left: x, top: 832, width: 120, height: 28, borderRadius: "0 0 60px 60px", backgroundColor: C.carte, ...vient(t, a + 0.2, i, Infinity, "loin") }} />)}
      {/* La bulle du père : ٱلْحَمْدُ, le ح allumé quand le petit corrige. */}
      <div style={{ position: "absolute", left: 120, top: 400, padding: "20px 40px", borderRadius: 40, backgroundColor: C.carte, ...vient(t, bulle, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.coran, fontSize: 96, color: C.encre, direction: "rtl" }}>ٱلْ<span style={{ color: c > 0.5 ? C.violet : C.encre }}>حَ</span>مْدُ</span>
      </div>
      <div style={{ position: "absolute", left: 120, top: 610, display: "flex", alignItems: "center", gap: 14, ...vient(t, m.quand("k8", "corrige") - 0.2, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 52, color: C.texteSombre }}>Le petit <span style={{ color: C.encre, backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 14 }}>corrige papa</span></span>
      </div>
      <div style={{ position: "absolute", right: MARGE, top: 400, display: "flex", flexDirection: "column", alignItems: "center", gap: 10, opacity: c, transform: `scale(${0.8 + 0.2 * c})` }}>
        <span style={{ fontFamily: P.arabe, fontSize: 200, lineHeight: 1.1, color: C.blanc }}>ح</span>
        <span style={{ display: "flex", alignItems: "center", gap: 8, padding: "8px 18px", borderRadius: 999, backgroundColor: C.carte, fontFamily: P.titre, fontWeight: 800, fontSize: 28, color: C.encre }}>
          <Icone nom="son" taille={28} couleur={C.violet} />Milieu de la gorge
        </span>
      </div>
    </div>
  );
};

const PlanK10: Plan = ({ t, m }) => {
  const a = m.debutPlan("k10"), fin = m.finPlan("k10");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 290, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}><Pastille nom="maison" taille={170} fond={C.lilas} couleur={C.encre} /></div>
      <Gros t={t} a={m.quand("k10", "avance") - 0.3} fin={fin} taille={84} top={500}>Toute la maison avance.</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 640, display: "flex", justifyContent: "center", ...vient(t, m.quand("k10", "Chacun") - 0.2, 0, fin, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.encre, backgroundColor: C.lilas, padding: "0 0.2em", borderRadius: 16 }}>Chacun à sa place.</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { k1: PlanK1, k2: PlanK2, k3: unTel(0, "k3"), k4: unTel(1, "k4"), k5: unTel(2, "k5"), k6: PlanK6, k7: PlanK7, k10: PlanK10 };

const POSES: Record<string, Pose> = {
  k1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "enthousiaste"], ["ensemble", "sourire"]] },
  k2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["Imaginez", "complice"]], main: "salut", geste: [[0, 1], ["Imaginez", 0]] },
  k3: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "sourire"]], montre: [["Papa", { x: 420, y: 560 }, 0.95]] },
  k4: { x: 870, y: 2090, taille: 880, sens: -1, visages: [[0, "sourire"]], montre: [["Maman", { x: 660, y: 560 }, 0.95]] },
  k5: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "enthousiaste"]], montre: [["enfants", { x: 420, y: 560 }, 0.95]] },
  k6: { x: 540, y: 2140, taille: 1000, sens: 1, face: 1, visages: [[0, "sourire"]], main: "presente", geste: [[0, 1]] },
  k7: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "complice"]] },
  k8: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], montre: [["corrige", { x: 300, y: 480 }, 0.9]] },
  k9: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "rire"]] },
  k10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]] },
  k11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  k1: { s: [1.0, 1.06] }, k2: { s: [1.06, 1] }, k3: { s: [1, 1.03] }, k4: { s: [1.03, 1] }, k5: { s: [1, 1.03] }, k6: { s: [1.03, 1] },
  k7: { s: [1, 1.03] }, k8: { s: [1.03, 1.05] }, k9: { s: [1.05, 1.06] }, k10: { s: [1.06, 1] }, k11: { s: [1, 1] },
};

export const V10: React.FC = () => (
  <Video m={M10} serie="v10" plans={PLANS} poses={POSES} cams={CAMS} etend={{ k7: "k9" }} sayyida
    mention={(id) => (["k3", "k4", "k5", "k6"].includes(id) ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        {["k3", "k4", "k5"].map((id) => <Son key={id} fichier="inscrire/toc.wav" a={m.debutPlan(id) + 0.2} volume={0.45} />)}
        <Son fichier="inscrire/appui.wav" a={m.quand("k6", "sa classe")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.debutPlan("k9")} volume={0.45} />
      </>
    )} />
);
