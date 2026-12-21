/**
 * V04 · « Votre enfant sait utiliser une tablette. Et lire le Coran ? » (masterplan du 20/12/2026,
 * dossier : docs/current/marque/masterplan-videos/V04.md). Présentatrice : Sayyida Khadija.
 *
 * La valeur d'abord (directeur, 21/12/2026) : ce qui compte dans un cours d'enfants en ligne, sans « chez nous » ;
 * l'appel vient à la fin. Tout écran est dans une tablette ou un téléphone.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { C, P, rgba } from "../../marque/jetons";
import { Son } from "../commun";
import { Avatar } from "../QueVoitUnParent";
import { Cam, courbe, creerMoteur, Gros, libelle, Ligne, MARGE, Mobile, NOIR, Pastille, Plan, Pose, valeur, Video, vient, Vignette } from "./moteur";
import { VOIX } from "./voix-v04";

const LIGNES: Ligne[] = [
  { id: "e1", texte: "Votre enfant sait utiliser une tablette. Et lire le Coran ?", sansSousTitre: true },
  { id: "e2", texte: "Je suis Sayyida Khadija, de Rewayah Academy. Ce n'est pas un reproche.", apres: 0.1 },
  { id: "e3", texte: "Cette tablette peut devenir sa salle de classe." },
  { id: "e4", texte: "Ce qui compte : un enseignant en direct, qui connaît votre enfant." },
  { id: "e5", texte: "Peu d'enfants par classe, et des séances courtes, avec une pause.", apres: 0.1 },
  { id: "e6", texte: "Que chaque enfant soit écouté à son tour." },
  { id: "e7", texte: "Et que vous puissiez regarder le cours." },
  { id: "e8", texte: "Toujours le même enseignant, plusieurs fois par semaine.", apres: 0.1 },
  { id: "e9", texte: "Le même écran. Un tout autre usage.", apres: 0.2 },
  { id: "e10", texte: "Envoyez-la à un parent qui se pose la question.", sansSousTitre: true },
  { id: "e11", texte: "Découvrez les classes sur rewayahacademy.com.", dit: "Découvrez les classes sur Rewayah academy point com.", sansSousTitre: true },
];
export const M04 = creerMoteur(LIGNES, VOIX, 1.4);

const ENS = { lettre: "K", nom: "Sayyida Khadija", teinte: C.lilas };
const ENFANTS = [{ l: "M", n: "Moussa", c: "#CDB6FA" }, { l: "I", n: "Inès", c: "#E6D8FD" }, { l: "A", n: "Ali", c: "#B79BF0" }, { l: "W", n: "Awa", c: "#D9C6FC" }];

/** La tablette, à plat, en paysage. */
const Tablette: React.FC<{ style?: React.CSSProperties; children: React.ReactNode; l?: number; h?: number; x?: number; y?: number }> = ({ style, children, l = 900, h = 620, x = 90, y = 330 }) => (
  <div style={{ position: "absolute", left: x, top: y, width: l, height: h, borderRadius: 44, backgroundColor: NOIR, padding: 20, boxSizing: "border-box", boxShadow: `0 0 0 3px ${rgba(C.lilas, 0.35)}, 0 50px 110px ${rgba("#000000", 0.45)}`, ...style }}>
    <div style={{ position: "relative", width: "100%", height: "100%", borderRadius: 26, backgroundColor: "#0E0B18", overflow: "hidden" }}>{children}</div>
  </div>
);

/** Un jeu flou : des formes grises qui bougent. */
const Jeu: React.FC<{ t: number }> = ({ t }) => (
  <div style={{ position: "absolute", inset: 0, filter: "blur(10px)", backgroundColor: "#3A3550" }}>
    {[0, 1, 2, 3, 4].map((i) => (
      <div key={i} style={{ position: "absolute", left: `${10 + i * 18 + Math.sin(t * 2 + i) * 4}%`, top: `${20 + ((i * 37) % 50) + Math.cos(t * 1.7 + i) * 6}%`, width: 90, height: 90, borderRadius: i % 2 ? 20 : 45, backgroundColor: ["#8C8AA0", "#6E6B85", "#A9A6BA", "#5E5A74", "#9A97AE"][i] }} />
    ))}
  </div>
);

