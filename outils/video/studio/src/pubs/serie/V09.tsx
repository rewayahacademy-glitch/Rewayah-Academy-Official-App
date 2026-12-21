/**
 * V09 · « Le Coran en ligne, ça marche vraiment ? » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V09.md).
 *
 * Trois conditions, chacune dessinée dans un appareil et cochée : un enseignant en direct, un rythme fixe avec le même
 * enseignant, être écouté et suivi. Le parent qui regarde : dans l'application, le tuteur entre dans la salle sans micro.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, libelle, Ligne, MARGE, Mobile, Ordinateur, Pastille, Plan, Pose, valeur, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v09";

const LIGNES: Ligne[] = [
  { id: "j1", texte: "Le Coran en ligne, ça marche vraiment ?", sansSousTitre: true },
  { id: "j2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. Honnêtement : ça dépend.", apres: 0.1 },
  { id: "j3", texte: "Ça dépend de trois choses." },
  { id: "j4", texte: "Un : un enseignant en direct, pas une vidéo enregistrée." },
  { id: "j5", texte: "Il vous entend et vous corrige tout de suite.", apres: 0.2 },
  { id: "j6", texte: "Deux : un rythme fixe, toujours avec le même enseignant.", apres: 0.2 },
  { id: "j7", texte: "Trois : être écouté et suivi." },
  { id: "j8", texte: "Chacun est écouté à son tour, et les parents peuvent regarder.", apres: 0.2 },
  { id: "j9", texte: "À Rewayah, nos classes sont construites sur ces trois choses." },
  { id: "j10", texte: "Laquelle compte le plus pour vous ? En commentaire.", sansSousTitre: true },
  { id: "j11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M09 = creerMoteur(LIGNES, VOIX, 1.4);

const CHOSES = ["En direct", "Même rythme, même enseignant", "Écouté et suivi"];

/** La liste des trois choses ; `coches` : combien sont cochées. */
const Liste: React.FC<{ t: number; a: number; coches: number; style?: React.CSSProperties; petit?: boolean }> = ({ t, a, coches, style, petit }) => (
  <div style={{ display: "flex", flexDirection: "column", gap: petit ? 14 : 22, ...style }}>
    {CHOSES.map((c, i) => {
      const on = i < coches;
      return (
        <div key={c} style={{ display: "flex", alignItems: "center", gap: 22, padding: petit ? "16px 22px" : "24px 28px", borderRadius: 30, backgroundColor: on ? C.carte : rgba(C.carte, 0.12), ...vient(t, a, i, Infinity, "gauche") }}>
          <div style={{ width: petit ? 60 : 80, height: petit ? 60 : 80, borderRadius: 40, backgroundColor: on ? C.lavande : "transparent", boxShadow: on ? "none" : `inset 0 0 0 4px ${rgba(C.lilas, 0.5)}`, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: petit ? 34 : 44, color: on ? C.encre : C.lilas }}>
            {on ? <Icone nom="coche" taille={petit ? 36 : 46} couleur={C.encre} /> : i + 1}
          </div>
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: petit ? 38 : 46, color: on ? C.encre : C.texteSombre }}>{c}</span>
        </div>
      );
    })}
  </div>
);

const PlanJ1: Plan = ({ t, m }) => {
  const fin = m.finPlan("j1");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 280, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 84, color: C.texteSombre, letterSpacing: -2 }}>Le Coran en ligne :</div>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 160, lineHeight: 1, letterSpacing: -6, color: C.lavande, ...vient(t, 0.25, 0, Infinity, "loin") }}>ça marche ?</div>
    </div>
  );
};

const PlanJ2: Plan = ({ t, m }) => {
  const a = m.debutPlan("j2"), fin = m.finPlan("j2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 290, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 640, height: 178 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 520, display: "flex", justifyContent: "center", ...vient(t, m.quand("j2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
      <Gros t={t} a={m.quand("j2", "ça dépend") - 0.1} fin={fin} taille={120} top={700} couleur={C.lavande}>Ça dépend.</Gros>
    </>
  );
};

