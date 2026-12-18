// Le registre des langues des e-mails et le choix du texte a envoyer
// (COURRIELS-1 et 2). Les textes vivent un par langue : `modeles_fr.ts`
// (reference), `modeles_en.ts`, `modeles_ar.ts`, `modeles_es.ts`,
// `modeles_pt.ts`. Les outils communs sont dans `outils.ts`.
//
// COURRIELS-SANS-GOOGLE (directeur, 11/12/2026 : « Pour les emails, on doit desactiver Google Traduction parce que
// ca coute trop cher. Il faut preparer tous les scenarios, tous les templates. ») : AUCUN courriel n'est plus
// traduit automatiquement.
// - Un courriel a modele part dans la langue du destinataire ; chaque modele existe dans les cinq langues
//   (`modeles_parite_test.ts`). Une langue absente du registre (le pulaar, par exemple) prend l'anglais, puis le
//   francais.
// - Un texte ecrit par une personne (`message_libre`, `nouvelles` : messages de la direction, annonces envoyees par
//   courriel, prospection) part dans la langue ou il a ete ecrit, tel quel. Son cadre (la raison du pied, le lien de
//   desinscription, et la ligne « Ce message de la direction est ecrit en … ») est dans la langue du destinataire.

import { type Contenu, SITE } from './gabarit.ts'
import { FRANCAIS, MODELES, RAISON } from './modeles_fr.ts'
import { ANGLAIS } from './modeles_en.ts'
import { ARABE } from './modeles_ar.ts'
import { ESPAGNOL } from './modeles_es.ts'
import { PORTUGAIS } from './modeles_pt.ts'
import type { Fabrique, LangueEcrite, Ligne } from './outils.ts'
import { blocGuide, blocInstaller, GUIDE, GUIDE_FR, INSTALLER, INSTALLER_FR, langueDuTexte, nomDeLangue } from './outils.ts'

export type { LangueEcrite, Ligne }
export { FRANCAIS }

export const LANGUES: Record<string, LangueEcrite> = {
  fr: FRANCAIS,
  en: ANGLAIS,
  ar: ARABE,
  es: ESPAGNOL,
  pt: PORTUGAIS,
}

/// Ce que le travailleur envoie pour une ligne de la file. Jamais de traduction : le contenu est pret.
export interface Rendu {
  contenu: Contenu
}

export function contenuPour(l: Ligne, langue = 'fr'): Contenu {
  return rendre(l, langue).contenu
}

/// La langue ecrite qui lit le cadre d'un courriel : celle du destinataire, sinon l'anglais, sinon le francais.
export function langueDuLecteur(langue: string): string {
  return [langue, 'en', 'fr'].find((x) => LANGUES[x] !== undefined) ?? 'fr'
}

/// La langue d'ecriture d'un texte libre : celle que le serveur pose (`langue_source`), sinon lue sur place
/// (`langueDuTexte`), sinon nulle (inconnue).
export function langueSource(d: Record<string, unknown>): string | null {
  const posee = typeof d.langue_source === 'string' ? d.langue_source.trim().toLowerCase().split('-')[0] : ''
  if (/^[a-z]{2,3}$/.test(posee)) return posee
  const texte = `${typeof d.sujet === 'string' ? d.sujet : ''}\n${typeof d.corps === 'string' ? d.corps : ''}`
  return langueDuTexte(texte)
}

