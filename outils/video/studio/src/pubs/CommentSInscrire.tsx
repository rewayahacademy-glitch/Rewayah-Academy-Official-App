/**
 * « Comment inscrire votre enfant » : publication organique verticale (nos propres pages, pas une publicité
 * payante), entièrement dessinée en code. Directeur, 20/12/2026 : « montrer aux gens comment ils tapent
 * l'adresse […] comment voir le bouton s'inscrire […] tu résumes le processus d'onboarding […] respecter les
 * règles tacites de trend […] forcer les gens à regarder jusqu'à la fin ».
 *
 * Les codes du format court, appliqués ici :
 * - l'accroche est lisible dès la première image (jamais un écran vide ni un fondu au départ) ;
 * - une promesse chiffrée tenue à l'écran (« 4 étapes ») et un compteur qui avance : on reste pour la fin ;
 * - un changement visuel toutes les deux secondes environ (cadre qui se resserre, carte qui change) ;
 * - de gros sous-titres au centre, mot par mot, le mot dit en violet ;
 * - des bruits de geste (frappe, appui, passage), jamais de musique ;
 * - une fin qui renvoie au début (la barre d'adresse) et annonce la vidéo suivante.
 *
 * Les textes des écrans sont ceux du site public (site-public/content/pages.json, build_site.py) et de
 * l'inscription (assets/i18n/fr.i18n.json, clés onboarding.* et vitrine.*). Pas d'essai gratuit, pas de
 * paiement montré : le paiement en ligne n'est pas encore installé (CYCLE-DEMANDE-CRENEAU §0.5).
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { Grain } from "../composants/Grain";
import { Icone } from "../composants/ecrans/Icone";
import { Ustadh } from "../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../marque/jetons";
import { s, Son } from "./commun";
import { Avatar, carte, courbe, libelle, PageMushaf, valeur } from "./QueVoitUnParent";

// ---------- Le texte ----------
type Scene = "accroche" | "adresse" | "site" | "questions" | "demande" | "creneau" | "suivi" | "fin";
type Ligne = { id: string; scene: Scene; texte: string; etape?: number; apres?: number };
const LIGNES: Ligne[] = [
  { id: "h1", scene: "accroche", texte: "Votre enfant peut apprendre le Coran, en ligne, avec un vrai enseignant." },
  { id: "h2", scene: "accroche", texte: "Voici comment l'inscrire. Quatre étapes, pas une de plus." },
  { id: "s1", scene: "adresse", etape: 1, texte: "Un : tapez rewayahacademy.com.", apres: 0.6 },
  { id: "s2", scene: "site", etape: 2, texte: "Deux : touchez « S'inscrire ».", apres: 0.4 },
  { id: "s3", scene: "questions", etape: 3, texte: "Trois : présentez votre enfant. Son prénom, son âge, son niveau.", apres: 0.8 },
  { id: "s4", scene: "demande", etape: 4, texte: "Quatre : votre adresse e-mail, et vous envoyez la demande.", apres: 0.6 },
  { id: "r1", scene: "creneau", texte: "La direction vous répond. Puis vous choisissez ses jours et son heure.", apres: 0.6 },
  { id: "r2", scene: "suivi", texte: "Et chaque semaine, vous suivez tout : son étape, ses sourates, sa page du Coran.", apres: 0.6 },
  { id: "f1", scene: "fin", texte: "Rewayahacademy.com. Abonnez-vous : la prochaine vidéo vous montre la classe." },
];
/** Durée de chaque fichier de voix (public/audio/inscrire/<id>.wav), en secondes. */
export const DUREES: Record<string, number> = { h1: 4.12, h2: 3.54, s1: 2.86, s2: 2.47, s3: 4.76, s4: 3.83, r1: 3.9, r2: 4.64, f1: 5.38 };
const ECART = 0.3;
const DEBUT: Record<string, number> = {};
let curseur = 0.15;
for (const l of LIGNES) {
  DEBUT[l.id] = curseur;
  curseur += DUREES[l.id] + ECART + (l.apres ?? 0);
}
const T_TOTAL = curseur + 1.2;
export const DUREE_COMMENT_S_INSCRIRE = s(T_TOTAL);

