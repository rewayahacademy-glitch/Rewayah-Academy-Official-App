/**
 * Les écrans de l'inscription d'une famille, recopiés de l'application pour la vidéo 11 (« Après le bouton »).
 * Dessinés à 390 × 844, à poser dans un `Telephone` (qui écrit « Écran de démonstration »).
 *
 * Sources (22/12/2026), à relire avant de publier si l'application a changé :
 * - mots : `assets/i18n/fr.i18n.json` (onboarding.pourQui, attente, vitrine, suiviAttente, suiviDemandes.garantie) ;
 * - disposition : `docs/current/captures/E2E/` : onboarding-praxis/04, pe-accueil-candidat/attente-apres,
 *   VT-CARTES-E, DEMANDE-CRENEAU, VT-PAIEMENT.
 * Un seul écart volontaire : **aucun prix** (décision du directeur pour les vidéos). La ligne du montant n'est pas
 * montrée ; la phrase qui l'accompagne est celle de l'application, mot pour mot.
 *
 * Chaque écran lit des avancements de 0 à 1 (ou un nombre d'étapes) : c'est la scène qui les anime.
 */
import React from "react";
import { Praxis } from "../../../composants/Praxis";
import { borne, C, P, rgba } from "../../../marque/jetons";

const FOND = "#F1EFF4";
/** Icônes Phosphor de l'application, par leur code. */
const CODE = { retour: 0xe058, fermer: 0xe4f6, coche: 0xe182, suite: 0xe06c, horloge: 0xe19a, sablier: 0xe2b2, groupe: 0xe68e, soir: 0xe5b6, globe: 0xe288, enveloppe: 0xe218 } as const;
const I: React.FC<{ n: keyof typeof CODE; t?: number; c?: string; pleine?: boolean }> = ({ n, t = 20, c = C.encre, pleine }) => (
  <span style={{ fontFamily: pleine ? P.iconesPleines : P.icones, fontSize: t, lineHeight: 1, color: c, width: t, height: t, display: "inline-block", flex: "none" }}>{String.fromCodePoint(CODE[n])}</span>
);
const Texte: React.FC<{ x?: number; y: number; w?: number; t?: number; g?: number; c?: string; titre?: boolean; centre?: boolean; lh?: number; children: React.ReactNode }> = ({ x = 16, y, w = 358, t = 14, g = 500, c = C.encre, titre, centre, lh = 1.35, children }) => (
  <div style={{ position: "absolute", left: x, top: y, width: w, fontFamily: titre ? P.titre : P.texte, fontWeight: g, fontSize: t, lineHeight: lh, letterSpacing: titre ? -0.5 : 0, color: c, textAlign: centre ? "center" : "left" }}>{children}</div>
);
const Page: React.FC<{ children: React.ReactNode }> = ({ children }) => <div style={{ position: "absolute", inset: 0, backgroundColor: FOND, color: C.encre, fontFamily: P.texte }}>{children}</div>;
const RondBouton: React.FC<{ x: number; y: number; n: "retour" | "fermer"; creux?: boolean }> = ({ x, y, n, creux }) => (
  <div style={{ position: "absolute", left: x, top: y, width: 46, height: 46, borderRadius: 999, backgroundColor: creux ? "transparent" : C.blanc, boxShadow: creux ? `inset 0 0 0 1px ${C.filet}` : undefined, display: "flex", alignItems: "center", justifyContent: "center" }}><I n={n} c={C.accent} t={21} /></div>
);
const Avance: React.FC<{ x: number; y: number; w: number; p: number }> = ({ x, y, w, p }) => (
  <div style={{ position: "absolute", left: x, top: y, width: w, height: 8, borderRadius: 9, backgroundColor: rgba(C.accent, 0.1) }}><div style={{ width: w * p, height: 8, borderRadius: 9, backgroundColor: C.violet }} /></div>
);
/** Une ligne à cocher ; `k` : choisie (0 à 1) ; `appui` : le doigt dessus (0 à 1). */
const Choix: React.FC<{ y: number; h: number; titre: string; detail?: string; k?: number; appui?: number; carre?: boolean; rang?: string }> = ({ y, h, titre, detail, k = 0, appui = 0, carre, rang }) => (
  <div style={{ position: "absolute", left: 16, top: y, width: 358, height: h, borderRadius: 26, backgroundColor: k > 0.5 ? C.lilasPale : C.blanc, boxShadow: `inset 0 0 0 ${1 + k * 0.6}px ${k > 0.5 ? C.accent : "#8F889B"}`, transform: `scale(${1 - 0.025 * appui})`, display: "flex", alignItems: "center", gap: 12, padding: "0 16px" }}>
    <div style={{ width: 24, height: 24, borderRadius: carre ? 8 : 99, flex: "none", backgroundColor: k > 0.5 ? C.accent : "transparent", boxShadow: `inset 0 0 0 2px ${k > 0.5 ? C.accent : "#7C7589"}`, display: "flex", alignItems: "center", justifyContent: "center" }}>
      <span style={{ transform: `scale(${k})`, display: "inline-flex" }}><I n="coche" c={C.blanc} t={15} /></span>
    </div>
    {rang && k > 0.5 && <span style={{ fontWeight: 600, fontSize: 15, color: C.lavisTexte }}>{rang}</span>}
    <div>
      <div style={{ fontWeight: 600, fontSize: 17, color: k > 0.5 ? C.lavisTexte : C.encre }}>{titre}</div>
      {detail && <div style={{ fontWeight: 500, fontSize: 13.5, color: C.doux, marginTop: 3 }}>{detail}</div>}
    </div>
  </div>
);
const Bouton: React.FC<{ y: number; texte: string; actif?: number; appui?: number; pilule?: boolean }> = ({ y, texte, actif = 1, appui = 0, pilule }) => (
  <div style={{ position: "absolute", left: 16, top: y, width: 358, height: 50, borderRadius: pilule ? 99 : 14, backgroundColor: actif > 0.5 ? C.violet : rgba(C.violet, 0.28), transform: `scale(${1 - 0.03 * appui})`, display: "flex", alignItems: "center", justifyContent: "center", gap: 10, fontWeight: 700, fontSize: 16.5, color: C.blanc }}>{texte}</div>
);