/** La classe dans un écran : l'enseignante et les enfants ; `tour` : l'index de l'enfant qui lit (-1 : l'enseignante). */
const Classe: React.FC<{ t: number; arrivee: number; tour: number; enfants?: number }> = ({ t, arrivee, tour, enfants = 4 }) => (
  <div style={{ position: "absolute", inset: 14, display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gridTemplateRows: "1fr 1fr", gap: 12 }}>
    <Vignette lettre={ENS.lettre} nom={ENS.nom} teinte={ENS.teinte} parle={tour < 0} />
    {ENFANTS.slice(0, enfants).map((e, i) => (
      <div key={e.n} style={vient(t, arrivee, i, Infinity, "loin")}><Vignette lettre={e.l} nom={e.n} teinte={e.c} parle={tour === i} style={{ height: "100%" }} /></div>
    ))}
  </div>
);

const PlanE1: Plan = ({ t, m }) => {
  const fin = m.finPlan("e1");
  const livre = courbe((t - m.quand("e1", "lire") + 0.1) / 0.3);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <div style={{ position: "absolute", left: MARGE, top: 280, fontFamily: P.titre, fontWeight: 800, fontSize: 84, color: C.texteSombre, letterSpacing: -2, ...vient(t, 0.05, 0, Infinity, "gauche") }}>La tablette, oui.</div>
      <div style={{ position: "absolute", left: MARGE, top: 390, fontFamily: P.titre, fontWeight: 800, fontSize: 124, lineHeight: 1, letterSpacing: -4, color: C.encre, ...vient(t, m.quand("e1", "Et lire") - 0.1, 0, Infinity, "loin") }}>
        <span style={{ backgroundColor: C.lilas, padding: "0 0.18em", borderRadius: 18 }}>Le Coran ?</span>
      </div>
      <Tablette x={740} y={300} l={280} h={200} style={{ transform: "rotate(6deg)", ...vient(t, 0.2, 0, Infinity, "droite") }}>
        <div style={{ opacity: 1 - livre }}><Jeu t={t} /></div>
        <div style={{ position: "absolute", inset: 0, display: "flex", alignItems: "center", justifyContent: "center", opacity: livre }}>
          <Icone nom="livreOuvert" taille={100} couleur={C.lilas} />
        </div>
      </Tablette>
    </div>
  );
};

const PlanE2: Plan = ({ t, m }) => {
  const a = m.debutPlan("e2"), fin = m.finPlan("e2");
  return (
    <>
      <div style={{ position: "absolute", left: 0, right: 0, top: 290, display: "flex", justifyContent: "center", ...vient(t, a, 0, fin, "loin") }}>
        <Img src={staticFile("logo/logo-horizontal.svg")} style={{ width: 640, height: 178 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 520, display: "flex", justifyContent: "center", ...vient(t, m.quand("e2", "Sayyida") - 0.1, 0, fin) }}>
        <div style={{ display: "flex", alignItems: "center", gap: 18, padding: "18px 34px 18px 18px", borderRadius: 999, backgroundColor: C.carte }}>
          <Avatar lettre="K" teinte="#CDB6FA" taille={72} />
          <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 46, color: C.encre }}>Sayyida Khadija</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 32, color: C.doux }}>enseignante</span>
        </div>
      </div>
      <Gros t={t} a={m.quand("e2", "reproche") - 0.3} fin={fin} taille={96} top={700}>Pas un reproche.</Gros>
    </>
  );
};

/** e3 : le jeu flou devient la salle de classe. */
const PlanE3: Plan = ({ t, m }) => {
  const a = m.debutPlan("e3"), fin = m.finPlan("e3");
  const sc = m.quand("e3", "salle de classe") - 0.15;
  const c = courbe((t - sc) / 0.4);
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Tablette style={vient(t, a, 0, Infinity, "bas")}>
        <div style={{ opacity: 1 - c }}><Jeu t={t} /></div>
        <div style={{ opacity: c }}><Classe t={t} arrivee={sc + 0.1} tour={-1} /></div>
      </Tablette>
      <div style={{ position: "absolute", left: 0, right: 0, top: 985, display: "flex", justifyContent: "center", alignItems: "center", gap: 16, ...vient(t, sc, 0, Infinity, "loin") }}>
        <Pastille nom="maison" taille={72} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 50, color: C.texteSombre }}>Sa salle de classe</span>
      </div>
    </div>
  );
};