const PlanJ3: Plan = ({ t, m }) => {
  const a = m.debutPlan("j3"), fin = m.finPlan("j3");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 90, color: C.texteSombre, marginBottom: 30, ...vient(t, a) }}><span style={{ color: C.lavande }}>3</span> choses</div>
      <Liste t={t} a={a + 0.2} coches={0} />
    </div>
  );
};

/** j4 et j5 : la vidéo enregistrée (barrée) contre l'enseignant en direct, qui vous entend et vous corrige. */
const PlanJ4: Plan = ({ t, m }) => {
  const a = m.debutPlan("j4"), fin = m.finPlan("j5");
  const barre = courbe((t - m.quand("j4", "pas une vidéo") + 0.1) / 0.3);
  const ent = m.quand("j5", "entend") - 0.1, cor = m.quand("j5", "corrige") - 0.1;
  const aller = courbe((t - ent) / 0.5), retour = courbe((t - cor) / 0.5);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, top: 268, display: "flex", alignItems: "center", gap: 18, ...vient(t, a, 0, Infinity, "gauche") }}>
        <span style={{ width: 70, height: 70, borderRadius: 35, backgroundColor: C.lavande, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 44, color: C.encre }}>1</span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En direct</span>
      </div>
      <Ordinateur navigateur={false} style={{ top: 365, ...vient(t, a + 0.1, 0, Infinity, "bas") }}>
        <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
          <div style={{ position: "relative", borderRadius: 22, backgroundColor: rgba(C.lilas, 0.12), display: "flex", alignItems: "center", justifyContent: "center", opacity: 1 - 0.5 * barre }}>
            <div style={{ width: 0, height: 0, borderTop: "40px solid transparent", borderBottom: "40px solid transparent", borderLeft: `66px solid ${C.lilas}`, marginLeft: 16 }} />
            <span style={{ position: "absolute", left: 16, bottom: 12, fontFamily: P.texte, fontWeight: 700, fontSize: 24, color: C.lilas }}>Vidéo enregistrée</span>
            <div style={{ position: "absolute", left: 30, right: 30, top: "50%", height: 10, borderRadius: 5, backgroundColor: C.lavande, transform: `rotate(-24deg) scaleX(${barre})` }} />
          </div>
          <div style={{ position: "relative" }}>
            <Vignette lettre="B" nom="Sayyid Bilal" teinte={C.lavande} parle style={{ height: "100%" }} />
            <span style={{ position: "absolute", right: 14, top: 14, display: "flex", alignItems: "center", gap: 8, padding: "6px 14px", borderRadius: 999, backgroundColor: C.carte, fontFamily: P.titre, fontWeight: 800, fontSize: 22, color: C.encre, ...vient(t, m.quand("j4", "direct") - 0.1, 0, Infinity, "loin") }}>
              <span style={{ width: 14, height: 14, borderRadius: 7, backgroundColor: C.violet, opacity: 0.5 + 0.5 * Math.sin(t * 8) }} />En direct
            </span>
          </div>
        </div>
      </Ordinateur>
      <div style={{ position: "absolute", left: 0, right: 0, top: 975, display: "flex", justifyContent: "center", gap: 60 }}>
        <div style={{ opacity: aller, transform: `translateY(${(1 - aller) * 30}px)`, display: "flex", alignItems: "center", gap: 12 }}><Pastille nom="son" taille={64} /><span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre }}>Il entend</span></div>
        <div style={{ opacity: retour, transform: `translateY(${(1 - retour) * 30}px)`, display: "flex", alignItems: "center", gap: 12 }}><Pastille nom="coche" taille={64} fond={C.lavande} couleur={C.encre} /><span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre }}>Il corrige</span></div>
      </div>
    </div>
  );
};