/** 1. « Qui va suivre les cours ? » ; `choix` : 0 aucun, 1 « Pour mon enfant » choisi (avancement) ; `appui` sur la ligne ; `bouton` : le doigt sur « Continuer ». */
export const EcranQui: React.FC<{ choix?: number; appui?: number; bouton?: number; t?: number; qui?: "moi" | "enfant" }> = ({ choix = 0, appui = 0, bouton = 0, t = 0, qui = "enfant" }) => (
  <Page>
    <RondBouton x={16} y={56} n="retour" />
    <Texte x={230} y={72} w={144} t={12.5} c={C.doux}><div style={{ textAlign: "right" }}>1/4 · Qui apprend</div></Texte>
    <Avance x={16} y={114} w={358} p={0.12} />
    <div style={{ position: "absolute", left: 0, top: 0, width: 390, height: 844 }}><Praxis x={64} y={244} largeur={106} temps={t} /></div>
    <div style={{ position: "absolute", left: 124, top: 142, width: 250, padding: "18px 20px", borderRadius: 20, backgroundColor: C.blanc, boxShadow: `inset 0 0 0 1px ${C.filet}`, fontWeight: 500, fontSize: 16, lineHeight: 1.45 }}>Dites-moi qui va suivre les cours, je m'occupe du reste.</div>
    <Texte y={270} t={27} g={700} titre>Qui va suivre les cours ?</Texte>
    <Choix y={318} h={76} titre="Pour moi" detail="Je suis adulte (18 ans ou plus)" k={qui === "moi" ? choix : 0} appui={qui === "moi" ? appui : 0} />
    <Choix y={410} h={76} titre="Pour mon enfant" detail="De 6 à 17 ans" k={qui === "enfant" ? choix : 0} appui={qui === "enfant" ? appui : 0} />
    <Choix y={502} h={94} titre="Pour plusieurs enfants" detail="Je poserai les mêmes questions pour chacun" />
    <Bouton y={634} texte="Continuer" actif={choix} appui={bouton} />
  </Page>
);