const SCENES: Scene[] = ["accroche", "adresse", "site", "questions", "demande", "creneau", "suivi", "fin"];
const debutScene = (sc: Scene) => DEBUT[LIGNES.find((l) => l.scene === sc)!.id];
const finScene = (sc: Scene) => {
  const i = SCENES.indexOf(sc);
  return i + 1 < SCENES.length ? debutScene(SCENES[i + 1]) - 0.12 : T_TOTAL + 1;
};
const quand = (id: string, mot: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  return DEBUT[id] + (DUREES[id] * Math.max(l.texte.indexOf(mot), 0)) / l.texte.length;
};

// ---------- Mouvement et mise en page ----------
const W = FORMAT.largeur;
const MARGE = 70;
const PAS = 0.07;
/** Entrée (et sortie) d'un élément, avec la courbe unique de la série. */
const vient = (t: number, a: number, i = 0, fin = Infinity) => {
  const e = courbe((t - a - i * PAS) / 0.5);
  const so = courbe((t - fin) / 0.3);
  return { opacity: e * (1 - so), transform: `translateY(${(1 - e) * 60 - so * 40}px) scale(${0.96 + 0.04 * e})` } as React.CSSProperties;
};
/** Zone de l'écran recréé : entre 360 et 1010 ; les sous-titres en dessous, jusqu'à 1 240. */
const ECRAN = { haut: 360, bas: 1010 };
const boite: React.CSSProperties = { ...carte, left: MARGE, width: W - 2 * MARGE, top: ECRAN.haut, overflow: "hidden" };

/** L'appui d'un doigt, à l'instant `a`, au point (x, y) de la carte. */
const Appui: React.FC<{ t: number; a: number; x: number; y: number }> = ({ t, a, x, y }) => {
  const u = t - a;
  if (u < -0.3 || u > 0.6) return null;
  const v = u < 0 ? 1 + u / 0.3 : 1 - borne(u / 0.35);
  return (
    <div style={{ position: "absolute", left: x - 42, top: y - 42, width: 84, height: 84, borderRadius: 99, backgroundColor: rgba(C.violet, 0.2 * v), border: `4px solid ${rgba(C.violet, 0.6 * v)}`, transform: `scale(${1 + borne(u / 0.6) * 0.6})` }} />
  );
};

/** Le texte qui se tape, lettre à lettre, avec son curseur. */
const Tape: React.FC<{ t: number; a: number; texte: string; vitesse?: number; style: React.CSSProperties }> = ({ t, a, texte, vitesse = 14, style }) => {
  const n = Math.max(0, Math.min(texte.length, Math.floor((t - a) * vitesse)));
  const curseur = t > a - 0.3 && Math.floor(t * 2.4) % 2 === 0;
  return (
    <span style={style}>
      {texte.slice(0, n)}
      <span style={{ display: "inline-block", width: 4, height: "1em", marginLeft: 3, verticalAlign: "-0.12em", backgroundColor: C.violet, opacity: curseur ? 1 : 0 }} />
    </span>
  );
};

// ---------- Le compteur des étapes (la promesse tenue) ----------
const Compteur: React.FC<{ t: number }> = ({ t }) => {
  const l = [...LIGNES].reverse().find((x) => t >= DEBUT[x.id] - 0.1);
  const etape = Math.max(0, ...LIGNES.filter((x) => x.etape && t >= DEBUT[x.id] - 0.1).map((x) => x.etape!));
  const visible = t > DEBUT.s1 - 0.2 && t < finScene("demande") + 0.4;
  if (!visible || !l) return null;
  const v = courbe((t - DEBUT.s1 + 0.2) / 0.4) * (1 - courbe((t - finScene("demande")) / 0.4));
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 272, display: "flex", alignItems: "center", gap: 18, opacity: v }}>
      <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 34, color: C.violet, whiteSpace: "nowrap" }}>Étape {Math.max(1, etape)} / 4</div>
      <div style={{ flex: 1, display: "flex", gap: 8 }}>
        {[1, 2, 3, 4].map((k) => {
          const a = LIGNES.find((x) => x.etape === k)!;
          const p = courbe((t - DEBUT[a.id]) / 0.5);
          return (
            <div key={k} style={{ flex: 1, height: 10, borderRadius: 5, backgroundColor: C.lilasPale, overflow: "hidden" }}>
              <div style={{ width: `${p * 100}%`, height: "100%", backgroundColor: C.violet }} />
            </div>
          );
        })}
      </div>
    </div>
  );
};