export function rendre(l: Ligne, langue = 'fr'): Rendu {
  const d = l.donnees ?? {}
  const libre = l.modele === 'message_libre' || l.modele === 'nouvelles'
  const lecteur = langueDuLecteur(langue)
  const jeton = typeof d.jeton_desinscription === 'string' ? d.jeton_desinscription : null
  const desinscription = !l.essentielle && jeton
    ? `${SITE}/fr/courriels/desinscription?jeton=${encodeURIComponent(jeton)}`
    : undefined

  if (libre) {
    // Le corps reste dans sa langue d'ecriture ; le cadre suit le destinataire. Aucune traduction.
    const source = langueSource(d)
    const cadre = LANGUES[lecteur]
    const corps = (LANGUES[source ?? ''] ?? cadre).modeles[l.modele](d)
    return {
      contenu: {
        ...corps,
        // PROSPECTION-IMAGE (27/11/2026) : un message de la direction peut dire lui-meme pourquoi
        // la personne le recoit (une organisation qui n'a jamais suivi « les nouvelles »).
        raison: typeof d.raison === 'string' && d.raison.trim() !== ''
          ? d.raison.trim().slice(0, 300)
          : cadre.raisons[l.categorie] ?? cadre.raisons.direction ?? RAISON.direction,
        libelleDesinscription: cadre.desinscription,
        noteLangue: source !== null && source !== lecteur ? cadre.ecritEn(nomDeLangue(source, lecteur)) : undefined,
        langue: source ?? lecteur,
        droiteAGauche: source !== null ? (LANGUES[source]?.droiteAGauche ?? source === 'ar') : (LANGUES[lecteur].droiteAGauche ?? false),
        desinscription,
      },
    }
  }

  // Un courriel a modele : la langue du destinataire, sinon l'anglais, sinon le francais.
  const choix = [langue, 'en', 'fr'].find((x) => LANGUES[x]?.modeles[l.modele] !== undefined)
  const m = choix ? LANGUES[choix].modeles[l.modele] : undefined
  if (!choix || !m) throw new Error(`modele inconnu : ${l.modele}`)
  const base = LANGUES[choix]
  const c = avecInstaller(l.modele, d, avecGuide(l.modele, m(d), base), base)
  return {
    contenu: {
      ...c,
      raison: base.raisons[l.categorie] ?? base.raisons.direction ?? RAISON.direction,
      libelleDesinscription: base.desinscription,
      langue: choix,
      droiteAGauche: base.droiteAGauche ?? false,
      desinscription,
    },
  }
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

/// H15 (directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement de l'app là où c'est visible surtout pour les
/// candidats sans oublier les élèves/famille, tu peux même ajouter le lien sur les e-mails ») : les courriels qui portent
/// la ligne d'installation de l'application. Le candidat : la candidature recue et le dossier accepte (un compte de
/// candidat ne recoit pas de push : la ligne dit « suivre votre candidature », rien de plus). La famille et l'eleve : la
/// demande acceptee (la bienvenue), la classe prete, l'eleve inscrit, tout est pret, le premier cours demain.
/// L'enseignant : l'accueil dans l'equipe, la classe confiee, l'eleve qui rejoint sa classe.
export const MODELES_INSTALLER_CANDIDAT: readonly string[] = ['candidature_recue', 'retenu_entretien']
export const MODELES_INSTALLER: readonly string[] = [
  ...MODELES_INSTALLER_CANDIDAT,
  'admission_acceptee', 'classe_validee', 'eleve_inscrit', 'tout_est_pret', 'premier_cours_demain',
  'compte_enseignant_valide', 'enseignant_affecte',
]

/// Ajoute la ligne d'installation : pour un courriel de repli (`donnees.repli`, migration 20261218500000 : une alerte
/// qui part par courriel parce que le push n'atteint pas la personne), la phrase qui dit pourquoi il arrive ; pour un
/// modele de la liste, l'invitation a installer. Meme place que le guide : avant la premiere note qui suit le bouton,
/// sinon, pour une lettre, avant la benediction et la signature, sinon a la fin. Jamais deux fois.
export function avecInstaller(
  modele: string, d: Record<string, unknown>, c: Omit<Contenu, 'raison'>, langue: LangueEcrite,
): Omit<Contenu, 'raison'> {
  const repli = d.repli === true
  if (!repli && !MODELES_INSTALLER.includes(modele)) return c
  if (c.blocs.some((b) => (b.type === 'lien' || b.type === 'bouton') && b.href === INSTALLER)) return c
  const m = langue.installer ?? INSTALLER_FR
  const bloc = repli
    ? blocInstaller(m.repli, m.libelleRepli)
    : blocInstaller(MODELES_INSTALLER_CANDIDAT.includes(modele) ? m.candidature : m.cours, m.libelle)
  const bouton = c.blocs.findIndex((b) => b.type === 'bouton')
  const note = c.blocs.findIndex((b, i) => b.type === 'note' && i > bouton)
  const place = note >= 0 ? note : c.lettre && c.blocs.length >= 2 ? c.blocs.length - 2 : c.blocs.length
  return { ...c, blocs: [...c.blocs.slice(0, place), bloc, ...c.blocs.slice(place)] }
}
