// Les e-mails en anglais, ecrits a la main. Ils suivent le sens du francais
// (`modeles_fr.ts`) ; memes liens, memes boutons. Competence `mots-rewayah`.

import { APP } from './gabarit.ts'
import { GUIDE, type MotsGuide, type MotsInstaller } from './outils.ts'
import { causeConversionRefusee, nomClasse, type MotsConversionRefusee } from './outils.ts'
import { avec, avisDans, bonjour, dateLongue, type Fabrique, type LangueEcrite, libre, type Parole, montantLisible, soldeVerifie, placementAPayer,
  precisions, type Precisions, phraseChangementHeure, type MotsChangementHeure} from './outils.ts'
import { quandSeance, codeCandidat } from './modeles_fr.ts'
import { nomFormulaireDans } from './outils.ts'
import { quotidien } from './modeles_quotidien.ts'
import { resumeDirection } from './modeles_resume_direction.ts'
import { avecMotifAnnulation, type MotsMotifAnnulation } from './outils.ts'
import { admissionPlacee, type MotsAdmissionPlacee, ouvreUnDossier } from './outils.ts'
import { quandLocal } from './outils.ts'

/// H15 (18/12/2026) : la ligne d'installation de l'application et la raison d'un courriel de repli, dans cette langue.
export const INSTALLER_EN: MotsInstaller = {
  cours: 'Install the app to get your class alerts on your phone.',
  candidature: 'Install the app on your phone to follow your application.',
  libelle: 'Install the app',
  repli: 'The app’s alerts are not reaching your phone, which is why you are receiving this email.',
  libelleRepli: 'Turn on notifications',
}

/// C4 CANDIDATS (03/12/2026) : la ligne du guide de l'enseignant, dans cette langue.
export const GUIDE_EN: MotsGuide = {
  texte: 'Before going further, read the teacher’s guide: pay, hours, waiting for a class, and our rules. It opens in the app, once you are signed in.',
  libelle: 'Read the teacher’s guide',
}

const PAROLE: Parole = {
  salut: 'Hello',
  fin: ',',
  salutSeul: 'Hello,',
  note: 'The details are in the app, once you are signed in.',
  sujetLibre: 'A message from Rewayah Academy',
  locale: 'en-GB',
}
export const PRECISIONS_EN: Precisions = {
  locale: 'en-GB',
  a: 'at',
  classe: (n) => `Class: “${n}”.`,
  eleves: (n, plusieurs) => plusieurs ? `Students: ${n}.` : `Student: ${n}.`,
  premiere: (q) => `First session: ${q}.`,
}

/// H27-BIS (19/12/2026) : pourquoi une seance est annulee (`avecMotifAnnulation`), les phrases de l'application.
export const MOTIF_ANNULATION_EN: MotsMotifAnnulation = {
  accesSuspenduEnseignant: 'No student could enter (access suspended): no replacement and no postponement.',
  accesSuspenduFamille: 'Access to the lessons was suspended: no replacement and no postponement.',
  aucunEleve: 'No student was enrolled: no replacement and no postponement.',
  classeFermee: 'The class is closed.',
  classeFermeeAvec: (m) => `The class is closed: “${m}”.`,
  coursArrete: 'The private lessons have ended.',
  coursArreteAvec: (m) => `The private lessons have ended: “${m}”.`,
  libre: (m) => `Reason: “${m}”.`,
  suite: 'The full reason is in the app.',
  lireLaSuite: 'Read more',
}

const avis = avisDans(PAROLE)

// H19-D (S1-3, 18/12/2026) : « Accepter et placer » ; voir `admissionPlacee` (outils.ts).
export const ADMISSION_PLACEE_EN: MotsAdmissionPlacee = {
  phrase: 'The management has accepted your request. Your space is open.',
  rejoint: (prenom, classe) => prenom === null
    ? (classe ? `You join the class “${classe}”.` : 'You join your class.')
    : (classe ? `${prenom} joins the class “${classe}”.` : `${prenom} joins their class.`),
  sansEnseignant: 'A teacher still has to be assigned to it; you will be notified.',
  aPlacer: (noms, soi) => `${noms === null ? 'For your own classes' : soi ? `For you and for ${noms}` : `For ${noms}`}, choose a time in the app, among those that are open; we will let you know as soon as a class is ready.`,
  paiement: 'The first payment is made at the start, before the first class.',
  voirClasse: 'View the class',
  voirClasses: 'View the classes',
  choisir: 'Choose a time',
}

const RAISON: Record<string, string> = {
  compte: 'You are receiving this e-mail because it concerns your Rewayah Academy account.',
  inscription: 'You are receiving this e-mail because it concerns a request made on Rewayah Academy.',
  classes: 'You are receiving this e-mail because it concerns a class you attend or teach.',
  facturation: 'You are receiving this e-mail because it concerns your household’s billing.',
  recrutement: 'You are receiving this e-mail because you are in contact with our recruitment team.',
  direction: 'You are receiving this e-mail from the management of Rewayah Academy.',
  nouvelles: 'You are receiving this e-mail because you follow the news from Rewayah Academy.',
}

const REFUS_ADMISSION: Record<string, string> = {
  refus_general: 'We are unable to follow up on your request for the moment.',
  refus_niveau: 'We are unable to follow up on your request: the level requested is not offered yet.',
  refus_besoins: 'We are unable to follow up on your request: our classes do not yet match what you are looking for.',
  refus_sans_reponse: 'We are unable to follow up on your request: we did not receive a reply to our last message.',
}

export const MOTS_CHANGEMENT_HEURE_EN: MotsChangementHeure = {
  locale: 'en-GB',
  un: (date, jour, avant, apres, foyer) => `From ${date}, ${foyer ? 'the class session' : 'your class'} on ${jour} moves from ${avant} to ${apres}.`,
  plusieurs: (date, liste, foyer) => `From ${date}, the time of ${foyer ? 'the class sessions' : 'your classes'} changes: ${liste}.`,
  ligne: (jour, avant, apres) => `${jour}, from ${avant} to ${apres}`,
  unJour: (date, ja, avant, jb, apres, foyer) => `From ${date}, ${foyer ? 'the class session' : 'your class'} moves from ${ja} ${avant} to ${jb} ${apres}.`,
  ligneJour: (ja, avant, jb, apres) => `from ${ja} ${avant} to ${jb} ${apres}`,
  mecque: 'The class stays at the same time in Mecca: it is the time in your city that changes.',
  separateur: '; ',
}

