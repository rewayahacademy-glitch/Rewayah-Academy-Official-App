/**
 * V08 · « Vous faites peut-être ces trois erreurs » (masterplan du 20/12/2026, dossier : docs/current/marque/masterplan-videos/V08.md).
 *
 * Trois règles du programme, chacune dessinée : le point de sortie (ح milieu, ه fond de la gorge), la voyelle brève ou
 * longue (un temps, deux temps), la chadda (la lettre doublée). رَبِّ et Al-Fatiha 1:2 recopiés de Tanzil (migration 0013),
 * en UthmanicHafs ; les lettres seules en Uthman Taha Naskh. Aucune récitation.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { LIEUX, TeteProfil } from "../../composants/TeteProfil";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, Ligne, MARGE, Ordinateur, Pastille, Plan, Pose, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v08";

const LIGNES: Ligne[] = [
  { id: "i1", texte: "Vous faites peut-être ces trois erreurs.", sansSousTitre: true },
  { id: "i2", texte: "Je suis Sayyid Bilal, de Rewayah Academy. On les corrige ensemble.", apres: 0.1 },
  { id: "i3", texte: "Un : confondre deux lettres proches." },
  { id: "i4", texte: "Celle-ci sort du milieu de la gorge. Celle-là, du fond.", apres: 0.3 },
  { id: "i5", texte: "Deux : raccourcir une voyelle longue." },
  { id: "i6", texte: "Ici, un temps. Là, deux temps. Le sens peut changer.", apres: 0.3 },
  { id: "i7", texte: "Trois : oublier la chadda." },
  { id: "i8", texte: "Ce petit signe double la lettre. Dans ce mot de la Fatiha, on appuie.", apres: 0.3 },
  { id: "i9", texte: "À Rewayah, votre enseignant vous écoute à votre tour, à chaque séance." },
  { id: "i10", texte: "Laquelle faites-vous ? Un, deux ou trois, en commentaire.", sansSousTitre: true },
  { id: "i11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M08 = creerMoteur(LIGNES, VOIX, 1.4);

/** Le numéro de l'erreur et son nom, en haut. */
const Numero: React.FC<{ t: number; a: number; fin: number; n: number; nom: string }> = ({ t, a, fin, n, nom }) => (
  <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 270, display: "flex", alignItems: "center", gap: 26, ...vient(t, a, 0, fin, "gauche") }}>
    <div style={{ width: 130, height: 130, borderRadius: 65, backgroundColor: C.lavande, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 90, color: C.encre }}>{n}</div>
    <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 60, lineHeight: 1.02, color: C.texteSombre }}>{nom}</span>
  </div>
);

const PlanI1: Plan = ({ t, m }) => {
  const fin = m.finPlan("i1");
  const e = courbe((t - 0.05) / 0.3);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", right: 60, top: 200, fontFamily: P.titre, fontWeight: 800, fontSize: 420, lineHeight: 1, color: C.lavande, transform: `scale(${0.5 + 0.5 * e}) rotate(${(1 - e) * -20}deg)`, opacity: e }}>3</div>
      <div style={{ position: "absolute", left: MARGE, top: 300, fontFamily: P.titre, fontWeight: 800, fontSize: 104, lineHeight: 1, letterSpacing: -3, color: C.texteSombre }}>Vous<br />faites<br /><span style={{ color: C.lavande }}>ces</span> erreurs ?</div>
    </div>
  );
};

const PlanI2: Plan = ({ t, m }) => {
  const a = m.debutPlan("i2"), fin = m.finPlan("i2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 320, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 700, height: 195 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 600, display: "flex", justifyContent: "center", ...vient(t, m.quand("i2", "Sayyid") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="B" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyid Bilal</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignant</span>
        </div>
      </div>
    </>
  );
};

/** 1 : ح et ه ; puis la tête de profil, deux points. */
const TETE = { x: 40, y: 420, taille: 560 };
const surTete = (p: { x: number; y: number }) => ({ x: TETE.x + (p.x * TETE.taille) / 600, y: TETE.y + (p.y * TETE.taille) / 600 });
const PlanI3: Plan = ({ t, m }) => {
  const a = m.debutPlan("i3"), fin = m.finPlan("i4");
  const tete = m.debutPlan("i4");
  const h1 = courbe((t - m.quand("i4", "Celle-ci") + 0.1) / 0.3), h2 = courbe((t - m.quand("i4", "Celle-là") + 0.1) / 0.3);
  const k = courbe((t - tete) / 0.4);
  const lettre = (l: string, c: string, on: number, sous: string) => (
    <div style={{ textAlign: "center", width: 220 }}>
      <div style={{ fontFamily: P.arabe, fontSize: (190 - 40 * k) * (l === "ه" ? 1.6 : 1), lineHeight: l === "ه" ? 0.7 : 1.1, color: c, opacity: 0.45 + 0.55 * Math.max(1 - k, on) }}>{l}</div>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 36, color: C.texteSombre, opacity: on, marginTop: 14 }}>{sous}</div>
    </div>
  );
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Numero t={t} a={a} fin={Infinity} n={1} nom={"Deux lettres\nproches"} />
      <TeteProfil {...TETE} temps={t} opacite={k} points={[{ lieu: "gorge", force: h1 }, { lieu: "fond", force: h2 }]} />
      <div style={{ position: "absolute", top: 470, left: 120 + 450 * k, right: 120 - 60 * k, display: "flex", flexDirection: k > 0.5 ? "column" : "row", justifyContent: "space-between", alignItems: "center", gap: 20, direction: "rtl", ...vient(t, m.quand("i3", "deux lettres") - 0.2, 0, Infinity, "loin") }}>
        {lettre("ح", C.lavande, h1, "milieu")}
        {lettre("ه", C.lilas, h2, "fond")}
      </div>
    </div>
  );
};

