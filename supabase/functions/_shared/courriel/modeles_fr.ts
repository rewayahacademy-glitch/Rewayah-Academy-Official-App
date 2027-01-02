// Les textes des e-mails en francais, un par modele de la file (COURRIELS-1).
// Le francais est la langue de reference : les autres langues en suivent le sens.
//
// Vocabulaire : competence `mots-rewayah` (classe, la direction, ferme et
// bienveillant, jamais « paiement confirme » sans preuve). Un e-mail ne porte
// jamais de detail sensible : il dit qu'il y a du nouveau et ouvre
// l'application, ou l'information vit derriere la connexion. « Detail
// sensible » vise le contenu d'un signalement ou la sante, pas le prenom de
// l'enfant envoye a sa propre famille (UX-026, garde-cap et pilote, 03/11/2026).
// Pour la securite d'un enfant, aucun e-mail, jamais.

import { APP } from './gabarit.ts'
import { causeConversionRefusee, nomClasse, type MotsConversionRefusee } from './outils.ts'
import { GUIDE, GUIDE_FR, INSTALLER_FR } from './outils.ts'
import { avec, avisDans, bonjour, dateLongue, type Donnees, type Fabrique, type LangueEcrite, libre, PAROLE_FR, montantLisible, soldeVerifie, placementAPayer,
  precisions, type Precisions, quandLocal, phraseChangementHeure, type MotsChangementHeure} from './outils.ts'
import { quotidien } from './modeles_quotidien.ts'
import { resumeDirection } from './modeles_resume_direction.ts'
import { avecMotifAnnulation, type MotsMotifAnnulation } from './outils.ts'
import { admissionPlacee, type MotsAdmissionPlacee, ouvreUnDossier } from './outils.ts'

export const RAISON: Record<string, string> = {
  compte: 'Vous recevez cet e-mail parce qu’il concerne votre compte Rewayah Academy.',
  inscription: 'Vous recevez cet e-mail parce qu’il concerne une demande faite sur Rewayah Academy.',
  classes: 'Vous recevez cet e-mail parce qu’il concerne une classe que vous suivez ou enseignez.',
  facturation: 'Vous recevez cet e-mail parce qu’il concerne la facturation de votre foyer.',
  recrutement: 'Vous recevez cet e-mail parce que vous êtes en relation avec notre recrutement.',
  direction: 'Vous recevez cet e-mail de la direction de Rewayah Academy.',
  nouvelles: 'Vous recevez cet e-mail parce que vous suivez les nouvelles de Rewayah Academy.',
}

const avis = avisDans(PAROLE_FR)

// H19-D (S1-3, 18/12/2026) : « Accepter et placer » ; voir `admissionPlacee` (outils.ts).
export const ADMISSION_PLACEE_FR: MotsAdmissionPlacee = {
  phrase: 'La direction a accepté votre demande. Votre espace est ouvert.',
  rejoint: (prenom, classe) => prenom === null
    ? (classe ? `Vous rejoignez la classe « ${classe} ».` : 'Vous rejoignez votre classe.')
    : (classe ? `${prenom} rejoint la classe « ${classe} ».` : `${prenom} rejoint sa classe.`),
  sansEnseignant: 'Il reste à lui affecter son enseignant ; vous serez prévenu.',
  aPlacer: (noms, soi) => `${noms === null ? 'Pour vos propres cours' : soi ? `Pour vous et pour ${noms}` : `Pour ${noms}`}, choisissez un horaire dans l’application, parmi ceux qui sont ouverts ; nous vous prévenons dès qu’une classe est prête.`,
  paiement: 'Le premier paiement se fait au début, avant le premier cours.',
  voirClasse: 'Voir la classe',
  voirClasses: 'Voir les classes',
  choisir: 'Choisir un horaire',
}

/// La phrase courte d'un refus d'admission, choisie pour la famille d'apres
/// le modele du refus (la famille ne voit jamais le motif interne).
export const REFUS_ADMISSION_FR: Record<string, string> = {
  refus_general: 'Nous ne pouvons pas donner suite à votre demande pour le moment.',
  refus_niveau: 'Nous ne pouvons pas donner suite à votre demande : le niveau demandé n’est pas encore proposé.',
  refus_besoins: 'Nous ne pouvons pas donner suite à votre demande : nos classes ne répondent pas encore à ce que vous cherchez.',
  refus_sans_reponse: 'Nous ne pouvons pas donner suite à votre demande : nous n’avons pas reçu de réponse à notre dernier message.',
}

/// L'heure locale d'une seance telle que le serveur la pose dans les
/// notifications des classes (`debut_local`, « AAAA-MM-JJTHH:MM:SS », deja
/// dans le fuseau de la personne, migration 20261027120000) : « 6 novembre
/// 2026 a 18:00 » ; `null` quand elle manque. Le jour vient de `dateLongue`,
/// l'heure est lue telle quelle (elle est deja locale, aucun fuseau a appliquer).
/// COURRIELS-UX (UX-026) : suivie du nom du fuseau quand le serveur le pose
/// (`fuseau`, migration 20261108100000).
export function quandSeance(d: Donnees, locale = 'fr-FR', a = 'à'): string | null {
  return quandLocal(d, 'debut_local', locale, a)
}

/// Les mots des precisions d'un avis de classe (COURRIELS-UX, UX-026).
export const PRECISIONS_FR: Precisions = {
  locale: 'fr-FR',
  a: 'à',
  classe: (n) => `Classe : « ${n} ».`,
  eleves: (n, plusieurs) => plusieurs ? `Élèves : ${n}.` : `Élève : ${n}.`,
  premiere: (q) => `Première séance : le ${q}.`,
}

/// H27-BIS (19/12/2026) : pourquoi une seance est annulee (`avecMotifAnnulation`), les phrases de l'application.
export const MOTIF_ANNULATION_FR: MotsMotifAnnulation = {
  accesSuspenduEnseignant: 'Aucun élève ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.',
  accesSuspenduFamille: 'L’accès aux cours était suspendu : pas de remplacement ni de report.',
  aucunEleve: 'Aucun élève n’était inscrit : pas de remplacement ni de report.',
  classeFermee: 'La classe est fermée.',
  classeFermeeAvec: (m) => `La classe est fermée : « ${m} ».`,
  coursArrete: 'Le cours individuel est arrêté.',
  coursArreteAvec: (m) => `Le cours individuel est arrêté : « ${m} ».`,
  libre: (m) => `Motif : « ${m} ».`,
  suite: 'Le motif entier se lit dans l’application.',
  lireLaSuite: 'Lire la suite',
}

// INVITATION-COMPTE (07/11/2026) : le code a usage unique du candidat, pose
// par la base a l'entree dans la file ; le lien le porte, la creation du
// compte le verifie.
export function codeCandidat(d: Donnees): string {
  return typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? `&code=${d.code}` : ''
}

export const MOTS_CHANGEMENT_HEURE_FR: MotsChangementHeure = {
  locale: 'fr-FR',
  un: (date, jour, avant, apres, foyer) => `À partir du ${date}, ${foyer ? 'le cours de la classe' : 'votre cours'} du ${jour} passe de ${avant} à ${apres}.`,
  plusieurs: (date, liste, foyer) => `À partir du ${date}, l’heure ${foyer ? 'des cours de la classe' : 'de vos cours'} change : ${liste}.`,
  ligne: (jour, avant, apres) => `le ${jour} de ${avant} à ${apres}`,
  unJour: (date, ja, avant, jb, apres, foyer) => `À partir du ${date}, ${foyer ? 'le cours de la classe' : 'votre cours'} passe du ${ja} ${avant} au ${jb} ${apres}.`,
  ligneJour: (ja, avant, jb, apres) => `du ${ja} ${avant} au ${jb} ${apres}`,
  mecque: 'Le cours reste à la même heure à La Mecque : c’est l’heure de votre ville qui change.',
  separateur: ' ; ',
}

