// Les petits outils communs aux textes de chaque langue (COURRIELS-1/2).
//
// Chaque langue ecrite a la main (`modeles_<code>.ts`) reutilise les memes
// outils : salutation, lien vers l'application, date en toutes lettres,
// message court « avis » et message libre de la direction. Le francais est la
// reference : ses parametres par defaut redonnent exactement ses textes.

import { APP, type Bloc, type Contenu, paragraphes, SITE } from './gabarit.ts'
import { villeDuFuseau } from './villes_fuseau.ts'

export type Donnees = Record<string, unknown>
export type Fabrique = (d: Donnees) => Omit<Contenu, 'raison'>

export interface Ligne {
  modele: string
  categorie: string
  donnees: Donnees
  essentielle: boolean
}

/// Une langue ecrite a la main : ses modeles, ses raisons, son libelle de
/// desinscription. Le francais est la reference ; les autres langues
/// s'enregistrent dans `LANGUES` (fichier `modeles.ts`). Aucune traduction
/// automatique (COURRIELS-SANS-GOOGLE, 11/12/2026) : chaque modele est ecrit
/// dans chaque langue (`modeles_parite_test.ts`) ; une langue absente du
/// registre prend l'anglais, puis le francais.
export interface LangueEcrite {
  modeles: Record<string, Fabrique>
  raisons: Record<string, string>
  desinscription: string
  droiteAGauche?: boolean
  /// C4 : la ligne du guide de l'enseignant dans cette langue.
  guide?: MotsGuide
  /// H15 : la ligne d'installation de l'application et la raison d'un courriel de repli, dans cette langue.
  installer: MotsInstaller
  /// COURRIELS-SANS-GOOGLE (11/12/2026) : la ligne du pied d'un message ecrit par une personne dans une autre
  /// langue (`nomLangue` : le nom de cette langue dans la langue du destinataire, ou nul s'il est inconnu).
  ecritEn: (nomLangue: string | null) => string
}

/// Les mots fixes d'une langue autour d'un message court.
export interface Parole {
  /// « Bonjour » ; suivi du prenom s'il existe.
  salut: string
  /// Ponctuation apres le salut (« , » ; « ، » en arabe).
  fin: string
  /// Salut sans prenom (l'invitation, ecrite a quelqu'un qui n'a pas de compte).
  salutSeul: string
  /// Note au pied de chaque avis.
  note: string
  /// Sujet d'un message libre sans sujet.
  sujetLibre: string
  /// Locale Intl pour les dates en toutes lettres.
  locale: string
}

export const PAROLE_FR: Parole = {
  salut: 'Bonjour',
  fin: ',',
  salutSeul: 'Bonjour,',
  note: 'Le détail se trouve dans l’application, une fois connecté.',
  sujetLibre: 'Un message de Rewayah Academy',
  locale: 'fr-FR',
}

export function bonjour(d: Donnees, p: Parole = PAROLE_FR): string {
  const prenom = typeof d.prenom === 'string' && d.prenom.trim() ? ` ${d.prenom.trim()}` : ''
  return `${p.salut}${prenom}${p.fin}`
}

/// PE-A1 (20/11/2026) : le nom d'un formulaire importe (`formulaire`), cite seulement s'il est ecrit dans
/// l'ecriture de la langue du message (`ecriture`) ; `null` : jamais cite (une langue dont on ne peut pas
/// distinguer l'ecriture du francais). Le francais le cite tel quel.
export function nomFormulaireDans(d: Donnees, ecriture: RegExp | null): string | null {
  const n = typeof d.formulaire === 'string' ? d.formulaire.trim() : ''
  return n !== '' && ecriture !== null && ecriture.test(n) ? n : null
}

export function lienApp(d: Donnees, repli: string): string {
  const dest = typeof d.destination === 'string' && /^\/[a-z][a-z0-9/_-]*$/.test(d.destination) ? d.destination : repli
  // H19-D (S2-7, 18/12/2026) : un courriel de la direction sur un candidat ouvre son dossier, comme l'avis dans
  // l'application (`destinationDuDossier`, lib/core/capacites/notifications_supabase.dart) : la liste des candidatures
  // ou « Fichiers a valider », avec la reference du dossier (`CAND-` puis des chiffres), devient le dossier lui-meme.
  const dossier = dossierCandidat(dest, d)
  if (dossier) return `${APP}/#${dossier}`
  // 01/01/2027 : le premier paiement ouvre la page sur l'eleve nomme, sa somme deja choisie.
  if (dest === '/tuteur/foyer/recharge' && d.premier === true && typeof d.eleve_id === 'string' && /^[0-9a-f-]{36}$/.test(d.eleve_id)) {
    return `${APP}/#${dest}?profils=${d.eleve_id}`
  }
  // L'application route sur le fragment : /#/chemin (CAND-04, 06/11/2026).
  return `${APP}/#${dest}`
}

