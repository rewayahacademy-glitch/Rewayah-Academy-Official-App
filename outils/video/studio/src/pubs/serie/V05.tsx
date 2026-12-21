/**
 * V05 · « Qui enseigne vraiment le Coran en ligne ? » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V05.md).
 *
 * Trois chiffres lus en base le 20/12/2026 (près de 400 enseignants acceptés, 28 pays, 17 langues), à relire la veille de
 * la publication. Aucun pays nommé, aucun contour de pays. Les langues montrées sont celles du questionnaire d'inscription
 * (« Langue des explications »).
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, libelle, Ligne, MARGE, Mobile, Ordinateur, Pastille, Plan, Pose, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v05";

const LIGNES: Ligne[] = [
  { id: "f1", texte: "Qui enseigne vraiment le Coran en ligne ?", sansSousTitre: true },
  { id: "f2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Voici la réponse.", apres: 0.1 },
  { id: "f3", texte: "Près de quatre cents enseignants déjà acceptés chez nous." },
  { id: "f4", texte: "Ils vivent dans vingt-huit pays." },
  { id: "f5", texte: "Et ensemble, ils parlent dix-sept langues.", apres: 0.2 },
  { id: "f6", texte: "Vous choisissez la langue des explications à l'inscription." },
  { id: "f7", texte: "Français, anglais, poular, et d'autres encore.", apres: 0.2 },
  { id: "f8", texte: "On vous apprend à lire le Coran. Les explications, dans votre langue." },
  { id: "f9", texte: "Et votre classe garde toujours le même enseignant.", apres: 0.2 },
  { id: "f10", texte: "Dans quelle langue aimeriez-vous apprendre ? Dites-le en commentaire.", sansSousTitre: true },
  { id: "f11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M05 = creerMoteur(LIGNES, VOIX, 1.4);

/** Un globe sans frontières : méridiens, parallèles, des points qui s'allument. */
const hasard = (k: number) => { const x = Math.sin(k * 12.9898) * 43758.5453; return x - Math.floor(x); };
const POINTS = Array.from({ length: 28 }, (_, i) => {
  const a = hasard(i + 1) * Math.PI * 2, r = 0.15 + 0.78 * Math.sqrt(hasard(i + 101));
  return { x: Math.cos(a) * r, y: Math.sin(a) * r * 0.85 };
});
const Globe: React.FC<{ t: number; taille: number; allumes: number; tourne?: number }> = ({ t, taille, allumes, tourne = 1 }) => {
  const d = (t * 14 * tourne) % 60;
  return (
    <svg width={taille} height={taille} viewBox="-110 -110 220 220">
      <defs><clipPath id="sphere"><circle r={100} /></clipPath></defs>
      <circle r={100} fill={C.nuitViolette} stroke={C.lavande} strokeWidth={3} />
      <g clipPath="url(#sphere)" stroke={rgba(C.lilas, 0.35)} strokeWidth={1.6} fill="none">
        {[-60, -30, 0, 30, 60].map((y) => <ellipse key={y} cx={0} cy={y} rx={Math.sqrt(1e4 - y * y)} ry={8} />)}
        {[-120, -60, 0, 60, 120].map((k) => {
          const x = ((k + d + 180) % 240) - 120;
          return <ellipse key={k} cx={0} cy={0} rx={Math.abs(x) * 0.83} ry={100} />;
        })}
      </g>
      {POINTS.map((p, i) => i < allumes && (
        <g key={i}>
          <circle cx={p.x * 92} cy={p.y * 92} r={9} fill={rgba(C.lavande, 0.3)} />
          <circle cx={p.x * 92} cy={p.y * 92} r={4.5} fill={C.lavande} />
        </g>
      ))}
    </svg>
  );
};