/// Avis a la direction : une classe que la tache de nuit refuse de convertir
/// (HORLOGE-ET-LIEU, I5). Cause fermee, jamais le texte SQL ni un identifiant.
export const MOTS_CONVERSION_REFUSEE_FR: MotsConversionRefusee = {
  sujet: 'Une classe n’a pas pu passer à l’heure de La Mecque',
  phrase: (classe, cause) => {
    const raison = { proche: 'un changement d’heure approche (moins de 28 jours)', demi_heure: 'un de ses créneaux n’a pas d’heure pleine à La Mecque', autre: 'une vérification a échoué, consultez la classe' }[cause]
    return classe ? `La classe ${classe} n’a pas pu passer à l’heure de La Mecque : ${raison}. Aucun horaire n’a changé ; elle sera réessayée cette nuit.` : 'Une classe n’a pas pu passer à l’heure de La Mecque. Aucun horaire n’a changé ; elle sera réessayée cette nuit.'
  },
  bouton: 'Voir le planning',
}

/// H4-BIS (18/12/2026) : la phrase courte d'un refus ou d'une pause d'un candidat enseignant, d'apres le modele
/// du geste ; les memes phrases que l'ecran du candidat (`recrutement.portail.modeles`).
const DECISION_CANDIDAT_FR: Record<string, string> = {
  refus_general: 'Après étude, l’académie ne donne pas suite à votre candidature pour le moment.',
  refus_niveau: 'L’académie ne donne pas suite à votre candidature pour le moment : le niveau demandé n’est pas atteint.',
  refus_besoins: 'L’académie ne donne pas suite à votre candidature pour le moment : elle n’a pas besoin de ce profil aujourd’hui.',
  refus_sans_reponse: 'L’académie ne donne pas suite à votre candidature : elle n’a pas reçu de réponse à son dernier message.',
  pause_attente_besoin: 'L’académie garde votre candidature de côté : elle n’a pas besoin de ce profil aujourd’hui.',
  pause_attente_informations: 'L’académie attend une information de votre part pour continuer. Écrivez-lui depuis l’onglet Messages de l’application.',
  pause_demande_candidat: 'Votre candidature est en pause, à votre demande.',
  pause_general: 'L’académie a mis votre candidature en pause.',
}