// ---------- Les sous-titres du format court : gros, centrés, mot par mot ----------
const SousTitre: React.FC<{ t: number }> = ({ t }) => {
  const l = [...LIGNES].reverse().find((x) => t >= DEBUT[x.id] - 0.05);
  if (!l) return null;
  const fin = DEBUT[l.id] + DUREES[l.id] + 0.25;
  if (t > fin) return null;
  // Par groupes de quatre mots au plus : on lit sans effort.
  const mots = l.texte.split(" ");
  const temps = mots.map((_, i) => DEBUT[l.id] + (DUREES[l.id] * mots.slice(0, i).join(" ").length) / l.texte.length);
  const groupes: number[][] = [];
  mots.forEach((m, i) => {
    const g = groupes[groupes.length - 1];
    if (!g || g.length >= 4 || /[.:?]$/.test(mots[g[g.length - 1]])) groupes.push([i]);
    else g.push(i);
  });
  const gi = groupes.findIndex((g, k) => t < (groupes[k + 1] ? temps[groupes[k + 1][0]] : Infinity));
  const g = groupes[Math.max(0, gi)];
  const a = temps[g[0]];
  const e = courbe((t - a) / 0.18);
  return (
    <div style={{ position: "absolute", left: 50, right: 50, top: 1060, height: 180, display: "flex", alignItems: "center", justifyContent: "center", textAlign: "center" }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 70, lineHeight: 1.05, letterSpacing: -1.5, transform: `scale(${0.92 + 0.08 * e})`, opacity: e }}>
        {g.map((i) => {
          const dit = t >= temps[i] - 0.05;
          const actuel = dit && (i + 1 >= mots.length || t < temps[i + 1]);
          return (
            <span key={i} style={{ marginRight: "0.22em", color: actuel ? C.violet : C.encre, opacity: dit ? 1 : 0.35, display: "inline-block", transform: `translateY(${actuel ? -4 : 0}px)` }}>
              {mots[i]}
            </span>
          );
        })}
      </div>
    </div>
  );
};

// ---------- Les écrans ----------
const Accroche: React.FC<{ t: number }> = ({ t }) => {
  const fin = finScene("accroche");
  const quatre = quand("h2", "Quatre");
  return (
    <>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, ...vient(t, -1, 0, fin) }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 104, lineHeight: 0.98, letterSpacing: -3, color: C.encre }}>
          Le <span style={{ color: C.violet }}>Coran</span>,<br />en ligne,<br />pour votre enfant.
        </div>
      </div>
      {t > quatre - 0.2 && (
        <div style={{ position: "absolute", left: MARGE, top: 700, display: "flex", gap: 18 }}>
          {[1, 2, 3, 4].map((k, i) => (
            <div key={k} style={{ width: 120, height: 120, borderRadius: 30, backgroundColor: i === 0 ? C.violet : C.carte, color: i === 0 ? C.blanc : C.violet, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 64, boxShadow: `0 16px 40px ${rgba(C.lavisTexte, 0.14)}`, ...vient(t, quatre, i, fin) }}>{k}</div>
          ))}
        </div>
      )}
    </>
  );
};