/// H19-D (S2-7) : vrai quand le bouton d'un courriel ouvre le dossier d'un candidat (son libelle le dit alors au
/// singulier : « Voir la candidature »).
export function ouvreUnDossier(d: Donnees, repli: string): boolean {
  return lienApp(d, repli).startsWith(`${APP}/#/admin/personnes/candidatures/CAND-`)
}

/// H19-D (S2-7) : l'adresse du dossier d'un candidat, la meme que celle que l'application ouvre depuis la cloche
/// (`destinationDuDossier`) ; nulle quand la destination n'est pas la liste des candidatures ou des dossiers, ou que
/// la reference n'a pas la forme du serveur (`candidatures.reference`).
export function dossierCandidat(destination: string, d: Donnees): string | null {
  if (destination !== '/admin/personnes/candidatures' && destination !== '/admin/personnes/dossiers') return null
  // La reference n'est lue que pour ces deux pages : les autres modeles ne la lisent pas (modeles_parite_test.ts).
  const reference = d.reference
  if (typeof reference !== 'string' || !/^CAND-[0-9]{5,14}$/.test(reference)) return null
  return `/admin/personnes/candidatures/${reference}?vue=candidats&depuis=liste`
}

export function dateLongue(v: unknown, locale = 'fr-FR'): string | null {
  if (typeof v !== 'string') return null
  const t = new Date(v)
  if (Number.isNaN(t.getTime())) return null
  return new Intl.DateTimeFormat(locale, { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' })
    .format(t)
}

/// « 165,00 $US » : le montant d'une commande (`montant_mineur`, en centimes,
/// et `devise` ISO), ecrit dans la langue du destinataire. Nul quand les
/// donnees manquent ou sont illisibles : le modele ecrit alors sans montant.
export function montantLisible(d: Donnees, locale = 'fr-FR'): string | null {
  const m = d.montant_mineur
  const devise = d.devise
  if (typeof m !== 'number' || !Number.isFinite(m)) return null
  if (typeof devise !== 'string' || !/^[A-Za-z]{3}$/.test(devise)) return null
  try {
    return new Intl.NumberFormat(locale, { style: 'currency', currency: devise.toUpperCase() }).format(m / 100)
  } catch {
    return null
  }
}

/// L'avis de fin de verification d'un paiement : ce qui reste a payer et jusqu'a quand, lu par le serveur a la cloture.
/// Nul quand le serveur ne l'a pas dit : le modele renvoie alors a l'application, sans rien affirmer.
export function soldeVerifie(d: Donnees, locale = 'fr-FR'): { reste: string | null; date: string | null; frais: string | null } | null {
  if (d.a_jour === true) return { reste: null, date: null, frais: null }
  const somme = (m: unknown) => typeof m === 'number' && m > 0 ? montantLisible({ montant_mineur: m, devise: d.devise }, locale) : null
  const reste = somme(d.reste_mineur)
  const frais = somme(d.frais_mineur)
  return reste === null && frais === null ? null : { reste, date: reste === null ? null : dateLongue(d.date_limite, locale), frais }
}

/// COURRIELS-UX (UX-026, UX-030, 03/11/2026) : « heure de Paris » : la ville du
/// fuseau `fuseau`, la meme que dans l'application (`villes_fuseau.ts`), dans
/// la langue de `locale` ; nul quand le fuseau manque ou est illisible.
const HEURE_DE: Record<string, (ville: string) => string> = {
  fr: (v) => `heure de ${v}`,
  en: (v) => `${v} time`,
  ar: (v) => `بتوقيت ${v}`,
  es: (v) => `hora de ${v}`,
  pt: (v) => `hora de ${v}`,
}

export function heureDeLaVille(d: Donnees, locale = 'fr-FR'): string | null {
  const langue = locale.slice(0, 2).toLowerCase()
  const ville = villeDuFuseau(d.fuseau, langue)
  if (!ville) return null
  return (HEURE_DE[langue] ?? HEURE_DE.fr)(ville)
}

/// Le nom de la classe (`classe`, pose par le serveur), ou nul.
export function nomClasse(d: Donnees): string | null {
  return typeof d.classe === 'string' && d.classe.trim() ? d.classe.trim() : null
}

/// Les prenoms des eleves du foyer concernes (`eleves`, portee `foyer`
/// seulement), joints dans la langue (« Lina et Yanis ») ; nul sans prenom.
export function prenomsEleves(d: Donnees, locale = 'fr-FR'): { texte: string; plusieurs: boolean } | null {
  const v = Array.isArray(d.eleves) ? d.eleves.filter((x): x is string => typeof x === 'string' && x.trim() !== '') : []
  if (v.length === 0) return null
  const noms = v.map((x) => x.trim())
  let texte = noms.join(', ')
  try {
    texte = new Intl.ListFormat(locale, { style: 'long', type: 'conjunction' }).format(noms)
  } catch { /* liste simple */ }
  return { texte, plusieurs: noms.length > 1 }
}

/// Les mots, dans une langue, des precisions ajoutees a un avis de classe.
export interface Precisions {
  locale: string
  /// Mot entre la date et l'heure (« à », « at », « الساعة »).
  a: string
  classe: (nom: string) => string
  eleves: (noms: string, plusieurs: boolean) => string
  premiere: (quand: string) => string
}

/// H25 (18/12/2026, migration 20261220700000) : l'heure dite est celle de La Mecque faute de fuseau enregistre
/// (`heure_mecque`, pose par le serveur) ; le courriel le dit, comme l'application.
const HEURE_DE_LA_MECQUE: Record<string, string> = {
  fr: 'heure de La Mecque',
  en: 'Makkah time',
  ar: 'بتوقيت مكة المكرمة',
  es: 'hora de La Meca',
  pt: 'hora de Meca',
}

/// La date et l'heure locales d'une cle (`debut_local` ou `prochaine_local`,
/// « AAAA-MM-JJTHH:MM:SS », deja dans le fuseau du destinataire), suivies de
/// la ville de ce fuseau entre parentheses quand le serveur le donne (UX-026,
/// UX-030) : « 6 novembre 2026 à 18:00 (heure de Paris) », ou de La Mecque
/// quand le serveur dit que c'est son heure, faute de fuseau (H25). Nul sans date.
export function quandLocal(d: Donnees, cle: string, locale = 'fr-FR', a = 'à'): string | null {
  const v = d[cle]
  if (typeof v !== 'string' || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(v)) return null
  const jour = dateLongue(v.slice(0, 10), locale)
  if (!jour) return null
  const langue = locale.slice(0, 2).toLowerCase()
  const zone = heureDeLaVille(d, locale)
    ?? (d.heure_mecque === true ? HEURE_DE_LA_MECQUE[langue] ?? HEURE_DE_LA_MECQUE.fr : null)
  return `${jour} ${a} ${v.slice(11, 16)}${zone ? ` (${zone})` : ''}`
}

/// PAYER DES LE PLACEMENT (01/01/2027) : l'avis unique a la famille d'un eleve place dans une classe. Nul quand le
/// serveur ne donne ni les creneaux ni la somme (avis d'avant) : le modele garde alors sa phrase generale.
export interface Placement {
  prenom: string | null
  classe: string | null
  /// Un cours individuel : ni « classe » ni nom de classe.
  individuel: boolean
  creneaux: string
  montant: string
  limite: string | null
  attend: boolean
}
export function placementAPayer(d: Donnees, locale: string, a: string): Placement | null {
  const c = d.creneau as { jours?: unknown; heures_locales?: unknown; minutes_locales?: unknown } | null | undefined
  const montant = montantLisible(d, locale)
  if (montant === null || typeof c !== 'object' || c === null || !Array.isArray(c.jours) || !Array.isArray(c.heures_locales)
    || c.jours.length === 0 || c.jours.length !== c.heures_locales.length) return null
  const minutes = Array.isArray(c.minutes_locales) ? c.minutes_locales : []
  const heures = c.heures_locales
  const lignes: string[] = []
  for (const [i, j] of c.jours.entries()) {
    const h = heures[i]
    const m = minutes[i] ?? 0
    if (typeof j !== 'number' || j < 1 || j > 7 || typeof h !== 'number' || typeof m !== 'number') return null
    lignes.push(`${nomDuJour(j, locale)} ${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`)
  }
  const zone = heureDeLaVille(d, locale)
  return {
    prenom: typeof d.eleve_prenom === 'string' && d.eleve_prenom.trim() ? d.eleve_prenom.trim() : null,
    classe: d.format === 'individuel' ? null : nomClasse(d),
    individuel: d.format === 'individuel',
    creneaux: lignes.join(locale.startsWith('ar') ? '، ' : ', ') + (zone ? ` (${zone})` : ''),
    montant,
    limite: quandLocal(d, 'limite_local', locale, a),
    attend: d.attend_enseignant === true,
  }
}

/// Les mots d'une langue pour l'annonce d'un changement d'heure (HORLOGE-ET-LIEU,
/// 12/11/2026, H3) : « A partir du dimanche 28 mars, votre cours du mercredi passe de
/// 19:00 a 20:00. » L'heure de La Mecque ne change pas ; c'est l'heure du pays
/// de la personne qui change.
export interface MotsChangementHeure {
  locale: string
  un: (date: string, jour: string, avant: string, apres: string, foyer: boolean) => string
  plusieurs: (date: string, liste: string, foyer: boolean) => string
  ligne: (jour: string, avant: string, apres: string) => string
  /// Quand le JOUR change aussi (dimanche 23:00 puis lundi 00:00).
  unJour: (date: string, jourAvant: string, avant: string, jourApres: string, apres: string, foyer: boolean) => string
  ligneJour: (jourAvant: string, avant: string, jourApres: string, apres: string) => string
  /// Dite seulement quand la classe est a l'heure de La Mecque : le cours ne
  /// bouge pas la-bas, c'est l'heure de la ville de la personne qui change.
  mecque: string
  separateur: string
}

/// Le nom d'un jour ISO (1 lundi a 7 dimanche) dans la langue `locale`.
export function nomDuJour(jourIso: number, locale: string): string {
  // Le 1er janvier 2024 etait un lundi.
  return new Intl.DateTimeFormat(locale, { weekday: 'long', timeZone: 'UTC' })
    .format(new Date(Date.UTC(2024, 0, jourIso)))
}

/// « dimanche 28 mars 2027 » a partir de « 2027-03-28 ».
function jourDuChangement(v: string, locale: string): string | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(v)) return null
  const t = new Date(`${v}T00:00:00Z`)
  if (Number.isNaN(t.getTime())) return null
  return new Intl.DateTimeFormat(locale, {
    weekday: 'long', day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC',
  }).format(t)
}