/// Avis a la direction : une classe que la tache de nuit refuse de convertir
/// (HORLOGE-ET-LIEU, I5). Cause fermee, jamais le texte SQL ni un identifiant.
export const MOTS_CONVERSION_REFUSEE_EN: MotsConversionRefusee = {
  sujet: 'A class could not move to Mecca time',
  phrase: (classe, cause) => {
    const raison = { proche: 'a clock change is less than 28 days away', demi_heure: 'one of its slots has no whole hour in Mecca', autre: 'a check failed, please look at the class' }[cause]
    return classe ? `The class ${classe} could not move to Mecca time: ${raison}. No schedule has changed; it will be tried again tonight.` : 'A class could not move to Mecca time. No schedule has changed; it will be tried again tonight.'
  },
  bouton: 'View the schedule',
}

/// H4-BIS (18/12/2026) : la phrase courte d'un refus ou d'une pause d'un candidat enseignant, d'apres le modele
/// du geste ; les memes phrases que l'ecran du candidat (`recrutement.portail.modeles`).
const DECISION_CANDIDAT_EN: Record<string, string> = {
  refus_general: 'After review, the academy is not taking your application further for now.',
  refus_niveau: 'The academy is not taking your application further for now: the level required has not been reached.',
  refus_besoins: 'The academy is not taking your application further for now: it does not need this profile today.',
  refus_sans_reponse: 'The academy is not taking your application further: it did not receive a reply to its last message.',
  pause_attente_besoin: 'The academy is keeping your application aside: it does not need this profile today.',
  pause_attente_informations: 'The academy is waiting for some information from you before it can continue. Write to it from the Messages tab of the app.',
  pause_demande_candidat: 'Your application is on hold, at your request.',
  pause_general: 'The academy has put your application on hold.',
}

