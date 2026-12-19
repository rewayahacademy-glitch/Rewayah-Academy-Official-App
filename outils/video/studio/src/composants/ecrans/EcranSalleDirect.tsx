/**
 * Écran recréé : le parent regarde la classe de son enfant en direct (visite de la salle).
 * Référence : `docs/current/captures/TUILE-TUTEUR-1/o2_salle_390x844@3_light.png` (thème clair,
 * 390 × 844). Même disposition, mêmes couleurs, mêmes polices ; seul le contenu de démonstration
 * change. À poser dans un `Telephone`.
 *
 * Le vert de « En direct » et de « Son reçu » est la couleur d'état de l'application (succès) :
 * il reste, comme sur la capture. Ce n'est pas une couleur de marque.
 *
 * Props :
 * - `minuteur` : temps de visite restant affiché ("01:42") ; `visites` : la phrase de droite ;
 * - `classe` : nom de la classe ; `eleve`, `enseignant` : la ligne sous le nom ;
 * - `support` : ce que l'enseignant partage (par défaut : l'état vide de la capture,
 *   « Le support partagé par l'enseignant s'affiche ici. ») ;
 * - `participants` : deux tuiles `{ nom, initiales?, video?, parle? }`. `video` est un nœud React
 *   (ex. un `OffthreadVideo`) qui remplit la tuile ; `parle` dessine le cadre violet et l'icône de son.
 */
import React from "react";
import { C, P } from "../../marque/jetons";
import { Icone } from "./Icone";

export type Participant = { nom: string; initiales?: string; video?: React.ReactNode; parle?: boolean };

export type EcranSalleDirectProps = {
  minuteur?: string;
  visites?: string;
  classe?: string;
  eleve?: string;
  enseignant?: string;
  support?: React.ReactNode;
  participants?: [Participant, Participant];
};

const Tuile: React.FC<{ p: Participant; fond: string }> = ({ p, fond }) => (
  <div style={{ flex: 1, height: 130, borderRadius: 15, backgroundColor: fond, position: "relative", overflow: "hidden", boxShadow: p.parle ? `inset 0 0 0 2.5px ${C.accent}` : undefined }}>
    {p.video ? (
      <div style={{ position: "absolute", inset: 0 }}>{p.video}</div>
    ) : p.initiales ? (
      <div style={{ position: "absolute", left: "50%", top: 30, marginLeft: -26, width: 52, height: 52, borderRadius: 999, backgroundColor: "rgba(255,255,255,0.22)", display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 19, color: C.blanc }}>
        {p.initiales}
      </div>
    ) : (
      <div style={{ position: "absolute", left: 0, right: 0, top: 40, textAlign: "center" }}>
        <Icone nom="personne" pleine taille={46} couleur="rgba(255,255,255,0.42)" />
      </div>
    )}
    {p.parle && <div style={{ position: "absolute", inset: 0, borderRadius: 15, boxShadow: `inset 0 0 0 2.5px ${C.accent}` }} />}
    <div style={{ position: "absolute", left: 8, bottom: 8, height: 24, padding: "0 9px", borderRadius: 999, backgroundColor: "#1C1A22", display: "flex", alignItems: "center", gap: 5, fontFamily: P.texte, fontWeight: 500, fontSize: 12.5, color: C.blanc }}>
      {p.nom}
      {p.parle && <Icone nom="son" taille={14} couleur="#3FBF7C" />}
    </div>
  </div>
);