/** 2. « Votre demande est en cours » ; `accepte` : 0 à 1, le courriel « Votre demande est acceptée » descend. */
export const EcranDemande: React.FC<{ accepte?: number }> = ({ accepte = 0 }) => (
  <Page>
    <Texte y={62} t={34} g={700} titre>Votre compte</Texte>
    <div style={{ position: "absolute", left: 16, top: 128, width: 358, height: 356, borderRadius: 18, backgroundColor: C.blanc, boxShadow: `inset 0 0 0 1px ${C.filet}` }} />
    <div style={{ position: "absolute", left: 0, right: 0, top: 154, textAlign: "center" }}><I n="groupe" t={62} c={C.accent} /></div>
    <Texte x={36} y={232} w={318} t={27} g={700} titre centre lh={1.28}>Votre demande est en cours</Texte>
    <Texte x={36} y={318} w={318} t={15} centre>La direction lit chaque demande avant d'ouvrir un compte.</Texte>
    <Texte x={36} y={372} w={318} t={13} c={C.doux} centre>Vous n'avez rien à envoyer. Nous vous écrivons à votre adresse e-mail dès que la direction a répondu.</Texte>
    <Texte x={36} y={440} w={318} t={14.5} centre>Votre demande porte sur : Yasmine, 9 ans.</Texte>
    {accepte > 0 && (
      <div style={{ position: "absolute", left: 10, top: 54 - (1 - accepte) * 150, width: 370, borderRadius: 24, backgroundColor: C.blanc, boxShadow: `0 14px 34px ${rgba(C.encre, 0.24)}`, padding: "16px 18px", display: "flex", gap: 14, alignItems: "center" }}>
        <div style={{ width: 46, height: 46, borderRadius: 14, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center", flex: "none" }}><I n="enveloppe" t={26} c={C.blanc} /></div>
        <div>
          <div style={{ fontWeight: 700, fontSize: 16.5 }}>Votre demande est acceptée</div>
          <div style={{ fontWeight: 500, fontSize: 13.5, color: C.doux, marginTop: 2 }}>Rewayah Academy · à l'instant</div>
        </div>
      </div>
    )}
  </Page>
);

const JOURS = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"];
const RANGS = ["1er", "2e", "3e"];
/** 3. « Choisissez votre premier jour » ; `choisis` : avancement de chacun des trois jours (mardi, jeudi, samedi). */
export const EcranJours: React.FC<{ choisis?: [number, number, number]; appui?: [number, number, number]; jours?: [number, number, number] }> = ({ choisis = [0, 0, 0], appui = [0, 0, 0], jours = [1, 3, 5] }) => {
  const n = choisis.filter((x) => x > 0.5).length;
  const rangs = jours.slice(0, n).map((j, i) => `${RANGS[i]} : ${JOURS[j]}`).join(" · ");
  return (
    <Page>
      <RondBouton x={16} y={56} n="retour" />
      <Avance x={76} y={75} w={112} p={0.28} />
      <Texte x={204} y={70} w={60} t={14}>1 sur 4</Texte>
      <RondBouton x={262} y={56} n="fermer" creux />
      <Texte y={122} t={27} g={700} titre lh={1.24}>{n >= 3 ? "Vos trois jours" : `Choisissez votre ${["premier", "deuxième", "troisième"][n]} jour`}</Texte>
      <Texte y={194} t={14} c={C.doux}>Une classe a trois séances par semaine, à la même heure.</Texte>
      <Texte y={244} t={16.5} g={600}>{rangs || "\u00a0"}</Texte>
      {JOURS.map((j, i) => {
        const r = jours.indexOf(i), k = r >= 0 ? choisis[r] : 0;
        return <Choix key={j} y={278 + i * 64} h={52} titre={j} k={k} appui={r >= 0 ? appui[r] : 0} rang={r >= 0 ? RANGS[r] : undefined} />;
      })}
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: 88, backgroundColor: C.blanc, boxShadow: `0 -1px 0 ${C.filet}`, transform: `translateY(${n >= 3 ? 0 : 20}px)` }} />
      {n >= 3 ? <Bouton y={774} texte="Continuer" pilule /> : <Texte y={798} t={14} c={C.doux} centre>{n === 2 ? "Choisissez encore 1 jour." : `Choisissez encore ${3 - n} jours.`}</Texte>}
    </Page>
  );
};