const MODELES: Record<string, Fabrique> = {
  // COURRIELS-COMPLETS (11/12/2026) : les avis du quotidien (modeles_quotidien.ts), ecrits a la main.
  ...quotidien('en', avis),
  // DIR-3 (19/12/2026) : le resume quotidien de la direction (`modeles_resume_direction.ts`).
  ...resumeDirection('en', PAROLE),
  demande_recue: (d) => avis(d, 'We have received your request', 'We have received your request',
    'We have received your request for a time slot. The management is reviewing it and will reply in the app.',
    'Follow my request', '/tuteur/demandes'),
  demande_presentation: (d) => avis(d, 'An introduction request has been received', 'Introduction request received',
    'An introduction request has been received. It is waiting for you in the app.',
    'Open the request', '/tuteur/demandes'),
  classe_validee: (d) => d.format === 'individuel'
    ? avis(d, 'Your private lessons are ready', 'Your private lessons are ready',
      'We have found a teacher, and your private lessons are ready. The teacher’s name and the schedule are in the app.',
      'View the lessons', '/tuteur/demandes')
    : avis(d, 'Your class is ready', 'Your class is ready',
    'The class matching your request is ready. You will be notified at each next step.',
    'View the class', '/tuteur/demandes'),
  // SUIVI-ATTENTE (12/11/2026) : courriel de l'enseignant a l'affectation.
  enseignant_affecte: (d) => {
    if (d.portee === 'classe') {
      const P = PRECISIONS_EN
      const n = Number(d.eleves_n)
      const tranche = d.public === 'adulte' ? 'adults' : d.public === 'enfant' ? 'children' : ''
      const eleves = Number.isInteger(n) && n > 0 ? `Students: ${n}${tranche ? ` (${tranche})` : ''}.` : ''
      const q = quandSeance(d, P.locale, P.a)
      const detail = [typeof d.classe === 'string' && d.classe ? P.classe(d.classe) : '', eleves, q ? `First class: ${q}.` : ''].filter(Boolean).join(' ')
      return avis(d, 'A class is entrusted to you', 'A class is entrusted to you',
        avec('A class is entrusted to you.', detail)
          + ' Introduce yourself to the families from the app: a message is already written, and you can edit it.',
        'Introduce myself', '/enseignant/classes')
    }
    return avis(d, 'A teacher has been assigned to the class', 'Your class has a teacher',
    'A teacher has been assigned to the class. You will find their name and the schedule in the app.',
    'View the class', '/tuteur/demandes')
  },
  // SUIVI-ATTENTE (12/11/2026): "Everything is ready" (step 5), to the family or the adult
  // student, never to a child.
  // CY-S1 (01/12/2026) : la veille du premier cours, le second et dernier courriel de la famille sur le parcours
  // d'une demande (directeur : l'affectation et le debut des cours).
  premier_cours_demain: (d) => {
    const P = PRECISIONS_EN
    if (d.portee === 'soi') {
      return avis(d, 'Your first lesson is tomorrow', 'Your first lesson is tomorrow',
        avec('It is tomorrow: your first lesson.', precisions(d, P, { premiere: true })) + ' Remember to sign in a few minutes early from the app.',
        d.format === 'individuel' ? 'See my lessons' : 'See my class', '/eleve')
    }
    return avis(d, 'The first lesson is tomorrow', 'The first lesson is tomorrow',
      avec('It is tomorrow: the first lesson.', precisions(d, P, { premiere: true })) + ' Remember to sign in a few minutes early from the app.',
      d.format === 'individuel' ? 'See the lessons' : 'See the class', '/tuteur')
  },
  // RAPPEL-COURS (02/01/2027) : une heure avant chaque cours, a qui le telephone ne recoit pas.
  rappel_cours: (d) => {
    const P = PRECISIONS_EN
    const q = quandLocal(d, 'debut_local', P.locale, P.a)
    if (d.portee === 'sans_eleve') {
      return avis(d, 'No lesson: no student is expected', 'No lesson: no student is expected',
        avec(`No student is expected at your lesson${q ? ` (${q})` : ''}, so you do not need to come.`, precisions(d, P, { eleves: false })) + ' If that changes before then, you will get a reminder.', 'Open the app', '/enseignant/journee')
    }
    const foyer = d.portee === 'foyer'
    return avis(d, foyer ? 'A lesson starts soon' : 'Your lesson starts soon', foyer ? 'A lesson starts soon' : 'Your lesson starts soon',
      avec(foyer ? `A reminder of your family’s lesson${q ? `: ${q}` : ''}.` : `A reminder of your lesson${q ? `: ${q}` : ''}.`, precisions(d, P, { eleves: foyer })) + ' Please join a few minutes early, from the app.',
      'Open the app', foyer ? '/tuteur' : d.portee === 'soi' ? '/eleve' : '/enseignant/journee')
  },
  tout_est_pret: (d) => {
    const P = PRECISIONS_EN
    // Un cours individuel n'a pas de nom de classe a dire.
    const seul = d.format === 'individuel'
    const dit = precisions(seul ? { ...d, classe: undefined } : d, P, { premiere: true })
    if (d.portee === 'soi') {
      return avis(d, seul ? 'Everything is ready for your first lesson' : 'Everything is ready for your first class', 'Everything is ready',
        avec(seul
          ? 'Everything is ready: your private lessons, your teacher and your schedule are confirmed.'
          : 'Everything is ready: your class, your teacher and your schedule are confirmed.', dit)
          + ' You can follow it in the app.',
        'See the tracking', '/eleve')
    }
    return avis(d, seul ? 'Everything is ready for the first lesson' : 'Everything is ready for the first class', 'Everything is ready',
      avec(seul
          ? 'Everything is ready: the private lessons, the teacher and the schedule are confirmed.'
          : 'Everything is ready: the class, the teacher and the schedule are confirmed.', dit)
        + ' You can follow it in the app.',
      'See the tracking', '/tuteur/demandes')
  },
  demande_close: (d) => avis(d, 'Your request has been closed', 'Your request has been closed',
    'Your time slot request has been closed. The management’s reply is in the app.',
    'Read the reply', '/tuteur/demandes'),
  classe_changee: (d) => {
    // 02/01/2027 : l'horaire change aussi ; la nouvelle classe et le prochain cours se disent.
    if (d.horaire_change === true) {
      const soi = d.portee === 'soi'
      return avis(d, 'New class, new time', 'New class, new time',
        avec(soi ? 'You are moving to another class, at a different time.' : 'A student in your household is moving to another class, at a different time.', precisions(d, PRECISIONS_EN, { premiere: true })) + ' The full new schedule is in the app.',
        'View the new class', soi ? '/eleve' : '/tuteur')
    }
    return avis(d, 'Class change, same schedule', 'Class change',
    'A student in your household has joined another class, at the same time.',
    'View the details', '/tuteur/demandes')
  },
  // Fiche of 27/10/2026, line 15: the nine class and session events.
  // COURRIELS-UX (UX-026, FN-108) : la classe, l'enfant, la premiere seance et son fuseau.
  classe_creee: (d) => {
    if (d.portee === 'classe') {
      return avis(d, 'A class is created', 'A class is created',
        avec('A class has just been created.', precisions(d, PRECISIONS_EN, { eleves: false, premiere: true })) + ' Its students and its schedule are in the app.',
        'View my classes', '/enseignant/classes')
    }
    return avis(d, 'Your class is created', 'Your class is created',
      avec(d.portee === 'foyer' ? 'A class is created for your household.' : 'Your class is created.', precisions(d, PRECISIONS_EN, { premiere: true })) + ' Its teacher and its full schedule are in the app.',
      'View the schedule', '/tuteur')
  },
  enseignant_change: (d) => avis(d, 'The class teacher is changing', 'The class teacher is changing',
    'Another teacher is taking the class, at the same time. The name is in the app.',
    'View the class', '/tuteur'),
  eleve_inscrit: (d) => {
    if (d.portee === 'foyer') {
      return avis(d, 'A class enrolment', 'A class enrolment',
        avec('A student from your household joins a class.', precisions(d, PRECISIONS_EN, { premiere: true })) + ' Their teacher and full schedule are in the app.',
        'View the class', '/tuteur')
    }
    if (d.portee === 'soi') {
      return avis(d, 'You join a class', 'You join a class',
        avec('You join a class.', precisions(d, PRECISIONS_EN, { premiere: true })) + ' Your teacher and your full schedule are in the app.',
        'View my class', '/eleve')
    }
    return avis(d, 'A student joins your class', 'A student joins your class',
      avec('A student joins your class.', precisions(d, PRECISIONS_EN, { eleves: false })) + ' The profile is in the app.',
      'View my classes', '/enseignant/classes')
  },
  eleve_retire: (d) => avis(d, 'A student leaves your class', 'A student leaves your class',
    'A student leaves your class. The updated list is in the app.',
    'View my classes', '/enseignant/classes'),
  creneau_change: (d) => {
    // I5 (13/11/2026) : l'avis de la direction n'est pas celui d'une famille.
    const cause = causeConversionRefusee(d)
    if (cause) {
      return avis(d, MOTS_CONVERSION_REFUSEE_EN.sujet, MOTS_CONVERSION_REFUSEE_EN.sujet,
        MOTS_CONVERSION_REFUSEE_EN.phrase(nomClasse(d), cause), MOTS_CONVERSION_REFUSEE_EN.bouton,
        '/admin/operations/planning')
    }
    const annonce = phraseChangementHeure(d, MOTS_CHANGEMENT_HEURE_EN)
    if (annonce) {
      return avis(d, 'The time of your class changes', 'The time of your class changes', annonce,
        'View my schedule', '/tuteur')
    }
    if (d.format === 'individuel') {
      return avis(d, 'The time of the private lessons is changing', 'The time of the private lessons is changing',
        'The time of the private lessons is changing. The new time is in the app.',
        'View the new schedule', '/tuteur')
    }
    return avis(d, 'The class schedule is changing', 'The class schedule is changing',
      'The class schedule is changing. The new schedule is in the app.',
      'View the new schedule', '/tuteur')
  },
  seance_annulee: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    return avecMotifAnnulation(avis(d, 'A session is cancelled', 'A session is cancelled',
      avec(quand ? `The session of ${quand} is cancelled.` : d.format === 'individuel' ? 'A session is cancelled.' : 'A class session is cancelled.', precisions(d, PRECISIONS_EN)),
      'View the schedule', '/tuteur'), d, MOTIF_ANNULATION_EN, '/tuteur')
  },
  seance_deplacee: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    return avis(d, 'A session is moved', 'A session is moved',
      quand ? `A session is moved to ${quand}.` : 'A session is moved. The new time is in the app.',
      'View the new time', '/tuteur')
  },
  enseignante_absente: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    return avis(d, 'The teacher is absent for a session', 'The teacher is absent for a session',
      (quand ? `The teacher is absent for the session of ${quand}.` : 'The teacher is absent for a session.')
        + ' The management will keep you informed.',
      'View the schedule', '/tuteur')
  },
  // A3 (31/10/2026) : le titulaire n’est pas entré dans la salle.
  remplacement_avertissement: (d) => avis(d, 'You are not in the room', 'You are not in the room',
    (typeof d.minutes === 'string' ? `Join within ${d.minutes} minutes` : 'Join now') + ': after that, if a teacher has offered to replace you, you lose access to today’s session.',
    'View my day', '/enseignant/journee'),
  remplacement_pre_alerte: (d) => avis(d, 'A replacement is being prepared', 'A replacement is being prepared',
    'A teacher is not in their room yet. Say you are ready in Replacements.',
    'View replacements', '/enseignant/journee/remplacements'),
  remplacement_inutile: (d) => avis(d, 'The replacement is no longer needed', 'The replacement is no longer needed',
    'The teacher has arrived. Thank you for being ready.',
    'View replacements', '/enseignant/journee/remplacements'),
  titulaire_en_retard: (d) => avis(d, 'The teacher is not in the room', 'The teacher is not in the room',
    d.portee === 'direction' ? 'A teacher is not in their room. A replacement is being sought.' : 'The academy is looking for a replacement: stay in the room.',
    'Open the app', '/tuteur'),
  // A3-bis (02/11/2026).
  // SNT (03/11/2026).
  seance_reportee: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    return avis(d, 'A session is postponed', 'A session is postponed',
      (quand ? `The session of ${quand} did not take place: it is postponed.` : 'A session did not take place: it is postponed.')
        + ' The new date will be given in the app.',
      'View the schedule', '/tuteur')
  },
  seance_reportee_fixee: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    return avis(d, 'The postponed session has its new date', 'The postponed session has its new date',
      avec(quand ? `The postponed session will take place on ${quand}.` : 'The postponed session has its new date: it is in the app.',
        precisions(d, PRECISIONS_EN)),
      'View the schedule', '/tuteur')
  },
  seance_reportee_direction: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    const classe = typeof d.classe === 'string' ? ` of the class ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Class teacher: ${d.enseignant}.` : ''
    const delai = typeof d.minutes === 'string' ? ` within ${d.minutes} minutes` : ''
    return avis(d, 'Session postponed: set the new date', 'Session postponed: set the new date',
      `No teacher joined the room${classe}${quand ? `, session of ${quand}` : ''}${delai}: the session is postponed.${ens} Set the new date in the schedule.`,
      'See the schedule', '/admin/operations/planning')
  },
  // ALERTES-SERVEUR (11/12/2026) : to the direction, posted by the server.
  paie_versement_manquant: (d) => {
    const n = typeof d.nombre === 'number' && d.nombre > 1 ? d.nombre : 1
    return avis(d, 'A pay transfer is not recorded yet', 'Pay transfer to record',
      (n > 1 ? `No transfer is recorded for ${n} teachers for last month’s pay.` : 'A pay transfer for last month is not recorded yet.')
        + ' Pay is sent by the 5th at the latest.',
      'Record a transfer', '/admin/finance/paiements')
  },
  remboursement_du: (d) => avis(d, 'A first month paid is to be refunded', 'Refund to confirm',
    d.motif === 'delai_depasse'
      ? 'No class was found in time for a time slot request: the first month paid is to be refunded.'
      : 'A first month paid for a time slot request is to be refunded.',
    'Confirm the refund', '/admin/finance/paiements'),
  remplacement_personne_en_salle: (d) => {
    const quand = quandSeance(d, 'en-GB', 'at')
    const classe = typeof d.classe === 'string' ? ` of the class ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Class teacher: ${d.enseignant}.` : ''
    return avis(d, 'Nobody is in the room', 'Nobody is in the room',
      `Neither the teacher nor a replacement has joined the room${classe}${quand ? `, session of ${quand}` : ''}.${ens} Find a replacement or inform the families.`,
      'See the schedule', '/admin/operations/planning')
  },
  remplacant_arrive: (d) => avis(d, 'A replacement teacher is on the way', 'A replacement teacher is on the way',
    'A replacement teacher is on the way: stay in the room.',
    'Open the app', '/tuteur'),
  classe_supprimee: (d) => avis(d, 'The class is closed', 'The class is closed',
    avec('The class is closed.', precisions(d, PRECISIONS_EN)) + ' The management will contact you about what comes next.',
    'Open the app', '/tuteur'),
  // H23 (18/12/2026) : the day and time of the session in the teacher's time (see modeles_fr.ts).
  remplacement_propose: (d) => {
    const quand = quandSeance(d, PRECISIONS_EN.locale, PRECISIONS_EN.a)
    return avis(d, 'A replacement is offered to you', 'A replacement is offered to you',
      (quand ? `A replacement is offered to you for the session of ${quand}.` : 'A replacement is offered to you.')
        + ' Reply in the app so that the session is covered.',
      'View the replacement', '/enseignant/journee/remplacements')
  },
  // H17 (18/12/2026) : the replacement teacher's own sentence (see modeles_fr.ts).
  remplacement_pris: (d) => d.portee === 'remplacant_maintenant'
    ? avis(d, 'The session is assigned to you', 'The session is assigned to you',
      'The session is assigned to you as a replacement: join the room now, the lesson has started.',
      'View my day', '/enseignant/journee')
    : d.portee === 'remplacant'
      ? avis(d, 'A session is assigned to you', 'A session is assigned to you',
        (quandSeance(d, PRECISIONS_EN.locale, PRECISIONS_EN.a)
          ? `A session is assigned to you as a replacement, on ${quandSeance(d, PRECISIONS_EN.locale, PRECISIONS_EN.a)}.`
          : 'A session is assigned to you as a replacement.') + ' You will find it in your day.',
        'View my day', '/enseignant/journee')
      : avis(d, 'The replacement has been assigned', 'The replacement has been assigned',
        'The replacement has been assigned.',
        'View my day', '/enseignant/journee/remplacements'),
  controle_mission_attribuee: (d) => avis(d, 'A review mission has been assigned to you', 'New review mission',
    'A review mission has been assigned to you.', 'Open the mission', '/controleur'),
  controle_mission_non_controlee: (d) => avis(d, 'A mission was left without verification', 'Mission without verification',
    'A review mission was left without verification.', 'View the draws', '/admin/securite-audit/tirages'),
  paiement_relance: (d) => {
    if (d.premier === true) {
      const jours = typeof d.remboursement_jours === 'number' && d.remboursement_jours > 0 ? `${d.remboursement_jours} days` : 'days'
      const x = placementAPayer(d, 'en-GB', 'at')
      if (x) {
        const qui = x.prenom ?? 'You'
        const a = `${x.prenom === null ? 'have' : 'has'} ${x.individuel ? 'private lessons' : 'a class'}`
        const place = x.prenom === null ? 'your place' : 'the place'
        const fin = x.limite === null ? '' : x.attend ? ` Please pay by ${x.limite}.`
          : ` Please pay by ${x.limite}: after that, the classroom stays closed until the payment arrives.`
        return avis(d, `${qui} ${a}: ${x.montant} left to pay`, `${qui} ${a}`,
          `${qui} now ${a}${x.classe ? `, “${x.classe}”` : ''}: ${x.creneaux}. Pay ${x.montant} to confirm ${place} and join the lessons.${fin} You can cancel within ${jours} of your first payment: we refund what was not attended.`,
          `Pay ${x.montant}`, '/tuteur/foyer/recharge')
      }
      return avis(d, 'Last step: pay to reserve the place', 'Last step: pay',
        `Your classes are ready. We receive many fake accounts, spam and scams, and we cannot hold a place in a class for an account that came out of curiosity. Paying before the first lesson shows us that you are serious. You can cancel within ${jours} of your first payment: we refund what was not attended.`,
        'Pay', '/tuteur/foyer/recharge')
    }
    const j = typeof d.jours_avant === 'number' ? d.jours_avant : null
    const quand = j === null ? 'soon' : j === 0 ? 'today' : j === 1 ? 'tomorrow' : `in ${j} days`
    return avis(d, `A payment is due ${quand}`, 'A payment is due',
      `This month’s payment is due ${quand}. It is made in the app, under Payments, so that classes continue without interruption.`,
      'Make the payment', '/tuteur/foyer/recharge')
  },
  // S2b : un mois rembourse n'est pas un paiement oublie.
  acces_suspendu_paiement: (d) => d.cause === 'remboursement' ? avis(d, 'Your month has been refunded', 'Your month has been refunded',
    'Your month has been refunded, so access to the class is suspended. To start lessons again, pay for a new month.',
    'Open Payments', '/tuteur/compte/paiements') : avis(d, 'Access is suspended', 'Access is suspended',
    'This month’s payment has not been received: access to the class is suspended. It returns as soon as the payment is received.',
    'Make the payment', '/tuteur/foyer/recharge'),
  acces_retabli_paiement: (d) => avis(d, 'Access has been restored', 'Access has been restored',
    'The payment has been received: access to the class is restored.', 'Open the app', '/tuteur/foyer/recharge'),
  // PAIEMENT A VERIFIER (25/12/2026) : la somme recue n'est pas celle demandee ; puis la verification est terminee.
  paiement_a_verifier: (d) => avis(d, 'We are checking your payment', 'We are checking your payment',
    'The amount we received is not the amount that was due. Please don’t pay again: we are looking into it and will let you know.',
    'Open the app', '/tuteur/foyer/recharge'),
  paiement_verifie: (d) => {
    const s = soldeVerifie(d, PAROLE.locale)
    const suite = s === null ? 'Please see in the app whether anything is left to pay.'
      : s.reste === null && s.frais === null ? 'Nothing is left to pay for the students it covers.'
      : [s.reste === null ? null : s.date === null ? `${s.reste} is still due.`
          : `${s.reste} is still due, by ${s.date}. After that day, access to classes stops until it is paid.`,
        s.frais === null ? null : `Your family also owes ${s.frais}.`].filter((x) => x !== null).join(' ')
    return avis(d, 'Your payment has been checked', 'Your payment has been checked',
      `We have finished checking your payment. ${suite}`,
      'Open the app', '/tuteur/foyer/recharge')
  },
  paiement_recu: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'The payment has been received', 'The payment has been received',
      m === null ? 'The payment has been received. The balance is up to date in the app.'
        : `The payment of ${m} has been received. The balance is up to date in the app.`,
      'Open the app', '/tuteur/foyer/recharge')
  },
  // FN-115b (02/11/2026) : remboursement et contestation d'un paiement.
  remboursement_effectue: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'A refund has been made', 'A refund has been made',
      m === null ? 'A refund has been made to the payment method used. The balance is up to date in the app.'
        : `A refund of ${m} has been made to the payment method used. The balance is up to date in the app.`,
      'Open the app', '/tuteur/compte/paiements')
  },
  litige_ouvert: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'A payment is disputed with the bank', 'A payment is disputed',
      m === null ? 'A payment is disputed with the bank. During the review, the students concerned cannot join their sessions. Their books stay open. If this is a mistake, write to us.'
        : `A payment of ${m} is disputed with the bank. During the review, the students concerned cannot join their sessions. Their books stay open. If this is a mistake, write to us.`,
      'Open the app', '/tuteur/compte/paiements')
  },
  litige_clos: (d) => {
    const f = montantLisible({ montant_mineur: d.frais_mineur, devise: d.devise }, PAROLE.locale)
    return avis(d, 'The dispute is closed', 'The dispute is closed',
      d.issue === 'gagne' && d.a_verifier === true ? 'The bank ruled in favour of the academy: the money is back with us and access to classes is restored.'
        : d.issue === 'gagne' ? 'The bank ruled in favour of the academy: the payment is restored and access returns once the month is paid again.'
        : f === null ? 'The bank ruled in your favour: the payment is treated as a full refund. The dispute fees are added to the household balance.'
        : `The bank ruled in your favour: the payment is treated as a full refund. The dispute fees (${f}) are added to the household balance.`,
      'Open the app', '/tuteur/compte/paiements')
  },
  invitation_foyer: (d) => {
    const qui = typeof d.invite_par === 'string' && d.invite_par.trim() ? d.invite_par.trim() : 'A member of your family'
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const lien = `${APP}/#/connexion${code ? `?mode=creer&foyer=1&code=${code}` : ''}`
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    return {
      sujet: `${qui} invites you to join their household on Rewayah Academy`,
      apercu: `${qui} invites you to follow the family’s classes with them.`,
      titre: 'You are invited to join a household',
      blocs: [
        { type: 'texte', texte: PAROLE.salutSeul },
        { type: 'texte', texte: `${qui} invites you to join their household on Rewayah Academy, to follow the family’s classes together.` },
        ...(code
          ? [{ type: 'texte', texte: 'Create your account with this e-mail address, or sign in if you already have one. Your invitation code:' } as const, { type: 'code', code } as const]
          : [{ type: 'texte', texte: 'Sign in with this e-mail address: the invitation is waiting for you in the app.' } as const]),
        { type: 'bouton', libelle: 'Open the invitation', href: lien },
        ...(code ? [{ type: 'texte', texte: 'The code only works with this address, and only once.' } as const] : []),
        { type: 'note', texte: (fin ? `The invitation is valid until ${fin}. ` : '') + 'If you do not know this person, ignore this message.' },
      ],
    }
  },
  // PE-A1 (20/11/2026) : les courriels du candidat enseignant, ecrits a la main en anglais (ils partaient
  // traduits automatiquement du francais). Memes liens, memes boutons que modeles_fr.ts.
  // H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le dossier est accepte ; sans moment
  // d'entretien vraiment ouvert, le resume de la verite (deux phrases, sans promesse ni delai) et « Lire la suite »,
  // qui ouvre la candidature ou le texte entier se lit ; avec un moment ouvert, l'invitation a le choisir.
  retenu_entretien: (d) => d.creneauxOuverts === true
    ? avis(d, 'Your file is accepted', 'Your file is accepted',
      'The management has accepted your file, and a video interview time is open for you. Choose it in the app: each time goes to the first person who chooses it.',
      'Choose my time', '/attente/entretien')
    : avis(d, 'Your file is accepted', 'Your file is accepted',
      'An accepted file is not an automatic call to an interview: the academy calls a person only when it needs them. Carry on with your usual activities.',
      'Read more', '/attente'),
  // H4-BIS (18/12/2026, Q7 et Q8 du directeur) : refus et pause d'un candidat enseignant, une phrase courte choisie
  // d'apres le modele du geste (jamais le motif interne), la meme que l'ecran (`recrutement.portail.modeles`).
  candidature_refusee: (d) => avis(d, 'About your application', 'Your application',
    DECISION_CANDIDAT_EN[String(d.modele ?? '')] ?? DECISION_CANDIDAT_EN.refus_general,
    'See my application', '/attente'),
  candidature_en_pause: (d) => avis(d, 'Your application is on hold', 'Your application is on hold',
    DECISION_CANDIDAT_EN[String(d.modele ?? '')] ?? DECISION_CANDIDAT_EN.pause_general,
    'See my application', '/attente'),
  // AUDIT-FAMILLE-6 (22/11/2026) : voir modeles_fr.ts. Ecrit a la main (avant : traduit du francais a l'envoi).
  admission_acceptee: (d) => {
    // H19-D (S1-3) : des eleves places dans le meme geste : le courriel dit leurs classes.
    const placee = admissionPlacee(d, ADMISSION_PLACEE_EN, PRECISIONS_EN, avis,
      'Your request is accepted', 'Welcome to Rewayah Academy')
    if (placee) return placee
    const c = avis(d, 'Your request is accepted', 'Welcome to Rewayah Academy',
      'The management has accepted your request. Your space is open. Here is what comes next:',
      'Choose a time', '/')
    c.blocs.splice(2, 0,
      { type: 'texte', texte: '1. Choose a time in the app, among those that are open.' },
      { type: 'texte', texte: '2. We will let you know as soon as your class is ready.' },
      { type: 'texte', texte: '3. The first payment is made at the start, before the first class.' })
    return c
  },
  // AUDIT-FAMILLE-7 (22/11/2026) : voir modeles_fr.ts.
  admission_reprise: (d) => avis(d, 'The management is reviewing your request again', 'Your request',
    d.cas === 'refus'
      ? 'The management is reviewing your request again, which it had declined. We will write to you as soon as a new answer is given.'
      : 'The management is reviewing your request again. Your space is closed while it does. We will write to you as soon as a new answer is given.',
    'See my request', '/attente'),
  // AUDIT-FAMILLE-4 (22/11/2026) : voir modeles_fr.ts.
  horaire_ouvert: (d) => avis(d, 'A time has opened', 'A time has opened',
    'A time matching your request is open. Open the app to see it and choose it.',
    'Choose a time', '/'),
  // PE-A7 (20/11/2026) : voir modeles_fr.ts.
  entretien_creneau_ouvert: (d) => avis(d, 'An interview time is open', 'Let’s get to know each other',
    'A video interview time has just opened for you. Choose the time that suits you in the app: each time goes to the first person who chooses it.',
    'Choose my time', '/attente/entretien'),
  invitation_enseignant: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Your invitation to teach at Rewayah Academy',
      apercu: 'The management invites you to create your teacher account.',
      titre: 'You are invited to teach at Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'The management of Rewayah Academy invites you to create your teacher account.' },
        ...(code ? [{ type: 'texte', texte: 'Your invitation code:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Create my teacher account', href: lien },
        { type: 'texte', texte: 'Create your account with this e-mail address: the code only works with it. If the button does not open, go to app.rewayahacademy.com, tap “I have an invitation code” and copy the code.' },
        { type: 'note', texte: (fin ? `The invitation is valid until ${fin} and can only be used once. ` : 'The invitation can only be used once. ') + 'Nothing to pay, at any stage. If you were not expecting this invitation, ignore this message.' },
      ],
    }
  },
  invitation_candidat_importe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const promesse = d.variante === 'A'
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    const sujet = 'Your personal invitation to join Rewayah Academy'
    return {
      sujet,
      apercu: promesse
        ? 'As promised, here is your personal link to continue your application in the app.'
        : 'Here is your personal link to continue your application in the app.',
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: promesse
          ? 'At the end of October, we promised you a personal e-mail. Here it is.'
          : 'Thank you for filling in our form to teach the Quran at Rewayah Academy.' },
        { type: 'texte', texte: 'We invite you to continue your application in the Rewayah app. Everything happens in one place, at your own pace:' },
        { type: 'texte', texte: '1. Create your account with the button below. Your answers to the form are already waiting for you there: you have nothing to type again.\n' +
          '2. Complete your application: read and accept our commitments, add your photo and your identity document.\n' +
          '3. Then choose, in the app, the time of our video interview, “Let’s get to know each other”.' },
        { type: 'bouton', libelle: 'Continue my application', href: lien },
        ...(code ? [{ type: 'texte', texte: 'Your personal code:' } as const, { type: 'code', code } as const] : []),
        { type: 'texte', texte: 'Create your account with this e-mail address: the code only works with it. If the button does not open, go to app.rewayahacademy.com, tap “I have an invitation code” and copy the code.' },
        { type: 'texte', texte: 'There is nothing to pay, at any stage: teaching at Rewayah Academy is paid work.' },
        { type: 'note', texte: (fin ? `This invitation is valid until ${fin} and can only be used once. ` : 'This invitation can only be used once. ') +
          'If you no longer wish to teach with us, one click on the link at the bottom of this message is enough, with no need to explain.' },
        { type: 'texte', texte: promesse
          ? 'May Allah reward you for your patience.'
          : 'May Allah reward you for your initiative.' },
        { type: 'texte', texte: 'The management\nRewayah Academy' },
      ],
    }
  },
  lien_inscription: (d) => {
    const quand = dateLongue(d.date_reponse, PAROLE.locale)
    // PE-A1 (20/11/2026) : le nom du formulaire est ecrit en francais ; il n'est pas cite en anglais.
    const formulaire = nomFormulaireDans(d, null)
    const nom = formulaire ? ` “${formulaire}”` : ''
    const rappel = `${quand ? `On ${quand}, you` : 'You'} answered our form${nom}.`
    return {
      sujet: 'Your application to Rewayah Academy: create your account',
      apercu: rappel,
      titre: 'Your application continues in the app',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: rappel },
        { type: 'texte', texte: 'This form was used to put forward your application to teach the Quran at Rewayah Academy, in small classes and by video.' },
        { type: 'texte', texte: 'Applications are now made in the Rewayah Academy app, and your answers are already there. Create your account with the same e-mail address as in the form: your application will be found there automatically.' },
        { type: 'bouton', libelle: 'Create my account', href: `${APP}/#/connexion?mode=creer&candidature=1${codeCandidat(d)}` },
        { type: 'texte', texte: 'Nothing to pay: applying and creating an account are free. No applicant pays, at any stage, and the academy will never ask you for money.' },
        { type: 'note', texte: 'We will never ask you for a password or a payment by message. The link leads to our official address, app.rewayahacademy.com. If you did not fill in this form, ignore this message.' },
      ],
    }
  },
  // C4 CANDIDATS (03/12/2026) : l'accuse de reception d'une candidature d'enseignant ; meme sens que le francais.
  candidature_recue: (d) => ({
    sujet: 'Your application has been received',
    apercu: 'Thank you. The management will read your application.',
    titre: 'Your application has been received',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'We have received your application to teach the Qur’an at Rewayah Academy. Thank you for your trust.' },
      { type: 'texte', texte: 'The management reads every application, one by one. Your application is not accepted yet: we cannot give you a date, because it depends on the number of applications and on the classes we open.' },
      { type: 'texte', texte: 'What happens next:\n1. The management reviews your application.\n2. If your file is accepted, you receive an e-mail. The academy calls to a video interview, “Let’s get to know each other”, only the people it needs; you then choose your time in the app.\n3. You can follow your application at any time in the app, in the File tab.' },
      { type: 'texte', texte: 'In the meantime, read the teacher’s guide: pay, hours, waiting for a class, and our rules. It answers most questions.' },
      { type: 'bouton', libelle: GUIDE_EN.libelle, href: GUIDE },
      { type: 'texte', texte: 'A question or a problem? Write to the management from the Messages tab of the app.' },
      { type: 'texte', texte: 'There is nothing to pay, at any step.' },
      { type: 'note', texte: 'The guide opens in the app, once you are signed in with this address.' },
    ],
  }),
  // R-09 (11/12/2026) : les modeles qui manquaient en anglais ; plus aucun courriel a modele ne passe par une traduction automatique.
  admission_recue: (d) => avis(d, 'Your request is received', 'Your request is in progress',
    'We have received your request. The management reads every request before opening an account. You have nothing to send: we will write to you at this address as soon as the management has replied.',
    'See my request', '/attente'),
  admission_refusee: (d) => avis(d, 'We are unable to follow up', 'Your request',
    REFUS_ADMISSION[String(d.modele ?? '')] ?? REFUS_ADMISSION.refus_general,
    'See my request', '/attente'),
  admission_precisions: (d) => {
    const c = avis(d, 'We are missing some information', 'We are missing some information',
      'To review your request, the management needs one clarification:',
      'See my request', '/attente')
    c.blocs.splice(2, 0, { type: 'texte', texte: String(d.precisions ?? '') })
    return c
  },
  compte_enseignant_valide: (d) => avis(d, 'Welcome to the team', 'Welcome to the team',
    'The management welcomes you to the team. Open the app: you still need to set up your payment details, your availability and your public photo. Your classes will appear there as soon as the management entrusts one to you. When a class needs a replacement, the offer is shown in the app: check it regularly and answer quickly.',
    'Open the app', '/'),
  coordonnees_versement_changees: (d) => avis(d, 'Your payment details have changed', 'Payment details changed',
    'The details where your pay is sent have just been changed from your account. They will be used once the management has validated them. If this was not you, write to the management right away.',
    'See my details', '/compte/paiements-recus'),
  coordonnees_versement_validees: (d) => avis(d, 'Your payment details are validated', 'Payment details validated',
    'The management has validated your payment details. Your next pay will be sent there. If you do not recognise these details, write to the management right away.',
    'See my details', '/compte/paiements-recus'),
  entretien_reserve: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_EN.a)
    return avis(d, 'Your interview is set', 'Your interview is set',
      (quand ? `Your interview with the management is set for ${quand}.` : 'Your interview with the management is set. The day and time are in the app.')
        + ' When the time comes, join it from the app.',
      'See my interview', '/attente/entretien')
  },
  entretien_rappel: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_EN.a)
    const bientot = d.sorte === 'quinze'
    return avis(d, bientot ? 'Your interview starts in 15 minutes' : 'Your interview is tomorrow',
      bientot ? 'Your interview starts soon' : 'Your interview is tomorrow',
      (bientot ? 'Your interview with the management starts in 15 minutes.' : `Your interview with the management is tomorrow${quand ? `, ${quand}` : ''}.`)
        + ' Join it from the app, in a quiet place, with your camera and microphone ready.',
      bientot ? 'Join the interview' : 'See my interview', '/attente/entretien')
  },
  entretien_rappel_direction: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_EN.a)
    return avis(d, 'An interview starts in 15 minutes', 'An interview starts in 15 minutes',
      `You are leading an interview that starts in 15 minutes${quand ? `, ${quand}` : ''}. Join it from the application’s page.`,
      ouvreUnDossier(d, '/admin/personnes/candidatures') ? 'See the application' : 'See the applications',
      '/admin/personnes/candidatures')
  },
  message_candidat_recu: (d) => avis(d, 'A candidate has written to you', 'A candidate has written to you',
    'A candidate has written to the management about their application. Read the message and reply from the app.',
    'Read the message', '/admin/operations/communications/messages'),
  entretien_tenu: (d) => avis(d, 'Thank you for this interview', 'Thank you for this interview',
    'Your interview took place. The management is reviewing your application and will write to you with what comes next in the app.',
    'See my application', '/attente/entretien'),
  entretien_a_replanifier: (d) => avis(d, 'Choose another time for your interview', 'Choose another time',
    'Your interview did not take place. Choose another time in the app.',
    'Choose a time', '/attente/entretien'),
  invitation_associe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Your invitation to join the Rewayah Academy team',
      apercu: 'The management invites you to create your account in the team.',
      titre: 'You are invited to join the Rewayah Academy team',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'The management of Rewayah Academy invites you to create your account to join the team.' },
        ...(code ? [{ type: 'texte', texte: 'Your invitation code:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Create my account', href: lien },
        { type: 'texte', texte: 'Create your account with this e-mail address: the code only works with it. If the button does not open, go to app.rewayahacademy.com, tap “I have an invitation code” and copy the code.' },
        { type: 'note', texte: (fin ? `The invitation is valid until ${fin} and can only be used once. ` : 'The invitation can only be used once. ') + 'If you were not expecting this invitation, ignore this message.' },
      ],
    }
  },
  invitation_famille_importee: (d) => ({
    sujet: 'Your Rewayah Academy space is waiting for you',
    apercu: 'Your registration is already in the app: sign in with this e-mail address.',
    titre: 'Your registration is already in the app',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'You are already registered at Rewayah Academy. What comes next happens in the app: the management has already recorded your family there.' },
      { type: 'texte', texte: 'Sign in with this e-mail address: you will find your household without having to enter anything again.' },
      { type: 'bouton', libelle: 'Open my space', href: `${APP}/#/connexion` },
      { type: 'note', texte: 'We will never ask you for a password or a payment by message. The link leads to our official address, app.rewayahacademy.com. If you do not know Rewayah Academy, ignore this message.' },
    ],
  }),
  attente_candidat: () => {
    const sujet = 'Your application to teach at Rewayah Academy: where we stand'
    const accroche = 'You filled in our form to teach the Qur’an at Rewayah Academy. Thank you for your trust: we owe you a clear answer.'
    return {
      sujet,
      apercu: accroche,
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: accroche },
        { type: 'texte', texte: 'Nearly six hundred of you have answered. We read every application one by one, and we only open classes with teachers we have met. This takes time, and we would rather take it than do it badly.' },
        { type: 'texte', texte: 'What will happen:' },
        { type: 'texte', texte: '1. Within three weeks, you will receive a personal e-mail from us, in every case.\n' +
          '2. If your profile matches our current needs, that e-mail will contain an invitation to create your account in the Rewayah app, then a video interview with the management.\n' +
          '3. If it does not for now, we will tell you so too, and we will keep your application for the next openings, unless you would rather we erase it.' },
        { type: 'texte', texte: 'There is nothing to pay, today or later: teaching at Rewayah Academy is paid work, never a paid course.' },
        { type: 'texte', texte: 'You have nothing to do today. There is no need to write to ask where your file stands: we will come back to you, at this address.' },
        { type: 'texte', texte: 'If you no longer wish to teach with us, one click on the link at the bottom of this message is enough, with no reason needed.' },
        { type: 'texte', texte: 'May Allah reward you for your effort.' },
        { type: 'texte', texte: 'The management\nRewayah Academy' },
      ],
    }
  },
  message_libre: (d) => libre(d, PAROLE.sujetLibre),
  nouvelles: (d) => libre(d, PAROLE.sujetLibre),
}

export const ANGLAIS: LangueEcrite = {
  modeles: MODELES,
  raisons: RAISON,
  desinscription: 'Stop receiving these e-mails',
  guide: GUIDE_EN,
  installer: INSTALLER_EN,
  ecritEn: (n) => n ? `This message was written in ${n}; it is sent to you as written.` : 'This message is sent to you as it was written, in its original language.',
}