/// La phrase de l'annonce, ou `null` quand la notification n'en est pas une (ou
/// ne se lit pas) : le modele garde alors sa phrase generale. Aucun prenom
/// d'eleve : seules des heures et un jour.
export function phraseChangementHeure(d: Donnees, m: MotsChangementHeure): string | null {
  if (d.motif !== 'changement_heure') return null
  const brut = d.changements
  if (!Array.isArray(brut) || brut.length === 0 || typeof d.date_changement !== 'string') return null
  const date = jourDuChangement(d.date_changement, m.locale)
  if (!date) return null
  type Ligne = { jourAvant: string; avant: string; jourApres: string; apres: string; change: boolean }
  const lignes: Ligne[] = []
  for (const c of brut) {
    if (typeof c !== 'object' || c === null) return null
    const r = c as Record<string, unknown>
    const j = r.jour_avant
    const avant = r.avant
    const apres = r.apres
    // Le jour d'arrivee : celui d'avant quand il n'est pas donne (ancienne annonce).
    const ja = typeof r.jour_apres === 'number' ? r.jour_apres : j
    if (typeof j !== 'number' || j < 1 || j > 7 || typeof ja !== 'number' || ja < 1 || ja > 7
      || typeof avant !== 'string' || typeof apres !== 'string') return null
    lignes.push({ jourAvant: nomDuJour(j, m.locale), avant, jourApres: nomDuJour(ja, m.locale), apres, change: ja !== j })
  }
  const foyer = d.portee === 'foyer'
  const base = lignes.length === 1
    ? (lignes[0].change
      ? m.unJour(date, lignes[0].jourAvant, lignes[0].avant, lignes[0].jourApres, lignes[0].apres, foyer)
      : m.un(date, lignes[0].jourAvant, lignes[0].avant, lignes[0].apres, foyer))
    : m.plusieurs(date, lignes.map((l) => l.change
      ? m.ligneJour(l.jourAvant, l.avant, l.jourApres, l.apres)
      : m.ligne(l.jourAvant, l.avant, l.apres)).join(m.separateur), foyer)
  return d.academie === true ? `${base} ${m.mecque}` : base
}