/** 2 : بَ un temps, بَا deux temps. */
const PlanI5: Plan = ({ t, m }) => {
  const a = m.debutPlan("i5"), fin = m.finPlan("i6");
  const u = m.quand("i6", "un temps") - 0.1, d = m.quand("i6", "deux temps") - 0.1;
  const temps = (n: number, a0: number) => (
    <div style={{ display: "flex", gap: 10, justifyContent: "center", marginTop: 20 }}>
      {Array.from({ length: n }, (_, i) => (
        <div key={i} style={{ width: 90, height: 34, borderRadius: 12, backgroundColor: rgba(C.lilas, 0.2), overflow: "hidden" }}>
          <div style={{ width: `${100 * courbe((t - a0 - i * 0.35) / 0.35)}%`, height: "100%", backgroundColor: C.lavande }} />
        </div>
      ))}
    </div>
  );
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Numero t={t} a={a} fin={Infinity} n={2} nom={"Brève\nou longue"} />
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 470, display: "flex", justifyContent: "space-around", direction: "rtl" }}>
        <div style={{ textAlign: "center", ...vient(t, m.quand("i5", "voyelle") - 0.2, 0, Infinity, "loin") }}>
          <div style={{ fontFamily: P.arabe, fontSize: 180, lineHeight: 1.2, color: C.texteSombre }}>بَ</div>
          {temps(1, u)}
          <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre, marginTop: 14, direction: "ltr", ...vient(t, u) }}>1 temps</div>
        </div>
        <div style={{ textAlign: "center", ...vient(t, m.quand("i5", "longue") - 0.2, 0, Infinity, "loin") }}>
          <div style={{ fontFamily: P.arabe, fontSize: 180, lineHeight: 1.2, color: C.texteSombre }}>بَا</div>
          {temps(2, d)}
          <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.lavande, marginTop: 14, direction: "ltr", ...vient(t, d) }}>2 temps</div>
        </div>
      </div>
    </div>
  );
};

/** 3 : la chadda de رَبِّ ; la loupe ; puis le verset 1:2. */
const PlanI7: Plan = ({ t, m }) => {
  const a = m.debutPlan("i7"), fin = m.finPlan("i8");
  const l = m.quand("i8", "petit signe") - 0.2, dbl = m.quand("i8", "double") - 0.05, v = m.quand("i8", "Dans ce mot") - 0.1;
  const loupe = courbe((t - l) / 0.4) * (1 - courbe((t - v) / 0.3));
  const dedouble = courbe((t - dbl) / 0.3) * (1 - courbe((t - dbl - 1.0) / 0.3));
  const verset = courbe((t - v) / 0.4);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Numero t={t} a={a} fin={Infinity} n={3} nom="La chadda" />
      <div style={{ position: "absolute", left: 0, right: 0, top: 440, textAlign: "center", opacity: 1 - verset }}><div style={vient(t, m.quand("i7", "chadda") - 0.2, 0, Infinity, "loin")}>
        <span style={{ fontFamily: P.coran, fontSize: 230, lineHeight: 1.4, color: C.texteSombre }}>رَبِّ</span>
        <div style={{ position: "absolute", left: 0, right: 0, top: 360, fontFamily: P.arabe, fontSize: 110, color: C.lavande, opacity: dedouble, direction: "rtl" }}>ب + ب</div>
      </div></div>
      <div style={{ position: "absolute", left: 430, top: 380, opacity: loupe, transform: `translateX(${(1 - loupe) * 160}px)` }}><Pastille nom="loupe" taille={150} fond={rgba(C.lavande, 0.85)} couleur={C.encre} /></div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 520, textAlign: "center", opacity: verset, transform: `scale(${0.9 + 0.1 * verset})` }}>
        <div style={{ fontFamily: P.coran, fontSize: 80, lineHeight: 1.6, color: C.texteSombre, direction: "rtl" }}>
          ٱلْحَمْدُ لِلَّهِ <span style={{ color: C.lavande }}>رَبِّ</span> ٱلْعَٰلَمِينَ
        </div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 28, color: C.douxSombre, marginTop: 10 }}>Al-Fatiha · 1:2</div>
      </div>
    </div>
  );
};