const PlanF1: Plan = ({ t, m }) => {
  const fin = m.finPlan("f1");
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 270 }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 150, lineHeight: 0.95, letterSpacing: -5, color: C.texteSombre }}>Qui <span style={{ color: C.lavande }}>enseigne</span></div>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 84, letterSpacing: -2, color: C.texteSombre, marginTop: 6 }}>vraiment ?</div>
      </div>
      <div style={{ position: "absolute", right: 40, top: 560, ...vient(t, 0.3, 0, fin, "droite") }}><Globe t={t} taille={260} allumes={0} /></div>
    </div>
  );
};

const PlanF2: Plan = ({ t, m }) => {
  const a = m.debutPlan("f2"), fin = m.finPlan("f2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("f2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** f3 : la grille d'avatars se remplit ; le compteur monte. */
const LETTRES = "AMFKSYOBIDHRTNLZ";
const TEINTES = ["#CDB6FA", "#E6D8FD", "#B79BF0", "#DCCAFD", C.lavande];
const PlanF3: Plan = ({ t, m }) => {
  const a = m.debutPlan("f3"), fin = m.finPlan("f3");
  const k = courbe((t - m.quand("f3", "Près")) / 1.6);
  const n = Math.round(400 * k);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, display: "grid", gridTemplateColumns: "repeat(8, 1fr)", gap: 12 }}>
        {Array.from({ length: 40 }, (_, i) => (
          <div key={i} style={{ opacity: courbe((k * 40 - i) / 2), transform: `scale(${0.6 + 0.4 * courbe((k * 40 - i) / 2)})` }}>
            <Avatar lettre={LETTRES[(i * 7) % LETTRES.length]} teinte={TEINTES[i % TEINTES.length]} taille={80} />
          </div>
        ))}
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 760, textAlign: "center", ...vient(t, a + 0.2) }}>
        <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 52, color: C.douxSombre }}>près de </span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 130, letterSpacing: -4, color: C.texteSombre }}>{n}</span>
        <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 46, color: C.lavande }}>enseignants acceptés</div>
      </div>
    </div>
  );
};

/** f4 et f5 : le globe ; 28 points ; 17 bulles. */
const PlanF4: Plan = ({ t, m }) => {
  const a = m.debutPlan("f4"), fin = m.finPlan("f5");
  const allumes = Math.round(28 * courbe((t - m.quand("f4", "vingt")) / 1.0));
  const tB = m.quand("f5", "dix-sept") - 0.3;
  const bulles = Math.round(17 * courbe((t - tB) / 1.1));
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: 320, top: 380, ...vient(t, a, 0, Infinity, "loin") }}><Globe t={t} taille={440} allumes={allumes} /></div>
      {Array.from({ length: 17 }, (_, i) => {
        const ang = -Math.PI / 2 + (i / 17) * Math.PI * 2, R = 290;
        const e = courbe(bulles - i);
        return (
          <div key={i} style={{ position: "absolute", left: 540 + Math.cos(ang) * R * e - 36, top: 600 + Math.sin(ang) * R * 0.92 * e - 30, opacity: e }}>
            <svg width={72} height={60} viewBox="0 0 72 60"><path d="M10 4 H62 Q68 4 68 10 V36 Q68 42 62 42 H30 L16 54 L18 42 H10 Q4 42 4 36 V10 Q4 4 10 4 Z" fill={C.lilas} /></svg>
          </div>
        );
      })}
      <div style={{ position: "absolute", left: MARGE, top: 880, ...vient(t, m.quand("f4", "vingt") - 0.1, 0, Infinity, "gauche") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 120, letterSpacing: -4, color: C.texteSombre }}>28</span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 54, color: C.lavande }}> pays</span>
      </div>
      <div style={{ position: "absolute", right: MARGE, top: 880, ...vient(t, tB, 0, Infinity, "droite") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 120, letterSpacing: -4, color: C.texteSombre }}>17</span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 54, color: C.lavande }}> langues</span>
      </div>
    </div>
  );
};