const Adresse: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("adresse") - 0.1;
  const fin = finScene("adresse");
  const frappe = quand("s1", "tapez") + 0.2;
  const tape = "rewayahacademy.com";
  const fini = frappe + tape.length / 14;
  const sugg = courbe((t - fini - 0.1) / 0.3);
  return (
    <div style={{ ...boite, height: 520, ...vient(t, a, 0, fin), backgroundColor: C.carte }}>
      {/* Une barre d'adresse de navigateur, neutre : aucun logo de marque tierce. */}
      <div style={{ padding: "40px 40px 0" }}>
        <div style={{ height: 112, borderRadius: 56, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 22, padding: "0 36px", boxShadow: t > frappe - 0.3 ? `inset 0 0 0 4px ${C.violet}` : "none" }}>
          <Icone nom="loupe" taille={40} couleur={C.doux} />
          {t < frappe - 0.05 ? (
            <span style={{ fontFamily: P.texte, fontSize: 34, color: C.doux }}>Rechercher sur Google ou saisir une URL</span>
          ) : (
            <Tape t={t} a={frappe} texte={tape} style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 46, color: C.encre }} />
          )}
        </div>
      </div>
      <div style={{ margin: "26px 40px 0", borderRadius: 28, padding: "26px 30px", display: "flex", alignItems: "center", gap: 22, backgroundColor: rgba(C.lilasPale, sugg), opacity: sugg, transform: `translateY(${(1 - sugg) * 20}px)` }}>
        <div style={{ width: 72, height: 72, borderRadius: 20, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center" }}>
          <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 44 }} />
        </div>
        <div>
          <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: C.encre }}>rewayahacademy.com</div>
          <div style={{ ...libelle, fontSize: 25, marginTop: 4 }}>Cours de Coran en ligne en petite classe</div>
        </div>
      </div>
      <Appui t={t} a={fini + 0.7} x={480} y={330} />
    </div>
  );
};

const Site: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("site") - 0.1;
  const fin = finScene("site");
  const appui = quand("s2", "S'inscrire") + 0.35;
    const presse = t > appui - 0.1 && t < appui + 0.2 ? 0.94 : 1;
  return (
    <div style={{ ...boite, height: 620, backgroundColor: "#F1EFF4", ...vient(t, a, 0, fin) }}>
      {/* Le site public, teinte « jour » : encre sur fond clair, le violet réservé au bouton. */}
      <div style={{ position: "absolute", inset: 0, transformOrigin: "50% 0%" }}>
        <div style={{ height: 110, display: "flex", alignItems: "center", padding: "0 34px", gap: 16, backgroundColor: rgba(C.blanc, 0.85), borderBottom: `2px solid ${C.filet}` }}>
          <Img src={staticFile("logo/symbole-violet.svg")} style={{ width: 52 }} />
          <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 32, color: C.encre, flex: 1 }}>Rewayah Academy</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: C.encre, marginRight: 10 }}>Se connecter</span>
          <div style={{ position: "relative", padding: "18px 30px", borderRadius: 999, backgroundColor: t > appui ? C.accent : C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 700, fontSize: 28, transform: `scale(${presse})`, boxShadow: `0 0 0 ${8 * Math.max(0, Math.sin((t - a) * 5))}px ${rgba(C.violet, 0.18)}` }}>
            S’inscrire
          </div>
        </div>
        <div style={{ padding: "60px 46px 0" }}>
          <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 70, lineHeight: 1.02, letterSpacing: -2, color: C.encre }}>Le Coran en ligne, en petite classe.</div>
          <div style={{ fontFamily: P.texte, fontSize: 28, lineHeight: 1.4, color: C.doux, marginTop: 24 }}>Chaque élève suit trois séances par semaine avec le même enseignant. Pour les enfants dès 6 ans et pour les adultes.</div>
          <div style={{ marginTop: 36, display: "inline-block", padding: "22px 36px", borderRadius: 999, backgroundColor: C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 700, fontSize: 28 }}>Commencer mon inscription</div>
        </div>
      </div>
      <Appui t={t} a={appui} x={826} y={62} />
    </div>
  );
};