/** i9 : la classe ; « Vous » s'allume. */
const PlanI9: Plan = ({ t, m }) => {
  const a = m.debutPlan("i9"), fin = m.finPlan("i9");
  const tour = m.quand("i9", "à votre tour") - 0.1;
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
          <div style={{ position: "absolute", right: 10, top: 10, ...vient(t, tour + 0.3, 0, Infinity, "loin") }}><Pastille nom="coche" taille={56} fond={C.lavande} couleur={C.encre} /></div>
        </div>
      </div>
    </Ordinateur>
  );
};

const PlanI10: Plan = ({ t, m }) => {
  const a = m.debutPlan("i10"), fin = m.finPlan("i10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={120} top={290}>Laquelle ?</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 470, display: "flex", justifyContent: "center", gap: 40 }}>
        {[1, 2, 3].map((n, i) => (
          <div key={n} style={{ width: 170, height: 170, borderRadius: 85, backgroundColor: C.carte, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 110, color: C.violet, ...vient(t, m.quand("i10", ["Un", "deux", "trois"][i]) - 0.15, 0, fin, "loin") }}>{n}</div>
        ))}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 720, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, m.quand("i10", "commentaire") - 0.3, 0, fin) }}>
        <Pastille nom="plus" taille={90} fond={C.lavande} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 56, color: C.texteSombre }}>En commentaire</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { i1: PlanI1, i2: PlanI2, i3: PlanI3, i5: PlanI5, i7: PlanI7, i9: PlanI9, i10: PlanI10 };

const POSES: Record<string, Pose> = {
  i1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "complice"], ["erreurs", "interroge"]] },
  i2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["ensemble", "complice"]], main: "salut", geste: [[0, 1]] },
  i3: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "reflexion"]], main: "presente", geste: [[0, 1]] },
  i4: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"], ["fond", "sourire"]], montre: [["Celle-ci", surTete(LIEUX.gorge), 0.9], ["Celle-là", surTete(LIEUX.fond), 0.9]] },
  i5: { x: 540, y: 2120, taille: 1000, sens: 1, face: 1, visages: [[0, "reflexion"]] },
  i6: { x: 540, y: 2120, taille: 1000, sens: 1, face: 1, visages: [[0, "neutre"], ["sens", "etonne"]] },
  i7: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "complice"]], main: "presente", geste: [[0, 1]] },
  i8: { x: 880, y: 2100, taille: 860, sens: -1, visages: [[0, "neutre"], ["appuie", "sourire"]], montre: [["petit signe", { x: 560, y: 560 }, 0.9], ["Dans ce mot", { x: 500, y: 600 }, 0.9]] },
  i9: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "sourire"]], montre: [["votre tour", { x: 840, y: 700 }, 1]] },
  i10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "interroge"], ["commentaire", "complice"]] },
  i11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  i1: { s: [1.0, 1.07] }, i2: { s: [1.06, 1] }, i3: { s: [1, 1.03] }, i4: { s: [1.03, 1.05] }, i5: { s: [1.05, 1.02] }, i6: { s: [1.02, 1.05] },
  i7: { s: [1, 1.03] }, i8: { s: [1.03, 1.06] }, i9: { s: [1, 1.04], y: [20, 0] }, i10: { s: [1.08, 1] }, i11: { s: [1, 1] },
};

export const V08: React.FC = () => (
  <Video m={M08} serie="v08" plans={PLANS} poses={POSES} cams={CAMS} etend={{ i3: "i4", i5: "i6", i7: "i8" }}
    mention={(id) => (id === "i9" ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        {["i3", "i5", "i7"].map((id) => <Son key={id} fichier="inscrire/toc.wav" a={m.debutPlan(id) + 0.05} volume={0.55} />)}
        <Son fichier="inscrire/toc.wav" a={m.quand("i4", "Celle-ci")} volume={0.4} />
        <Son fichier="inscrire/toc.wav" a={m.quand("i4", "Celle-là")} volume={0.4} />
        <Son fichier="inscrire/toc.wav" a={m.quand("i6", "un temps")} volume={0.4} />
        <Son fichier="inscrire/toc.wav" a={m.quand("i6", "deux temps")} volume={0.4} />
        <Son fichier="inscrire/toc.wav" a={m.quand("i6", "deux temps") + 0.35} volume={0.4} />
        <Son fichier="inscrire/appui.wav" a={m.quand("i9", "à votre tour")} volume={0.5} />
      </>
    )} />
);