/** 4. « Voici les places disponibles » : deux créneaux ; `choisie` : avancement du choix du premier. Le montant n'est pas montré. */
export const EcranPlaces: React.FC<{ choisie?: number; appui?: number; arrivee?: number }> = ({ choisie = 0, appui = 0, arrivee = 1 }) => {
  const carte = (y: number, heure: string, k: number, a: number, e: number) => (
    <div style={{ position: "absolute", left: 16, top: y + (1 - e) * 60, width: 358, height: 262, borderRadius: 18, backgroundColor: k > 0.5 ? C.lilasPale : C.blanc, boxShadow: `inset 0 0 0 ${1 + k}px ${k > 0.5 ? C.accent : C.filet}`, transform: `scale(${1 - 0.02 * a})`, opacity: e }}>
      <div style={{ position: "absolute", left: 20, top: 18 }}><I n="soir" t={24} c={C.doux} /></div>
      <Texte x={20} y={44} w={300} t={48} g={700} titre lh={1.08}>{heure}</Texte>
      <Texte x={20} y={98} w={300} t={13} c={C.doux}>chez vous · toute l'année</Texte>
      <Texte x={20} y={122} w={300} t={17} g={600}>Mardi, jeudi, samedi</Texte>
      <div style={{ position: "absolute", left: 20, top: 158, padding: "5px 12px", borderRadius: 99, backgroundColor: k > 0.5 ? C.accent : C.succesPale, color: k > 0.5 ? C.blanc : C.succesTexte, fontWeight: 600, fontSize: 13 }}>{k > 0.5 ? "Choisie" : "Place disponible"}</div>
      <div style={{ position: "absolute", left: 20, top: 200, display: "flex", gap: 10, alignItems: "center", fontWeight: 500, fontSize: 14.5 }}><I n="globe" t={17} c={C.doux} />En français</div>
      <div style={{ position: "absolute", left: 20, top: 228, display: "flex", gap: 10, alignItems: "center", fontWeight: 500, fontSize: 14.5 }}><I n="groupe" t={17} c={C.doux} />Filles de 6 à 9 ans</div>
    </div>
  );
  return (
    <Page>
      <RondBouton x={16} y={56} n="retour" />
      <Avance x={76} y={75} w={112} p={0.75} />
      <Texte x={204} y={70} w={60} t={14}>3 sur 4</Texte>
      <RondBouton x={262} y={56} n="fermer" creux />
      <Texte y={122} t={27} g={700} titre lh={1.24}>Voici les places disponibles pour Yasmine</Texte>
      <Texte y={196} t={14} c={C.doux}>Filles de 6 à 9 ans, en français</Texte>
      {carte(232, "18:00", choisie, appui, borne(arrivee * 1.4))}
      {carte(510, "19:00", 0, 0, borne(arrivee * 1.4 - 0.4))}
    </Page>
  );
};