const Option: React.FC<{ texte: string; detail?: string; choisi: number; style?: React.CSSProperties }> = ({ texte, detail, choisi, style }) => (
  <div style={{ borderRadius: 26, padding: "26px 30px", backgroundColor: choisi > 0.5 ? C.lilasPale : C.carte, boxShadow: `inset 0 0 0 ${2 + 2 * choisi}px ${choisi > 0.5 ? C.violet : C.filet}`, display: "flex", alignItems: "center", gap: 20, ...style }}>
    <div style={{ width: 34, height: 34, borderRadius: 99, boxShadow: `inset 0 0 0 3px ${choisi > 0.5 ? C.violet : C.filet}`, display: "flex", alignItems: "center", justifyContent: "center" }}>
      <div style={{ width: 18, height: 18, borderRadius: 99, backgroundColor: C.violet, transform: `scale(${choisi})` }} />
    </div>
    <div>
      <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 32, color: C.encre }}>{texte}</div>
      {detail && <div style={{ ...libelle, fontSize: 24, marginTop: 2 }}>{detail}</div>}
    </div>
  </div>
);

const Questions: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("questions") - 0.1;
  const fin = finScene("questions");
  // Trois écrans d'une question chacun, au rythme des mots « prénom », « âge », « niveau ».
  const q2 = quand("s3", "Son prénom");
  const q3 = quand("s3", "son niveau") - 0.2;
  const ecran = t < q2 ? 0 : t < q3 ? 1 : 2;
  const debut = [a, q2, q3][ecran];
  const chap = ["Qui apprend", "Qui apprend", "Où en est le niveau"][ecran];
  const v = courbe((t - debut) / 0.4);
  return (
    <div style={{ ...boite, height: 620, padding: "36px 40px", boxSizing: "border-box", ...vient(t, a, 0, fin) }}>
      <div style={{ display: "flex", gap: 8, marginBottom: 26 }}>
        {[0, 1, 2, 3].map((k) => <div key={k} style={{ flex: 1, height: 8, borderRadius: 4, backgroundColor: k <= (ecran < 2 ? 0 : 1) ? C.violet : C.lilasPale }} />)}
      </div>
      <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>{chap}</div>
      <div key={ecran} style={{ opacity: v, transform: `translateX(${(1 - v) * 60}px)` }}>
        {ecran === 0 && (
          <>
            <div style={{ ...valeur, fontSize: 48, margin: "14px 0 28px" }}>Qui va suivre les cours ?</div>
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <Option texte="Pour moi" choisi={0} />
              <Option texte="Pour mon enfant" detail="De 6 à 17 ans" choisi={courbe((t - a - 1.2) / 0.25)} />
              <Option texte="Pour plusieurs enfants" choisi={0} />
            </div>
          </>
        )}
        {ecran === 1 && (
          <>
            <div style={{ ...valeur, fontSize: 48, margin: "14px 0 28px" }}>Le prénom de votre enfant</div>
            <div style={{ height: 110, borderRadius: 26, boxShadow: `inset 0 0 0 4px ${C.violet}`, display: "flex", alignItems: "center", padding: "0 30px" }}>
              <Tape t={t} a={q2 + 0.25} texte="Ibrahim" vitesse={10} style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 44, color: C.encre }} />
            </div>
            <div style={{ ...valeur, fontSize: 40, margin: "36px 0 18px", opacity: courbe((t - q2 - 1.1) / 0.3) }}>Quel âge a Ibrahim ?</div>
            <div style={{ display: "flex", gap: 14, opacity: courbe((t - q2 - 1.1) / 0.3) }}>
              {[8, 9, 10, 11, 12].map((n) => {
                const c = n === 10 ? courbe((t - q2 - 1.6) / 0.2) : 0;
                return <div key={n} style={{ width: 120, height: 96, borderRadius: 22, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 700, fontSize: 40, color: c > 0.5 ? C.blanc : C.encre, backgroundColor: c > 0.5 ? C.violet : C.creux }}>{n}</div>;
              })}
            </div>
          </>
        )}
        {ecran === 2 && (
          <>
            <div style={{ ...valeur, fontSize: 48, margin: "14px 0 28px" }}>Où en est Ibrahim aujourd'hui ?</div>
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              <Option texte="Il débute avec les lettres" choisi={courbe((t - q3 - 0.9) / 0.25)} />
              <Option texte="Il a déjà mémorisé une partie" choisi={0} />
            </div>
          </>
        )}
      </div>
    </div>
  );
};

