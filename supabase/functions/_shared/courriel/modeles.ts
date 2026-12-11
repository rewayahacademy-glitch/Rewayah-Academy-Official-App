// Le registre des langues des e-mails et le choix du texte a envoyer
// (COURRIELS-1 et 2). Les textes vivent un par langue : `modeles_fr.ts`
// (reference), `modeles_en.ts`, `modeles_ar.ts`, `modeles_es.ts`,
// `modeles_pt.ts`. Les outils communs sont dans `outils.ts`. Une langue non
// ecrite prend le modele anglais, puis francais : jamais une traduction automatique
// (R-09, 11/12/2026). Seuls les messages libres de la direction (`message_libre`,
// `nouvelles`), ecrits par une personne dans une langue, se traduisent encore (traduction.ts).

import { type Contenu, SITE } from './gabarit.ts'
import { FRANCAIS, MODELES, RAISON } from './modeles_fr.ts'
import { ANGLAIS } from './modeles_en.ts'
import { ARABE } from './modeles_ar.ts'
import { ESPAGNOL } from './modeles_es.ts'
import { PORTUGAIS } from './modeles_pt.ts'
import type { Fabrique, LangueEcrite, Ligne } from './outils.ts'
import { blocGuide, GUIDE, GUIDE_FR } from './outils.ts'

export type { LangueEcrite, Ligne }
export { FRANCAIS }

export const LANGUES: Record<string, LangueEcrite> = {
  fr: FRANCAIS,
  en: ANGLAIS,
  ar: ARABE,
  es: ESPAGNOL,
  pt: PORTUGAIS,
}

/// Ce que le travailleur doit faire pour une ligne de la file : le contenu,
/// et la langue d'ou le traduire. Pour un courriel a modele, jamais : une langue
/// sans modele prend l'anglais puis le francais (R-09).
export interface Rendu {
  contenu: Contenu
  /// Langue source a traduire vers `langue` ; absente quand rien n'est a traduire.
  /// Posee seulement pour un message libre de la direction ecrit dans une autre langue.
  traduireDepuis?: string
}

export function contenuPour(l: Ligne, langue = 'fr'): Contenu {
  return rendre(l, langue).contenu
}

export function rendre(l: Ligne, langue = 'fr'): Rendu {
  const d = l.donnees ?? {}
  // Un message ecrit par la direction est dans sa langue d'ecriture.
  const libre = l.modele === 'message_libre' || l.modele === 'nouvelles'
  const source = libre && typeof d.langue_source === 'string' ? d.langue_source : 'fr'
  // R-09 : langue du destinataire, sinon anglais, sinon francais. Le texte rendu garde la langue de son modele.
  const ordre: string[] = libre ? [source, 'fr'] : [langue, 'en', 'fr']
  const choix = ordre.find((x) => LANGUES[x]?.modeles[l.modele] !== undefined)
  const base: LangueEcrite = choix ? LANGUES[choix] : FRANCAIS
  const m = choix ? LANGUES[choix].modeles[l.modele] : undefined
  if (!m) throw new Error(`modele inconnu : ${l.modele}`)
  // Un message libre garde la langue ecrite par la direction, meme inconnue du registre (il se traduit alors).
  const langueDuTexte = libre ? source : (choix ?? 'fr')
  const c = avecGuide(l.modele, m(d), base)
  const jeton = typeof d.jeton_desinscription === 'string' ? d.jeton_desinscription : null
  // Les chrome (raison, desinscription) suivent la langue du texte rendu.
  const chrome = libre ? (LANGUES[source] ?? FRANCAIS) : base
  const contenu: Contenu = {
    ...c,
    // PROSPECTION-IMAGE (27/11/2026) : un message de la direction peut dire lui-meme pourquoi
    // la personne le recoit (une organisation qui n'a jamais suivi « les nouvelles »).
    raison: libre && typeof d.raison === 'string' && d.raison.trim() !== ''
      ? d.raison.trim().slice(0, 300)
      : chrome.raisons[l.categorie] ?? chrome.raisons.direction ?? RAISON.direction,
    libelleDesinscription: chrome.desinscription,
    langue: langueDuTexte,
    droiteAGauche: (LANGUES[langueDuTexte]?.droiteAGauche) ?? false,
    desinscription: !l.essentielle && jeton
      ? `${SITE}/fr/courriels/desinscription?jeton=${encodeURIComponent(jeton)}`
      : undefined,
  }
  return libre && langueDuTexte !== langue ? { contenu, traduireDepuis: langueDuTexte } : { contenu }
}

export const modelesConnus = Object.keys(MODELES)

/// C4 CANDIDATS (directeur, 03/12/2026 : « Le lien du guide doit etre dans les e-mails qu'ils recoivent ») : les courriels
/// ecrits a un candidat enseignant (ou a la personne invitee a le devenir, ou au candidat tout juste accueilli). Chacun
/// porte la ligne du guide, dans sa langue, posee ici une fois pour toutes les langues ; un modele qui la pose lui-meme
/// (`candidature_recue`, dont le guide est le bouton) ne la recoit pas une seconde fois.
/// Hors liste, et pourquoi : `attente_candidat` (texte valide mot pour mot le 24/10, campagne close le 29/10, plus
/// aucun envoi) ; `entretien_rappel_direction` et `message_candidat_recu` (ecrits a la direction).
//
// Revue du 03/12/2026 (arbitrage du pilote) : lien_inscription, invitation_candidat_importe et invitation_enseignant n'ont
// PAS le guide. Leurs destinataires n'ont pas encore de compte : le guide ne leur ouvre pas (connexion et accords exiges),
// et le lien leur ferait perdre leur code d'invitation (l'adresse du guide ne porte ni code ni candidature=1). Le guide
// reviendra dans ces trois courriels quand public.lire_guide_public sera allumee, avec un lien public.
export const MODELES_CANDIDAT: readonly string[] = [
  'candidature_recue', 'retenu_entretien', 'entretien_creneau_ouvert', 'entretien_reserve', 'entretien_rappel',
  'entretien_tenu', 'entretien_a_replanifier', 'compte_enseignant_valide',
]

/// Ajoute la ligne du guide a un courriel de candidat : avant la premiere note qui suit le bouton (le geste principal reste
/// en tete), sinon, pour une lettre, avant la benediction et la signature, sinon a la fin.
export function avecGuide(modele: string, c: Omit<Contenu, 'raison'>, langue: LangueEcrite): Omit<Contenu, 'raison'> {
  if (!MODELES_CANDIDAT.includes(modele)) return c
  if (c.blocs.some((b) => (b.type === 'lien' || b.type === 'bouton') && b.href === GUIDE)) return c
  const bloc = blocGuide(langue.guide ?? GUIDE_FR)
  const bouton = c.blocs.findIndex((b) => b.type === 'bouton')
  const note = c.blocs.findIndex((b, i) => b.type === 'note' && i > bouton)
  const place = note >= 0 ? note : c.lettre && c.blocs.length >= 2 ? c.blocs.length - 2 : c.blocs.length
  return { ...c, blocs: [...c.blocs.slice(0, place), bloc, ...c.blocs.slice(place)] }
}