/// Les mots d'une langue pour l'avis donne a la DIRECTION quand la tache de nuit
/// refuse de convertir une classe a l'heure de La Mecque (HORLOGE-ET-LIEU, I5,
/// 13/11/2026). Aucun texte d'erreur SQL, aucun identifiant : une cause fermee.
export type CauseConversionRefusee = 'proche' | 'demi_heure' | 'autre'

export interface MotsConversionRefusee {
  sujet: string
  /// La phrase ; `classe` est nul quand la notification ne la nomme pas.
  phrase: (classe: string | null, cause: CauseConversionRefusee) => string
  bouton: string
}

/// La cause d'un refus de conversion, ou `null` quand la notification n'en est pas
/// un. Toute valeur inconnue devient `autre` : jamais un texte brut a l'ecran.
export function causeConversionRefusee(d: Donnees): CauseConversionRefusee | null {
  if (d.motif !== 'conversion_refusee') return null
  return d.cause === 'proche' || d.cause === 'demi_heure' ? d.cause : 'autre'
}

/// Les precisions d'un avis de classe, en phrases courtes : la classe, les
/// eleves du foyer, la prochaine seance. Chaine vide quand rien n'est connu.
export function precisions(
  d: Donnees, p: Precisions, quoi: { eleves?: boolean; premiere?: boolean } = {},
): string {
  const parts: string[] = []
  // Un cours individuel n'a pas de nom de classe a dire.
  const c = d.format === 'individuel' ? null : nomClasse(d)
  if (c) parts.push(p.classe(c))
  const e = quoi.eleves === false ? null : prenomsEleves(d, p.locale)
  if (e) parts.push(p.eleves(e.texte, e.plusieurs))
  const q = quoi.premiere ? quandLocal(d, 'prochaine_local', p.locale, p.a) : null
  if (q) parts.push(p.premiere(q))
  return parts.join(' ')
}