/** f6 et f7 : le questionnaire d'inscription ; la langue choisie. */
const LANGUES = ["Français", "Anglais", "Poular", "Haoussa", "Wolof", "Bambara"];
const PlanF6: Plan = ({ t, m }) => {
  const a = m.debutPlan("f6"), fin = m.finPlan("f7");
  const choix = ["Français", "anglais", "poular"].map((w) => m.quand("f7", w));
  const sel = choix.reduce((acc, c, i) => (t >= c ? i : acc), -1);
  return (
    <Mobile style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
      <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
        <Icone nom="globe" taille={32} couleur={C.violet} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 31, color: C.encre, whiteSpace: "nowrap" }}>Langue des explications</span>
      </div>
      <div style={{ ...libelle, marginTop: 8 }}>Les cours se font dans cette langue.</div>
      <div style={{ marginTop: 22, display: "flex", flexDirection: "column", gap: 12 }}>
        {LANGUES.map((l, i) => {
          const on = i === sel;
          return (
            <div key={l} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", padding: "20px 22px", borderRadius: 22, backgroundColor: on ? C.lilasPale : C.creux, boxShadow: on ? `inset 0 0 0 3px ${C.violet}` : "none" }}>
              <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 36, color: C.encre }}>{l}</span>
              <div style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: on ? C.violet : "transparent", boxShadow: on ? "none" : `inset 0 0 0 3px ${C.doux}`, display: "flex", alignItems: "center", justifyContent: "center" }}>
                {on && <Icone nom="coche" taille={26} couleur={C.blanc} />}
              </div>
            </div>
          );
        })}
      </div>
    </Mobile>
  );
};

/** f8 : lire le Coran ; les explications dans votre langue. */
const PlanF8: Plan = ({ t, m }) => {
  const a = m.debutPlan("f8"), fin = m.finPlan("f8");
  const b = m.quand("f8", "Les explications") - 0.1;
  const carte = (icone: "livreOuvert" | "son", titre: string, sous: string, a0: number, de: "gauche" | "droite") => (
    <div style={{ flex: 1, padding: "34px 20px", borderRadius: 40, backgroundColor: C.carte, textAlign: "center", ...vient(t, a0, 0, fin, de) }}>
      <div style={{ display: "flex", justifyContent: "center" }}><Pastille nom={icone} taille={130} fond={C.lilasPale} /></div>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 44, color: C.encre, marginTop: 22, lineHeight: 1.05 }}>{titre}</div>
      <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 30, color: C.violet, marginTop: 10 }}>{sous}</div>
    </div>
  );
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 330, display: "flex", gap: 26 }}>
      {carte("livreOuvert", "Lire le Coran", "le texte arabe", a + 0.05, "gauche")}
      {carte("son", "Les explications", "dans votre langue", b, "droite")}
    </div>
  );
};

/** f9 : la classe dans l'ordinateur ; les jours passent, l'enseignant reste. */
const JOURS = ["Lun.", "Mer.", "Ven.", "Lun.", "Mer.", "Ven."];
const PlanF9: Plan = ({ t, m }) => {
  const a = m.debutPlan("f9"), fin = m.finPlan("f9");
  const j = Math.min(JOURS.length - 1, Math.max(0, Math.floor((t - a - 0.3) / 0.45)));
  return (
    <Ordinateur navigateur={false} style={vient(t, a, 0, fin, "bas")}>
      <div style={{ position: "absolute", left: 18, right: 18, top: 14, display: "flex", alignItems: "center", gap: 12 }}>
        <Icone nom="calendrier" taille={30} couleur={C.lavande} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 30, color: C.blanc }}>{JOURS[j]} · 19 h</span>
      </div>
      <div style={{ position: "absolute", inset: "64px 18px 18px", display: "grid", gridTemplateColumns: "1.4fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
        <div style={{ gridRow: "1 / span 2", position: "relative" }}>
          <Vignette lettre="B" nom="Sayyid Bilal · le même" teinte={C.lavande} parle style={{ height: "100%" }} />
        </div>
        {[{ l: "F", n: "Fatou", c: "#CDB6FA" }, { l: "K", n: "Karim", c: "#E6D8FD" }, { l: "A", n: "Aminata", c: "#B79BF0" }, { l: "V", n: "Vous", c: C.lilas }].map((e) => (
          <Vignette key={e.n} lettre={e.l} nom={e.n} teinte={e.c} />
        ))}
      </div>
    </Ordinateur>
  );
};