/** e4 et e5 : l'enseignante en direct qui connaît chaque enfant ; peu d'enfants ; une heure avec une pause. */
const PlanE4: Plan = ({ t, m }) => {
  const a = m.debutPlan("e4"), fin = m.finPlan("e5");
  const direct = m.quand("e4", "direct") - 0.1;
  const peu = m.quand("e5", "enfants") - 0.2;
  const courte = m.quand("e5", "courtes") - 0.1, pause = m.quand("e5", "pause") - 0.1;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Tablette style={vient(t, a, 0, Infinity, "bas")}>
        <div style={{ position: "absolute", inset: 14, display: "grid", gridTemplateColumns: t > peu ? "1fr 1fr 1fr" : "1fr", gridTemplateRows: t > peu ? "1fr 1fr" : "1fr", gap: 12 }}>
          <div style={{ position: "relative" }}>
            <Vignette lettre={ENS.lettre} nom={ENS.nom} teinte={ENS.teinte} parle={t < peu} style={{ height: "100%" }} />
            <span style={{ position: "absolute", right: 12, top: 12, display: "flex", alignItems: "center", gap: 8, padding: "6px 14px", borderRadius: 999, backgroundColor: C.carte, fontFamily: P.titre, fontWeight: 800, fontSize: t > peu ? 18 : 26, color: C.encre, ...vient(t, direct, 0, Infinity, "loin") }}>
              <span style={{ width: 14, height: 14, borderRadius: 7, backgroundColor: C.violet, opacity: 0.5 + 0.5 * Math.sin(t * 8) }} />En direct
            </span>
          </div>
          {t > peu && ENFANTS.map((e, i) => <div key={e.n} style={vient(t, peu, i, Infinity, "loin")}><Vignette lettre={e.l} nom={e.n} teinte={e.c} style={{ height: "100%" }} /></div>)}
        </div>
      </Tablette>
      <div style={{ position: "absolute", left: 0, right: 0, top: 985, display: "flex", justifyContent: "center", gap: 40 }}>
        <div style={{ display: "flex", alignItems: "center", gap: 12, ...vient(t, peu, 0, Infinity, "loin") }}><Pastille nom="personne" taille={64} /><span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre }}>Peu d'enfants</span></div>
        <div style={{ display: "flex", alignItems: "center", gap: 12, ...vient(t, courte, 0, Infinity, "loin") }}><Pastille nom="horloge" taille={64} fond={C.lilas} couleur={C.encre} /><span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre }}>Court</span></div>
        <div style={{ display: "flex", alignItems: "center", gap: 12, ...vient(t, pause, 0, Infinity, "loin") }}><Pastille nom="sablier" taille={64} /><span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 38, color: C.texteSombre }}>Pause</span></div>
      </div>
    </div>
  );
};

/** e6 : un enfant lit à son tour ; Al-Ikhlas 112:1 (Tanzil, sans la basmala). */
const PlanE6: Plan = ({ t, m }) => {
  const a = m.debutPlan("e6"), fin = m.finPlan("e6");
  const tour = m.quand("e6", "à son tour") - 0.2;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Tablette y={330} h={560} style={vient(t, a, 0, Infinity, "bas")}>
        <Classe t={t} arrivee={-10} tour={t > tour ? 0 : -1} />
        <div style={{ position: "absolute", left: 0, right: 0, bottom: 24, display: "flex", justifyContent: "center", ...vient(t, tour, 0, Infinity, "loin") }}>
          <span style={{ display: "flex", alignItems: "center", gap: 10, padding: "10px 22px", borderRadius: 999, backgroundColor: C.lilas, fontFamily: P.titre, fontWeight: 800, fontSize: 30, color: C.encre }}>
            <Icone nom="son" taille={30} couleur={C.encre} />Moussa · à ton tour
          </span>
        </div>
      </Tablette>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 900, textAlign: "center", ...vient(t, tour + 0.2, 0, Infinity, "loin") }}>
        <div style={{ fontFamily: P.coran, fontSize: 60, lineHeight: 1.4, color: C.blanc, direction: "rtl" }}>قُلْ هُوَ ٱللَّهُ أَحَدٌ</div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 24, color: rgba(C.blanc, 0.8) }}>Al-Ikhlas · 112:1</div>
      </div>
    </div>
  );
};

