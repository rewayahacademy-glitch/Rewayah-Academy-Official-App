// Les e-mails en espagnol, ecrits a la main (« usted »). Ils suivent le sens
// du francais (`modeles_fr.ts`) ; memes liens, memes boutons. Competence `mots-rewayah`.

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
export const INSTALLER_ES: MotsInstaller = {
  cours: 'Instale la aplicación para recibir en su teléfono los avisos de sus clases.',
  candidature: 'Instale la aplicación en su teléfono para seguir su candidatura.',
  libelle: 'Instalar la aplicación',
  repli: 'Los avisos de la aplicación no llegan a su teléfono: por eso recibe este correo.',
  libelleRepli: 'Activar las notificaciones',
}

/// C4 CANDIDATS (03/12/2026) : la ligne du guide de l'enseignant, dans cette langue.
export const GUIDE_ES: MotsGuide = {
  texte: 'Antes de seguir, lea la guía del docente: el pago, las horas, la espera de una clase y nuestras normas. Se abre en la aplicación, una vez que haya iniciado sesión.',
  libelle: 'Leer la guía del docente',
}

const PAROLE: Parole = {
  salut: 'Hola',
  fin: ',',
  salutSeul: 'Hola,',
  note: 'Los detalles están en la aplicación, una vez iniciada la sesión.',
  sujetLibre: 'Un mensaje de Rewayah Academy',
  locale: 'es-ES',
}
export const PRECISIONS_ES: Precisions = {
  locale: 'es-ES',
  a: 'a las',
  classe: (n) => `Clase: «${n}».`,
  eleves: (n, plusieurs) => plusieurs ? `Alumnos: ${n}.` : `Alumno: ${n}.`,
  premiere: (q) => `Primera sesión: el ${q}.`,
}

/// H27-BIS (19/12/2026) : pourquoi une seance est annulee (`avecMotifAnnulation`), les phrases de l'application.
export const MOTIF_ANNULATION_ES: MotsMotifAnnulation = {
  accesSuspenduEnseignant: 'Ningún alumno podía entrar (acceso suspendido): ni sustitución ni aplazamiento.',
  accesSuspenduFamille: 'El acceso a las clases estaba suspendido: ni sustitución ni aplazamiento.',
  aucunEleve: 'No había ningún alumno inscrito: ni sustitución ni aplazamiento.',
  classeFermee: 'La clase está cerrada.',
  classeFermeeAvec: (m) => `La clase está cerrada: «${m}».`,
  coursArrete: 'Las clases individuales han terminado.',
  coursArreteAvec: (m) => `Las clases individuales han terminado: «${m}».`,
  libre: (m) => `Motivo: «${m}».`,
  suite: 'El motivo completo está en la aplicación.',
  lireLaSuite: 'Leer más',
}

const avis = avisDans(PAROLE)

// H19-D (S1-3, 18/12/2026) : « Accepter et placer » ; voir `admissionPlacee` (outils.ts).
export const ADMISSION_PLACEE_ES: MotsAdmissionPlacee = {
  phrase: 'La dirección ha aceptado su solicitud. Su espacio está abierto.',
  rejoint: (prenom, classe) => prenom === null
    ? (classe ? `Usted se une a la clase «${classe}».` : 'Usted se une a su clase.')
    : (classe ? `${prenom} se une a la clase «${classe}».` : `${prenom} se une a su clase.`),
  sansEnseignant: 'Falta asignarle su docente; se le avisará.',
  aPlacer: (noms, soi) => `${noms === null ? 'Para sus propias clases' : soi ? `Para usted y para ${noms}` : `Para ${noms}`}, elija un horario en la aplicación, entre los que están abiertos; le avisaremos en cuanto una clase esté lista.`,
  paiement: 'El primer pago se hace al principio, antes de la primera clase.',
  voirClasse: 'Ver la clase',
  voirClasses: 'Ver las clases',
  choisir: 'Elegir un horario',
}

const RAISON: Record<string, string> = {
  compte: 'Recibe este correo electrónico porque concierne a su cuenta de Rewayah Academy.',
  inscription: 'Recibe este correo electrónico porque concierne a una solicitud hecha en Rewayah Academy.',
  classes: 'Recibe este correo electrónico porque concierne a una clase que usted sigue o imparte.',
  facturation: 'Recibe este correo electrónico porque concierne a la facturación de su hogar.',
  recrutement: 'Recibe este correo electrónico porque está en contacto con nuestro equipo de selección.',
  direction: 'Recibe este correo electrónico de la dirección de Rewayah Academy.',
  nouvelles: 'Recibe este correo electrónico porque sigue las novedades de Rewayah Academy.',
}

export const MOTS_CHANGEMENT_HEURE_ES: MotsChangementHeure = {
  locale: 'es-ES',
  un: (date, jour, avant, apres, foyer) => `A partir del ${date}, ${foyer ? 'la clase del grupo' : 'su clase'} del ${jour} pasa de las ${avant} a las ${apres}.`,
  plusieurs: (date, liste, foyer) => `A partir del ${date}, cambia la hora de ${foyer ? 'las clases del grupo' : 'sus clases'}: ${liste}.`,
  ligne: (jour, avant, apres) => `el ${jour}, de las ${avant} a las ${apres}`,
  unJour: (date, ja, avant, jb, apres, foyer) => `A partir del ${date}, ${foyer ? 'la clase del grupo' : 'su clase'} pasa del ${ja} a las ${avant} al ${jb} a las ${apres}.`,
  ligneJour: (ja, avant, jb, apres) => `del ${ja} a las ${avant} al ${jb} a las ${apres}`,
  mecque: 'La clase mantiene la misma hora en La Meca: lo que cambia es la hora de su ciudad.',
  separateur: '; ',
}

/// Avis a la direction : une classe que la tache de nuit refuse de convertir
/// (HORLOGE-ET-LIEU, I5). Cause fermee, jamais le texte SQL ni un identifiant.
export const MOTS_CONVERSION_REFUSEE_ES: MotsConversionRefusee = {
  sujet: 'Una clase no pudo pasar a la hora de La Meca',
  phrase: (classe, cause) => {
    const raison = { proche: 'un cambio de hora está a menos de 28 días', demi_heure: 'una de sus franjas no tiene hora en punto en La Meca', autre: 'una comprobación falló, consulte la clase' }[cause]
    return classe ? `La clase ${classe} no pudo pasar a la hora de La Meca: ${raison}. Ningún horario ha cambiado; se volverá a intentar esta noche.` : 'Una clase no pudo pasar a la hora de La Meca. Ningún horario ha cambiado; se volverá a intentar esta noche.'
  },
  bouton: 'Ver el horario',
}

/// La phrase courte d'un refus d'admission (meme sens que REFUS_ADMISSION_FR ; la famille ne voit jamais le motif interne).
const REFUS_ADMISSION: Record<string, string> = {
  refus_general: 'No podemos dar curso a su solicitud por el momento.',
  refus_niveau: 'No podemos dar curso a su solicitud: el nivel solicitado aún no se ofrece.',
  refus_besoins: 'No podemos dar curso a su solicitud: nuestras clases aún no responden a lo que busca.',
  refus_sans_reponse: 'No podemos dar curso a su solicitud: no hemos recibido respuesta a nuestro último mensaje.',
}