/// Une phrase suivie de ses precisions, separees d'une espace.
export function avec(phrase: string, suite: string): string {
  return suite ? `${phrase} ${suite}` : phrase
}

/// H27-BIS (19/12/2026) : pourquoi une seance est annulee, dans le courriel. Le serveur pose le motif sur la
/// notification (`motif_annulation_code`, `motif_annulation`, `private.notifier_classe`, migration 20261221000000) et
/// le courriel le recoit avec elle. Les phrases des codes sont celles de l'application (`etat.motifs`,
/// lib/core/seance_annulee/motif_annulation.dart) ; le texte libre de la direction est cite tel quel.
export interface MotsMotifAnnulation {
  /// `acces_suspendu`, a l'enseignant (portee `classe`).
  accesSuspenduEnseignant: string
  /// `acces_suspendu`, a la famille et a l'eleve adulte (un mineur ne recoit jamais de courriel).
  accesSuspenduFamille: string
  aucunEleve: string
  classeFermee: string
  /// La classe est fermee, et la direction a ecrit pourquoi (`motif` : son texte, deja isole et coupe).
  classeFermeeAvec: (motif: string) => string
  /// `cours_arrete` : le meme fait, pour un cours individuel (migration 20261226371200).
  coursArrete: string
  coursArreteAvec: (motif: string) => string
  /// Un texte libre, sans code (`motif` : le texte, deja isole et coupe).
  libre: (motif: string) => string
  /// Regle 7 de CLAUDE.md : le texte est coupe ; la phrase, puis le lien qui ouvre l'application.
  suite: string
  lireLaSuite: string
}

/// Regle 7 (directeur, 18/12/2026 : « écrire une portion et proposer un lien pour lire le reste ») : au-dela de ce
/// nombre de lettres, le texte de la direction est coupe et « Lire la suite » ouvre l'application.
export const MOTIF_ANNULATION_MAX = 160

/// La page des notifications de la personne, selon la portee posee par le serveur : la notification y porte le
/// motif entier (`raisonSeanceAnnuleeDepuis`, lib/features/notifications/contenu_notification.dart).
const NOTIFICATIONS_DE: Record<string, string> = {
  soi: '/eleve/notifications',
  foyer: '/tuteur/notifications',
  classe: '/enseignant/notifications',
}

/// Le texte coupe a `max` lettres, au dernier espace s'il n'est pas trop loin, suivi de « … ».
export function couperTexte(t: string, max: number): { texte: string; coupe: boolean } {
  const lettres = Array.from(t)
  if (lettres.length <= max) return { texte: t, coupe: false }
  let debut = lettres.slice(0, max).join('')
  const espace = debut.lastIndexOf(' ')
  if (espace >= debut.length / 2) debut = debut.slice(0, espace)
  return { texte: `${debut.replace(/[\s,;:.!?-]+$/u, '')}…`, coupe: true }
}