const Demande: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("demande") - 0.1;
  const fin = finScene("demande");
  const envoi = quand("s4", "vous envoyez");
  const envoye = envoi + 0.5;
  const v = courbe((t - envoye) / 0.45);
  return (
    <div style={{ ...boite, height: 620, padding: "44px 40px", boxSizing: "border-box", ...vient(t, a, 0, fin) }}>
      <div style={{ opacity: 1 - v, transform: `translateX(${-v * 60}px)` }}>
        <div style={{ ...valeur, fontSize: 48, marginBottom: 28 }}>Votre adresse e-mail</div>
        <div style={{ height: 110, borderRadius: 26, boxShadow: `inset 0 0 0 4px ${C.violet}`, display: "flex", alignItems: "center", padding: "0 30px" }}>
          <Tape t={t} a={a + 0.5} texte="aicha@exemple.com" vitesse={16} style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 40, color: C.encre }} />
        </div>
        <div style={{ marginTop: 40, padding: "28px 0", borderRadius: 999, textAlign: "center", backgroundColor: C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 700, fontSize: 32, transform: `scale(${t > envoi - 0.1 && t < envoi + 0.2 ? 0.95 : 1})` }}>Envoyer ma demande</div>
        <Appui t={t} a={envoi} x={470} y={390} />
      </div>
      <div style={{ position: "absolute", inset: 0, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 26, opacity: v, transform: `scale(${0.9 + 0.1 * v})` }}>
        <div style={{ width: 150, height: 150, borderRadius: 99, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 0 0 ${24 * v}px ${rgba(C.violet, 0.12)}` }}>
          <Icone nom="coche" taille={90} couleur={C.blanc} />
        </div>
        <div style={{ ...valeur, fontSize: 52 }}>Votre demande est en cours</div>
        <div style={{ padding: "20px 34px", borderRadius: 999, boxShadow: `inset 0 0 0 3px ${C.violet}`, fontFamily: P.texte, fontWeight: 700, fontSize: 28, color: C.violet }}>Suivre ma demande</div>
      </div>
    </div>
  );
};

const Creneau: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("creneau") - 0.1;
  const fin = finScene("creneau");
  const jours = quand("r1", "Puis") + 0.3;
  const heure = jours + 1.2;
  const JOURS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"];
  const choisis = [1, 3, 5];
  const place = courbe((t - heure) / 0.45);
  return (
    <div style={{ ...boite, height: 620, padding: "40px 40px", boxSizing: "border-box", ...vient(t, a, 0, fin) }}>
      <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>Choisir un créneau</div>
      <div style={{ ...valeur, fontSize: 44, margin: "10px 0 24px" }}>Choisissez vos trois jours</div>
      <div style={{ display: "flex", gap: 10 }}>
        {JOURS.map((j, i) => {
          const r = choisis.indexOf(i);
          const c = r >= 0 ? courbe((t - jours - r * 0.25) / 0.2) : 0;
          return <div key={j} style={{ flex: 1, height: 84, borderRadius: 20, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.texte, fontWeight: 700, fontSize: 26, color: c > 0.5 ? C.blanc : C.encre, backgroundColor: c > 0.5 ? C.violet : C.creux }}>{j}</div>;
        })}
      </div>
      <div style={{ marginTop: 30, borderRadius: 28, padding: "28px 30px", boxShadow: `inset 0 0 0 3px ${C.lavande}`, backgroundColor: C.lilasPale, opacity: place, transform: `translateY(${(1 - place) * 30}px)` }}>
        <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>Place disponible</div>
        <div style={{ ...valeur, fontSize: 38, marginTop: 8 }}>Mar · Jeu · Sam, 18:00</div>
        <div style={{ display: "flex", gap: 10, marginTop: 18, flexWrap: "wrap" }}>
          {["Enfants, 8 à 11 ans", "En français", "60 min par séance"].map((x) => (
            <span key={x} style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 23, padding: "9px 16px", borderRadius: 999, backgroundColor: C.carte, color: C.lavisTexte }}>{x}</span>
          ))}
        </div>
        <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 34, color: C.encre, marginTop: 18 }}>55 $ par mois, hors taxes</div>
      </div>
    </div>
  );
};

const Suivi: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("suivi") - 0.1;
  const fin = finScene("suivi");
  const page = quand("r2", "sa page");
  const vPage = courbe((t - page + 0.2) / 0.45);
  const lignes = [
    { titre: "Étape du programme", texte: "Les sourates courtes", mot: "son étape" },
    { titre: "Sourates validées", texte: "7 sur 17", mot: "ses sourates" },
  ];
  return (
    <div style={{ ...boite, height: 620, padding: "36px 40px", boxSizing: "border-box", ...vient(t, a, 0, fin) }}>
      <div style={{ display: "flex", alignItems: "center", gap: 18, opacity: 1 - vPage }}>
        <Avatar lettre="I" teinte="#CDB6FA" taille={64} />
        <div style={{ ...valeur, fontSize: 40 }}>Où en est Ibrahim</div>
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 14, marginTop: 26, opacity: 1 - vPage }}>
        {lignes.map((r) => {
          const al = courbe((t - quand("r2", r.mot) + 0.1) / 0.3);
          return (
            <div key={r.titre} style={{ borderRadius: 24, padding: "22px 26px", backgroundColor: rgba(C.lilasPale, al), boxShadow: `inset 0 0 0 ${3 * al}px ${rgba(C.lavande, al)}` }}>
              <div style={libelle}>{r.titre}</div>
              <div style={{ ...valeur, fontSize: 36, marginTop: 4 }}>{r.texte}</div>
            </div>
          );
        })}
      </div>
      {vPage > 0 && (
        <div style={{ position: "absolute", inset: 0, opacity: vPage, transform: `scale(${0.94 + 0.06 * vPage})` }}>
          <PageMushaf echelle={1.25} v={1} />
        </div>
      )}
    </div>
  );
};

const Fin: React.FC<{ t: number }> = ({ t }) => {
  const a = debutScene("fin") - 0.1;
  const suite = quand("f1", "Abonnez-vous");
  return (
    <>
      <div style={{ ...boite, height: 200, padding: "44px 40px", boxSizing: "border-box", ...vient(t, a, 0) }}>
        <div style={{ height: 112, borderRadius: 56, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 22, padding: "0 36px", boxShadow: `inset 0 0 0 4px ${C.violet}`, marginTop: -6 }}>
          <Icone nom="loupe" taille={40} couleur={C.doux} />
          <span style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 50, color: C.encre }}>rewayahacademy.com</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 620, display: "flex", alignItems: "center", gap: 24, ...vient(t, suite, 0) }}>
        <div style={{ padding: "22px 36px", borderRadius: 999, backgroundColor: C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 800, fontSize: 34 }}>Abonnez-vous</div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 30, color: C.doux, lineHeight: 1.3 }}>Prochaine vidéo :<br /><span style={{ color: C.encre, fontWeight: 700 }}>la classe en direct</span></div>
      </div>
    </>
  );
};

// ---------- Les bruits de geste, aux mêmes instants que les gestes dessinés ----------
const GESTES = () => {
  const frappeAdresse = quand("s1", "tapez") + 0.2;
  const aQ = debutScene("questions") - 0.1;
  const q2 = quand("s3", "Son prénom");
  const q3 = quand("s3", "son niveau") - 0.2;
  const aD = debutScene("demande") - 0.1;
  const jours = quand("r1", "Puis") + 0.3;
  return {
    frappes: [[frappeAdresse, 18 / 14], [q2 + 0.25, 7 / 10], [aD + 0.5, 17 / 16]] as [number, number][],
    appuis: [frappeAdresse + 18 / 14 + 0.7, quand("s2", "S'inscrire") + 0.35, aQ + 1.2, q2 + 1.6, q3 + 0.9, quand("s4", "vous envoyez"), jours, jours + 0.25, jours + 0.5],
  };
};

// ---------- La vidéo ----------
export const CommentSInscrire: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  const parle = LIGNES.some((l) => t >= DEBUT[l.id] && t < DEBUT[l.id] + DUREES[l.id]) ? 1 : 0;
  const sc = [...SCENES].reverse().find((x) => t >= debutScene(x) - 0.12) ?? "accroche";
  const montre = (x: Scene) => t > debutScene(x) - 0.3 && t < finScene(x) + 0.4;
  // À chaque nouvelle scène, le cadre se resserre d'un coup puis revient : un « coup de zoom » du format court.
  const dernier = Math.max(...SCENES.map((x) => debutScene(x)).filter((d) => d <= t + 0.12));
  const coup = 1 + 0.035 * Math.max(0, 1 - (t - dernier + 0.12) / 0.35);
  const grand = sc === "accroche" || sc === "fin";
  const kT = courbe((t - (sc === "fin" ? debutScene("fin") - 0.3 : debutScene("adresse") - 0.3)) / 0.7);
  const taille = grand ? (sc === "fin" ? 380 + 220 * kT : 640) : 640 - 260 * kT;
  const x = grand ? (sc === "fin" ? 180 + 360 * kT : 760) : 760 - 600 * kT;
  return (
    <AbsoluteFill style={{ backgroundColor: C.toile, overflow: "hidden" }}>
      <div style={{ position: "absolute", right: -380, top: -420, width: 1300, height: 1300, borderRadius: "50%", background: `radial-gradient(circle, ${rgba(C.lilas, 0.55)}, transparent 65%)` }} />
      <div style={{ position: "absolute", inset: 0, transform: `scale(${coup})` }}>
        {montre("accroche") && <Accroche t={t} />}
        {montre("adresse") && <Adresse t={t} />}
        {montre("site") && <Site t={t} />}
        {montre("questions") && <Questions t={t} />}
        {montre("demande") && <Demande t={t} />}
        {montre("creneau") && <Creneau t={t} />}
        {montre("suivi") && <Suivi t={t} />}
        {montre("fin") && <Fin t={t} />}
      </div>
      <Compteur t={t} />
      <SousTitre t={t} />
      <div style={{ position: "absolute", left: 0, right: 0, top: ECRAN.bas + 14, textAlign: "center", fontFamily: P.texte, fontSize: 21, fontWeight: 600, color: rgba(C.doux, 0.75), opacity: sc !== "accroche" && sc !== "fin" ? 1 : 0 }}>
        Écrans de démonstration · prénoms fictifs · voix de synthèse
      </div>
      <Ustadh x={x} y={1930} taille={taille} temps={t} parle={parle} geste={grand ? 0.9 : 0.8} regard={grand ? 0 : 0.6} />
      <Grain force={0.04} />
      {LIGNES.map((l) => <Son key={l.id} fichier={`inscrire/${l.id}.wav`} a={DEBUT[l.id]} />)}
      {SCENES.slice(1).map((x) => <Son key={x} fichier="inscrire/passage.wav" a={debutScene(x) - 0.15} volume={0.5} />)}
      {GESTES().frappes.map(([a, d], i) => <Son key={`f${i}`} fichier="inscrire/frappe.wav" a={a} duree={d} volume={0.55} />)}
      {GESTES().appuis.map((a, i) => <Son key={`a${i}`} fichier="inscrire/appui.wav" a={a} volume={0.8} />)}
    </AbsoluteFill>
  );
};