/** f10 : « Votre langue ? » ; des bulles autour. */
const PlanF10: Plan = ({ t, m }) => {
  const a = m.debutPlan("f10"), fin = m.finPlan("f10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={120} top={300}>Votre langue ?</Gros>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 500, display: "flex", flexWrap: "wrap", justifyContent: "center", gap: 16 }}>
        {["Français", "English", "Poular", "Wolof", "Haoussa", "…"].map((l, i) => (
          <span key={l} style={{ padding: "14px 26px", borderRadius: 999, backgroundColor: i === 5 ? rgba(C.lilas, 0.25) : C.carte, fontFamily: P.titre, fontWeight: 800, fontSize: 40, color: i === 5 ? C.texteSombre : C.encre, ...vient(t, a + 0.3, i, fin, "loin") }}>{l}</span>
        ))}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 760, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, m.quand("f10", "Dites") - 0.1, 0, fin) }}>
        <Pastille nom="plus" taille={90} fond={C.lavande} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En commentaire</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { f1: PlanF1, f2: PlanF2, f3: PlanF3, f4: PlanF4, f6: PlanF6, f8: PlanF8, f9: PlanF9, f10: PlanF10 };

const POSES: Record<string, Pose> = {
  f1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["vraiment", "etonne"]] },
  f2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["réponse", "complice"]], main: "salut", geste: [[0, 1]] },
  f3: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"], ["acceptés", "sourire"]], main: "presente", geste: [[0, 1]] },
  f4: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], montre: [["vingt", { x: 540, y: 580 }, 0.9]] },
  f5: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "enthousiaste"]], main: "presente", geste: [[0, 1]] },
  f6: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "neutre"]], montre: [["langue", { x: 540, y: 400 }, 0.95]] },
  f7: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "sourire"]], montre: [["Français", { x: 540, y: 400 }, 0.95]] },
  f8: { x: 540, y: 2120, taille: 1000, sens: 1, face: 1, visages: [[0, "neutre"], ["explications", "sourire"]] },
  f9: { x: 870, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], montre: [["même", { x: 330, y: 560 }, 0.95]] },
  f10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "interroge"], ["Dites", "complice"]] },
  f11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  f1: { s: [1.0, 1.06] }, f2: { s: [1.06, 1] }, f3: { s: [1, 1.04] }, f4: { s: [1.04, 1.02] }, f5: { s: [1.02, 1.06] }, f6: { s: [1, 1.03] },
  f7: { s: [1.03, 1.05] }, f8: { s: [1.06, 1] }, f9: { s: [1, 1.04], y: [20, 0] }, f10: { s: [1.08, 1] }, f11: { s: [1, 1] },
};

export const V05: React.FC = () => (
  <Video m={M05} serie="v05" plans={PLANS} poses={POSES} cams={CAMS} etend={{ f4: "f5", f6: "f7" }}
    mention={(id) => (["f6", "f7", "f9"].includes(id) ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/toc.wav" a={m.quand("f3", "Près")} volume={0.5} />
        <Son fichier="inscrire/toc.wav" a={m.quand("f4", "vingt")} volume={0.5} />
        <Son fichier="inscrire/passage.wav" a={m.quand("f5", "dix-sept") - 0.3} volume={0.5} />
        {["Français", "anglais", "poular"].map((w) => <Son key={w} fichier="inscrire/toc.wav" a={m.quand("f7", w)} volume={0.45} />)}
        <Son fichier="inscrire/appui.wav" a={m.quand("f9", "même")} volume={0.5} />
      </>
    )} />
);