/// Le courriel `seance_annulee` complete de sa raison, juste sous sa phrase ; tel quel quand la notification ne porte
/// aucun motif (notification d'avant H27, aucun motif ecrit). Un texte libre est isole (U+2068 ... U+2069 : il peut
/// etre dans une autre ecriture que la phrase, comme dans l'application) ; long, il est coupe et suivi de « Lire la
/// suite ».
export function avecMotifAnnulation(
  c: Omit<Contenu, 'raison'>, d: Donnees, m: MotsMotifAnnulation, repli: string,
): Omit<Contenu, 'raison'> {
  const code = d.motif_annulation_code
  const brut = typeof d.motif_annulation === 'string' ? d.motif_annulation.replace(/\s+/gu, ' ').trim() : ''
  const libre = brut === '' ? null : couperTexte(brut, MOTIF_ANNULATION_MAX)
  const cite = libre ? `\u2068${libre.texte}\u2069` : null
  let phrase: string | null = null
  let lu = false
  if (code === 'acces_suspendu') {
    phrase = d.portee === 'classe' ? m.accesSuspenduEnseignant : m.accesSuspenduFamille
  } else if (code === 'aucun_eleve') {
    phrase = m.aucunEleve
  } else if (code === 'classe_fermee') {
    phrase = cite ? m.classeFermeeAvec(cite) : m.classeFermee
    lu = cite !== null
  } else if (code === 'cours_arrete') {
    phrase = cite ? m.coursArreteAvec(cite) : m.coursArrete
    lu = cite !== null
  } else if (cite) {
    phrase = m.libre(cite)
    lu = true
  }
  if (phrase === null) return c
  const blocs: Bloc[] = [{ type: 'texte', texte: phrase }]
  if (lu && libre?.coupe) {
    const page = typeof d.portee === 'string' ? NOTIFICATIONS_DE[d.portee] : undefined
    blocs.push({ type: 'lien', texte: m.suite, libelle: m.lireLaSuite, href: page ? `${APP}/#${page}` : lienApp(d, repli) })
  }
  c.blocs.splice(2, 0, ...blocs)
  return c
}

/// H19-D (S1-3, 18/12/2026) : « Accepter et placer ». La direction accepte la demande et place des eleves dans le
/// meme geste ; le serveur complete le courriel d'acceptation (`private.h19d_admission_placee`) : `places` (pour
/// chaque eleve place : `prenom`, absent pour le titulaire, `soi`, `classe`, `enseignant`, `prochaine_local`,
/// `fuseau`), `classes` (leur nombre), `a_placer` (les prenoms de ceux qui n'ont encore aucune classe),
/// `a_placer_soi`, `destination`. Le courriel dit alors la classe de chacun au lieu de « Choisissez un horaire ».
export interface MotsAdmissionPlacee {
  /// La phrase d'ouverture, sans « Voici la suite ».
  phrase: string
  /// « Lina rejoint la classe « Al-Fatiha ». » ; `prenom` nul : le titulaire lui-meme ; `classe` nulle : sans nom.
  rejoint: (prenom: string | null, classe: string | null) => string
  /// La classe n'a pas encore son enseignant (les memes mots que « classe validee »).
  sansEnseignant: string
  /// Ceux qui n'ont encore aucune classe : leurs prenoms (nul : aucun), et le titulaire lui-meme (`soi`).
  aPlacer: (noms: string | null, soi: boolean) => string
  /// Le premier paiement (la troisieme etape du courriel d'acceptation).
  paiement: string
  voirClasse: string
  voirClasses: string
  /// Le bouton quand quelqu'un reste a placer (celui du courriel d'acceptation).
  choisir: string
}

interface PlaceAdmission {
  prenom: string | null
  classe: string | null
  enseignant: boolean
  quand: string | null
}

/// Les eleves places, dans l'ordre du serveur ; nul quand le courriel n'en porte pas (acceptation sans placement).
/// Une entree illisible est ignoree ; aucune entree lisible : nul (le courriel garde son texte d'acceptation).
function placesAdmission(d: Donnees, p: Precisions): PlaceAdmission[] | null {
  const brut = d.places
  if (!Array.isArray(brut)) return null
  const places: PlaceAdmission[] = []
  for (const x of brut) {
    if (typeof x !== 'object' || x === null) continue
    const o = x as Donnees
    const soi = o.soi === true
    const prenom = typeof o.prenom === 'string' && o.prenom.trim() ? o.prenom.trim() : null
    if (!soi && prenom === null) continue
    const enseignant = o.enseignant === true
    places.push({
      prenom: soi ? null : prenom,
      classe: nomClasse(o),
      enseignant,
      quand: enseignant ? quandLocal(o, 'prochaine_local', p.locale, p.a) : null,
    })
  }
  return places.length > 0 ? places : null
}

/// Une liste de prenoms, joints dans la langue (« Lina et Yanis ») ; nulle sans prenom.
function listePrenoms(v: unknown, locale: string): string | null {
  const noms = Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string' && x.trim() !== '').map((x) => x.trim()) : []
  if (noms.length === 0) return null
  try {
    return new Intl.ListFormat(locale, { style: 'long', type: 'conjunction' }).format(noms)
  } catch {
    return noms.join(', ')
  }
}

