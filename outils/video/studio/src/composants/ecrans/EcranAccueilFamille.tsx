/**
 * Écran recréé : l'accueil de la famille (le parent voit où en est chaque enfant).
 * Référence : `docs/current/captures/DUREE-INSECABLE-1/apres_famille_390x1_sombre_ltr.png` pour la
 * disposition (390 de large) et `apres_famille_320x2_ltr.png` pour les couleurs du thème clair.
 * Il n'existe pas de capture claire à 390 : cet écran est l'adaptation claire de la capture sombre.
 * À poser dans un `Telephone`.
 *
 * Props :
 * - `enfants` : `{ nom, initiales, etat, prochain? }` ; le premier est l'enfant choisi
 *   (`prochain` = vrai colore « Dans 3 h 28 » en accent) ;
 * - `classe`, `enseignant`, `initialesEnseignant` ;
 * - `date`, `heure`, `duree`, `dans` : la prochaine séance.
 */
import React from "react";
import { C, P } from "../../marque/jetons";
import { Icone, ICONES } from "./Icone";

export type Enfant = { nom: string; initiales: string; etat: string; prochain?: boolean };

export type EcranAccueilFamilleProps = {
  enfants?: Enfant[];
  classe?: string;
  enseignant?: string;
  initialesEnseignant?: string;
  date?: string;
  heure?: string;
  duree?: string;
  dans?: string;
};

const Pastille: React.FC<{ texte: string; taille: number; anneau?: boolean; point?: string }> = ({ texte, taille, anneau, point }) => (
  <div style={{ width: taille, height: taille, borderRadius: 999, position: "relative", flex: "none", boxShadow: anneau ? `0 0 0 2px ${C.toile}, 0 0 0 4px ${C.accent}` : undefined }}>
    <div style={{ position: "absolute", inset: 0, borderRadius: 999, backgroundColor: C.lilasPale, boxShadow: `inset 0 0 0 1px #CFC6DE`, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.texte, fontWeight: 600, fontSize: taille * 0.36, color: C.encre }}>{texte}</div>
    {point && <div style={{ position: "absolute", right: 0, bottom: 1, width: 10, height: 10, borderRadius: 999, backgroundColor: point, boxShadow: `0 0 0 2px ${C.toile}` }} />}
  </div>
);

const ONGLETS: [keyof typeof ICONES, string][] = [["maison", "Accueil"], ["foyer", "Foyer"], ["historique", "Historique"], ["personne", "Compte"]];