/** e7 : le parent regarde le cours dans son téléphone, sans micro. */
const PlanE7: Plan = ({ t, m }) => {
  const a = m.debutPlan("e7"), fin = m.finPlan("e7");
  const reg = m.quand("e7", "regarder") - 0.15;
  return (
    <Mobile onglet={0} style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
      <div style={libelle}>Le cours de Moussa</div>
      <div style={{ position: "relative", height: 300, marginTop: 16, borderRadius: 26, backgroundColor: "#0E0B18", overflow: "hidden" }}>
        <Classe t={t} arrivee={-10} tour={Math.floor(t * 1.5) % 4} />
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 16, marginTop: 24, padding: 18, borderRadius: 26, backgroundColor: C.lilasPale, ...vient(t, reg, 0, Infinity, "loin") }}>
        <Icone nom="oeil" taille={46} couleur={C.violet} />
        <Icone nom="microCoupe" taille={46} couleur={C.violet} />
        <div style={{ ...valeur, fontSize: 34 }}>Vous regardez</div>
      </div>
    </Mobile>
  );
};

/** e8 : la même enseignante, plusieurs jours dans la semaine. */
const PlanE8: Plan = ({ t, m }) => {
  const a = m.debutPlan("e8"), fin = m.finPlan("e8");
  const lp = courbe((t - m.quand("e8", "même enseignant") + 0.1) / 0.3);
  return (
    <Mobile onglet={1} style={vient(t, a, 0, fin, "droite")}>
      <div style={{ height: 84 }} />
      <div style={libelle}>Votre classe</div>
      <div style={{ display: "flex", gap: 14, marginTop: 20 }}>
        {["Lun.", "Mer.", "Ven."].map((j, i) => {
          const on = t > m.quand("e8", "plusieurs") + i * 0.15;
          return (
            <div key={j} style={{ flex: 1, padding: "20px 0", borderRadius: 24, textAlign: "center", backgroundColor: on ? C.violet : C.creux }}>
              <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 38, color: on ? C.blanc : C.encre }}>{j}</div>
              <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: on ? C.lilas : C.doux, marginTop: 4 }}>17 h</div>
            </div>
          );
        })}
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 20, marginTop: 28, padding: 16, borderRadius: 28, backgroundColor: rgba(C.lilasPale, lp), boxShadow: `inset 0 0 0 ${3 * lp}px ${rgba(C.lilas, lp)}` }}>
        <Avatar lettre="K" teinte="#CDB6FA" taille={84} />
        <div>
          <div style={valeur}>Sayyida Khadija</div>
          <div style={{ ...libelle, marginTop: 4 }}>Toujours la même</div>
        </div>
      </div>
    </Mobile>
  );
};

/** e9 : le même écran, deux usages. */
const PlanE9: Plan = ({ t, m }) => {
  const a = m.debutPlan("e9"), fin = m.finPlan("e9");
  const autre = m.quand("e9", "autre") - 0.2;
  return (
    <div style={{ opacity: 1 - courbe((t - fin) / 0.2) }}>
      <Tablette x={50} y={420} l={430} h={300} style={vient(t, a, 0, Infinity, "gauche")}><Jeu t={t} /></Tablette>
      <div style={{ position: "absolute", left: 495, top: 530, ...vient(t, a + 0.3, 0, Infinity, "loin") }}><Icone nom="fleche" taille={90} couleur={C.blanc} /></div>
      <Tablette x={600} y={420} l={430} h={300} style={vient(t, autre, 0, Infinity, "droite")}><Classe t={t} arrivee={-10} tour={Math.floor(t * 1.5) % 4} /></Tablette>
      <div style={{ position: "absolute", left: 0, right: 0, top: 280, textAlign: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.texteSombre, ...vient(t, a, 0, Infinity, "loin") }}>Le même écran.</div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 790, display: "flex", justifyContent: "center", ...vient(t, autre, 0, Infinity, "loin") }}>
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 64, color: C.encre, backgroundColor: C.lilas, padding: "0 0.2em", borderRadius: 16 }}>Un autre usage.</span>
      </div>
    </div>
  );
};