/// Le courriel d'acceptation quand des eleves sont places dans le meme geste, ou nul (le modele garde alors son texte).
/// Un seul bouton : la classe (ou les classes) quand tout le monde est place, sinon « Choisir un horaire ».
export function admissionPlacee(
  d: Donnees,
  m: MotsAdmissionPlacee,
  p: Precisions,
  avis: (d: Donnees, sujet: string, titre: string, phrase: string, bouton: string, repli: string) => Omit<Contenu, 'raison'>,
  sujet: string,
  titre: string,
): Omit<Contenu, 'raison'> | null {
  const places = placesAdmission(d, p)
  if (places === null) return null
  const restants = listePrenoms(d.a_placer, p.locale)
  const soi = d.a_placer_soi === true
  const reste = restants !== null || soi
  const classes = typeof d.classes === 'number' && d.classes > 0 ? d.classes : places.length
  const bouton = reste ? m.choisir : classes > 1 ? m.voirClasses : m.voirClasse
  const c = avis(d, sujet, titre, m.phrase, bouton, '/')
  const lignes: Bloc[] = places.map((x) => ({
    type: 'texte',
    texte: avec(m.rejoint(x.prenom, x.classe), x.enseignant ? (x.quand ? p.premiere(x.quand) : '') : m.sansEnseignant),
  }))
  if (reste) lignes.push({ type: 'texte', texte: m.aPlacer(restants, soi) })
  lignes.push({ type: 'texte', texte: m.paiement })
  c.blocs.splice(2, 0, ...lignes)
  return c
}

/// Un message court qui renvoie vers l'application, dans la langue de `p`.
export function avisDans(p: Parole) {
  return (
    d: Donnees, sujet: string, titre: string, phrase: string, bouton: string, repli: string,
  ): Omit<Contenu, 'raison'> => ({
    sujet,
    apercu: phrase,
    titre,
    blocs: [
      { type: 'texte', texte: bonjour(d, p) },
      { type: 'texte', texte: phrase },
      { type: 'bouton', libelle: bouton, href: lienApp(d, repli) },
      { type: 'note', texte: p.note },
    ],
  })
}

/// Un message ecrit par la direction : sujet et corps tels quels.
export function libre(d: Donnees, sujetParDefaut = PAROLE_FR.sujetLibre): Omit<Contenu, 'raison'> {
  const sujet = typeof d.sujet === 'string' ? d.sujet : sujetParDefaut
  const corps = typeof d.corps === 'string' ? d.corps : ''
  const textes: Bloc[] = paragraphes(corps).map((texte) => ({ type: 'texte', texte }))
  const image = imageLibre(d.image)
  const blocs: Bloc[] = image ? [image, ...textes] : textes
  return { sujet, apercu: textes[0]?.type === 'texte' ? textes[0].texte.slice(0, 120) : sujet, titre: sujet, blocs }
}

/// PROSPECTION-IMAGE (27/11/2026) : l'image optionnelle d'un message de la direction,
/// `donnees.image = { src, alt, largeur?, hauteur? }`. Seulement une image PNG ou JPEG
/// des ressources du site public, avec un texte de remplacement ; sinon aucune image.
export function imageLibre(v: unknown): Bloc | undefined {
  if (v === null || typeof v !== 'object') return undefined
  const o = v as Record<string, unknown>
  const src = typeof o.src === 'string' ? o.src : ''
  const alt = typeof o.alt === 'string' ? o.alt.trim() : ''
  if (!src.startsWith(`${SITE}/fr/assets/`) || !/^[\w\/:.-]+\.(png|jpe?g)$/i.test(src) || alt === '') return undefined
  const entier = (x: unknown, defaut: number) =>
    typeof x === 'number' && Number.isInteger(x) && x > 0 && x <= 1200 ? x : defaut
  return { type: 'image', src, alt: alt.slice(0, 200), largeur: entier(o.largeur, 600), hauteur: entier(o.hauteur, 315) }
}

/// C4 CANDIDATS (directeur, 03/12/2026 : « Le lien du guide doit etre dans les e-mails qu'ils recoivent ») : l'adresse
/// stable du guide de l'enseignant dans l'application. C'est la route `Routes.lettreEnseignants` (`/lire/guide-enseignant`,
/// lib/core/router/routes.dart) sous la strategie d'adresse de l'application (fragment `#/`, comme chaque lien de ces
/// courriels). Sans session, l'application passe par la connexion et revient au guide (`deciderRedirection`).
export const GUIDE = `${APP}/#/lire/guide-enseignant`

/// La ligne du guide, dans la langue d'un courriel : une phrase et le texte du lien.
export interface MotsGuide {
  texte: string
  libelle: string
}

export const GUIDE_FR: MotsGuide = {
  texte: 'Avant d’aller plus loin, lisez le guide de l’enseignant : la paie, les heures, l’attente d’une classe et nos règles. Il s’ouvre dans l’application, une fois connecté.',
  libelle: 'Lire le guide de l’enseignant',
}