export const EcranAccueilFamille: React.FC<EcranAccueilFamilleProps> = ({
  enfants = [
    { nom: "Yusuf", initiales: "YD", etat: "Dans 3 h 28", prochain: true },
    { nom: "Amina", initiales: "AD", etat: "Aucune séance" },
  ],
  classe = "Classe du lundi, mercredi, vendredi",
  enseignant = "Ustadh Ibrahima",
  initialesEnseignant = "IB",
  date = "Lundi 21 décembre",
  heure = "18:00 Paris",
  duree = "45 min",
  dans = "Cours dans 3 h 28",
}) => (
  <div style={{ position: "absolute", inset: 0, backgroundColor: C.toile, fontFamily: P.texte, color: C.encre }}>
    <div style={{ position: "absolute", left: 16, top: 60, fontFamily: P.titre, fontWeight: 700, fontSize: 28, letterSpacing: "-0.02em" }}>Accueil</div>
    <div style={{ position: "absolute", right: 28, top: 68 }}><Icone nom="cloche" taille={22} /></div>
    {/* Les enfants du foyer. */}
    <div style={{ position: "absolute", left: 14, top: 114, display: "flex", gap: 6 }}>
      {enfants.map((e, i) => (
        <div key={i} style={{ width: 84, display: "flex", flexDirection: "column", alignItems: "center" }}>
          <Pastille texte={e.initiales} taille={48} anneau={i === 0} point={i === 0 ? "#B38000" : "#9B97A8"} />
          <div style={{ fontWeight: 600, fontSize: 14, marginTop: 9 }}>{e.nom}</div>
          <div style={{ fontSize: 11, color: e.prochain ? C.accent : C.doux, marginTop: 1 }}>{e.etat}</div>
        </div>
      ))}
      <div style={{ width: 70, display: "flex", flexDirection: "column", alignItems: "center" }}>
        <div style={{ width: 48, height: 48, borderRadius: 999, boxShadow: `inset 0 0 0 1.5px ${C.accent}`, display: "flex", alignItems: "center", justifyContent: "center" }}><Icone nom="plus" taille={22} couleur={C.accent} /></div>
        <div style={{ fontWeight: 600, fontSize: 14, marginTop: 9, color: C.accent }}>Ajouter</div>
      </div>
    </div>
    {/* La carte de l'enfant choisi. */}
    <div style={{ position: "absolute", left: 16, right: 16, top: 222, display: "flex", flexDirection: "column", gap: 16 }}>
    <div style={{ borderRadius: 20, backgroundColor: C.carte, boxShadow: `inset 0 0 0 1px ${C.filet}`, padding: 16 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
        <Pastille texte={enfants[0].initiales} taille={48} />
        <div style={{ fontFamily: P.titre, fontWeight: 600, fontSize: 20 }}>{enfants[0].nom}</div>
      </div>
      <div style={{ fontWeight: 600, fontSize: 15.5, marginTop: 12 }}>{classe}</div>
      <div style={{ display: "flex", alignItems: "center", gap: 10, marginTop: 10, color: C.doux, fontSize: 15 }}>
        <Pastille texte={initialesEnseignant} taille={30} />
        {enseignant}
      </div>
      <div style={{ marginTop: 14, borderRadius: 12, backgroundColor: C.creux, padding: "14px 16px 16px" }}>
        <div style={{ fontWeight: 600, fontSize: 16 }}>{date}</div>
        <div style={{ display: "flex", marginTop: 12 }}>
          <div style={{ width: 162 }}>
            <div style={{ fontSize: 13.5, color: C.doux }}>Votre heure</div>
            <div style={{ fontWeight: 600, fontSize: 16, marginTop: 2, fontVariantNumeric: "tabular-nums" }}>{heure}</div>
          </div>
          <div style={{ width: 1, backgroundColor: "#D6D0E0", marginRight: 15 }} />
          <div>
            <div style={{ fontSize: 13.5, color: C.doux }}>Durée</div>
            <div style={{ fontWeight: 600, fontSize: 16, marginTop: 2 }}>{duree}</div>
          </div>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginTop: 16, fontWeight: 600, fontSize: 16 }}>
          <Icone nom="horloge" taille={22} couleur={C.doux} />
          {dans}
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginTop: 12, fontSize: 13, lineHeight: "19px", color: C.doux }}>
          <Icone nom="appareils" taille={22} />
          <span>Tablette ou ordinateur conseillé pour le cours. Le téléphone reste pris en charge.</span>
        </div>
      </div>
      <div style={{ display: "flex", justifyContent: "flex-end", alignItems: "center", gap: 6, marginTop: 16, marginBottom: 2, fontWeight: 600, fontSize: 15.5, color: C.accent }}>
        Voir la classe <Icone nom="fleche" taille={17} />
      </div>
    </div>
    {/* La carte suivante, coupée par la barre du bas comme sur la capture. */}
    <div style={{ height: 200, borderRadius: 20, backgroundColor: C.carte, boxShadow: `inset 0 0 0 1px ${C.filet}`, padding: "20px 16px" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 10, fontWeight: 600, fontSize: 14.5 }}>
        <Icone nom="livreOuvert" taille={19} couleur={C.accent} />
        <span style={{ flex: 1 }}>Avant le prochain cours</span>
        <span style={{ color: C.accent, fontSize: 15.5, display: "flex", alignItems: "center", gap: 6 }}>Voir tout <Icone nom="fleche" taille={17} /></span>
      </div>
    </div>
    </div>
    {/* La barre du bas : elle flotte, comme dans l'application. */}
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12, height: 64, borderRadius: 20, backgroundColor: C.creux, boxShadow: `inset 0 0 0 1px ${C.filet}, 0 6px 18px rgba(17,14,32,0.10)`, display: "flex", alignItems: "center", justifyContent: "space-around", padding: "0 6px" }}>
      {ONGLETS.map(([icone, nom], i) => (
        <div key={nom} style={{ width: 80, display: "flex", flexDirection: "column", alignItems: "center", color: i === 0 ? C.accent : C.doux, position: "relative" }}>
          <Icone nom={icone} taille={23} pleine={i === 0} />
          <div style={{ fontSize: 12, fontWeight: i === 0 ? 600 : 500, marginTop: 3 }}>{nom}</div>
          {i === 0 && <div style={{ position: "absolute", bottom: -7, width: 28, height: 2.5, borderRadius: 2, backgroundColor: C.accent }} />}
        </div>
      ))}
    </div>
  </div>
);