/** j6 : la classe dans le téléphone ; trois jours, même heure, même enseignant. */
const PlanJ6: Plan = ({ t, m }) => {
  const a = m.debutPlan("j6"), fin = m.finPlan("j6");
  const lp = courbe((t - m.quand("j6", "même enseignant") + 0.1) / 0.3);
  return (
    <Mobile onglet={1} style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
      <div style={libelle}>Votre classe</div>
      <div style={{ display: "flex", gap: 14, marginTop: 20 }}>
        {["Lun.", "Mer.", "Ven."].map((j, i) => {
          const on = t > m.quand("j6", "rythme") + i * 0.15;
          return (
            <div key={j} style={{ flex: 1, padding: "20px 0", borderRadius: 24, textAlign: "center", backgroundColor: on ? C.violet : C.creux }}>
              <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 38, color: on ? C.blanc : C.encre }}>{j}</div>
              <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: on ? C.lilas : C.doux, marginTop: 4 }}>19 h</div>
            </div>
          );
        })}
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 20, marginTop: 28, padding: 16, borderRadius: 28, backgroundColor: rgba(C.lilasPale, lp), boxShadow: `inset 0 0 0 ${3 * lp}px ${rgba(C.lavande, lp)}` }}>
        <Avatar lettre="B" teinte="#CDB6FA" taille={84} />
        <div>
          <div style={valeur}>Sayyid Bilal</div>
          <div style={{ ...libelle, marginTop: 4 }}>Toujours le même</div>
        </div>
      </div>
    </Mobile>
  );
};

/** j7 et j8 : écouté et suivi ; la classe, chacun à son tour ; le parent regarde, sans micro. */
const ELEVES = [{ l: "F", n: "Fatou", c: "#CDB6FA" }, { l: "K", n: "Karim", c: "#E6D8FD" }, { l: "A", n: "Aminata", c: "#B79BF0" }, { l: "V", n: "Vous", c: C.lilas }];
const PlanJ7: Plan = ({ t, m }) => {
  const a = m.debutPlan("j7"), fin = m.finPlan("j8");
  const classe = m.debutPlan("j8");
  const tour = Math.floor((t - m.quand("j8", "à son tour")) / 0.4);
  const parent = m.quand("j8", "parents") - 0.1;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, top: 268, display: "flex", alignItems: "center", gap: 18, ...vient(t, a, 0, Infinity, "gauche") }}>
        <span style={{ width: 70, height: 70, borderRadius: 35, backgroundColor: C.lavande, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 44, color: C.encre }}>3</span>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>Écouté et suivi</span>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 470, display: "flex", justifyContent: "center", gap: 40, opacity: 1 - courbe((t - classe) / 0.25) }}>
        <div style={vient(t, m.quand("j7", "écouté") - 0.1, 0, Infinity, "loin")}><Pastille nom="son" taille={180} /></div>
        <div style={vient(t, m.quand("j7", "suivi") - 0.1, 0, Infinity, "loin")}><Pastille nom="chemin" taille={180} fond={C.lavande} couleur={C.encre} /></div>
      </div>
      <Ordinateur navigateur={false} style={{ top: 365, ...vient(t, classe, 0, Infinity, "bas") }}>
        <div style={{ position: "absolute", inset: 18, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 14 }}>
          <Vignette lettre="B" nom="Sayyid Bilal" teinte={C.lavande} parle={tour < 0} />
          {ELEVES.map((e, i) => <Vignette key={e.n} lettre={e.l} nom={e.n} teinte={e.c} parle={tour >= 0 && t < parent + 0.6 && tour % ELEVES.length === i} />)}
          <div style={{ borderRadius: 22, backgroundColor: rgba(C.lilas, 0.12), display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 10, boxShadow: t > parent ? `inset 0 0 0 4px ${C.lavande}` : "none", ...vient(t, parent, 0, Infinity, "loin") }}>
            <div style={{ display: "flex", gap: 10 }}>
              <Icone nom="oeil" taille={48} couleur={C.lavande} />
              <Icone nom="microCoupe" taille={48} couleur={C.lilas} />
            </div>
            <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 26, color: C.blanc }}>Parent · regarde</span>
          </div>
        </div>
      </Ordinateur>
    </div>
  );
};