/// Le bloc du guide (un lien discret, jamais un second bouton : un seul geste principal par courriel).
export function blocGuide(m: MotsGuide = GUIDE_FR): Bloc {
  return { type: 'lien', texte: m.texte, libelle: m.libelle, href: GUIDE }
}

/// H15 (directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement de l'app là où c'est visible surtout pour
/// les candidats sans oublier les élèves/famille, tu peux même ajouter le lien sur les e-mails ») : l'adresse de la page
/// d'installation de l'application (route `/installer`, lot H14), sous le fragment `#/` comme chaque lien de ces courriels
/// (CAND-04 : l'application route sur le fragment ; `web/index.html` reecrit aussi `/installer` en `/#/installer`, mais un
/// courriel ne compte pas sur cette reecriture).
export const INSTALLER = `${APP}/#/installer`

/// La ligne d'installation, dans la langue d'un courriel (une phrase courte et le texte du lien, regle 7).
export interface MotsInstaller {
  /// Famille, eleve, enseignant : le telephone recoit les alertes des cours.
  cours: string
  /// Candidat : suivre sa candidature (un compte pending_kyc ne recoit pas de push : rien n'est promis de plus).
  candidature: string
  /// Le texte du lien.
  libelle: string
  /// Le courriel de repli (`donnees.repli`) : pourquoi il arrive, en une phrase.
  repli: string
  /// Le texte du lien du repli.
  libelleRepli: string
}

export const INSTALLER_FR: MotsInstaller = {
  cours: 'Installez l’application pour recevoir les alertes de vos cours sur votre téléphone.',
  candidature: 'Installez l’application sur votre téléphone pour suivre votre candidature.',
  libelle: 'Installer l’application',
  repli: 'Les alertes de l’application n’arrivent pas sur votre téléphone : c’est pourquoi vous recevez cet e-mail.',
  libelleRepli: 'Activer les notifications',
}

/// Le bloc d'installation (un lien discret, jamais un second bouton : un seul geste principal par courriel).
export function blocInstaller(texte: string, libelle: string): Bloc {
  return { type: 'lien', texte, libelle, href: INSTALLER }
}

/// COURRIELS-SANS-GOOGLE (directeur, 11/12/2026) : la langue d'ecriture d'un texte libre (annonce, message de la
/// direction) quand le serveur ne la pose pas (`langue_source` absente), lue sur place, sans aucun service payant.
/// L'arabe se reconnait a son ecriture ; le francais, l'anglais, l'espagnol et le portugais a leurs petits mots
/// les plus frequents. Nul quand rien n'est sur : on ne dit alors jamais « ecrit en … ».
const PETITS_MOTS: Record<string, readonly string[]> = {
  fr: ['le', 'les', 'des', 'est', 'et', 'une', 'du', 'pour', 'dans', 'vous', 'nous', 'pas', 'sur', 'au', 'avec', 'ce',
    'qui', 'votre', 'sont', 'cette'],
  en: ['the', 'and', 'is', 'are', 'you', 'your', 'we', 'our', 'to', 'of', 'for', 'with', 'this', 'that', 'will', 'be',
    'it', 'have', 'not', 'from'],
  es: ['el', 'los', 'las', 'es', 'y', 'una', 'del', 'usted', 'su', 'con', 'por', 'está', 'muy', 'sus', 'pero', 'como',
    'más', 'al', 'ustedes', 'esta'],
  pt: ['o', 'os', 'é', 'e', 'uma', 'da', 'você', 'seu', 'sua', 'com', 'não', 'em', 'dos', 'das', 'mais', 'ao', 'na',
    'nas', 'essa', 'vocês'],
}

export function langueDuTexte(texte: string): string | null {
  const arabe = (texte.match(/[؀-ۿݐ-ݿࢠ-ࣿ]/g) ?? []).length
  const latin = (texte.match(/[A-Za-zÀ-ÿ]/g) ?? []).length
  if (arabe > 0 && arabe >= latin) return 'ar'
  const mots = texte.toLowerCase().match(/[a-zà-ÿ]+/g) ?? []
  const scores = Object.entries(PETITS_MOTS).map(([l, liste]) => [l, mots.filter((m) => liste.includes(m)).length] as const)
    .sort((a, b) => b[1] - a[1])
  const [premier, second] = scores
  return premier[1] >= 3 && premier[1] >= 2 * second[1] ? premier[0] : null
}

/// Le nom d'une langue (`ar`) dans la langue `locale` (« arabe », « Arabic », « العربية ») ; nul si inconnu.
export function nomDeLangue(code: string, locale: string): string | null {
  try {
    const nom = new Intl.DisplayNames([locale], { type: 'language' }).of(code)
    return nom && nom !== code ? nom : null
  } catch {
    return null
  }
}