/// H4-BIS (18/12/2026) : la phrase courte d'un refus ou d'une pause d'un candidat enseignant, d'apres le modele
/// du geste ; les memes phrases que l'ecran du candidat (`recrutement.portail.modeles`).
const DECISION_CANDIDAT_ES: Record<string, string> = {
  refus_general: 'Tras estudiarla, la academia no da curso a su candidatura por el momento.',
  refus_niveau: 'La academia no da curso a su candidatura por el momento: no se alcanza el nivel requerido.',
  refus_besoins: 'La academia no da curso a su candidatura por el momento: hoy no necesita este perfil.',
  refus_sans_reponse: 'La academia no da curso a su candidatura: no ha recibido respuesta a su último mensaje.',
  pause_attente_besoin: 'La academia deja su candidatura a un lado: hoy no necesita este perfil.',
  pause_attente_informations: 'La academia espera una información de su parte para continuar. Escríbale desde la pestaña «Messages» de la aplicación.',
  pause_demande_candidat: 'Su candidatura está en pausa, a petición suya.',
  pause_general: 'La academia ha puesto su candidatura en pausa.',
}

const MODELES: Record<string, Fabrique> = {
  // COURRIELS-COMPLETS (11/12/2026) : les avis du quotidien (modeles_quotidien.ts), ecrits a la main.
  ...quotidien('es', avis),
  // DIR-3 (19/12/2026) : le resume quotidien de la direction (`modeles_resume_direction.ts`).
  ...resumeDirection('es', PAROLE),
  demande_recue: (d) => avis(d, 'Hemos recibido su solicitud', 'Hemos recibido su solicitud',
    'Hemos recibido su solicitud de horario. La dirección la estudia y le responde en la aplicación.',
    'Seguir mi solicitud', '/tuteur/demandes'),
  demande_presentation: (d) => avis(d, 'Se ha recibido una solicitud de presentación', 'Solicitud de presentación recibida',
    'Se ha recibido una solicitud de presentación. Le espera en la aplicación.',
    'Abrir la solicitud', '/tuteur/demandes'),
  classe_validee: (d) => d.format === 'individuel'
    ? avis(d, 'Sus clases individuales están listas', 'Sus clases individuales están listas',
      'Ya hay docente: sus clases individuales están listas. Su nombre y el horario están en la aplicación.',
      'Ver las clases', '/tuteur/demandes')
    : avis(d, 'Su clase está lista', 'Su clase está lista',
    'La clase correspondiente a su solicitud está lista. Se le avisará en cada nueva etapa.',
    'Ver la clase', '/tuteur/demandes'),
  // SUIVI-ATTENTE (12/11/2026) : courriel de l'enseignant a l'affectation.
  enseignant_affecte: (d) => {
    if (d.portee === 'classe') {
      const P = PRECISIONS_ES
      const n = Number(d.eleves_n)
      const tranche = d.public === 'adulte' ? 'adultos' : d.public === 'enfant' ? 'niños' : ''
      const eleves = Number.isInteger(n) && n > 0 ? `Alumnos: ${n}${tranche ? ` (${tranche})` : ''}.` : ''
      const q = quandSeance(d, P.locale, P.a)
      const detail = [typeof d.classe === 'string' && d.classe ? P.classe(d.classe) : '', eleves, q ? `Primera clase: ${q}.` : ''].filter(Boolean).join(' ')
      return avis(d, 'Se le confía una clase', 'Se le confía una clase',
        avec('Se le confía una clase.', detail)
          + ' Preséntese a las familias desde la aplicación: ya hay un mensaje redactado y puede modificarlo.',
        'Presentarme', '/enseignant/classes')
    }
    return avis(d, 'Se ha asignado un docente a la clase', 'Su clase ya tiene docente',
    'Se ha asignado un docente a la clase. Encontrará su nombre y los horarios en la aplicación.',
    'Ver la clase', '/tuteur/demandes')
  },
  // SUIVI-ATTENTE (12/11/2026): «Todo está listo» (etapa 5), a la familia o al alumno
  // adulto, nunca a un niño.
  // CY-S1 (01/12/2026) : la veille du premier cours, le second et dernier courriel de la famille sur le parcours
  // d'une demande (directeur : l'affectation et le debut des cours).
  premier_cours_demain: (d) => {
    const P = PRECISIONS_ES
    if (d.portee === 'soi') {
      return avis(d, 'Su primera clase es mañana', 'Su primera clase es mañana',
        avec('Es mañana: su primera clase.', precisions(d, P, { premiere: true })) + ' Recuerde conectarse unos minutos antes desde la aplicación.',
        d.format === 'individuel' ? 'Ver mis clases' : 'Ver mi clase', '/eleve')
    }
    return avis(d, 'La primera clase es mañana', 'La primera clase es mañana',
      avec('Es mañana: la primera clase.', precisions(d, P, { premiere: true })) + ' Recuerde conectarse unos minutos antes desde la aplicación.',
      d.format === 'individuel' ? 'Ver las clases' : 'Ver la clase', '/tuteur')
  },
  // RAPPEL-COURS (02/01/2027) : une heure avant chaque cours, a qui le telephone ne recoit pas.
  rappel_cours: (d) => {
    const P = PRECISIONS_ES
    const q = quandLocal(d, 'debut_local', P.locale, P.a)
    if (d.portee === 'sans_eleve') {
      return avis(d, 'No hay clase: no se espera a ningún alumno', 'No hay clase: no se espera a ningún alumno',
        avec(`No se espera a ningún alumno en su clase${q ? ` (${q})` : ''}: no hace falta que venga.`, precisions(d, P, { eleves: false })) + ' Si eso cambia antes de la hora, recibirá un recordatorio.', 'Abrir la aplicación', '/enseignant/journee')
    }
    const foyer = d.portee === 'foyer'
    return avis(d, foyer ? 'Una clase empieza pronto' : 'Su clase empieza pronto', foyer ? 'Una clase empieza pronto' : 'Su clase empieza pronto',
      avec(foyer ? `Le recordamos la clase de su familia${q ? `: ${q}` : ''}.` : `Le recordamos su clase${q ? `: ${q}` : ''}.`, precisions(d, P, { eleves: foyer })) + ' Entre unos minutos antes desde la aplicación.',
      'Abrir la aplicación', foyer ? '/tuteur' : d.portee === 'soi' ? '/eleve' : '/enseignant/journee')
  },
  tout_est_pret: (d) => {
    const P = PRECISIONS_ES
    // Un cours individuel n'a pas de nom de classe a dire.
    const seul = d.format === 'individuel'
    const dit = precisions(seul ? { ...d, classe: undefined } : d, P, { premiere: true })
    if (d.portee === 'soi') {
      return avis(d, 'Todo está listo para su primera clase', 'Todo está listo',
        avec(seul
          ? 'Todo está listo: sus clases individuales, su docente y su horario están confirmados.'
          : 'Todo está listo: su clase, su docente y su horario están confirmados.', dit)
          + ' Puede seguirlo en la aplicación.',
        'Ver el seguimiento', '/eleve')
    }
    return avis(d, 'Todo está listo para la primera clase', 'Todo está listo',
      avec(seul
          ? 'Todo está listo: las clases individuales, el docente y el horario están confirmados.'
          : 'Todo está listo: la clase, el docente y el horario están confirmados.', dit)
        + ' Puede seguirlo en la aplicación.',
      'Ver el seguimiento', '/tuteur/demandes')
  },
  demande_close: (d) => avis(d, 'Su solicitud ha sido cerrada', 'Su solicitud ha sido cerrada',
    'Su solicitud de horario ha sido cerrada. La respuesta de la dirección está en la aplicación.',
    'Leer la respuesta', '/tuteur/demandes'),
  classe_changee: (d) => {
    // 02/01/2027 : l'horaire change aussi ; la nouvelle classe et le prochain cours se disent.
    if (d.horaire_change === true) {
      const soi = d.portee === 'soi'
      return avis(d, 'Nueva clase y nuevo horario', 'Nueva clase y nuevo horario',
        avec(soi ? 'Usted pasa a otra clase, con un horario distinto.' : 'Un alumno de su hogar pasa a otra clase, con un horario distinto.', precisions(d, PRECISIONS_ES, { premiere: true })) + ' Todo el nuevo horario está en la aplicación.',
        'Ver la nueva clase', soi ? '/eleve' : '/tuteur')
    }
    return avis(d, 'Cambio de clase, mismo horario', 'Cambio de clase',
    'Un alumno de su hogar se ha unido a otra clase, en el mismo horario.',
    'Ver el detalle', '/tuteur/demandes')
  },
  // Ficha del 27/10/2026, línea 15: los nueve eventos de clases y sesiones.
  // COURRIELS-UX (UX-026, FN-108) : la classe, l'enfant, la premiere seance et son fuseau.
  classe_creee: (d) => {
    if (d.portee === 'classe') {
      return avis(d, 'Se crea una clase', 'Se crea una clase',
        avec('Se acaba de crear una clase.', precisions(d, PRECISIONS_ES, { eleves: false, premiere: true })) + ' Sus alumnos y su horario están en la aplicación.',
        'Ver mis clases', '/enseignant/classes')
    }
    return avis(d, 'Su clase está creada', 'Su clase está creada',
      avec(d.portee === 'foyer' ? 'Se crea una clase para su hogar.' : 'Su clase está creada.', precisions(d, PRECISIONS_ES, { premiere: true })) + ' Su profesor y todo su horario están en la aplicación.',
      'Ver el horario', '/tuteur')
  },
  enseignant_change: (d) => avis(d, 'El profesor de la clase cambia', 'El profesor de la clase cambia',
    'Otro profesor toma la clase, en el mismo horario. Su nombre está en la aplicación.',
    'Ver la clase', '/tuteur'),
  eleve_inscrit: (d) => {
    if (d.portee === 'foyer') {
      return avis(d, 'Una inscripción en una clase', 'Una inscripción en una clase',
        avec('Un alumno de su hogar se une a una clase.', precisions(d, PRECISIONS_ES, { premiere: true })) + ' Su profesor y todo su horario están en la aplicación.',
        'Ver la clase', '/tuteur')
    }
    if (d.portee === 'soi') {
      return avis(d, 'Se une a una clase', 'Se une a una clase',
        avec('Usted se une a una clase.', precisions(d, PRECISIONS_ES, { premiere: true })) + ' Su profesor y todo su horario están en la aplicación.',
        'Ver mi clase', '/eleve')
    }
    return avis(d, 'Un alumno se une a su clase', 'Un alumno se une a su clase',
      avec('Un alumno se une a su clase.', precisions(d, PRECISIONS_ES, { eleves: false })) + ' Su ficha está en la aplicación.',
      'Ver mis clases', '/enseignant/classes')
  },
  eleve_retire: (d) => avis(d, 'Un alumno deja su clase', 'Un alumno deja su clase',
    'Un alumno deja su clase. La lista actualizada está en la aplicación.',
    'Ver mis clases', '/enseignant/classes'),
  creneau_change: (d) => {
    // I5 (13/11/2026) : l'avis de la direction n'est pas celui d'une famille.
    const cause = causeConversionRefusee(d)
    if (cause) {
      return avis(d, MOTS_CONVERSION_REFUSEE_ES.sujet, MOTS_CONVERSION_REFUSEE_ES.sujet,
        MOTS_CONVERSION_REFUSEE_ES.phrase(nomClasse(d), cause), MOTS_CONVERSION_REFUSEE_ES.bouton,
        '/admin/operations/planning')
    }
    const annonce = phraseChangementHeure(d, MOTS_CHANGEMENT_HEURE_ES)
    if (annonce) {
      return avis(d, 'La hora de su clase cambia', 'La hora de su clase cambia', annonce,
        'Ver mi horario', '/tuteur')
    }
    if (d.format === 'individuel') {
      return avis(d, 'El horario de las clases individuales cambia', 'El horario de las clases individuales cambia',
        'El horario de las clases individuales cambia. El nuevo horario está en la aplicación.',
        'Ver el nuevo horario', '/tuteur')
    }
    return avis(d, 'El horario de la clase cambia', 'El horario de la clase cambia',
      'El horario de la clase cambia. El nuevo horario está en la aplicación.',
      'Ver el nuevo horario', '/tuteur')
  },
  seance_annulee: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    return avecMotifAnnulation(avis(d, 'Una sesión está anulada', 'Una sesión está anulada',
      avec(quand ? `La sesión del ${quand} está anulada.` : d.format === 'individuel' ? 'Una sesión está anulada.' : 'Una sesión de la clase está anulada.', precisions(d, PRECISIONS_ES)),
      'Ver la planificación', '/tuteur'), d, MOTIF_ANNULATION_ES, '/tuteur')
  },
  seance_deplacee: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    return avis(d, 'Una sesión se traslada', 'Una sesión se traslada',
      quand ? `Una sesión se traslada al ${quand}.` : 'Una sesión se traslada. El nuevo horario está en la aplicación.',
      'Ver el nuevo horario', '/tuteur')
  },
  enseignante_absente: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    return avis(d, 'El profesor está ausente en una sesión', 'El profesor está ausente en una sesión',
      (quand ? `El profesor está ausente en la sesión del ${quand}.` : 'El profesor está ausente en una sesión.')
        + ' La dirección le mantiene informado.',
      'Ver la planificación', '/tuteur')
  },
  // A3 (31/10/2026) : le titulaire n’est pas entré dans la salle.
  remplacement_avertissement: (d) => avis(d, 'No está en la sala', 'No está en la sala',
    (typeof d.minutes === 'string' ? `Entre en los próximos ${d.minutes} minutos` : 'Entre cuanto antes') + ': pasado ese plazo, si un profesor se ha ofrecido para sustituirle, pierde el acceso a la sesión de hoy.',
    'Ver mi jornada', '/enseignant/journee'),
  remplacement_pre_alerte: (d) => avis(d, 'Se prepara un reemplazo', 'Se prepara un reemplazo',
    'Un profesor todavía no está en su sala. Indique que está listo en Reemplazos.',
    'Ver los reemplazos', '/enseignant/journee/remplacements'),
  remplacement_inutile: (d) => avis(d, 'El reemplazo ya no es necesario', 'El reemplazo ya no es necesario',
    'El profesor ha llegado. Gracias por estar listo.',
    'Ver los reemplazos', '/enseignant/journee/remplacements'),
  titulaire_en_retard: (d) => avis(d, 'El profesor titular no está en la sala', 'El profesor titular no está en la sala',
    d.portee === 'direction' ? 'Un profesor titular no está en su sala. Se busca un reemplazo.' : 'La academia busca un reemplazo: quédense en la sala.',
    'Abrir la aplicación', '/tuteur'),
  // A3-bis (02/11/2026).
  // SNT (03/11/2026).
  seance_reportee: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    return avis(d, 'Una sesión se aplaza', 'Una sesión se aplaza',
      (quand ? `La sesión del ${quand} no tuvo lugar: se aplaza.` : 'Una sesión no tuvo lugar: se aplaza.')
        + ' La nueva fecha se indicará en la aplicación.',
      'Ver la planificación', '/tuteur')
  },
  seance_reportee_fixee: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    return avis(d, 'La sesión aplazada tiene nueva fecha', 'La sesión aplazada tiene nueva fecha',
      avec(quand ? `La sesión aplazada tendrá lugar el ${quand}.` : 'La sesión aplazada tiene nueva fecha: está en la aplicación.',
        precisions(d, PRECISIONS_ES)),
      'Ver la planificación', '/tuteur')
  },
  seance_reportee_direction: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    const classe = typeof d.classe === 'string' ? ` de la clase ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Profesor de la clase: ${d.enseignant}.` : ''
    const delai = typeof d.minutes === 'string' ? ` en ${d.minutes} minutos` : ''
    return avis(d, 'Sesión aplazada: fije la nueva fecha', 'Sesión aplazada: fije la nueva fecha',
      `Ningún profesor entró en la sala${classe}${quand ? `, sesión del ${quand}` : ''}${delai}: la sesión se aplaza.${ens} Fije la nueva fecha en el calendario.`,
      'Ver el calendario', '/admin/operations/planning')
  },
  // ALERTES-SERVEUR (11/12/2026) : a la direction, poses par le serveur.
  paie_versement_manquant: (d) => {
    const n = typeof d.nombre === 'number' && d.nombre > 1 ? d.nombre : 1
    return avis(d, 'Una transferencia de pago aún no está anotada', 'Transferencia de pago por anotar',
      (n > 1 ? `No hay ninguna transferencia anotada para ${n} profesores por el pago del mes pasado.` : 'Una transferencia de pago del mes pasado aún no está anotada.')
        + ' El pago se envía a más tardar el día 5.',
      'Anotar una transferencia', '/admin/finance/paiements')
  },
  remboursement_du: (d) => avis(d, 'Un primer mes pagado debe reembolsarse', 'Reembolso por confirmar',
    d.motif === 'delai_depasse'
      ? 'No se encontró ninguna clase a tiempo para una solicitud de horario: el primer mes pagado debe reembolsarse.'
      : 'Un primer mes pagado para una solicitud de horario debe reembolsarse.',
    'Confirmar el reembolso', '/admin/finance/paiements'),
  remplacement_personne_en_salle: (d) => {
    const quand = quandSeance(d, 'es-ES', 'a las')
    const classe = typeof d.classe === 'string' ? ` de la clase ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Profesor de la clase: ${d.enseignant}.` : ''
    return avis(d, 'No hay nadie en la sala', 'No hay nadie en la sala',
      `Ni el profesor ni un sustituto ha entrado en la sala${classe}${quand ? `, sesión del ${quand}` : ''}.${ens} Busque un sustituto o avise a las familias.`,
      'Ver el calendario', '/admin/operations/planning')
  },
  remplacant_arrive: (d) => avis(d, 'Llega un profesor de reemplazo', 'Llega un profesor de reemplazo',
    'Llega un profesor de reemplazo: quédense en la sala.',
    'Abrir la aplicación', '/tuteur'),
  classe_supprimee: (d) => avis(d, 'La clase está cerrada', 'La clase está cerrada',
    avec('La clase está cerrada.', precisions(d, PRECISIONS_ES)) + ' La dirección se pone en contacto con usted para lo que sigue.',
    'Abrir la aplicación', '/tuteur'),
  // H23 (18/12/2026) : el día y la hora de la sesión en la hora del docente (ver modeles_fr.ts).
  remplacement_propose: (d) => {
    const quand = quandSeance(d, PRECISIONS_ES.locale, PRECISIONS_ES.a)
    return avis(d, 'Se le propone una sustitución', 'Se le propone una sustitución',
      (quand ? `Se le propone la sustitución de una sesión el ${quand}.` : 'Se le propone la sustitución de una sesión.')
        + ' Responda en la aplicación para que la sesión quede cubierta.',
      'Ver la sustitución', '/enseignant/journee/remplacements')
  },
  // H17 (18/12/2026) : la frase propia del sustituto (ver modeles_fr.ts).
  remplacement_pris: (d) => d.portee === 'remplacant_maintenant'
    ? avis(d, 'Se le confía la sesión', 'Se le confía la sesión',
      'Se le confía la sesión como sustituto: entre en la sala ahora, la sesión ya ha empezado.',
      'Ver mi jornada', '/enseignant/journee')
    : d.portee === 'remplacant'
      ? avis(d, 'Se le confía una sesión', 'Se le confía una sesión',
        (quandSeance(d, PRECISIONS_ES.locale, PRECISIONS_ES.a)
          ? `Se le confía una sesión como sustituto, el ${quandSeance(d, PRECISIONS_ES.locale, PRECISIONS_ES.a)}.`
          : 'Se le confía una sesión como sustituto.') + ' La encontrará en su jornada.',
        'Ver mi jornada', '/enseignant/journee')
      : avis(d, 'La sustitución ha sido asignada', 'La sustitución ha sido asignada',
        'La sustitución ha sido asignada.',
        'Ver mi jornada', '/enseignant/journee/remplacements'),
  controle_mission_attribuee: (d) => avis(d, 'Se le ha asignado una misión de control', 'Nueva misión de control',
    'Se le ha asignado una misión de control.', 'Abrir la misión', '/controleur'),
  controle_mission_non_controlee: (d) => avis(d, 'Una misión se ha quedado sin verificar', 'Misión sin verificar',
    'Una misión de control se ha quedado sin verificar.', 'Ver los sorteos', '/admin/securite-audit/tirages'),
  paiement_relance: (d) => {
    if (d.premier === true) {
      const dias = typeof d.remboursement_jours === 'number' && d.remboursement_jours > 0 ? `${d.remboursement_jours} días` : 'días'
      const x = placementAPayer(d, 'es-ES', 'a las')
      if (x) {
        const quoi = x.individuel ? 'clases individuales' : 'clase'
        const qui = x.prenom === null ? `Ya tienen ${quoi}` : `${x.prenom} ya tiene ${quoi}`
        const fin = x.limite === null ? '' : x.attend ? ` Plazo de pago: ${x.limite}.`
          : ` Plazo de pago: ${x.limite}; después, la entrada a clase se cierra hasta recibir el pago.`
        return avis(d, `${qui}: quedan ${x.montant} por pagar`, qui,
          `${qui}${x.classe ? ` en «${x.classe}»` : ''}: ${x.creneaux}. Paguen ${x.montant} para confirmar la plaza y entrar en clase.${fin} Pueden cancelar dentro de los ${dias} siguientes a su primer pago: reembolsamos lo que no se haya seguido.`,
          `Pagar ${x.montant}`, '/tuteur/foyer/recharge')
      }
      return avis(d, 'Último paso: pagar para reservar la plaza', 'Último paso: pagar',
        `Sus clases están listas. Recibimos muchas cuentas falsas, spam y estafas, y no podemos guardar una plaza en una clase para una cuenta creada por curiosidad. Pagar antes de la primera clase nos muestra que van en serio. Pueden cancelar dentro de los ${dias} siguientes a su primer pago: reembolsamos lo que no se haya seguido.`,
        'Pagar', '/tuteur/foyer/recharge')
    }
    const j = typeof d.jours_avant === 'number' ? d.jours_avant : null
    const quand = j === null ? 'pronto' : j === 0 ? 'hoy' : j === 1 ? 'mañana' : `dentro de ${j} días`
    return avis(d, `Un pago vence ${quand}`, 'Un pago está por vencer',
      `El pago del mes vence ${quand}. Se realiza en la aplicación, en la sección Pagos, para que las clases continúen sin interrupción.`,
      'Realizar el pago', '/tuteur/foyer/recharge')
  },
  // S2b : un mois rembourse n'est pas un paiement oublie.
  acces_suspendu_paiement: (d) => d.cause === 'remboursement' ? avis(d, 'Su mes está reembolsado', 'Su mes está reembolsado',
    'Su mes está reembolsado: el acceso a la clase queda suspendido. Para retomar las clases, pague un nuevo mes.',
    'Abrir Pagos', '/tuteur/compte/paiements') : avis(d, 'Un acceso está suspendido', 'Un acceso está suspendido',
    'No se ha recibido el pago del mes: el acceso a la clase está suspendido. Se restablece en cuanto se recibe el pago.',
    'Realizar el pago', '/tuteur/foyer/recharge'),
  acces_retabli_paiement: (d) => avis(d, 'El acceso se ha restablecido', 'El acceso se ha restablecido',
    'Se ha recibido el pago: el acceso a la clase se ha restablecido.', 'Abrir la aplicación', '/tuteur/foyer/recharge'),
  // PAIEMENT A VERIFIER (25/12/2026) : la somme recue n'est pas celle demandee ; puis la verification est terminee.
  paiement_a_verifier: (d) => avis(d, 'Estamos comprobando su pago', 'Estamos comprobando su pago',
    'El importe recibido no es el que correspondía. No pague otra vez: la dirección lo está comprobando y le avisará.',
    'Abrir la aplicación', '/tuteur/foyer/recharge'),
  paiement_verifie: (d) => {
    const s = soldeVerifie(d, PAROLE.locale)
    const suite = s === null ? 'Consulte en la aplicación si queda algo por pagar.'
      : s.reste === null && s.frais === null ? 'No queda nada por pagar para los alumnos de este pago.'
      : [s.reste === null ? null : s.date === null ? `Quedan ${s.reste} por pagar.`
          : `Quedan ${s.reste} por pagar, a más tardar el ${s.date}. Pasado ese día, el acceso a las clases se suspende hasta que se pague.`,
        s.frais === null ? null : `La familia debe además ${s.frais}.`].filter((x) => x !== null).join(' ')
    return avis(d, 'Su pago ya está comprobado', 'Su pago ya está comprobado',
      `La dirección ha comprobado su pago. ${suite}`,
      'Abrir la aplicación', '/tuteur/foyer/recharge')
  },
  paiement_recu: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Se ha recibido el pago', 'Se ha recibido el pago',
      m === null ? 'Se ha recibido el pago. El saldo está al día en la aplicación.'
        : `Se ha recibido el pago de ${m}. El saldo está al día en la aplicación.`,
      'Abrir la aplicación', '/tuteur/foyer/recharge')
  },
  // FN-115b (02/11/2026) : remboursement et contestation d'un paiement.
  remboursement_effectue: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Se ha hecho un reembolso', 'Se ha hecho un reembolso',
      m === null ? 'Se ha hecho un reembolso al medio de pago utilizado. El saldo está al día en la aplicación.'
        : `Se ha hecho un reembolso de ${m} al medio de pago utilizado. El saldo está al día en la aplicación.`,
      'Abrir la aplicación', '/tuteur/compte/paiements')
  },
  litige_ouvert: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Un pago está impugnado ante el banco', 'Un pago está impugnado',
      m === null ? 'Un pago está impugnado ante el banco. Durante la revisión, los alumnos afectados no tienen acceso a las sesiones. Sus libros siguen abiertos. Si es un error, escríbanos.'
        : `Un pago de ${m} está impugnado ante el banco. Durante la revisión, los alumnos afectados no tienen acceso a las sesiones. Sus libros siguen abiertos. Si es un error, escríbanos.`,
      'Abrir la aplicación', '/tuteur/compte/paiements')
  },
  litige_clos: (d) => {
    const f = montantLisible({ montant_mineur: d.frais_mineur, devise: d.devise }, PAROLE.locale)
    return avis(d, 'La impugnación está cerrada', 'La impugnación está cerrada',
      d.issue === 'gagne' && d.a_verifier === true ? 'El banco dio la razón a la academia: hemos recuperado el dinero de este pago y el acceso a las clases vuelve a estar abierto.'
        : d.issue === 'gagne' ? 'El banco dio la razón a la academia: el pago se restablece y el acceso vuelve en cuanto el mes vuelva a estar pagado.'
        : f === null ? 'El banco le dio la razón: el pago se trata como un reembolso total. Los gastos de la impugnación se añaden al saldo de la familia.'
        : `El banco le dio la razón: el pago se trata como un reembolso total. Los gastos de la impugnación (${f}) se añaden al saldo de la familia.`,
      'Abrir la aplicación', '/tuteur/compte/paiements')
  },
  invitation_foyer: (d) => {
    const qui = typeof d.invite_par === 'string' && d.invite_par.trim() ? d.invite_par.trim() : 'Un miembro de su familia'
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const lien = `${APP}/#/connexion${code ? `?mode=creer&foyer=1&code=${code}` : ''}`
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    return {
      sujet: `${qui} le invita a unirse a su hogar en Rewayah Academy`,
      apercu: `${qui} le invita a seguir juntos las clases de la familia.`,
      titre: 'Tiene una invitación a un hogar',
      blocs: [
        { type: 'texte', texte: PAROLE.salutSeul },
        { type: 'texte', texte: `${qui} le invita a unirse a su hogar en Rewayah Academy, para seguir juntos las clases de la familia.` },
        ...(code
          ? [{ type: 'texte', texte: 'Cree su cuenta con esta dirección de correo electrónico, o inicie sesión si ya tiene una. Su código de invitación:' } as const, { type: 'code', code } as const]
          : [{ type: 'texte', texte: 'Inicie sesión con esta dirección de correo electrónico: la invitación le espera en la aplicación.' } as const]),
        { type: 'bouton', libelle: 'Abrir la invitación', href: lien },
        ...(code ? [{ type: 'texte', texte: 'El código solo sirve con esta dirección, y una sola vez.' } as const] : []),
        { type: 'note', texte: (fin ? `La invitación es válida hasta el ${fin}. ` : '') + 'Si no conoce a esta persona, ignore este mensaje.' },
      ],
    }
  },
  lien_inscription: (d) => {
    const quand = dateLongue(d.date_reponse, PAROLE.locale)
    // PE-A1 (20/11/2026) : le nom du formulaire est ecrit en francais ; il n'est pas cite ici.
    const formulaire = nomFormulaireDans(d, null)
    const nom = formulaire ? ` «${formulaire}»` : ''
    const rappel = `${quand ? `El ${quand} respondió` : 'Respondió'} a nuestro formulario${nom}.`
    return {
      sujet: 'Su candidatura a Rewayah Academy: cree su cuenta',
      apercu: rappel,
      titre: 'Su candidatura continúa en la aplicación',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: rappel },
        { type: 'texte', texte: 'Este formulario servía para presentar su candidatura para enseñar el Corán en Rewayah Academy, en clases reducidas y por videollamada.' },
        { type: 'texte', texte: 'Las candidaturas se hacen ahora en la aplicación de Rewayah Academy, y sus respuestas ya están allí. Cree su cuenta con la misma dirección de correo electrónico que en el formulario: su candidatura se encontrará allí por sí sola.' },
        { type: 'bouton', libelle: 'Crear mi cuenta', href: `${APP}/#/connexion?mode=creer&candidature=1${codeCandidat(d)}` },
        { type: 'texte', texte: 'Nada que pagar: presentar la candidatura y crear la cuenta son gratuitos. Ningún candidato paga, en ninguna etapa, y la academia nunca le pedirá dinero.' },
        { type: 'note', texte: 'Nunca le pediremos una contraseña ni un pago por mensaje. El enlace lleva a nuestra dirección oficial, app.rewayahacademy.com. Si no ha rellenado este formulario, ignore este mensaje.' },
      ],
    }
  },
  // C4 CANDIDATS (03/12/2026) : l'accuse de reception d'une candidature d'enseignant ; meme sens que le francais.
  candidature_recue: (d) => ({
    sujet: 'Hemos recibido su candidatura',
    apercu: 'Gracias. La dirección va a leer su expediente.',
    titre: 'Hemos recibido su candidatura',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'Hemos recibido su candidatura para enseñar el Corán en Rewayah Academy. Gracias por su confianza.' },
      { type: 'texte', texte: 'La dirección lee cada expediente, uno por uno. Su candidatura aún no está aceptada: no podemos darle un plazo, porque depende del número de expedientes y de las clases que abrimos.' },
      { type: 'texte', texte: 'Lo que sigue:\n1. La dirección examina su expediente.\n2. Si su expediente es aceptado, recibirá un correo. La academia solo llama a la entrevista por videollamada, «Conozcámonos», a las personas que necesita; entonces elegirá su momento en la aplicación.\n3. Puede seguir su candidatura en todo momento en la aplicación, pestaña «Dossier».' },
      { type: 'texte', texte: 'Mientras tanto, lea la guía del docente: el pago, las horas, la espera de una clase y nuestras normas. Responde a la mayoría de las preguntas.' },
      { type: 'bouton', libelle: GUIDE_ES.libelle, href: GUIDE },
      { type: 'texte', texte: '¿Una pregunta o una dificultad? Escriba a la dirección desde la pestaña «Messages» de la aplicación.' },
      { type: 'texte', texte: 'No hay nada que pagar, en ninguna etapa.' },
      { type: 'note', texte: 'La guía se abre en la aplicación, una vez que haya iniciado sesión con esta dirección.' },
    ],
  }),
  // COURRIELS-SANS-GOOGLE (directeur, 11/12/2026) : les 22 modeles qui manquaient en espagnol (ils partaient en anglais
  // depuis R-09, traduits du francais avant). Ecrits a la main, memes liens, memes variables, memes blocs que
  // modeles_en.ts et modeles_fr.ts (`modeles_parite_test.ts`).
  // H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le dossier est accepte ; sans moment
  // d'entretien vraiment ouvert, le resume de la verite (deux phrases, sans promesse ni delai) et « Lire la suite »,
  // qui ouvre la candidature ou le texte entier se lit ; avec un moment ouvert, l'invitation a le choisir.
  retenu_entretien: (d) => d.creneauxOuverts === true
    ? avis(d, 'Su expediente ha sido aceptado', 'Su expediente ha sido aceptado',
      'La dirección ha aceptado su expediente y hay un horario de entrevista por videollamada abierto para usted. Elíjalo en la aplicación: cada horario es para la primera persona que lo elige.',
      'Elegir mi horario', '/attente/entretien')
    : avis(d, 'Su expediente ha sido aceptado', 'Su expediente ha sido aceptado',
      'Un expediente aceptado no es una convocatoria automática a la entrevista: la academia solo llama a una persona cuando la necesita. Siga con sus ocupaciones.',
      'Leer más', '/attente'),
  // H4-BIS (18/12/2026, Q7 et Q8 du directeur) : refus et pause d'un candidat enseignant, une phrase courte choisie
  // d'apres le modele du geste (jamais le motif interne), la meme que l'ecran (`recrutement.portail.modeles`).
  candidature_refusee: (d) => avis(d, 'Sobre su candidatura', 'Su candidatura',
    DECISION_CANDIDAT_ES[String(d.modele ?? '')] ?? DECISION_CANDIDAT_ES.refus_general,
    'Ver mi candidatura', '/attente'),
  candidature_en_pause: (d) => avis(d, 'Su candidatura está en pausa', 'Su candidatura está en pausa',
    DECISION_CANDIDAT_ES[String(d.modele ?? '')] ?? DECISION_CANDIDAT_ES.pause_general,
    'Ver mi candidatura', '/attente'),
  admission_acceptee: (d) => {
    // H19-D (S1-3) : des eleves places dans le meme geste : le courriel dit leurs classes.
    const placee = admissionPlacee(d, ADMISSION_PLACEE_ES, PRECISIONS_ES, avis,
      'Su solicitud ha sido aceptada', 'Le damos la bienvenida a Rewayah Academy')
    if (placee) return placee
    const c = avis(d, 'Su solicitud ha sido aceptada', 'Le damos la bienvenida a Rewayah Academy',
      'La dirección ha aceptado su solicitud. Su espacio está abierto. Esto es lo que sigue:',
      'Elegir un horario', '/')
    c.blocs.splice(2, 0,
      { type: 'texte', texte: '1. Elija un horario en la aplicación, entre los que están abiertos.' },
      { type: 'texte', texte: '2. Le avisaremos en cuanto su clase esté lista.' },
      { type: 'texte', texte: '3. El primer pago se hace al principio, antes de la primera clase.' })
    return c
  },
  admission_reprise: (d) => avis(d, 'La dirección vuelve a examinar su solicitud', 'Su solicitud',
    d.cas === 'refus'
      ? 'La dirección vuelve a examinar su solicitud, que había rechazado. Le escribiremos en cuanto haya una nueva respuesta.'
      : 'La dirección vuelve a examinar su solicitud. Su espacio está cerrado mientras dura este examen. Le escribiremos en cuanto haya una nueva respuesta.',
    'Ver mi solicitud', '/attente'),
  horaire_ouvert: (d) => avis(d, 'Se ha abierto un horario', 'Se ha abierto un horario',
    'Hay un horario abierto que corresponde a su solicitud. Entre en la aplicación para consultarlo y elegirlo.',
    'Elegir un horario', '/'),
  entretien_creneau_ouvert: (d) => avis(d, 'Hay un horario de entrevista abierto', 'Conozcámonos',
    'Se acaba de abrir para usted un horario de entrevista por videollamada. Elija en la aplicación el que le convenga: cada horario es para la primera persona que lo elige.',
    'Elegir mi horario', '/attente/entretien'),
  invitation_enseignant: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Su invitación para enseñar en Rewayah Academy',
      apercu: 'La dirección le invita a crear su cuenta de docente.',
      titre: 'Tiene una invitación para enseñar en Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'La dirección de Rewayah Academy le invita a crear su cuenta de docente.' },
        ...(code ? [{ type: 'texte', texte: 'Su código de invitación:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Crear mi cuenta de docente', href: lien },
        { type: 'texte', texte: 'Cree su cuenta con esta dirección de correo electrónico: el código solo funciona con ella. Si el botón no se abre, vaya a app.rewayahacademy.com, elija la opción del código de invitación y copie el código.' },
        { type: 'note', texte: (fin ? `La invitación es válida hasta el ${fin} y solo sirve una vez. ` : 'La invitación solo sirve una vez. ') + 'Nada que pagar, en ninguna etapa. Si no esperaba esta invitación, ignore este mensaje.' },
      ],
    }
  },
  invitation_candidat_importe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const promesse = d.variante === 'A'
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    const sujet = 'Su invitación personal para unirse a Rewayah Academy'
    return {
      sujet,
      apercu: promesse
        ? 'Como le prometimos, aquí tiene su enlace personal para continuar su candidatura en la aplicación.'
        : 'Aquí tiene su enlace personal para continuar su candidatura en la aplicación.',
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: promesse
          ? 'A finales de octubre le prometimos un correo personal. Aquí lo tiene.'
          : 'Gracias por haber rellenado nuestro formulario para enseñar el Corán en Rewayah Academy.' },
        { type: 'texte', texte: 'Le invitamos a continuar su candidatura en la aplicación Rewayah. Todo se hace en un solo lugar, a su ritmo:' },
        { type: 'texte', texte: '1. Cree su cuenta con el botón de abajo. Sus respuestas al formulario ya le esperan allí: no tiene que volver a escribir nada.\n' +
          '2. Complete su candidatura: lea y acepte nuestros compromisos, añada su foto y su documento de identidad.\n' +
          '3. Después elija, en la aplicación, el horario de nuestra entrevista por videollamada, «Conozcámonos».' },
        { type: 'bouton', libelle: 'Continuar mi candidatura', href: lien },
        ...(code ? [{ type: 'texte', texte: 'Su código personal:' } as const, { type: 'code', code } as const] : []),
        { type: 'texte', texte: 'Cree su cuenta con esta dirección de correo electrónico: el código solo funciona con ella. Si el botón no se abre, vaya a app.rewayahacademy.com, elija la opción del código de invitación y copie el código.' },
        { type: 'texte', texte: 'No hay nada que pagar, en ninguna etapa: enseñar en Rewayah Academy es un trabajo remunerado.' },
        { type: 'note', texte: (fin ? `Esta invitación es válida hasta el ${fin} y solo sirve una vez. ` : 'Esta invitación solo sirve una vez. ') +
          'Si ya no desea enseñar con nosotros, basta un clic en el enlace al pie de este mensaje, sin necesidad de explicarse.' },
        { type: 'texte', texte: promesse
          ? 'Que Allah le recompense por su paciencia.'
          : 'Que Allah le recompense por su iniciativa.' },
        { type: 'texte', texte: 'La dirección\nRewayah Academy' },
      ],
    }
  },
  admission_recue: (d) => avis(d, 'Hemos recibido su solicitud', 'Su solicitud está en curso',
    'Hemos recibido su solicitud. La dirección lee cada solicitud antes de abrir una cuenta. No tiene nada que enviar: le escribiremos a este correo en cuanto la dirección haya respondido.',
    'Ver mi solicitud', '/attente'),
  admission_refusee: (d) => avis(d, 'No podemos dar curso a su solicitud', 'Su solicitud',
    REFUS_ADMISSION[String(d.modele ?? '')] ?? REFUS_ADMISSION.refus_general,
    'Ver mi solicitud', '/attente'),
  admission_precisions: (d) => {
    const c = avis(d, 'Nos falta una información', 'Nos falta una información',
      'Para estudiar su solicitud, la dirección necesita una precisión:',
      'Ver mi solicitud', '/attente')
    c.blocs.splice(2, 0, { type: 'texte', texte: String(d.precisions ?? '') })
    return c
  },
  compte_enseignant_valide: (d) => avis(d, 'Le damos la bienvenida al equipo', 'Le damos la bienvenida al equipo',
    'La dirección le da la bienvenida al equipo. Entre en la aplicación: todavía debe configurar sus datos de cobro, sus disponibilidades y su foto pública. Sus clases aparecerán allí en cuanto la dirección le confíe una. Cuando una clase necesite un sustituto, la oferta se muestra en la aplicación: consúltela con regularidad y responda rápido.',
    'Entrar en la aplicación', '/'),
  coordonnees_versement_changees: (d) => avis(d, 'Sus datos de cobro han cambiado', 'Datos de cobro modificados',
    'Los datos donde se ingresa su pago acaban de modificarse desde su cuenta. Se usarán después de que la dirección los valide. Si no ha sido usted, escriba enseguida a la dirección.',
    'Ver mis datos', '/compte/paiements-recus'),
  coordonnees_versement_validees: (d) => avis(d, 'Sus datos de cobro están validados', 'Datos de cobro validados',
    'La dirección ha validado sus datos de cobro. Su próximo pago se ingresará allí. Si no reconoce estos datos, escriba enseguida a la dirección.',
    'Ver mis datos', '/compte/paiements-recus'),
  entretien_reserve: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_ES.a)
    return avis(d, 'Su entrevista está fijada', 'Su entrevista está fijada',
      (quand ? `Su entrevista con la dirección está fijada para el ${quand}.` : 'Su entrevista con la dirección está fijada. El día y la hora están en la aplicación.')
        + ' Llegado el momento, únase a ella desde la aplicación.',
      'Ver mi entrevista', '/attente/entretien')
  },
  entretien_rappel: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_ES.a)
    const bientot = d.sorte === 'quinze'
    return avis(d, bientot ? 'Su entrevista empieza en 15 minutos' : 'Su entrevista es mañana',
      bientot ? 'Su entrevista empieza pronto' : 'Su entrevista es mañana',
      (bientot ? 'Su entrevista con la dirección empieza en 15 minutos.' : `Su entrevista con la dirección es mañana${quand ? `, el ${quand}` : ''}.`)
        + ' Únase a ella desde la aplicación, en un lugar tranquilo, con la cámara y el micrófono listos.',
      bientot ? 'Unirme a la entrevista' : 'Ver mi entrevista', '/attente/entretien')
  },
  entretien_rappel_direction: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_ES.a)
    return avis(d, 'Una entrevista empieza en 15 minutos', 'Una entrevista empieza en 15 minutos',
      `Usted dirige una entrevista que empieza en 15 minutos${quand ? `, el ${quand}` : ''}. Únase a ella desde la ficha de la candidatura.`,
      ouvreUnDossier(d, '/admin/personnes/candidatures') ? 'Ver la candidatura' : 'Ver las candidaturas',
      '/admin/personnes/candidatures')
  },
  message_candidat_recu: (d) => avis(d, 'Un candidato le ha escrito', 'Un candidato le ha escrito',
    'Un candidato ha escrito a la dirección sobre su candidatura. Lea su mensaje y respóndale desde la aplicación.',
    'Leer el mensaje', '/admin/operations/communications/messages'),
  entretien_tenu: (d) => avis(d, 'Gracias por esta entrevista', 'Gracias por esta entrevista',
    'Su entrevista se ha realizado. La dirección estudia su candidatura y le escribirá lo que sigue en la aplicación.',
    'Ver mi candidatura', '/attente/entretien'),
  entretien_a_replanifier: (d) => avis(d, 'Elija otro momento para su entrevista', 'Elija otro momento',
    'Su entrevista no se ha realizado. Elija otro momento en la aplicación.',
    'Elegir un momento', '/attente/entretien'),
  invitation_associe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'Su invitación para unirse al equipo de Rewayah Academy',
      apercu: 'La dirección le invita a crear su cuenta en el equipo.',
      titre: 'Tiene una invitación para unirse al equipo de Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'La dirección de Rewayah Academy le invita a crear su cuenta para unirse al equipo.' },
        ...(code ? [{ type: 'texte', texte: 'Su código de invitación:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Crear mi cuenta', href: lien },
        { type: 'texte', texte: 'Cree su cuenta con esta dirección de correo electrónico: el código solo funciona con ella. Si el botón no se abre, vaya a app.rewayahacademy.com, elija la opción del código de invitación y copie el código.' },
        { type: 'note', texte: (fin ? `La invitación es válida hasta el ${fin} y solo sirve una vez. ` : 'La invitación solo sirve una vez. ') + 'Si no esperaba esta invitación, ignore este mensaje.' },
      ],
    }
  },
  invitation_famille_importee: (d) => ({
    sujet: 'Su espacio en Rewayah Academy le espera',
    apercu: 'Su inscripción ya está en la aplicación: inicie sesión con esta dirección de correo electrónico.',
    titre: 'Su inscripción ya está en la aplicación',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'Su familia ya está inscrita en Rewayah Academy. Lo que sigue ocurre en la aplicación: la dirección ya ha registrado allí a su familia.' },
      { type: 'texte', texte: 'Inicie sesión con esta dirección de correo electrónico: encontrará su hogar sin tener que volver a escribir nada.' },
      { type: 'bouton', libelle: 'Abrir mi espacio', href: `${APP}/#/connexion` },
      { type: 'note', texte: 'Nunca le pediremos una contraseña ni un pago por mensaje. El enlace lleva a nuestra dirección oficial, app.rewayahacademy.com. Si no conoce Rewayah Academy, ignore este mensaje.' },
    ],
  }),
  attente_candidat: () => {
    const sujet = 'Su candidatura para enseñar en Rewayah Academy: en qué punto estamos'
    const accroche = 'Rellenó nuestro formulario para enseñar el Corán en Rewayah Academy. Gracias por su confianza: le debemos una respuesta clara.'
    return {
      sujet,
      apercu: accroche,
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: accroche },
        { type: 'texte', texte: 'Casi seiscientas personas han respondido. Leemos cada candidatura una por una, y solo abrimos clases con docentes a los que hemos conocido. Esto lleva tiempo, y preferimos tomarlo antes que hacerlo mal.' },
        { type: 'texte', texte: 'Lo que va a pasar:' },
        { type: 'texte', texte: '1. En un plazo de tres semanas recibirá un correo personal nuestro, en todos los casos.\n' +
          '2. Si su perfil corresponde a nuestras necesidades actuales, ese correo contendrá una invitación para crear su cuenta en la aplicación Rewayah y, después, una entrevista por videollamada con la dirección.\n' +
          '3. Si por ahora no es así, también se lo diremos, y conservaremos su candidatura para las próximas aperturas, salvo que prefiera que la borremos.' },
        { type: 'texte', texte: 'No hay nada que pagar, ni hoy ni más adelante: enseñar en Rewayah Academy es un trabajo remunerado, nunca una formación de pago.' },
        { type: 'texte', texte: 'Hoy no tiene nada que hacer. No es necesario escribirnos para preguntar por su expediente: le volveremos a escribir, a este correo.' },
        { type: 'texte', texte: 'Si ya no desea enseñar con nosotros, basta un clic en el enlace al pie de este mensaje, sin necesidad de dar una razón.' },
        { type: 'texte', texte: 'Que Allah le recompense por su esfuerzo.' },
        { type: 'texte', texte: 'La dirección\nRewayah Academy' },
      ],
    }
  },
  message_libre: (d) => libre(d, PAROLE.sujetLibre),
  nouvelles: (d) => libre(d, PAROLE.sujetLibre),
}

export const ESPAGNOL: LangueEcrite = {
  modeles: MODELES,
  raisons: RAISON,
  desinscription: 'Dejar de recibir estos correos',
  guide: GUIDE_ES,
  installer: INSTALLER_ES,
  ecritEn: (n) => n ? `Este mensaje se escribió en ${n}; se lo enviamos tal como se escribió.` : 'Le enviamos este mensaje tal como se escribió, en su idioma original.',
}