const PlanE10: Plan = ({ t, m }) => {
  const a = m.debutPlan("e10"), fin = m.finPlan("e10");
  return (
    <>
      <Gros t={t} a={a + 0.05} fin={fin} taille={100} top={300}>Envoyez-la</Gros>
      <div style={{ position: "absolute", left: 0, right: 0, top: 470, display: "flex", justifyContent: "center", alignItems: "center", gap: 18, ...vient(t, m.quand("e10", "parent") - 0.2, 0, fin) }}>
        <Pastille nom="fleche" taille={110} fond={C.lilas} couleur={C.encre} />
        <span style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 60, color: C.texteSombre }}>à un parent</span>
      </div>
    </>
  );
};

const PLANS: Record<string, Plan> = { e1: PlanE1, e2: PlanE2, e3: PlanE3, e4: PlanE4, e6: PlanE6, e7: PlanE7, e8: PlanE8, e9: PlanE9, e10: PlanE10 };

const POSES: Record<string, Pose> = {
  e1: { x: 540, y: 2430, taille: 1950, sens: 1, face: 1, visages: [[0, "interroge"], ["Et lire", "etonne"]] },
  e2: { x: 250, y: 2060, taille: 900, sens: 1, face: 1, visages: [[0, "sourire"], ["reproche", "complice"]], main: "salut", geste: [[0, 1], ["reproche", 0]] },
  e3: { x: 210, y: 2100, taille: 860, sens: 1, visages: [[0, "neutre"], ["salle", "sourire"]], montre: [["tablette", { x: 540, y: 640 }, 0.9]] },
  e4: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "neutre"], ["connaît", "sourire"]], montre: [["enseignant", { x: 300, y: 600 }, 0.9]] },
  e5: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "sourire"]], main: "presente", geste: [[0, 1]] },
  e6: { x: 880, y: 2120, taille: 820, sens: -1, visages: [[0, "reflexion"], ["tour", "sourire"]], montre: [["chaque", { x: 540, y: 700 }, 0.95]] },
  e7: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "complice"]], montre: [["regarder", { x: 540, y: 820 }, 0.95]] },
  e8: { x: 210, y: 2090, taille: 880, sens: 1, visages: [[0, "neutre"], ["même", "sourire"]], montre: [["même enseignant", { x: 420, y: 560 }, 1]] },
  e9: { x: 540, y: 2140, taille: 1000, sens: 1, face: 1, visages: [[0, "reflexion"], ["autre", "sourire"]] },
  e10: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "complice"]], main: "presente", geste: [[0, 1]] },
  e11: { x: 540, y: 2140, taille: 1050, sens: 1, face: 1, visages: [[0, "sourire"]], main: "salut", geste: [[0, 1]] },
};
const CAMS: Record<string, Cam> = {
  e1: { s: [1.0, 1.07] }, e2: { s: [1.06, 1] }, e3: { s: [1, 1.04] }, e4: { s: [1, 1.02] }, e5: { s: [1.02, 1.04] }, e6: { s: [1, 1.04] },
  e7: { s: [1, 1.03] }, e8: { s: [1.03, 1] }, e9: { s: [1, 1.04] }, e10: { s: [1.08, 1] }, e11: { s: [1, 1] },
};

export const V04: React.FC = () => (
  <Video m={M04} serie="v04" plans={PLANS} poses={POSES} cams={CAMS} etend={{ e4: "e5" }} sayyida
    mention={(id) => (["e3", "e4", "e5", "e6", "e7", "e8", "e9"].includes(id) ? "Écrans de démonstration · prénoms fictifs · voix de synthèse" : "Personnage dessiné · voix de synthèse")}
    sons={(m) => (
      <>
        <Son fichier="inscrire/appui.wav" a={m.quand("e3", "salle de classe")} volume={0.5} />
        <Son fichier="inscrire/toc.wav" a={m.quand("e5", "enfants")} volume={0.5} />
        <Son fichier="inscrire/appui.wav" a={m.quand("e7", "regarder")} volume={0.5} />
        {[0, 1, 2].map((k) => <Son key={k} fichier="inscrire/toc.wav" a={m.quand("e8", "plusieurs") + k * 0.15} volume={0.45} />)}
      </>
    )} />
);