/** j9 : les trois choses cochées, sous le logo. */
const PlanJ9: Plan = ({ t, m }) => {
  const a = m.debutPlan("j9"), fin = m.finPlan("j9");
  const c0 = m.quand("j9", "construites") - 0.2;
  const coches = Math.min(3, Math.max(0, Math.floor((t - c0) / 0.3) + 1));
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 270, opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ display: "flex", justifyContent: "center", ...vient(t, a, 0, Infinity, "loin") }}><Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 520, height: 145 }} /></div>
      <Liste t={t} a={a + 0.15} coches={coches} petit style={{ marginTop: 34 }} />
    </div>
  );
};

const PlanJ10: Plan = ({ t, m }) => {
  const a = m.debutPlan("j10"), fin = m.finPlan("j10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={120} top={290}>Laquelle ?</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 470, display: "flex", justifyContent: "center", gap: 40 }}>
        {[1, 2, 3].map((n, i) => (
          <div key={n} style={{ width: 170, height: 170, borderRadius: 85, backgroundColor: C.carte, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 110, color: C.violet, ...vient(t, a + 0.3, i, fin, "loin") }}>{n}</div>
        ))}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 720, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, m.quand("j10", "commentaire") - 0.3, 0, fin) }}>
        <Pastille nom="plus" taille={90} fond={C.lavande} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En commentaire</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { j1: PlanJ1, j2: PlanJ2, j3: PlanJ3, j4: PlanJ4, j6: PlanJ6, j7: PlanJ7, j9: PlanJ9, j10: PlanJ10 };

const POSES: Record<string, Pose> = {
  j1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["vraiment", "etonne"]] },
  j2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["Honnêtement", "reflexion"]], main: "salut", geste: [[0, 1], ["Honnêtement", 0]] },
  j3: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "complice"]], main: "presente", geste: [[0, 1]] },
  j4: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "neutre"]], montre: [["pas une", { x: 300, y: 600 }, 0.9]] },
  j5: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], main: "presente", geste: [[0, 1]] },
  j6: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "neutre"], ["même", "sourire"]], montre: [["rythme", { x: 540, y: 430 }, 0.95], ["même enseignant", { x: 420, y: 560 }, 1]] },
  j7: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "neutre"]], main: "presente", geste: [[0, 1]] },
  j8: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], montre: [["parents", { x: 820, y: 760 }, 1]] },
  j9: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "sourire"]], montre: [["construites", { x: 300, y: 560 }, 0.9]] },
  j10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "interroge"], ["commentaire", "complice"]] },
  j11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  j1: { s: [1.0, 1.07] }, j2: { s: [1.06, 1] }, j3: { s: [1, 1.04] }, j4: { s: [1, 1.02] }, j5: { s: [1.02, 1.04] }, j6: { s: [1, 1.04] },
  j7: { s: [1, 1.02] }, j8: { s: [1.02, 1.04] }, j9: { s: [1.04, 1] }, j10: { s: [1.08, 1] }, j11: { s: [1, 1] },
};

export const V09: React.FC = () => (
  <Video m={M09} serie="v09" plans={PLANS} poses={POSES} cams={CAMS} etend={{ j4: "j5", j7: "j8" }}
    mention={(id) => (["j4", "j5", "j6", "j8"].includes(id) ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/toc.wav" a={m.quand("j3", "trois")} volume={0.5} />
        <Son fichier="inscrire/toc.wav" a={m.quand("j4", "pas une vidéo")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("j5", "corrige")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("j8", "parents")} volume={0.5} />
        {[0, 1, 2].map((k) => <Son key={k} fichier="inscrire/toc.wav" a={m.quand("j9", "construites") - 0.2 + k * 0.3} volume={0.45} />)}
      </>
    )} />
);