/** 5. « Premier mois » : la phrase de l'application, sans le montant ; `paye` : l'état passe à « Payé, en attente de Classe ». */
export const EcranPremierMois: React.FC<{ paye?: number }> = ({ paye = 0 }) => (
  <Page>
    <Texte y={62} t={34} g={700} titre lh={1.24}>Suivi des demandes de créneau</Texte>
    <div style={{ position: "absolute", left: 16, top: 164, width: 358, height: 346, borderRadius: 18, backgroundColor: C.blanc, boxShadow: `inset 0 0 0 1px ${C.filet}` }} />
    <Texte x={36} y={186} w={318} t={18} g={600}>Demande de créneau de Yasmine</Texte>
    <Texte x={36} y={228} w={318} t={14} c={C.doux}>Mardi, jeudi, samedi à 18:00</Texte>
    <Texte x={36} y={274} w={200} t={22} g={700} titre>Premier mois</Texte>
    <div style={{ position: "absolute", left: 36, top: 314, padding: "6px 13px", borderRadius: 99, backgroundColor: paye > 0.5 ? C.succesPale : C.lilasPale, color: paye > 0.5 ? C.succesTexte : C.lavisTexte, fontWeight: 600, fontSize: 14 }}>{paye > 0.5 ? "Payé, en attente de Classe" : "À payer"}</div>
    <Texte x={36} y={364} w={318} t={16} lh={1.46}>{paye > 0.5 ? "Si aucune Classe ne commence, ou si vous retirez la demande, le mois vous est rendu en entier." : "Payer maintenant garde votre demande. Si aucune Classe ne commence, ou si vous retirez la demande, le mois vous est rendu en entier."}</Texte>
  </Page>
);

const ETAPES: [string, string, string][] = [
  ["Demande reçue", "Votre demande est arrivée à l'académie.", "Votre demande est arrivée à l'académie."],
  ["Classe en formation", "L'académie réunit les élèves de cette classe.", "Les élèves de la classe sont réunis."],
  ["Classe confirmée", "L'académie confirme la classe quand ses élèves sont réunis.", "Votre classe est confirmée."],
  ["Enseignant affecté", "L'académie désigne l'enseignant de la classe.", "Votre enseignant est connu."],
  ["Tout est prêt", "Votre premier cours est annoncé une fois l'enseignant affecté.", "La classe, l'enseignant et le premier cours sont connus."],
];
/** 6. « Où en est votre demande » ; `etape` : 0 à 5, l'avancement continu (1 = la première est faite). */
export const EcranSuivi: React.FC<{ etape?: number }> = ({ etape = 1 }) => (
  <Page>
    <RondBouton x={16} y={56} n="retour" />
    <Texte x={70} y={64} w={310} t={23} g={700} titre>Où en est votre demande</Texte>
    <Texte y={116} t={15} c={C.doux}>L'académie confirme chaque étape. Vous êtes prévenu à chaque passage.</Texte>
    <Texte y={176} t={21} g={600}>Pour Yasmine</Texte>
    <div style={{ position: "absolute", left: 26, top: 232, width: 2, height: 440, backgroundColor: C.filet }} />
    <div style={{ position: "absolute", left: 26, top: 232, width: 2, height: 110 * borne(etape - 0.5, 0, 4), backgroundColor: C.accent }} />
    {ETAPES.map(([nom, enCours, fait], i) => {
      const k = borne((etape - i) * 2 - 1), ici = etape >= i - 0.5 && k < 1;
      return (
        <React.Fragment key={nom}>
          {ici && <div style={{ position: "absolute", left: 52, top: 216 + i * 110, width: 322, height: 96, borderRadius: 18, backgroundColor: C.lilasPale, boxShadow: `inset 0 0 0 1px ${C.lilas}` }} />}
          <div style={{ position: "absolute", left: 16, top: 226 + i * 110, width: 22, height: 22, borderRadius: 99, backgroundColor: k >= 1 ? C.accent : ici ? C.violet : FOND, boxShadow: k >= 1 || ici ? undefined : `inset 0 0 0 2px #8F889B`, display: "flex", alignItems: "center", justifyContent: "center" }}>
            {k >= 1 ? <I n="coche" t={14} c={C.blanc} /> : ici ? <I n="horloge" t={15} c={C.blanc} /> : null}
          </div>
          <Texte x={ici ? 68 : 54} y={226 + i * 110} w={300} t={17.5} g={600} c={k >= 1 ? C.encre : ici ? C.accent : C.doux}>{nom}</Texte>
          <Texte x={ici ? 68 : 54} y={252 + i * 110} w={296} t={14} c={C.doux}>{k >= 1 ? fait : enCours}</Texte>
        </React.Fragment>
      );
    })}
  </Page>
);