export const MODELES: Record<string, Fabrique> = {
  // COURRIELS-COMPLETS (11/12/2026) : les avis du quotidien (modeles_quotidien.ts), ecrits a la main.
  ...quotidien('fr', avis),
  // DIR-3 (19/12/2026) : le resume quotidien de la direction (`modeles_resume_direction.ts`).
  ...resumeDirection('fr', PAROLE_FR),
  demande_recue: (d) => avis(d, 'Votre demande est bien reçue', 'Votre demande est bien reçue',
    'Nous avons reçu votre demande de créneau. La direction l’étudie et vous répond dans l’application.',
    'Suivre ma demande', '/tuteur/demandes'),
  // Admission, lot B (decision du directeur du 27/10/2026, regle 4) : la
  // demande d'acces d'une famille ou d'un eleve adulte, a son inscription.
  // Admission, lot C (30/10/2026) : les trois gestes de la direction qui
  // changent l'etat d'une demande de famille ou d'eleve adulte.
  // AUDIT-FAMILLE-6 (22/11/2026) : l'acceptation dit la suite concrete (choisir un horaire, etre prevenu, payer au
  // debut) ; avant, « Votre espace est ouvert » sans rien d'autre (R22, R33, L10).
  admission_acceptee: (d) => {
    // H19-D (S1-3) : des eleves places dans le meme geste : le courriel dit leurs classes.
    const placee = admissionPlacee(d, ADMISSION_PLACEE_FR, PRECISIONS_FR, avis,
      'Votre demande est acceptée', 'Bienvenue à Rewayah Academy')
    if (placee) return placee
    const c = avis(d, 'Votre demande est acceptée', 'Bienvenue à Rewayah Academy',
      'La direction a accepté votre demande. Votre espace est ouvert. Voici la suite :',
      'Choisir un horaire', '/')
    c.blocs.splice(2, 0,
      { type: 'texte', texte: '1. Choisissez un horaire dans l’application, parmi ceux qui sont ouverts.' },
      { type: 'texte', texte: '2. Nous vous prévenons dès que votre classe est prête.' },
      { type: 'texte', texte: '3. Le premier paiement se fait au début, avant le premier cours.' })
    return c
  },
  admission_refusee: (d) => avis(d, 'Nous ne pouvons pas donner suite', 'Votre demande',
    REFUS_ADMISSION_FR[String(d.modele ?? '')] ?? REFUS_ADMISSION_FR.refus_general,
    'Voir ma demande', '/attente'),
  // AUDIT-FAMILLE-7 (22/11/2026) : la direction annule une acceptation ou un refus (sept jours) ; sans ce courriel, la
  // famille voyait « en cours » sans un mot. `cas` : acceptation ou refus.
  admission_reprise: (d) => avis(d, 'La direction reprend l’examen de votre demande', 'Votre demande',
    d.cas === 'refus'
      ? 'La direction reprend l’examen de votre demande, qu’elle avait refusée. Nous vous écrivons dès qu’une nouvelle réponse est donnée.'
      : 'La direction reprend l’examen de votre demande. Votre espace est fermé le temps de cet examen. Nous vous écrivons dès qu’une nouvelle réponse est donnée.',
    'Voir ma demande', '/attente'),
  // AUDIT-FAMILLE-4 (22/11/2026) : un horaire ouvert correspond a une demande « Me prévenir ». Aucune date ni place
  // promise : l'horaire se choisit dans l'application.
  horaire_ouvert: (d) => avis(d, 'Un horaire s’est ouvert', 'Un horaire s’est ouvert',
    'Un horaire correspondant à votre demande est ouvert. Entrez dans l’application pour le consulter et le choisir.',
    'Choisir un horaire', '/'),
  admission_precisions: (d) => {
    const c = avis(d, 'Il nous manque une information', 'Il nous manque une information',
      'Pour étudier votre demande, la direction a besoin d’une précision :',
      'Voir ma demande', '/attente')
    c.blocs.splice(2, 0, { type: 'texte', texte: String(d.precisions ?? '') })
    return c
  },
  // D2 (30/10/2026) : proposition, texte non valide par le directeur.
  // SALLE-3-ACCUEIL (07/11/2026) : le meme courriel, qui part a l'activation du
  // compte, devient « Bienvenue dans l'equipe » ; aucun second courriel.
  compte_enseignant_valide: (d) => avis(d, 'Bienvenue dans l’équipe', 'Bienvenue dans l’équipe',
    'La direction vous accueille dans l’équipe. Entrez dans l’application : il vous reste à configurer vos coordonnées de versement, vos disponibilités et votre photo publique. Vos classes y apparaîtront dès que la direction vous en confiera une. Quand une classe a besoin d’un remplaçant, l’offre s’affiche dans l’application : regardez-la régulièrement et répondez vite.',
    'Entrer dans l’application', '/'),
  // SALLE-1 (07/11/2026, migration 20261119100000) : a l'admission en salle 2
  // (« Faisons connaissance »). Texte valide par le garde-cap le 07/11/2026.
  // COURRIEL-ENTRETIEN (16/11/2026) : le courriel dit la verite du moment. Le serveur pose `creneauxOuverts`
  // a l'admission : vrai seulement quand au moins un moment d'entretien du bon cote est ouvert et choisissable.
  // Sans la cle (courriel d'avant, ou absente), le texte qui n'invite pas a choisir : jamais une invitation a faire
  // quelque chose d'impossible.
  // H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le dossier est accepte ; sans moment
  // d'entretien vraiment ouvert, le resume de la verite (deux phrases, sans promesse ni delai) et « Lire la suite »,
  // qui ouvre la candidature ou le texte entier se lit ; avec un moment ouvert, l'invitation a le choisir.
  retenu_entretien: (d) => d.creneauxOuverts === true
    ? avis(d, 'Votre dossier est accepté', 'Votre dossier est accepté',
      'La direction a accepté votre dossier, et un moment d’entretien en visio est ouvert pour vous. Choisissez-le dans l’application : chaque créneau revient à la première personne qui le choisit.',
      'Choisir mon créneau', '/attente/entretien')
    : avis(d, 'Votre dossier est accepté', 'Votre dossier est accepté',
      'Un dossier accepté n’est pas un appel automatique à l’entretien : l’académie n’appelle une personne que lorsqu’elle a besoin d’elle. Continuez vos occupations.',
      'Lire la suite', '/attente'),
  // H4-BIS (18/12/2026, Q7 et Q8 du directeur) : refus et pause d'un candidat enseignant, une phrase courte choisie
  // d'apres le modele du geste (jamais le motif interne), la meme que l'ecran (`recrutement.portail.modeles`).
  candidature_refusee: (d) => avis(d, 'Réponse à votre candidature', 'Votre candidature',
    DECISION_CANDIDAT_FR[String(d.modele ?? '')] ?? DECISION_CANDIDAT_FR.refus_general,
    'Voir ma candidature', '/attente'),
  candidature_en_pause: (d) => avis(d, 'Votre candidature est en pause', 'Votre candidature est en pause',
    DECISION_CANDIDAT_FR[String(d.modele ?? '')] ?? DECISION_CANDIDAT_FR.pause_general,
    'Voir ma candidature', '/attente'),
  // C4 CANDIDATS (03/12/2026, migration 20261210213000 ; PDF du directeur du 01/12, §8) : l'accuse de reception d'une
  // candidature d'enseignant, une fois, a l'envoi. Il confirme et remercie, dit que le dossier va etre lu, donne les
  // etapes suivantes SANS DELAI CHIFFRE (aucun n'est garanti), ouvre le guide (le seul bouton), dit comment joindre
  // l'academie, et ne laisse jamais croire que la candidature est acceptee.
  candidature_recue: (d) => ({
    sujet: 'Votre candidature est bien reçue',
    apercu: 'Merci. La direction va lire votre dossier.',
    titre: 'Votre candidature est bien reçue',
    blocs: [
      { type: 'texte', texte: bonjour(d) },
      { type: 'texte', texte: 'Nous avons bien reçu votre candidature pour enseigner le Coran à Rewayah Academy. Merci de votre confiance.' },
      { type: 'texte', texte: 'La direction lit chaque dossier, un par un. Votre candidature n’est pas encore acceptée : nous ne pouvons pas vous donner de délai, car il dépend du nombre de dossiers et des classes à ouvrir.' },
      { type: 'texte', texte: 'La suite :\n' +
        '1. La direction examine votre dossier.\n' +
        '2. Si votre dossier est accepté, vous recevez un courriel. L’académie n’appelle à l’entretien en visio, « Faisons connaissance », que les personnes dont elle a besoin ; vous choisissez alors votre moment dans l’application.\n' +
        '3. Vous suivez votre candidature à tout moment dans l’application, onglet Dossier.' },
      { type: 'texte', texte: 'En attendant, lisez le guide de l’enseignant : la paie, les heures, l’attente d’une classe et nos règles. Il répond à la plupart des questions.' },
      { type: 'bouton', libelle: 'Lire le guide de l’enseignant', href: GUIDE },
      { type: 'texte', texte: 'Une question ou une difficulté ? Écrivez à la direction depuis l’onglet Messages de l’application.' },
      { type: 'texte', texte: 'Il n’y a rien à payer, à aucune étape.' },
      { type: 'note', texte: 'Le guide s’ouvre dans l’application, une fois connecté avec cette adresse.' },
    ],
  }),
  // PE-A7 (20/11/2026, migration 20261130941000) : un moment d'entretien vient de s'ouvrir pour un candidat qui
  // attend le sien (R22 : la promesse « nous vous ecrirons » de retenu_entretien). Aucune date : elle se lit
  // dans l'application, ou le moment peut deja etre pris.
  entretien_creneau_ouvert: (d) => avis(d, 'Un moment d’entretien est ouvert', 'Faisons connaissance',
    'Un moment d’entretien en visio vient de s’ouvrir pour vous. Choisissez dans l’application le créneau qui vous convient : chaque créneau revient à la première personne qui le choisit.',
    'Choisir mon créneau', '/attente/entretien'),
  // FINANCE-ENSEIGNANT (06/11/2026, migration 20261110700000) : a chaque
  // changement de coordonnees de versement, et a leur validation.
  coordonnees_versement_changees: (d) => avis(d, 'Vos coordonnées de versement ont changé', 'Coordonnées de versement modifiées',
    'Les coordonnées où votre paie est versée viennent d’être modifiées depuis votre compte. Elles seront utilisées après validation par la direction. Si ce n’est pas vous, écrivez tout de suite à la direction.',
    'Voir mes coordonnées', '/compte/paiements-recus'),
  coordonnees_versement_validees: (d) => avis(d, 'Vos coordonnées de versement sont validées', 'Coordonnées de versement validées',
    'La direction a validé vos coordonnées de versement. Votre prochaine paie y sera versée. Si vous ne reconnaissez pas ces coordonnées, écrivez tout de suite à la direction.',
    'Voir mes coordonnées', '/compte/paiements-recus'),
  // SALLE-2-ENTRETIEN (07/11/2026, migration 20261119200000) : les avis de
  // l'entretien d'une candidature. Le candidat lit « entretien », jamais un
  // nom de salle, un avis ni un compte rendu.
  entretien_reserve: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'Votre entretien est fixé', 'Votre entretien est fixé',
      (quand ? `Votre entretien avec la direction est fixé au ${quand}.` : 'Votre entretien avec la direction est fixé. Le jour et l’heure sont dans l’application.')
        + ' Le moment venu, rejoignez-le depuis l’application.',
      'Voir mon entretien', '/attente/entretien')
  },
  entretien_rappel: (d) => {
    const quand = quandSeance(d)
    const bientot = d.sorte === 'quinze'
    return avis(d, bientot ? 'Votre entretien commence dans 15 minutes' : 'Votre entretien a lieu demain',
      bientot ? 'Votre entretien commence bientôt' : 'Votre entretien a lieu demain',
      (bientot ? 'Votre entretien avec la direction commence dans 15 minutes.' : `Votre entretien avec la direction a lieu demain${quand ? `, le ${quand}` : ''}.`)
        + ' Rejoignez-le depuis l’application, dans un endroit calme, caméra et micro prêts.',
      bientot ? 'Rejoindre l’entretien' : 'Voir mon entretien', '/attente/entretien')
  },
  entretien_rappel_direction: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'Un entretien commence dans 15 minutes', 'Un entretien commence dans 15 minutes',
      `Vous menez un entretien qui commence dans 15 minutes${quand ? `, le ${quand}` : ''}. Rejoignez-le depuis la fiche de la candidature.`,
      ouvreUnDossier(d, '/admin/personnes/candidatures') ? 'Voir la candidature' : 'Voir les candidatures',
      '/admin/personnes/candidatures')
  },
  // MESSAGERIE-PUSH (14/11/2026) : a la direction, quand un candidat ecrit.
  // Aucun nom ni texte : le message se lit dans l'application.
  message_candidat_recu: (d) => avis(d, 'Un candidat vous a écrit', 'Un candidat vous a écrit',
    'Un candidat a écrit à la direction au sujet de sa candidature. Lisez son message et répondez-lui depuis l’application.',
    'Lire le message', '/admin/operations/communications/messages'),
  entretien_tenu: (d) => avis(d, 'Merci pour cet entretien', 'Merci pour cet entretien',
    'Votre entretien a bien eu lieu. La direction étudie votre candidature et vous écrit la suite dans l’application.',
    'Voir ma candidature', '/attente/entretien'),
  entretien_a_replanifier: (d) => avis(d, 'Choisissez un autre moment pour votre entretien', 'Choisissez un autre moment',
    'Votre entretien n’a pas eu lieu. Choisissez un autre moment dans l’application.',
    'Choisir un moment', '/attente/entretien'),
  admission_recue: (d) => avis(d, 'Votre demande est bien reçue', 'Votre demande est en cours',
    'Nous avons bien reçu votre demande. La direction lit chaque demande avant d’ouvrir un compte. Vous n’avez rien à envoyer : nous vous écrivons à cette adresse dès que la direction a répondu.',
    'Voir ma demande', '/attente'),
  demande_presentation: (d) => avis(d, 'Une demande de présentation est reçue', 'Demande de présentation reçue',
    'Une demande de présentation a été reçue. Elle vous attend dans l’application.',
    'Ouvrir la demande', '/tuteur/demandes'),
  classe_validee: (d) => d.format === 'individuel'
    ? avis(d, 'Votre cours individuel est prêt', 'Votre cours individuel est prêt',
      'Un enseignant est trouvé : votre cours individuel est prêt. Son nom et l’horaire sont dans l’application.',
      'Voir le cours', '/tuteur/demandes')
    : avis(d, 'Votre classe est prête', 'Votre classe est prête',
    'La classe correspondant à votre demande est prête. Vous serez prévenu à chaque nouvelle étape.',
    'Voir la classe', '/tuteur/demandes'),
  // SUIVI-ATTENTE (12/11/2026) : a l'affectation, l'enseignant recoit son propre
  // courriel (S5, trace) : la classe, ses eleves, le premier cours, et le geste
  // « Me presenter ». Avant ce lot, la portee `classe` aurait recu le texte
  // ecrit pour la famille.
  enseignant_affecte: (d) => {
    if (d.portee === 'classe') {
      const P = PRECISIONS_FR
      const n = Number(d.eleves_n)
      const tranche = typeof d.tranche === 'string' && d.tranche ? d.tranche : (d.public === 'adulte' ? 'adultes' : d.public === 'enfant' ? 'enfants' : '')
      const eleves = Number.isInteger(n) && n > 0 ? `Élèves : ${n}${tranche ? ` (${tranche})` : ''}.` : (tranche ? `Public : ${tranche}.` : '')
      const q = quandSeance(d, P.locale, P.a)
      const detail = [typeof d.classe === 'string' && d.classe ? P.classe(d.classe) : '', eleves, q ? `Premier cours : le ${q}.` : ''].filter(Boolean).join(' ')
      return avis(d, 'Une classe vous est confiée', 'Une classe vous est confiée',
        avec('Une classe vous est confiée.', detail)
          + ' Présentez-vous aux familles depuis l’application : un message est déjà rédigé, vous pouvez le modifier.',
        'Me présenter', '/enseignant/classes')
    }
    return avis(d, 'Un enseignant est affecté à la classe', 'Votre enseignant est connu',
    'Un enseignant a été affecté à la classe. Vous retrouvez son nom et les horaires dans l’application.',
    'Voir la classe', '/tuteur/demandes')
  },
  // SUIVI-ATTENTE (12/11/2026) : « Tout est pret » (etape 5), a la famille ou a l'eleve
  // adulte, jamais a un enfant.
  // CY-S1 (01/12/2026) : la veille du premier cours, le second et dernier courriel de la famille sur le parcours
  // d'une demande (directeur : l'affectation et le debut des cours).
  premier_cours_demain: (d) => {
    const P = PRECISIONS_FR
    if (d.portee === 'soi') {
      return avis(d, 'Votre premier cours a lieu demain', 'Votre premier cours a lieu demain',
        avec('C’est demain : votre premier cours.', precisions(d, P, { premiere: true })) + ' Pensez à vous connecter quelques minutes avant l’heure depuis l’application.',
        d.format === 'individuel' ? 'Voir mon cours' : 'Voir ma classe', '/eleve')
    }
    return avis(d, 'Le premier cours a lieu demain', 'Le premier cours a lieu demain',
      avec('C’est demain : le premier cours.', precisions(d, P, { premiere: true })) + ' Pensez à vous connecter quelques minutes avant l’heure depuis l’application.',
      d.format === 'individuel' ? 'Voir le cours' : 'Voir la classe', '/tuteur')
  },
  // RAPPEL-COURS (02/01/2027) : une heure avant chaque cours, a qui le telephone ne recoit pas.
  rappel_cours: (d) => {
    const P = PRECISIONS_FR
    const q = quandLocal(d, 'debut_local', P.locale, P.a)
    if (d.portee === 'sans_eleve') {
      return avis(d, 'Pas de cours : aucun élève n’est attendu', 'Pas de cours : aucun élève n’est attendu',
        avec(`Aucun élève n’est attendu à votre cours${q ? ` (${q})` : ''} : vous n’avez pas à venir.`, precisions(d, P, { eleves: false })) + ' Si un élève est attendu d’ici là, vous recevrez un rappel.', 'Ouvrir l’application', '/enseignant/journee')
    }
    const foyer = d.portee === 'foyer'
    return avis(d, foyer ? 'Un cours commence bientôt' : 'Votre cours commence bientôt', foyer ? 'Un cours commence bientôt' : 'Votre cours commence bientôt',
      avec(foyer ? `Rappel du cours de votre foyer${q ? ` : ${q}` : ''}.` : `Rappel de votre cours${q ? ` : ${q}` : ''}.`, precisions(d, P, { eleves: foyer })) + ' Entrez quelques minutes avant l’heure, depuis l’application.',
      'Ouvrir l’application', foyer ? '/tuteur' : d.portee === 'soi' ? '/eleve' : '/enseignant/journee')
  },
  tout_est_pret: (d) => {
    const P = PRECISIONS_FR
    // Un cours individuel n'a pas de nom de classe a dire.
    const seul = d.format === 'individuel'
    const dit = precisions(seul ? { ...d, classe: undefined } : d, P, { premiere: true })
    if (d.portee === 'soi') {
      return avis(d, 'Tout est prêt pour votre premier cours', 'Tout est prêt',
        avec(seul
          ? 'Tout est prêt : votre cours individuel, votre enseignant et votre horaire sont confirmés.'
          : 'Tout est prêt : votre classe, votre enseignant et votre horaire sont confirmés.', dit)
          + ' Retrouvez le suivi dans l’application.',
        'Voir le suivi', '/eleve')
    }
    return avis(d, 'Tout est prêt pour le premier cours', 'Tout est prêt',
      avec(seul
          ? 'Tout est prêt : le cours individuel, l’enseignant et l’horaire sont confirmés.'
          : 'Tout est prêt : la classe, l’enseignant et l’horaire sont confirmés.', dit)
        + ' Retrouvez le suivi dans l’application.',
      'Voir le suivi', '/tuteur/demandes')
  },
  demande_close: (d) => avis(d, 'Votre demande est clôturée', 'Votre demande est clôturée',
    'Votre demande de créneau a été clôturée. La réponse de la direction est dans l’application.',
    'Lire la réponse', '/tuteur/demandes'),
  classe_changee: (d) => {
    // 02/01/2027 : l'horaire change aussi ; la nouvelle classe et le prochain cours se disent.
    if (d.horaire_change === true) {
      const soi = d.portee === 'soi'
      return avis(d, 'Changement de classe et d’horaire', 'Changement de classe et d’horaire',
        avec(soi ? 'Vous changez de classe, et votre horaire change aussi.' : 'Un élève de votre foyer change de classe, et son horaire change aussi.', precisions(d, PRECISIONS_FR, { premiere: true })) + ' Tout le nouvel horaire est dans l’application.',
        'Voir la nouvelle classe', soi ? '/eleve' : '/tuteur')
    }
    return avis(d, 'Changement de classe, même horaire', 'Changement de classe',
    'Un élève de votre foyer a rejoint une autre classe, au même horaire.',
    'Voir le détail', '/tuteur/demandes')
  },
  // Fiche « Fraicheur et notifications » (27/10/2026), ligne 15 : les neuf
  // evenements des classes et des seances (migration 20261027120000). Le
  // lien reel vient de `destination` (accueil de l'eleve, classe ou planning
  // du tuteur, classes ou journee de l'enseignant) ; le repli suit le
  // destinataire que l'evenement vise d'abord.
  // COURRIELS-UX (UX-026) : la classe, l'enfant et la premiere seance, avec
  // son fuseau ; le texte suit la portee (FN-108).
  classe_creee: (d) => {
    const P = PRECISIONS_FR
    if (d.portee === 'classe') {
      return avis(d, 'Une classe est créée', 'Une classe est créée',
        avec('Une classe vient d’être créée.', precisions(d, P, { eleves: false, premiere: true }))
          + ' Ses élèves et son horaire sont dans l’application.',
        'Voir mes classes', '/enseignant/classes')
    }
    return avis(d, 'Votre classe est créée', 'Votre classe est créée',
      avec(d.portee === 'foyer' ? 'Une classe est créée pour votre foyer.' : 'Votre classe est créée.',
        precisions(d, P, { premiere: true }))
        + ' Son enseignant et tout son horaire sont dans l’application.',
      'Voir l’horaire', '/tuteur')
  },
  enseignant_change: (d) => avis(d, 'L’enseignant de la classe change', 'L’enseignant de la classe change',
    'Un autre enseignant prend la classe, au même horaire. Son nom est dans l’application.',
    'Voir la classe', '/tuteur'),
  // FN-108 : la famille et l'eleve recoivent leur propre texte, jamais celui
  // ecrit pour l'enseignant.
  eleve_inscrit: (d) => {
    const P = PRECISIONS_FR
    if (d.portee === 'foyer') {
      return avis(d, 'Une inscription dans une classe', 'Une inscription dans une classe',
        avec('Un élève de votre foyer rejoint une classe.', precisions(d, P, { premiere: true }))
          + ' Son enseignant et tout son horaire sont dans l’application.',
        'Voir la classe', '/tuteur')
    }
    if (d.portee === 'soi') {
      return avis(d, 'Vous rejoignez une classe', 'Vous rejoignez une classe',
        avec('Vous rejoignez une classe.', precisions(d, P, { premiere: true }))
          + ' Votre enseignant et tout votre horaire sont dans l’application.',
        'Voir ma classe', '/eleve')
    }
    return avis(d, 'Un élève rejoint votre classe', 'Un élève rejoint votre classe',
      avec('Un élève rejoint votre classe.', precisions(d, P, { eleves: false }))
        + ' Sa fiche est dans l’application.',
      'Voir mes classes', '/enseignant/classes')
  },
  eleve_retire: (d) => avis(d, 'Un élève quitte votre classe', 'Un élève quitte votre classe',
    'Un élève quitte votre classe. La liste à jour est dans l’application.',
    'Voir mes classes', '/enseignant/classes'),
  creneau_change: (d) => {
    // I5 (13/11/2026) : l'avis de la direction n'est pas celui d'une famille.
    const cause = causeConversionRefusee(d)
    if (cause) {
      return avis(d, MOTS_CONVERSION_REFUSEE_FR.sujet, MOTS_CONVERSION_REFUSEE_FR.sujet,
        MOTS_CONVERSION_REFUSEE_FR.phrase(nomClasse(d), cause), MOTS_CONVERSION_REFUSEE_FR.bouton,
        '/admin/operations/planning')
    }
    const annonce = phraseChangementHeure(d, MOTS_CHANGEMENT_HEURE_FR)
    if (annonce) {
      return avis(d, 'L’heure de votre cours change', 'L’heure de votre cours change', annonce,
        'Voir mon planning', '/tuteur')
    }
    if (d.format === 'individuel') {
      return avis(d, 'L’horaire de votre cours individuel change', 'L’horaire de votre cours individuel change',
        'L’horaire de votre cours individuel change. Le nouvel horaire est dans l’application.',
        'Voir le nouvel horaire', '/tuteur')
    }
    return avis(d, 'L’horaire de la classe change', 'L’horaire de la classe change',
      'L’horaire de la classe change. Le nouvel horaire est dans l’application.',
      'Voir le nouvel horaire', '/tuteur')
  },
  seance_annulee: (d) => {
    const quand = quandSeance(d)
    return avecMotifAnnulation(avis(d, 'Une séance est annulée', 'Une séance est annulée',
      avec(quand ? `La séance du ${quand} est annulée.` : d.format === 'individuel' ? 'Une séance est annulée.' : 'Une séance de la classe est annulée.',
        precisions(d, PRECISIONS_FR)),
      'Voir le planning', '/tuteur'), d, MOTIF_ANNULATION_FR, '/tuteur')
  },
  seance_deplacee: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'Une séance est déplacée', 'Une séance est déplacée',
      quand ? `Une séance est déplacée au ${quand}.` : 'Une séance est déplacée. Le nouvel horaire est dans l’application.',
      'Voir le nouvel horaire', '/tuteur')
  },
  enseignante_absente: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'L’enseignant est absent pour une séance', 'L’enseignant est absent pour une séance',
      (quand ? `L’enseignant est absent pour la séance du ${quand}.` : 'L’enseignant est absent pour une séance.')
        + ' La direction vous tient informé.',
      'Voir le planning', '/tuteur')
  },
  // A3 (31/10/2026) : le titulaire n’est pas entré dans la salle.
  remplacement_avertissement: (d) => avis(d, 'Vous n’êtes pas dans la salle', 'Vous n’êtes pas dans la salle',
    (typeof d.minutes === 'string' ? `Entrez dans les ${d.minutes} minutes` : 'Entrez vite') + ' : passé ce délai, si un enseignant s’est proposé pour vous remplacer, vous perdez l’accès à la séance de ce jour.',
    'Voir ma journée', '/enseignant/journee'),
  remplacement_pre_alerte: (d) => avis(d, 'Un remplacement se prépare', 'Un remplacement se prépare',
    'Un enseignant n’est pas encore dans sa salle. Déclarez-vous prêt dans Remplacements.',
    'Voir les remplacements', '/enseignant/journee/remplacements'),
  remplacement_inutile: (d) => avis(d, 'Le remplacement n’est plus nécessaire', 'Le remplacement n’est plus nécessaire',
    'L’enseignant du cours est arrivé. Merci d’avoir été prêt.',
    'Voir les remplacements', '/enseignant/journee/remplacements'),
  titulaire_en_retard: (d) => avis(d, 'L’enseignant n’est pas dans la salle', 'L’enseignant n’est pas dans la salle',
    d.portee === 'direction' ? 'Un enseignant n’est pas dans sa salle. Un remplaçant est recherché.' : 'L’académie cherche un remplaçant : restez dans la salle.',
    'Ouvrir l’application', '/tuteur'),
  // A3-bis (02/11/2026) : ni le titulaire ni un remplaçant n’est dans la salle ; pour la direction.
  // SNT (03/11/2026) : seance non tenue a T+30, reportee.
  seance_reportee: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'Une séance est reportée', 'Une séance est reportée',
      (quand ? `La séance du ${quand} n’a pas eu lieu : elle est reportée.` : 'Une séance n’a pas eu lieu : elle est reportée.')
        + ' La nouvelle date vous sera donnée dans l’application.',
      'Voir le planning', '/tuteur')
  },
  // H18 (18/12/2026) : la nouvelle date d'une seance reportee est fixee (par l'enseignant ou la direction).
  seance_reportee_fixee: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'La séance reportée a sa nouvelle date', 'La séance reportée a sa nouvelle date',
      avec(quand ? `La séance reportée aura lieu le ${quand}.` : 'La séance reportée a sa nouvelle date : elle est dans l’application.',
        precisions(d, PRECISIONS_FR)),
      'Voir le planning', '/tuteur')
  },
  seance_reportee_direction: (d) => {
    const quand = quandSeance(d)
    const classe = typeof d.classe === 'string' ? ` de la classe ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Enseignant de la classe : ${d.enseignant}.` : ''
    const delai = typeof d.minutes === 'string' ? ` en ${d.minutes} minutes` : ''
    return avis(d, 'Séance reportée : nouvelle date à fixer', 'Séance reportée : nouvelle date à fixer',
      `Aucun enseignant n’a rejoint la salle${classe}${quand ? `, séance du ${quand}` : ''}${delai} : la séance est reportée.${ens} Fixez la nouvelle date dans le planning.`,
      'Voir le planning', '/admin/operations/planning')
  },
  // ALERTES-SERVEUR (11/12/2026) : a la direction, poses par le serveur (application seulement par defaut).
  paie_versement_manquant: (d) => {
    const n = typeof d.nombre === 'number' && d.nombre > 1 ? d.nombre : 1
    return avis(d, 'Un versement de paie n’est pas encore noté', 'Versement de paie à noter',
      (n > 1 ? `Aucun versement n’est noté pour ${n} enseignants pour la paie du mois écoulé.` : 'Un versement de paie du mois écoulé n’est pas encore noté.')
        + ' La paie se verse au plus tard le 5.',
      'Noter un versement fait', '/admin/finance/paiements')
  },
  remboursement_du: (d) => avis(d, 'Un premier mois payé est à rembourser', 'Remboursement à confirmer',
    d.motif === 'delai_depasse'
      ? 'Aucune classe n’a été trouvée à temps pour une demande de créneau : le premier mois payé est à rembourser.'
      : 'Un premier mois payé pour une demande de créneau est à rembourser.',
    'Confirmer le remboursement', '/admin/finance/paiements'),
  remplacement_personne_en_salle: (d) => {
    const quand = quandSeance(d)
    const classe = typeof d.classe === 'string' ? ` de la classe ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Enseignant de la classe : ${d.enseignant}.` : ''
    return avis(d, 'Personne n’est dans la salle', 'Personne n’est dans la salle',
      `Ni l’enseignant ni un remplaçant n’a rejoint la salle${classe}${quand ? `, séance du ${quand}` : ''}.${ens} Trouvez un remplaçant ou prévenez les familles.`,
      'Voir le planning', '/admin/operations/planning')
  },
  remplacant_arrive: (d) => avis(d, 'Un remplaçant arrive', 'Un remplaçant arrive',
    'Un remplaçant arrive : restez dans la salle.',
    'Ouvrir l’application', '/tuteur'),
  classe_supprimee: (d) => avis(d, 'La classe est fermée', 'La classe est fermée',
    avec('La classe est fermée.', precisions(d, PRECISIONS_FR)) + ' La direction vous contacte pour la suite.',
    'Ouvrir l’application', '/tuteur'),
  // H23 (18/12/2026) : le jour et l'heure de la seance chez l'enseignant (`debut_local`, migration 20261220300000).
  remplacement_propose: (d) => {
    const quand = quandSeance(d)
    return avis(d, 'Un remplacement vous est proposé', 'Un remplacement vous est proposé',
      (quand ? `Un remplacement de cours vous est proposé pour la séance du ${quand}.` : 'Un remplacement de cours vous est proposé.')
        + ' Répondez dans l’application pour que le cours soit assuré.',
      'Voir le remplacement', '/enseignant/journee/remplacements')
  },
  // H17 (18/12/2026) : le remplacant retenu (portee « remplacant_maintenant » ou « remplacant ») lit sa propre phrase ;
  // il ne recoit ce courriel qu'en repli, quand son push ne marche pas. L'equipe n'en recoit aucun (courriels.modeles_jamais).
  remplacement_pris: (d) => d.portee === 'remplacant_maintenant'
    ? avis(d, 'La séance vous est confiée', 'La séance vous est confiée',
      'La séance vous est confiée en remplacement : entrez dans la salle maintenant, le cours a commencé.',
      'Voir ma journée', '/enseignant/journee')
    : d.portee === 'remplacant'
      // H25 (18/12/2026) : le jour et l'heure de la seance chez lui, quand le serveur les donne.
      ? avis(d, 'Une séance vous est confiée', 'Une séance vous est confiée',
        (quandSeance(d) ? `Une séance vous est confiée en remplacement, le ${quandSeance(d)}.`
          : 'Une séance vous est confiée en remplacement.') + ' Retrouvez-la dans votre journée.',
        'Voir ma journée', '/enseignant/journee')
      : avis(d, 'Le remplacement est attribué', 'Le remplacement est attribué',
        'Le remplacement de cours a été attribué.',
        'Voir ma journée', '/enseignant/journee/remplacements'),
  controle_mission_attribuee: (d) => avis(d, 'Une mission de contrôle vous est attribuée', 'Nouvelle mission de contrôle',
    'Une mission de contrôle vous a été attribuée.', 'Ouvrir la mission', '/controleur'),
  controle_mission_non_controlee: (d) => avis(d, 'Une mission est restée sans vérification', 'Mission sans vérification',
    'Une mission de contrôle est restée sans vérification.', 'Voir les tirages', '/admin/securite-audit/tirages'),
  paiement_relance: (d) => {
    if (d.premier === true) {
      const jours = typeof d.remboursement_jours === 'number' && d.remboursement_jours > 0 ? `${d.remboursement_jours} jours` : 'jours'
      const x = placementAPayer(d, 'fr-FR', 'à')
      if (x) {
        const qui = x.prenom ?? 'Vous'
        const a = `${x.prenom === null ? 'avez' : 'a'} ${x.individuel ? (x.prenom === null ? 'votre cours individuel' : 'son cours individuel') : x.prenom === null ? 'votre classe' : 'sa classe'}`
        const place = x.prenom === null ? 'votre place' : 'sa place'
        const fin = x.limite === null ? '' : x.attend ? ` À payer avant le ${x.limite}.`
          : ` À payer avant le ${x.limite} : ensuite, l’entrée en cours se ferme jusqu’au paiement.`
        return avis(d, `${qui} ${a} : il reste ${x.montant} à régler`, `${qui} ${a}`,
          `${qui} ${a}${x.classe ? ` « ${x.classe} »` : ''} : ${x.creneaux}. Réglez ${x.montant} pour confirmer ${place} et entrer en cours.${fin} Vous pouvez annuler dans les ${jours} qui suivent votre premier paiement : nous remboursons ce qui n’a pas été suivi.`,
          `Payer ${x.montant}`, '/tuteur/foyer/recharge')
      }
      return avis(d, 'Dernière étape : payer pour réserver la place', 'Dernière étape : payer',
        `Vos classes sont prêtes. Nous recevons beaucoup de faux comptes, de spam et d’arnaques, et nous ne pouvons pas garder une place en classe pour un compte venu par curiosité. Payer avant le premier cours nous montre que vous êtes sérieux. Vous pouvez annuler dans les ${jours} qui suivent votre premier paiement : nous remboursons ce qui n’a pas été suivi.`,
        'Payer', '/tuteur/foyer/recharge')
    }
    const j = typeof d.jours_avant === 'number' ? d.jours_avant : null
    const quand = j === null ? 'bientôt' : j === 0 ? 'aujourd’hui' : j === 1 ? 'demain' : `dans ${j} jours`
    return avis(d, `Un paiement arrive à échéance ${quand}`, 'Un paiement arrive à échéance',
      `Le paiement du mois arrive à échéance ${quand}. Il se règle dans l’application, rubrique Paiements, pour que les cours continuent sans interruption.`,
      'Régler le paiement', '/tuteur/foyer/recharge')
  },
  // S2b : un mois rembourse n'est pas un paiement oublie.
  acces_suspendu_paiement: (d) => d.cause === 'remboursement' ? avis(d, 'Votre mois est remboursé', 'Votre mois est remboursé',
    'Votre mois est remboursé : l’accès à la classe est suspendu. Pour reprendre les cours, réglez un nouveau mois.',
    'Ouvrir Paiements', '/tuteur/compte/paiements') : avis(d, 'Un accès est suspendu', 'Un accès est suspendu',
    'Le paiement du mois n’est pas reçu : l’accès à la classe est suspendu. Il revient dès que le paiement est reçu.',
    'Régler le paiement', '/tuteur/foyer/recharge'),
  acces_retabli_paiement: (d) => avis(d, 'L’accès est rétabli', 'L’accès est rétabli',
    'Le paiement est reçu : l’accès à la classe est rétabli.', 'Ouvrir l’application', '/tuteur/foyer/recharge'),
  // PAIEMENT A VERIFIER (25/12/2026) : la somme recue n'est pas celle demandee ; puis la verification est terminee.
  paiement_a_verifier: (d) => avis(d, 'Votre paiement est à vérifier', 'Votre paiement est à vérifier',
    'La somme reçue n’est pas celle qui était demandée. Ne payez pas une seconde fois : la direction vérifie ce paiement et vous prévient.',
    'Ouvrir l’application', '/tuteur/foyer/recharge'),
  paiement_verifie: (d) => {
    const s = soldeVerifie(d)
    const suite = s === null ? 'Voyez dans l’application s’il reste quelque chose à payer.'
      : s.reste === null && s.frais === null ? 'Il ne reste rien à payer pour les élèves de ce paiement.'
      : [s.reste === null ? null : s.date === null ? `Il reste ${s.reste} à payer.`
          : `Il reste ${s.reste} à payer, au plus tard le ${s.date}. Passé ce jour, l’accès aux cours est suspendu jusqu’au paiement.`,
        s.frais === null ? null : `La famille doit par ailleurs ${s.frais}.`].filter((x) => x !== null).join(' ')
    return avis(d, 'La vérification de votre paiement est terminée', 'La vérification de votre paiement est terminée',
      `La direction a vérifié votre paiement. ${suite}`,
      'Ouvrir l’application', '/tuteur/foyer/recharge')
  },
  paiement_recu: (d) => {
    const m = montantLisible(d)
    return avis(d, 'Le paiement est reçu', 'Le paiement est reçu',
      m === null ? 'Le paiement est reçu. Le solde est à jour dans l’application.'
        : `Le paiement de ${m} est reçu. Le solde est à jour dans l’application.`,
      'Ouvrir l’application', '/tuteur/foyer/recharge')
  },
  // FN-115b (02/11/2026) : remboursement et contestation d'un paiement.
  remboursement_effectue: (d) => {
    const m = montantLisible(d)
    return avis(d, 'Un remboursement est fait', 'Un remboursement est fait',
      m === null ? 'Un remboursement est fait sur le moyen de paiement utilisé. Le solde est à jour dans l’application.'
        : `Un remboursement de ${m} est fait sur le moyen de paiement utilisé. Le solde est à jour dans l’application.`,
      'Ouvrir l’application', '/tuteur/compte/paiements')
  },
  litige_ouvert: (d) => {
    const m = montantLisible(d)
    return avis(d, 'Un paiement est contesté auprès de la banque', 'Un paiement est contesté',
      m === null ? 'Un paiement est contesté auprès de la banque. Pendant l’examen, l’accès des élèves concernés aux séances est suspendu. Leurs livres restent ouverts. Si c’est une erreur, écrivez-nous.'
        : `Un paiement de ${m} est contesté auprès de la banque. Pendant l’examen, l’accès des élèves concernés aux séances est suspendu. Leurs livres restent ouverts. Si c’est une erreur, écrivez-nous.`,
      'Ouvrir l’application', '/tuteur/compte/paiements')
  },
  litige_clos: (d) => {
    const f = montantLisible({ montant_mineur: d.frais_mineur, devise: d.devise })
    return avis(d, 'La contestation est close', 'La contestation est close',
      d.issue === 'gagne' && d.a_verifier === true ? 'La banque a donné raison à l’académie\u00a0: l’argent de ce paiement nous est revenu et l’accès aux cours est rétabli.'
        : d.issue === 'gagne' ? 'La banque a donné raison à l’académie\u00a0: le paiement est rétabli et l’accès revient dès que le mois est de nouveau payé.'
        : f === null ? 'La banque vous a donné raison\u00a0: le paiement est traité comme un remboursement total. Les frais de la contestation sont ajoutés au solde du foyer.'
        : `La banque vous a donné raison\u00a0: le paiement est traité comme un remboursement total. Les frais de la contestation (${f}) sont ajoutés au solde du foyer.`,
      'Ouvrir l’application', '/tuteur/compte/paiements')
  },
  invitation_foyer: (d) => {
    const qui = typeof d.invite_par === 'string' && d.invite_par.trim() ? d.invite_par.trim() : 'Un membre de votre famille'
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const lien = `${APP}/#/connexion${code ? `?mode=creer&foyer=1&code=${code}` : ''}`
    const fin = dateLongue(d.expire_le)
    return {
      sujet: `${qui} vous invite à rejoindre son foyer sur Rewayah Academy`,
      apercu: `${qui} vous invite à suivre les cours de la famille avec lui.`,
      titre: 'Vous êtes invité à rejoindre un foyer',
      blocs: [
        { type: 'texte', texte: 'Bonjour,' },
        { type: 'texte', texte: `${qui} vous invite à rejoindre son foyer sur Rewayah Academy, pour suivre ensemble les cours de la famille.` },
        ...(code
          ? [{ type: 'texte', texte: 'Créez votre compte avec cette adresse e-mail, ou connectez-vous si vous en avez déjà un. Votre code d’invitation :' } as const, { type: 'code', code } as const]
          : [{ type: 'texte', texte: 'Connectez-vous avec cette adresse e-mail : l’invitation vous attend dans l’application.' } as const]),
        { type: 'bouton', libelle: 'Ouvrir l’invitation', href: lien },
        ...(code ? [{ type: 'texte', texte: 'Le code ne sert qu’avec cette adresse, et une seule fois.' } as const] : []),
        { type: 'note', texte: (fin ? `L’invitation est valable jusqu’au ${fin}. ` : '') + 'Si vous ne connaissez pas cette personne, ignorez ce message.' },
      ],
    }
  },
  // I1 (02/11/2026) : l'invitation d'un enseignant par la direction
  // (inviter_enseignant), avec son code et le lien qui le porte. Proposition,
  // texte non valide par le directeur. Donnees : `code` (AAAA-BBBB-CCCC),
  // `expire_le` (ISO). Le lien garde `invitation=1` et le code : la creation du
  // compte s'ouvre sans le questionnaire des familles, et le code est retenu.
  invitation_enseignant: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Votre invitation à enseigner à Rewayah Academy',
      apercu: 'La direction vous invite à créer votre compte enseignant.',
      titre: 'Vous êtes invité à enseigner à Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d) },
        { type: 'texte', texte: 'La direction de Rewayah Academy vous invite à créer votre compte enseignant.' },
        ...(code ? [{ type: 'texte', texte: 'Votre code d’invitation :' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Créer mon compte enseignant', href: lien },
        { type: 'texte', texte: 'Créez votre compte avec cette adresse e-mail : le code ne sert qu’avec elle. Si le bouton ne s’ouvre pas, ouvrez app.rewayahacademy.com, touchez « J’ai un code d’invitation » et recopiez le code.' },
        { type: 'note', texte: (fin ? `L’invitation est valable jusqu’au ${fin} et ne sert qu’une fois. ` : 'L’invitation ne sert qu’une fois. ') + 'Rien à payer, à aucune étape. Si vous n’attendiez pas cette invitation, ignorez ce message.' },
      ],
    }
  },
  // V0-DIAG-EQUIPE (28/11/2026) : l'invitation d'un collaborateur de la direction (associe). Avant ce modele,
  // `inviter_associe` ne mettait aucun courriel en file : le code n'etait lu que par la direction, qui devait le
  // transmettre a la main. Meme lien que l'enseignant (`invitation=1` et le code) : la creation du compte passe par
  // `invitation-compte` (type `equipe`), puis l'accueil des invites mene a `/inscription/associe`. Donnees :
  // `code`, `expire_le` (ISO). Proposition, texte non valide par le directeur.
  invitation_associe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Votre invitation à rejoindre l’équipe de Rewayah Academy',
      apercu: 'La direction vous invite à créer votre compte dans l’équipe.',
      titre: 'Vous êtes invité à rejoindre l’équipe de Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d) },
        { type: 'texte', texte: 'La direction de Rewayah Academy vous invite à créer votre compte pour rejoindre l’équipe.' },
        ...(code ? [{ type: 'texte', texte: 'Votre code d’invitation :' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Créer mon compte', href: lien },
        { type: 'texte', texte: 'Créez votre compte avec cette adresse e-mail : le code ne sert qu’avec elle. Si le bouton ne s’ouvre pas, ouvrez app.rewayahacademy.com, touchez « J’ai un code d’invitation » et recopiez le code.' },
        { type: 'note', texte: (fin ? `L’invitation est valable jusqu’au ${fin} et ne sert qu’une fois. ` : 'L’invitation ne sert qu’une fois. ') + 'Si vous n’attendiez pas cette invitation, ignorez ce message.' },
      ],
    }
  },
  // I1 (02/11/2026) : une famille deja inscrite, importee par la direction
  // (DECISION-IMMATRICULATION-2026-10-12.md §5), invitee a ouvrir son espace.
  // Envoye seulement sur un geste de la direction. Proposition, texte non
  // valide par le directeur. Aucune donnee de la famille n'entre dans le
  // message : elle la retrouve apres connexion avec cette adresse.
  invitation_famille_importee: (d) => ({
    sujet: 'Votre espace Rewayah Academy vous attend',
    apercu: 'Votre inscription est déjà dans l’application : connectez-vous avec cette adresse e-mail.',
    titre: 'Votre inscription est déjà dans l’application',
    blocs: [
      { type: 'texte', texte: bonjour(d) },
      { type: 'texte', texte: 'Vous êtes déjà inscrits à Rewayah Academy. La suite se passe dans l’application : la direction y a déjà enregistré votre famille.' },
      { type: 'texte', texte: 'Connectez-vous avec cette adresse e-mail : vous retrouverez votre foyer sans rien ressaisir.' },
      { type: 'bouton', libelle: 'Ouvrir mon espace', href: `${APP}/#/connexion` },
      { type: 'note', texte: 'Nous ne vous demanderons jamais de mot de passe ni de paiement par message. Le lien mène à notre adresse officielle, app.rewayahacademy.com. Si vous ne connaissez pas Rewayah Academy, ignorez ce message.' },
    ],
  }),
  // Candidats inscrits aux formulaires Google, prevenus de creer leur compte
  // (DECISION-CANDIDATURES-2026-10-21.md, « Le message qui previent les inscrits
  // des formulaires Google », regles 1 a 8). Donnees : `date_reponse` (horodatage
  // importe, ISO), `formulaire` (nom du formulaire), `prenom` facultatif. Aucune
  // reponse du formulaire n'entre dans le message.
  lien_inscription: (d) => {
    const quand = dateLongue(d.date_reponse)
    const nom = typeof d.formulaire === 'string' && d.formulaire.trim() ? ` « ${d.formulaire.trim()} »` : ''
    const rappel = `${quand ? `Le ${quand}, vous` : 'Vous'} avez répondu à notre formulaire${nom}.`
    return {
      sujet: 'Votre candidature à Rewayah Academy : créez votre compte',
      apercu: rappel,
      titre: 'Votre candidature continue dans l’application',
      blocs: [
        { type: 'texte', texte: bonjour(d) },
        { type: 'texte', texte: rappel },
        { type: 'texte', texte: 'Ce formulaire servait à proposer votre candidature pour enseigner le Coran à Rewayah Academy, en petite classe et en visio.' },
        { type: 'texte', texte: 'Les candidatures se font désormais dans l’application Rewayah Academy, et vos réponses y sont déjà. Créez votre compte avec la même adresse e-mail que dans le formulaire : votre candidature s’y retrouvera d’elle-même.' },
        { type: 'bouton', libelle: 'Créer mon compte', href: `${APP}/#/connexion?mode=creer&candidature=1${codeCandidat(d)}` },
        { type: 'texte', texte: 'Rien à payer : postuler et créer son compte sont gratuits. Aucun candidat ne paie, à aucune étape, et l’académie ne vous demandera jamais d’argent.' },
        { type: 'note', texte: 'Nous ne vous demanderons jamais de mot de passe ni de paiement par message. Le lien mène à notre adresse officielle, app.rewayahacademy.com. Si vous n’avez pas rempli ce formulaire, ignorez ce message.' },
      ],
    }
  },
  // B3.1 (Boucle 3) : les candidats des formulaires Google, prevenus de ce qui
  // va se passer. Texte valide par le directeur le 24/10/2026, mot pour mot :
  // docs/current/CANDIDATURES/COURRIEL_ATTENTE_2026-10-24.md. Ecrit a la main
  // dans chaque langue (aucune traduction automatique depuis le 11/12/2026),
  // jamais trois langues dans un message. Campagne close le 29/10 : plus aucun envoi. Categorie
  // `recrutement`, non essentielle : lien de desinscription en un clic.
  attente_candidat: () => {
    const sujet = 'Votre candidature pour enseigner à Rewayah Academy : où nous en sommes'
    const accroche = 'Vous avez rempli notre formulaire pour enseigner le Coran à Rewayah Academy. Nous vous remercions de votre confiance et nous vous devons une réponse claire.'
    return {
      sujet,
      apercu: accroche,
      titre: sujet,
      // Lettre personnelle (pilote, 25/10/2026) : jamais « Promotions ».
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamou alaykoum wa rahmatoullah,' },
        { type: 'texte', texte: accroche },
        { type: 'texte', texte: 'Vous êtes près de six cents à avoir répondu. Nous lisons chaque candidature une par une, et nous n’ouvrons les classes qu’avec des enseignants que nous avons rencontrés. Cela prend du temps, et nous préférons le prendre plutôt que de mal faire.' },
        { type: 'texte', texte: 'Ce qui va se passer :' },
        { type: 'texte', texte: '1. D’ici trois semaines, vous recevrez un courriel personnel de notre part, dans tous les cas.\n' +
          '2. Si votre profil correspond à nos besoins du moment, ce courriel contiendra une invitation à créer votre compte dans l’application Rewayah, puis un entretien en visio avec la direction.\n' +
          '3. Si ce n’est pas le cas pour l’instant, nous vous le dirons aussi, et nous garderons votre candidature pour les prochaines ouvertures, sauf si vous préférez qu’on l’efface.' },
        { type: 'texte', texte: 'Il n’y a rien à payer, ni aujourd’hui ni plus tard : enseigner à Rewayah Academy est un travail rémunéré, jamais une formation payante.' },
        { type: 'texte', texte: 'Vous n’avez rien à faire aujourd’hui. Inutile de nous écrire pour demander où en est votre dossier : c’est nous qui reviendrons vers vous, à cette adresse.' },
        { type: 'texte', texte: 'Si vous ne souhaitez plus enseigner avec nous, un clic sur le lien en bas de ce message suffit, sans justification.' },
        { type: 'texte', texte: 'Qu’Allah vous récompense pour votre démarche.' },
        { type: 'texte', texte: 'La direction\nRewayah Academy' },
      ],
    }
  },
  // INVITATIONS-PERSONNELLES (lot 7, 07/11/2026) : le courriel personnel promis
  // aux candidats des formulaires importes. PROPOSITION du garde-cap, a lire par
  // le directeur avant l'envoi : docs/current/CANDIDATURES/
  // COURRIEL_INVITATION_2026-11-15.md (PR 306). Donnees : `code`
  // (AAAA-BBBB-CCCC), `expire_le` (ISO), `variante` ('A' : a recu le courriel
  // d'attente ; sinon B), choisie par le serveur, jamais par la direction.
  // La phrase « Si elle a expire, repondez simplement a ce message » n'est pas
  // ecrite tant que le directeur n'a pas confirme que la boite recrutement@ est
  // lue (consigne du garde-cap, 07/11). Lettre personnelle, lien de
  // desinscription en corps.
  invitation_candidat_importe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le)
    const promesse = d.variante === 'A'
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    const sujet = 'Votre invitation personnelle à rejoindre Rewayah Academy'
    return {
      sujet,
      apercu: promesse
        ? 'Comme promis, voici votre lien personnel pour poursuivre votre candidature dans l’application.'
        : 'Voici votre lien personnel pour poursuivre votre candidature dans l’application.',
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamou alaykoum wa rahmatoullah,' },
        { type: 'texte', texte: promesse
          ? 'Fin octobre, nous vous avions promis un courriel personnel. Le voici.'
          : 'Merci d’avoir rempli notre formulaire pour enseigner le Coran à Rewayah Academy.' },
        { type: 'texte', texte: 'Nous vous invitons à poursuivre votre candidature dans l’application Rewayah. Tout se fait au même endroit, à votre rythme :' },
        { type: 'texte', texte: '1. Créez votre compte avec le bouton ci-dessous. Vos réponses au formulaire vous y attendent déjà : vous n’avez rien à ressaisir.\n' +
          '2. Complétez votre candidature : lisez et acceptez nos engagements, ajoutez votre photo et votre pièce d’identité.\n' +
          '3. Choisissez ensuite, dans l’application, l’heure de notre entretien en visio, « Faisons connaissance ».' },
        { type: 'bouton', libelle: 'Poursuivre ma candidature', href: lien },
        ...(code ? [{ type: 'texte', texte: 'Votre code personnel :' } as const, { type: 'code', code } as const] : []),
        { type: 'texte', texte: 'Créez votre compte avec cette adresse e-mail : le code ne sert qu’avec elle. Si le bouton ne s’ouvre pas, ouvrez app.rewayahacademy.com, touchez « J’ai un code d’invitation » et recopiez le code.' },
        { type: 'texte', texte: 'Il n’y a rien à payer, à aucune étape : enseigner à Rewayah Academy est un travail rémunéré.' },
        { type: 'note', texte: (fin ? `Cette invitation est valable jusqu’au ${fin} et ne sert qu’une fois. ` : 'Cette invitation ne sert qu’une fois. ') +
          'Si vous ne souhaitez plus enseigner avec nous, un clic sur le lien en bas de ce message suffit, sans justification.' },
        { type: 'texte', texte: promesse
          ? 'Qu’Allah vous récompense pour votre patience.'
          : 'Qu’Allah vous récompense pour votre démarche.' },
        { type: 'texte', texte: 'La direction\nRewayah Academy' },
      ],
    }
  },
  message_libre: (d) => libre(d),
  nouvelles: (d) => libre(d),
}

export const FRANCAIS: LangueEcrite = {
  modeles: MODELES,
  raisons: RAISON,
  desinscription: 'Ne plus recevoir ces e-mails',
  guide: GUIDE_FR,
  installer: INSTALLER_FR,
  ecritEn: (n) => n ? `Ce message a été écrit en ${n} ; il vous est envoyé tel quel.` : 'Ce message vous est envoyé tel qu’il a été écrit, dans sa langue d’origine.',
}