export const EcranSalleDirect: React.FC<EcranSalleDirectProps> = ({
  minuteur = "01:42",
  visites = "1/2 visite restante pour cette séance",
  classe = "Classe du lundi, mercredi, vendredi",
  eleve = "Yusuf",
  enseignant = "Ustadh Ibrahima",
  support,
  participants = [{ nom: "Ustadh Ibrahima", initiales: "IB" }, { nom: "Yusuf", parle: true }],
}) => (
  <div style={{ position: "absolute", inset: 0, backgroundColor: C.toile, fontFamily: P.texte, color: C.encre, display: "flex", flexDirection: "column", padding: "71px 16px 0" }}>
    {/* Le temps de visite restant. */}
    <div style={{ height: 56, borderRadius: 16, backgroundColor: C.lilasPale, color: C.lavisTexte, display: "flex", alignItems: "center", padding: "0 16px 0 18px", gap: 8, flex: "none" }}>
      <Icone nom="sablier" taille={19} />
      <span style={{ fontWeight: 700, fontSize: 21, fontVariantNumeric: "tabular-nums", marginLeft: 2 }}>{minuteur}</span>
      <span style={{ fontSize: 12.5, marginTop: 3 }}>restantes</span>
      <span style={{ flex: 1, textAlign: "right", fontSize: 12, lineHeight: "16px", marginLeft: 8 }}>{visites}</span>
    </div>
    {/* La classe, et « En direct ». */}
    <div style={{ display: "flex", alignItems: "center", gap: 10, marginTop: 14, flex: "none" }}>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ fontFamily: P.titre, fontWeight: 600, fontSize: 18, lineHeight: "23px", letterSpacing: "-0.01em" }}>{classe}</div>
        <div style={{ fontSize: 13, lineHeight: "18px", color: C.doux, marginTop: 2 }}>
          {eleve} · {enseignant}
        </div>
      </div>
      <div style={{ height: 24, padding: "0 12px 0 11px", borderRadius: 999, backgroundColor: C.succesPale, color: C.succesTexte, display: "flex", alignItems: "center", gap: 8, fontSize: 12.5, fontWeight: 500, flex: "none" }}>
        <span style={{ width: 7, height: 7, borderRadius: 999, backgroundColor: C.succes }} />
        En direct
      </div>
    </div>
    {/* Le support partagé par l'enseignant. */}
    <div style={{ flex: 1, marginTop: 12, borderRadius: 20, backgroundColor: C.carte, boxShadow: `inset 0 0 0 1px ${C.filet}`, position: "relative", overflow: "hidden", display: "flex", alignItems: "center", justifyContent: "center" }}>
      {support ?? (
        <div style={{ textAlign: "center", color: C.doux, padding: "0 16px" }}>
          <Icone nom="livres" taille={28} />
          <div style={{ fontSize: 13.5, lineHeight: "20px", marginTop: 8 }}>Le support partagé par l'enseignant s'affiche ici.</div>
        </div>
      )}
    </div>
    {/* Les participants. */}
    <div style={{ display: "flex", gap: 12, marginTop: 12, flex: "none" }}>
      <Tuile p={participants[0]} fond="#6F6A86" />
      <Tuile p={participants[1]} fond="#8C84A8" />
    </div>
    {/* La barre d'actions de la visite. */}
    <div style={{ height: 68, marginTop: 12, marginBottom: 50, borderRadius: 20, backgroundColor: C.carte, boxShadow: `inset 0 0 0 1px ${C.filet}`, display: "flex", alignItems: "center", padding: "0 8px", flex: "none", fontSize: 12.5 }}>
      <div style={{ width: 40, height: 40, borderRadius: 999, backgroundColor: C.succesPale, display: "flex", alignItems: "center", justifyContent: "center", flex: "none" }}>
        <Icone nom="son" taille={19} couleur={C.succesTexte} />
      </div>
      <span style={{ marginLeft: 8, flex: 1, whiteSpace: "nowrap" }}>Son reçu</span>
      <div style={{ width: 40, height: 40, borderRadius: 999, backgroundColor: C.lilasPale, display: "flex", alignItems: "center", justifyContent: "center", flex: "none" }}>
        <Icone nom="cible" taille={19} couleur={C.lavisTexte} />
      </div>
      <span style={{ marginLeft: 8, flex: 1, whiteSpace: "nowrap" }}>Agrandir</span>
      <div style={{ width: 124, height: 52, borderRadius: 14, backgroundColor: C.alertePale, color: C.alerteTexte, display: "flex", alignItems: "center", justifyContent: "center", gap: 9, fontFamily: P.titre, fontWeight: 600, fontSize: 16.5, flex: "none" }}>
        <Icone nom="quitter" taille={19} />
        Quitter
      </div>
    </div>
  </div>
);

/**
 * Un support de démonstration : trois lettres de l'alphabet, comme une page de lecture.
 * Ce n'est pas une capture d'un support réel de l'application : à remplacer par un vrai support
 * dès qu'il y en a un. Jamais de texte du Coran ici.
 */
export const SupportLettres: React.FC<{ lettres?: string[]; titre?: string }> = ({ lettres = ["ب", "ت", "ث"], titre = "Les lettres" }) => (
  <div style={{ position: "absolute", inset: 0, padding: "16px 18px", display: "flex", flexDirection: "column" }}>
    <div style={{ fontFamily: P.texte, fontSize: 12.5, color: C.doux }}>{titre}</div>
    <div style={{ flex: 1, display: "flex", flexDirection: "row-reverse", alignItems: "center", justifyContent: "center", gap: 14 }}>
      {lettres.map((l, i) => (
        <div key={i} style={{ width: 92, height: 124, borderRadius: 16, backgroundColor: i === 0 ? C.lilasPale : C.creux, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.arabe, fontWeight: 500, fontSize: 64, lineHeight: 1, color: i === 0 ? C.lavisTexte : C.encre, paddingBottom: 10 }}>
          {l}
        </div>
      ))}
    </div>
  </div>
);
