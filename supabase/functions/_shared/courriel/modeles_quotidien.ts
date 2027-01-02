// COURRIELS-COMPLETS (directeur, 11/12/2026 : « tu n'as pas touche les e-mails du quotidien (alerte de remplacement,
// et tout ce qui touche la classe). En fait tu dois faire tout ce qui ne change pas et n'a pas besoin d'une
// traduction a la volee, alors elargis ta liste. »)
//
// Chaque evenement de `public.notifications` qui n'avait pas encore de modele de courriel en a un ici, ecrit a la main
// dans les cinq langues (fr, en, ar, es, pt). Le texte reprend le sens de l'avis affiche dans l'application
// (`lib/features/notifications/contenu_notification.dart`), sans rien promettre de plus : le detail reste derriere la
// connexion. Un seul code choisit la variante pour toutes les langues : les cinq lisent les memes donnees
// (`modeles_parite_test.ts`).
//
// Ce que ces modeles NE changent PAS : l'interrupteur `private.notification_courriel` (decision du directeur du
// 01/11/2026, « application seulement » par defaut). Un evenement de cette liste ne part par courriel que si sa ligne
// le dit ; le jour ou elle le dit, le courriel part dans la langue du destinataire au lieu d'echouer (« modele
// inconnu »).
//
// Hors liste, et pourquoi :
// - `annonce_direction`, `message_academie_eleve` : un texte ecrit par une personne (l'annonce part deja par
//   `message_libre`, telle qu'ecrite) ; un eleve peut etre mineur.
// - `signalement_eleve_recu`, `signalement_depose`, `contact_masque`, `fuite_signalee` : securite d'un enfant et
//   contacts masques, jamais par courriel (regle de `modeles_fr.ts`) ; la migration 20261211280000 les ferme au
//   courriel meme si une ligne de l'interrupteur les ouvrait.
// - `paiement_en_retard`, `depart_enregistre_equipe` : aucun emetteur dans les migrations (11/12/2026).

import type { Contenu } from './gabarit.ts'
import type { Donnees, Fabrique } from './outils.ts'
import { ouvreUnDossier } from './outils.ts'

export type LangueQuotidien = 'fr' | 'en' | 'ar' | 'es' | 'pt'
/// [sujet, titre, phrase, bouton]
type Quatre = [string, string, string, string]
type Avis = (d: Donnees, sujet: string, titre: string, phrase: string, bouton: string, repli: string) => Omit<Contenu, 'raison'>

interface Entree {
  /// La page ouverte quand la notification ne donne pas sa destination.
  repli: string
  /// La variante du texte, lue une fois pour toutes les langues (« x » sans variante).
  variante?: (d: Donnees) => string
  textes: Record<LangueQuotidien, Record<string, Quatre>>
}

const decision = (d: Donnees) => d.decision === 'acceptee' ? 'acceptee' : 'refusee'
const reponse = (d: Donnees) => d.reponse === 'acceptee' ? 'acceptee' : d.reponse === 'refusee' ? 'refusee' : 'x'
const capacites = (d: Donnees) =>
  d.invitation === true ? 'invitation' : d.invitation_acceptee === true ? 'acceptee'
    : d.invitation_refusee === true ? 'refusee' : 'x'
const decisionRemboursement = (d: Donnees) =>
  d.etat === 'acceptee' || d.etat === 'refusee' || d.etat === 'echec' ? d.etat : 'x'
const direction = (d: Donnees) => d.portee === 'direction' ? 'direction' : 'x'
// H19-D (S2-7) : le lien ouvre le dossier du candidat (sa reference) ; sinon la liste, avec son bouton d'avant.
const dossier = (d: Donnees) => ouvreUnDossier(d, '/admin/personnes/candidatures') ? 'dossier' : 'x'

export const QUOTIDIEN: Record<string, Entree> = {
  // --- La classe et la salle -------------------------------------------------------------------------------------
  assiduite_avertissement: {
    repli: '/enseignant/journee',
    textes: {
      fr: { x: ['Avertissement d’assiduité', 'Avertissement d’assiduité',
        'Vous avez été remplacé sans avoir prévenu. Si cela continue, la classe passera à un autre enseignant.', 'Voir le détail'] },
      en: { x: ['Attendance warning', 'Attendance warning',
        'You were replaced without giving notice. If this continues, the class will pass to another teacher.', 'View the details'] },
      ar: { x: ['تنبيه بشأن الانتظام', 'تنبيه بشأن الانتظام',
        'عُوِّضتَ دون أن تُخبر مسبقًا. إن تكرر ذلك، يُسنَد الفصل إلى معلم آخر.', 'عرض التفاصيل'] },
      es: { x: ['Aviso de asistencia', 'Aviso de asistencia',
        'Ha sido sustituido sin haber avisado. Si esto continúa, la clase pasará a otro profesor.', 'Ver el detalle'] },
      pt: { x: ['Aviso de assiduidade', 'Aviso de assiduidade',
        'Foi substituído sem ter avisado. Se isto continuar, a turma passará para outro professor.', 'Ver o detalhe'] },
    },
  },
  assiduite_classe_a_retirer: {
    repli: '/admin/operations/planning',
    textes: {
      fr: { x: ['Une classe est à confier à un autre enseignant', 'Une classe à confier',
        'Un enseignant a été remplacé trop souvent sans prévenir : sa classe est à confier à un autre enseignant.', 'Ouvrir le planning'] },
      en: { x: ['A class must be given to another teacher', 'A class to reassign',
        'A teacher was replaced too often without giving notice: their class must be given to another teacher.', 'Open the schedule'] },
      ar: { x: ['فصل يجب إسناده إلى معلم آخر', 'فصل يجب إسناده',
        'عُوِّض معلم مرات كثيرة دون أن يُخبر مسبقًا: يجب إسناد فصله إلى معلم آخر.', 'فتح الجدول'] },
      es: { x: ['Una clase debe confiarse a otro profesor', 'Una clase por confiar',
        'Un profesor ha sido sustituido demasiadas veces sin avisar: su clase debe confiarse a otro profesor.', 'Abrir el calendario'] },
      pt: { x: ['Uma turma deve ser confiada a outro professor', 'Uma turma a confiar',
        'Um professor foi substituído demasiadas vezes sem avisar: a sua turma deve ser confiada a outro professor.', 'Abrir o calendário'] },
    },
  },
  enseignant_sorti_salle: {
    repli: '/admin/operations/planning',
    textes: {
      fr: { x: ['Un enseignant est sorti de sa salle', 'Un enseignant est sorti de sa salle',
        'Un enseignant est sorti de sa salle pendant son cours.', 'Voir le détail'] },
      en: { x: ['A teacher left their room', 'A teacher left their room',
        'A teacher left their room during their class.', 'View the details'] },
      ar: { x: ['خرج معلم من قاعته', 'خرج معلم من قاعته',
        'خرج معلم من قاعته أثناء حصته.', 'عرض التفاصيل'] },
      es: { x: ['Un profesor ha salido de su sala', 'Un profesor ha salido de su sala',
        'Un profesor ha salido de su sala durante su clase.', 'Ver el detalle'] },
      pt: { x: ['Um professor saiu da sua sala', 'Um professor saiu da sua sala',
        'Um professor saiu da sua sala durante a aula.', 'Ver o detalhe'] },
    },
  },
  cahier_en_retard: {
    repli: '/enseignant/journee',
    textes: {
      fr: { x: ['Un point de fin de séance vous attend', 'Un point de fin de séance vous attend',
        'Le point de fin d’une séance attend vos réponses.', 'Écrire le point'] },
      en: { x: ['An end-of-session check is waiting for you', 'An end-of-session check is waiting for you',
        'The check for one of your sessions is waiting for your answers.', 'Write the check'] },
      ar: { x: ['ملخّص إحدى حصصك بانتظارك', 'ملخّص إحدى حصصك بانتظارك',
        'ملخّص نهاية إحدى حصصك بانتظار إجاباتك.', 'كتابة الملخّص'] },
      es: { x: ['Le espera el balance de una sesión', 'Le espera el balance de una sesión',
        'El balance de una de sus sesiones espera sus respuestas.', 'Escribir el balance'] },
      pt: { x: ['O balanço de uma sessão espera por si', 'O balanço de uma sessão espera por si',
        'O balanço de uma das suas sessões espera as suas respostas.', 'Escrever o balanço'] },
    },
  },
  seance_terminee: {
    repli: '/tuteur/suivi',
    textes: {
      fr: { x: ['Une séance est terminée', 'Une séance est terminée',
        'Une séance de la classe est terminée. Son point se lit dans l’application.', 'Voir le point de la séance'] },
      en: { x: ['A session has ended', 'A session has ended',
        'A session of the class has ended. Its summary can be read in the app.', 'View the session summary'] },
      ar: { x: ['انتهت حصة', 'انتهت حصة',
        'انتهت إحدى حصص الفصل. تجد ملخصها في التطبيق.', 'عرض ملخص الحصة'] },
      es: { x: ['Una sesión ha terminado', 'Una sesión ha terminado',
        'Una sesión de la clase ha terminado. Puede leer el balance en la aplicación.', 'Ver el balance de la sesión'] },
      pt: { x: ['Uma sessão terminou', 'Uma sessão terminou',
        'Uma sessão da turma terminou. Pode ler o balanço na aplicação.', 'Ver o balanço da sessão'] },
    },
  },
  // --- Fermetures de l'academie et pauses ------------------------------------------------------------------------
  fermeture_annoncee: {
    repli: '/tuteur',
    textes: {
      fr: { x: ['L’académie sera fermée', 'L’académie sera fermée',
        'L’académie sera fermée quelques jours : des séances n’auront pas lieu. Les dates et les séances concernées sont dans l’application.', 'Voir les séances'] },
      en: { x: ['The academy will be closed', 'The academy will be closed',
        'The academy will be closed for a few days: some sessions will not take place. The dates and the sessions concerned are in the app.', 'View the sessions'] },
      ar: { x: ['ستُغلق الأكاديمية', 'ستُغلق الأكاديمية',
        'ستُغلق الأكاديمية بضعة أيام: لن تُقام بعض الحصص. تجد التواريخ والحصص المعنية في التطبيق.', 'عرض الحصص'] },
      es: { x: ['La academia estará cerrada', 'La academia estará cerrada',
        'La academia estará cerrada algunos días: algunas sesiones no tendrán lugar. Las fechas y las sesiones afectadas están en la aplicación.', 'Ver las sesiones'] },
      pt: { x: ['A academia estará fechada', 'A academia estará fechada',
        'A academia estará fechada alguns dias: algumas sessões não se realizarão. As datas e as sessões em causa estão na aplicação.', 'Ver as sessões'] },
    },
  },
  fermeture_levee: {
    repli: '/tuteur',
    textes: {
      fr: { x: ['La fermeture de l’académie est retirée', 'La fermeture est retirée',
        'La fermeture de l’académie est retirée. Les séances rétablies sont dans l’application.', 'Voir les séances'] },
      en: { x: ['The academy closure is lifted', 'The closure is lifted',
        'The academy closure is lifted. The restored sessions are in the app.', 'View the sessions'] },
      ar: { x: ['أُلغي إغلاق الأكاديمية', 'أُلغي الإغلاق',
        'أُلغي إغلاق الأكاديمية. تجد الحصص المستعادة في التطبيق.', 'عرض الحصص'] },
      es: { x: ['Se anula el cierre de la academia', 'Se anula el cierre',
        'Se anula el cierre de la academia. Las sesiones restablecidas están en la aplicación.', 'Ver las sesiones'] },
      pt: { x: ['O encerramento da academia foi anulado', 'O encerramento foi anulado',
        'O encerramento da academia foi anulado. As sessões restabelecidas estão na aplicação.', 'Ver as sessões'] },
    },
  },
  fermeture_conflit: {
    repli: '/admin/operations/planning',
    textes: {
      fr: { x: ['Une séance ne peut pas être rétablie', 'Une séance ne peut pas être rétablie',
        'Une séance n’est plus sous une fermeture mais ne peut pas être rétablie : l’enseignant a pris un autre cours à la même heure. Libérez-le, la séance sera rétablie la nuit suivante.', 'Ouvrir le planning'] },
      en: { x: ['A session cannot be restored', 'A session cannot be restored',
        'A session is no longer under a closure but cannot be restored: the teacher took another class at the same time. Free the teacher, and the session will be restored the following night.', 'Open the schedule'] },
      ar: { x: ['لا يمكن استعادة حصة', 'لا يمكن استعادة حصة',
        'لم تعد إحدى الحصص تحت الإغلاق، لكن لا يمكن استعادتها: أخذ المعلم حصة أخرى في الساعة نفسها. حرّر المعلم، فتُستعاد الحصة في الليلة التالية.', 'فتح الجدول'] },
      es: { x: ['Una sesión no puede restablecerse', 'Una sesión no puede restablecerse',
        'Una sesión ya no está bajo un cierre pero no puede restablecerse: el profesor ha tomado otra clase a la misma hora. Libérelo y la sesión se restablecerá la noche siguiente.', 'Abrir el calendario'] },
      pt: { x: ['Uma sessão não pode ser restabelecida', 'Uma sessão não pode ser restabelecida',
        'Uma sessão já não está sob um encerramento, mas não pode ser restabelecida: o professor ficou com outra aula à mesma hora. Liberte-o e a sessão será restabelecida na noite seguinte.', 'Abrir o calendário'] },
    },
  },
  pause_repondue: {
    repli: '/tuteur',
    variante: decision,
    textes: {
      fr: {
        acceptee: ['La pause est acceptée', 'La pause est acceptée',
          'La pause est acceptée. La date limite recule d’autant et la place est gardée. Les dates, et ce qui reste dû pour un mois déjà commencé, sont dans l’application.', 'Voir la pause'],
        refusee: ['La pause d’un mois n’est pas acceptée', 'La pause n’est pas acceptée',
          'La pause d’un mois demandée n’est pas acceptée. Le motif est dans l’application.', 'Voir le motif'],
      },
      en: {
        acceptee: ['The break is accepted', 'The break is accepted',
          'The break is accepted. The deadline moves back by as much and the place is kept. The app shows the dates, and what is still owed if the month had already started.', 'View the break'],
        refusee: ['The one-month break is not accepted', 'The break is not accepted',
          'The one-month break you asked for is not accepted. The reason is in the app.', 'View the reason'],
      },
      ar: {
        acceptee: ['قُبل التوقف', 'قُبل التوقف',
          'قُبل التوقف. يتأخر الموعد النهائي بالمدة نفسها ويبقى المكان محفوظًا. تجد في التطبيق المواعيد وما بقي مستحقًا إن كان الشهر قد بدأ.', 'عرض التوقف'],
        refusee: ['لم يُقبل التوقف لمدة شهر', 'لم يُقبل التوقف',
          'لم يُقبل التوقف لمدة شهر الذي طلبته. تجد السبب في التطبيق.', 'عرض السبب'],
      },
      es: {
        acceptee: ['Se acepta la pausa', 'Se acepta la pausa',
          'Se acepta la pausa. La fecha límite se retrasa el mismo tiempo y la plaza se mantiene. Las fechas, y lo que queda por pagar de un mes ya empezado, están en la aplicación.', 'Ver la pausa'],
        refusee: ['No se acepta la pausa de un mes', 'No se acepta la pausa',
          'No se acepta la pausa de un mes solicitada. El motivo está en la aplicación.', 'Ver el motivo'],
      },
      pt: {
        acceptee: ['A pausa foi aceite', 'A pausa foi aceite',
          'A pausa foi aceite. O prazo é adiado pelo mesmo tempo e o lugar fica guardado. As datas, e o que fica por pagar de um mês já começado, estão na aplicação.', 'Ver a pausa'],
        refusee: ['A pausa de um mês não foi aceite', 'A pausa não foi aceite',
          'A pausa de um mês pedida não foi aceite. O motivo está na aplicação.', 'Ver o motivo'],
      },
    },
  },
  // --- Demandes de creneaux (familles et direction) --------------------------------------------------------------
  demande_prise_en_charge: {
    repli: '/tuteur/demandes',
    textes: {
      fr: { x: ['La direction étudie votre demande', 'La direction étudie votre demande',
        'La direction étudie votre demande de créneau. Vous serez prévenu de la suite.', 'Voir ma demande'] },
      en: { x: ['The management is studying your request', 'The management is studying your request',
        'The management is studying your time slot request. You will be told what happens next.', 'View my request'] },
      ar: { x: ['الإدارة تدرس طلبك', 'الإدارة تدرس طلبك',
        'الإدارة تدرس طلب الموعد الذي قدّمته. ستُبلَّغ بما يلي.', 'عرض طلبي'] },
      es: { x: ['La dirección estudia su solicitud', 'La dirección estudia su solicitud',
        'La dirección estudia su solicitud de horario. Se le informará de lo que sigue.', 'Ver mi solicitud'] },
      pt: { x: ['A direção está a estudar o seu pedido', 'A direção está a estudar o seu pedido',
        'A direção está a estudar o seu pedido de horário. Será avisado do que se segue.', 'Ver o meu pedido'] },
    },
  },
  creneau_contre_propose: {
    repli: '/tuteur/demandes',
    textes: {
      fr: { x: ['Un autre créneau vous est proposé', 'Un autre créneau vous est proposé',
        'La direction vous propose un autre créneau. Répondez dans l’application.', 'Répondre'] },
      en: { x: ['Another time slot is offered to you', 'Another time slot is offered to you',
        'The management offers you another time slot. Reply in the app.', 'Reply'] },
      ar: { x: ['يُقترح عليك موعد آخر', 'يُقترح عليك موعد آخر',
        'تقترح عليك الإدارة موعدًا آخر. أجب في التطبيق.', 'الرد'] },
      es: { x: ['Se le propone otro horario', 'Se le propone otro horario',
        'La dirección le propone otro horario. Responda en la aplicación.', 'Responder'] },
      pt: { x: ['É-lhe proposto outro horário', 'É-lhe proposto outro horário',
        'A direção propõe-lhe outro horário. Responda na aplicação.', 'Responder'] },
    },
  },
  places_disponibles: {
    repli: '/tuteur/demandes',
    textes: {
      fr: { x: ['Des places sont libres', 'Des places sont libres',
        'Des places sont libres dans la vitrine. Choisissez un créneau dans l’application.', 'Choisir un créneau'] },
      en: { x: ['Places are available', 'Places are available',
        'Places are available in the showcase. Choose a time slot in the app.', 'Choose a time slot'] },
      ar: { x: ['توجد أماكن شاغرة', 'توجد أماكن شاغرة',
        'توجد أماكن شاغرة في الواجهة. اختر موعدًا في التطبيق.', 'اختيار موعد'] },
      es: { x: ['Hay plazas libres', 'Hay plazas libres',
        'Hay plazas libres. Elija un horario en la aplicación.', 'Elegir un horario'] },
      pt: { x: ['Há lugares livres', 'Há lugares livres',
        'Há lugares livres. Escolha um horário na aplicação.', 'Escolher um horário'] },
    },
  },
  creneaux_nouvelles_demandes: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['De nouvelles demandes de créneaux', 'De nouvelles demandes de créneaux',
        'De nouvelles demandes de créneaux sont à traiter.', 'Ouvrir les demandes'] },
      en: { x: ['New time slot requests', 'New time slot requests',
        'New time slot requests are waiting to be handled.', 'Open the requests'] },
      ar: { x: ['طلبات مواعيد جديدة', 'طلبات مواعيد جديدة',
        'طلبات مواعيد جديدة تنتظر المعالجة.', 'فتح الطلبات'] },
      es: { x: ['Nuevas solicitudes de horario', 'Nuevas solicitudes de horario',
        'Hay nuevas solicitudes de horario por tratar.', 'Abrir las solicitudes'] },
      pt: { x: ['Novos pedidos de horário', 'Novos pedidos de horário',
        'Há novos pedidos de horário a tratar.', 'Abrir os pedidos'] },
    },
  },
  creneaux_classe_peut_ouvrir: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Une classe peut ouvrir', 'Une classe peut ouvrir',
        'Un créneau a assez de demandes : la classe peut se créer, même sans enseignant.', 'Ouvrir les demandes'] },
      en: { x: ['A class can open', 'A class can open',
        'A time slot has enough requests: the class can be created, even without a teacher.', 'Open the requests'] },
      ar: { x: ['يمكن فتح فصل', 'يمكن فتح فصل',
        'لأحد المواعيد طلبات كافية: يمكن إنشاء الفصل حتى من دون معلم.', 'فتح الطلبات'] },
      es: { x: ['Una clase puede abrir', 'Una clase puede abrir',
        'Un horario tiene suficientes solicitudes: la clase se puede crear, incluso sin profesor.', 'Abrir las solicitudes'] },
      pt: { x: ['Uma turma pode abrir', 'Uma turma pode abrir',
        'Um horário tem pedidos suficientes: a turma pode ser criada, mesmo sem professor.', 'Abrir os pedidos'] },
    },
  },
  creneaux_demande_attend: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Une demande attend sa prise en charge', 'Une demande attend',
        'Une demande de créneau attend sa prise en charge depuis longtemps.', 'Ouvrir les demandes'] },
      en: { x: ['A request is waiting to be taken on', 'A request is waiting',
        'A time slot request has been waiting a long time to be taken on.', 'Open the requests'] },
      ar: { x: ['طلب ينتظر التكفل به', 'طلب ينتظر',
        'طلب موعد ينتظر التكفل به منذ مدة طويلة.', 'فتح الطلبات'] },
      es: { x: ['Una solicitud espera ser atendida', 'Una solicitud espera',
        'Una solicitud de horario lleva mucho tiempo esperando ser atendida.', 'Abrir las solicitudes'] },
      pt: { x: ['Um pedido espera resposta', 'Um pedido espera',
        'Um pedido de horário espera há muito tempo por uma resposta.', 'Abrir os pedidos'] },
    },
  },
  creneaux_resume_matin: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Le point du matin sur les demandes', 'Le point du matin',
        'Le point du matin sur les demandes de créneaux est prêt.', 'Ouvrir les demandes'] },
      en: { x: ['The morning summary of requests', 'The morning summary',
        'The morning summary of time slot requests is ready.', 'Open the requests'] },
      ar: { x: ['ملخص الصباح عن الطلبات', 'ملخص الصباح',
        'ملخص الصباح عن طلبات المواعيد جاهز.', 'فتح الطلبات'] },
      es: { x: ['El resumen de la mañana sobre las solicitudes', 'El resumen de la mañana',
        'El resumen de la mañana sobre las solicitudes de horario está listo.', 'Abrir las solicitudes'] },
      pt: { x: ['O resumo da manhã sobre os pedidos', 'O resumo da manhã',
        'O resumo da manhã sobre os pedidos de horário está pronto.', 'Abrir os pedidos'] },
    },
  },
  creneaux_reponse_famille: {
    repli: '/admin/operations/demandes-creneaux',
    variante: reponse,
    textes: {
      fr: {
        acceptee: ['Une famille a accepté le créneau', 'Une famille a répondu', 'Une famille a accepté le créneau proposé.', 'Ouvrir les demandes'],
        refusee: ['Une famille a refusé le créneau', 'Une famille a répondu', 'Une famille a refusé le créneau proposé.', 'Ouvrir les demandes'],
        x: ['Une famille a répondu', 'Une famille a répondu', 'Une famille a répondu au créneau proposé.', 'Ouvrir les demandes'],
      },
      en: {
        acceptee: ['A family accepted the time slot', 'A family replied', 'A family accepted the time slot offered.', 'Open the requests'],
        refusee: ['A family declined the time slot', 'A family replied', 'A family declined the time slot offered.', 'Open the requests'],
        x: ['A family replied', 'A family replied', 'A family replied to the time slot offered.', 'Open the requests'],
      },
      ar: {
        acceptee: ['قبلت أسرة الموعد', 'ردّت أسرة', 'قبلت أسرة الموعد المقترح.', 'فتح الطلبات'],
        refusee: ['رفضت أسرة الموعد', 'ردّت أسرة', 'رفضت أسرة الموعد المقترح.', 'فتح الطلبات'],
        x: ['ردّت أسرة', 'ردّت أسرة', 'ردّت أسرة على الموعد المقترح.', 'فتح الطلبات'],
      },
      es: {
        acceptee: ['Una familia ha aceptado el horario', 'Una familia ha respondido', 'Una familia ha aceptado el horario propuesto.', 'Abrir las solicitudes'],
        refusee: ['Una familia ha rechazado el horario', 'Una familia ha respondido', 'Una familia ha rechazado el horario propuesto.', 'Abrir las solicitudes'],
        x: ['Una familia ha respondido', 'Una familia ha respondido', 'Una familia ha respondido al horario propuesto.', 'Abrir las solicitudes'],
      },
      pt: {
        acceptee: ['Uma família aceitou o horário', 'Uma família respondeu', 'Uma família aceitou o horário proposto.', 'Abrir os pedidos'],
        refusee: ['Uma família recusou o horário', 'Uma família respondeu', 'Uma família recusou o horário proposto.', 'Abrir os pedidos'],
        x: ['Uma família respondeu', 'Uma família respondeu', 'Uma família respondeu ao horário proposto.', 'Abrir os pedidos'],
      },
    },
  },
  creneaux_demande_annulee: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Une demande a été retirée', 'Une demande a été retirée',
        'Une famille a retiré une demande déjà prise en charge.', 'Ouvrir les demandes'] },
      en: { x: ['A request was withdrawn', 'A request was withdrawn',
        'A family withdrew a request that was already being handled.', 'Open the requests'] },
      ar: { x: ['سُحب طلب', 'سُحب طلب',
        'سحبت أسرة طلبًا كان قيد المعالجة.', 'فتح الطلبات'] },
      es: { x: ['Se ha retirado una solicitud', 'Se ha retirado una solicitud',
        'Una familia ha retirado una solicitud que ya estaba atendida.', 'Abrir las solicitudes'] },
      pt: { x: ['Um pedido foi retirado', 'Um pedido foi retirado',
        'Uma família retirou um pedido que já estava a ser tratado.', 'Abrir os pedidos'] },
    },
  },
  demande_horaire_recue: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Une demande d’horaire est à examiner', 'Une demande d’horaire est à examiner',
        'Une nouvelle demande d’horaire est à examiner.', 'Ouvrir les demandes'] },
      en: { x: ['A schedule request is to be reviewed', 'A schedule request is to be reviewed',
        'A new schedule request is waiting to be reviewed.', 'Open the requests'] },
      ar: { x: ['طلب موعد ينتظر الدراسة', 'طلب موعد ينتظر الدراسة',
        'طلب موعد جديد ينتظر الدراسة.', 'فتح الطلبات'] },
      es: { x: ['Una solicitud de horario por examinar', 'Una solicitud de horario por examinar',
        'Hay una nueva solicitud de horario por examinar.', 'Abrir las solicitudes'] },
      pt: { x: ['Um pedido de horário a examinar', 'Um pedido de horário a examinar',
        'Há um novo pedido de horário a examinar.', 'Abrir os pedidos'] },
    },
  },
  creneau_personnalise_demande: {
    repli: '/admin/operations/demandes-creneaux',
    textes: {
      fr: { x: ['Un horaire personnalisé est demandé', 'Un horaire personnalisé est demandé',
        'Une famille demande un horaire personnalisé.', 'Ouvrir les demandes'] },
      en: { x: ['A custom schedule is requested', 'A custom schedule is requested',
        'A family is asking for a custom schedule.', 'Open the requests'] },
      ar: { x: ['طُلب موعد مخصّص', 'طُلب موعد مخصّص',
        'تطلب أسرة موعدًا مخصّصًا.', 'فتح الطلبات'] },
      es: { x: ['Se solicita un horario personalizado', 'Se solicita un horario personalizado',
        'Una familia solicita un horario personalizado.', 'Abrir las solicitudes'] },
      pt: { x: ['É pedido um horário personalizado', 'É pedido um horário personalizado',
        'Uma família pede um horário personalizado.', 'Abrir os pedidos'] },
    },
  },
  // --- Famille et compte ------------------------------------------------------------------------------------------
  compte_corrige: {
    repli: '/tuteur',
    textes: {
      fr: { x: ['La direction a corrigé votre compte', 'Votre compte est corrigé',
        'La direction a corrigé votre compte. Ouvrez l’application pour voir le changement.', 'Ouvrir l’application'] },
      en: { x: ['The management corrected your account', 'Your account is corrected',
        'The management corrected your account. Open the app to see the change.', 'Open the app'] },
      ar: { x: ['صحّحت الإدارة حسابك', 'صُحّح حسابك',
        'صحّحت الإدارة حسابك. افتح التطبيق لترى التغيير.', 'فتح التطبيق'] },
      es: { x: ['La dirección ha corregido su cuenta', 'Su cuenta está corregida',
        'La dirección ha corregido su cuenta. Abra la aplicación para ver el cambio.', 'Abrir la aplicación'] },
      pt: { x: ['A direção corrigiu a sua conta', 'A sua conta foi corrigida',
        'A direção corrigiu a sua conta. Abra a aplicação para ver a alteração.', 'Abrir a aplicação'] },
    },
  },
  enfant_ajoute: {
    repli: '/tuteur',
    textes: {
      fr: { x: ['Un enfant est ajouté à votre famille', 'Un enfant est ajouté à votre famille',
        'La direction a ajouté un enfant à votre famille.', 'Voir ma famille'] },
      en: { x: ['A child was added to your family', 'A child was added to your family',
        'The management added a child to your family.', 'View my family'] },
      ar: { x: ['أُضيف طفل إلى أسرتك', 'أُضيف طفل إلى أسرتك',
        'أضافت الإدارة طفلًا إلى أسرتك.', 'عرض أسرتي'] },
      es: { x: ['Se ha añadido un hijo a su familia', 'Se ha añadido un hijo a su familia',
        'La dirección ha añadido un hijo a su familia.', 'Ver mi familia'] },
      pt: { x: ['Foi adicionado um filho à sua família', 'Foi adicionado um filho à sua família',
        'A direção adicionou um filho à sua família.', 'Ver a minha família'] },
    },
  },
  eleve_depart_enregistre: {
    repli: '/tuteur',
    textes: {
      fr: { x: ['Le départ d’un élève est enregistré', 'Le départ d’un élève est enregistré',
        'Le départ d’un élève de votre famille est enregistré.', 'Voir ma famille'] },
      en: { x: ['A student’s departure is recorded', 'A student’s departure is recorded',
        'The departure of a student of your family is recorded.', 'View my family'] },
      ar: { x: ['سُجّل مغادرة طالب', 'سُجّل مغادرة طالب',
        'سُجّل مغادرة طالب من أسرتك.', 'عرض أسرتي'] },
      es: { x: ['Se ha registrado la salida de un alumno', 'Se ha registrado la salida de un alumno',
        'Se ha registrado la salida de un alumno de su familia.', 'Ver mi familia'] },
      pt: { x: ['A saída de um aluno foi registada', 'A saída de um aluno foi registada',
        'A saída de um aluno da sua família foi registada.', 'Ver a minha família'] },
    },
  },
  paiement_echoue: {
    repli: '/tuteur/foyer/recharge',
    variante: direction,
    textes: {
      fr: {
        x: ['Votre paiement n’a pas abouti', 'Votre paiement n’a pas abouti',
          'Votre paiement n’a pas abouti. Il se règle dans Paiements, dans l’application.', 'Ouvrir Paiements'],
        direction: ['Un paiement a échoué', 'Un paiement a échoué', 'Un paiement a échoué.', 'Ouvrir les paiements'],
      },
      en: {
        x: ['Your payment did not go through', 'Your payment did not go through',
          'Your payment did not go through. It can be settled in Payments, in the app.', 'Open Payments'],
        direction: ['A payment failed', 'A payment failed', 'A payment failed.', 'Open the payments'],
      },
      ar: {
        x: ['لم تكتمل عملية الدفع', 'لم تكتمل عملية الدفع',
          'لم تكتمل عملية الدفع. تُسوّى في قسم المدفوعات في التطبيق.', 'فتح المدفوعات'],
        direction: ['فشلت عملية دفع', 'فشلت عملية دفع', 'فشلت عملية دفع.', 'فتح المدفوعات'],
      },
      es: {
        x: ['Su pago no se ha completado', 'Su pago no se ha completado',
          'Su pago no se ha completado. Puede regularizarlo en Pagos, en la aplicación.', 'Abrir Pagos'],
        direction: ['Un pago ha fallado', 'Un pago ha fallado', 'Un pago ha fallado.', 'Abrir los pagos'],
      },
      pt: {
        x: ['O seu pagamento não foi concluído', 'O seu pagamento não foi concluído',
          'O seu pagamento não foi concluído. Pode regularizá-lo em Pagamentos, na aplicação.', 'Abrir Pagamentos'],
        direction: ['Um pagamento falhou', 'Um pagamento falhou', 'Um pagamento falhou.', 'Abrir os pagamentos'],
      },
    },
  },
  remboursement_demande: {
    repli: '/admin/finance/paiements',
    // S2b : la direction lit la demande ; la famille lit la decision.
    variante: decisionRemboursement,
    textes: {
      fr: {
        x: ['Un remboursement est demandé', 'Un remboursement est demandé', 'Un remboursement est demandé.', 'Ouvrir la finance'],
        acceptee: ['Votre remboursement est accepté', 'Votre remboursement est accepté', 'Votre demande de remboursement est acceptée. La somme et la suite sont dans l’application.', 'Voir la demande'],
        refusee: ['Votre remboursement n’est pas accepté', 'Votre remboursement n’est pas accepté', 'Votre demande de remboursement n’est pas acceptée. Le motif est dans l’application.', 'Voir le motif'],
        echec: ['Votre remboursement n’a pas abouti', 'Votre remboursement n’a pas abouti', 'La banque n’a pas accepté l’envoi : l’argent n’est pas arrivé. L’académie s’en occupe. Le détail est dans l’application.', 'Voir le détail'],
      },
      en: {
        x: ['A refund is requested', 'A refund is requested', 'A refund is requested.', 'Open finance'],
        acceptee: ['Your refund has been approved', 'Your refund has been approved', 'Your refund request has been approved. The amount and what happens next are in the app.', 'See the request'],
        refusee: ['Your refund was not approved', 'Your refund was not approved', 'Your refund request was not approved. The reason is in the app.', 'See the reason'],
        echec: ['Your refund did not go through', 'Your refund did not go through', 'The bank did not accept the transfer, so the money has not arrived. The academy is taking care of it. The details are in the app.', 'See the details'],
      },
      ar: {
        x: ['طُلب استرداد', 'طُلب استرداد', 'طُلب استرداد مبلغ.', 'فتح المالية'],
        acceptee: ['وافقنا على طلب الاسترداد', 'وافقنا على طلب الاسترداد', 'وافقت الإدارة على إعادة المبلغ إليكم. تجدون قيمته وما يلي ذلك في التطبيق.', 'عرض الطلب'],
        refusee: ['لم يُقبل طلب الاسترداد', 'لم يُقبل طلب الاسترداد', 'لم توافق الإدارة على إعادة المبلغ. تجدون السبب في التطبيق.', 'عرض السبب'],
        echec: ['لم يكتمل ردّ المبلغ', 'لم يكتمل ردّ المبلغ', 'لم يقبل المصرف التحويل، فلم يصلكم المبلغ. الأكاديمية تتولّى الأمر، وتجدون التفاصيل في التطبيق.', 'عرض التفاصيل'],
      },
      es: {
        x: ['Se solicita un reembolso', 'Se solicita un reembolso', 'Se solicita un reembolso.', 'Abrir finanzas'],
        acceptee: ['Su reembolso está aceptado', 'Su reembolso está aceptado', 'Su solicitud de reembolso está aceptada. El importe y los siguientes pasos están en la aplicación.', 'Ver la solicitud'],
        refusee: ['Su reembolso no está aceptado', 'Su reembolso no está aceptado', 'Su solicitud de reembolso no está aceptada. El motivo está en la aplicación.', 'Ver el motivo'],
        echec: ['Su reembolso no se ha completado', 'Su reembolso no se ha completado', 'El banco no aceptó el envío: el dinero no ha llegado. La academia se ocupa de ello. Los detalles están en la aplicación.', 'Ver los detalles'],
      },
      pt: {
        x: ['É pedido um reembolso', 'É pedido um reembolso', 'É pedido um reembolso.', 'Abrir as finanças'],
        acceptee: ['O seu reembolso foi aceite', 'O seu reembolso foi aceite', 'O seu pedido de reembolso foi aceite. O valor e os próximos passos estão na aplicação.', 'Ver o pedido'],
        refusee: ['O seu reembolso não foi aceite', 'O seu reembolso não foi aceite', 'O seu pedido de reembolso não foi aceite. O motivo está na aplicação.', 'Ver o motivo'],
        echec: ['O seu reembolso não foi concluído', 'O seu reembolso não foi concluído', 'O banco não aceitou o envio: o dinheiro não chegou. A academia está a tratar do assunto. Os detalhes estão na aplicação.', 'Ver os detalhes'],
      },
    },
  },
  remboursement_echec: {
    repli: '/admin/finance/paiements',
    textes: {
      fr: { x: ['Un remboursement n’a pas abouti', 'Un remboursement n’a pas abouti', 'Un remboursement n’a pas abouti.', 'Ouvrir la finance'] },
      en: { x: ['A refund did not go through', 'A refund did not go through', 'A refund did not go through.', 'Open finance'] },
      ar: { x: ['لم يكتمل استرداد', 'لم يكتمل استرداد', 'لم تكتمل عملية استرداد.', 'فتح المالية'] },
      es: { x: ['Un reembolso no se ha completado', 'Un reembolso no se ha completado', 'Un reembolso no se ha completado.', 'Abrir finanzas'] },
      pt: { x: ['Um reembolso não foi concluído', 'Um reembolso não foi concluído', 'Um reembolso não foi concluído.', 'Abrir as finanças'] },
    },
  },
  suppression_compte_demandee: {
    repli: '/admin/personnes/suppressions',
    textes: {
      fr: { x: ['Une suppression de compte est demandée', 'Une suppression de compte est demandée', 'Une suppression de compte est demandée.', 'Ouvrir les demandes'] },
      en: { x: ['An account deletion is requested', 'An account deletion is requested', 'An account deletion is requested.', 'Open the requests'] },
      ar: { x: ['طُلب حذف حساب', 'طُلب حذف حساب', 'طُلب حذف حساب.', 'فتح الطلبات'] },
      es: { x: ['Se solicita eliminar una cuenta', 'Se solicita eliminar una cuenta', 'Se solicita eliminar una cuenta.', 'Abrir las solicitudes'] },
      pt: { x: ['É pedida a eliminação de uma conta', 'É pedida a eliminação de uma conta', 'É pedida a eliminação de uma conta.', 'Abrir os pedidos'] },
    },
  },
  dossier_attribue: {
    repli: '/admin/familles',
    textes: {
      fr: { x: ['Un dossier de famille vous est attribué', 'Un dossier vous est attribué', 'Un dossier de famille vous est attribué.', 'Ouvrir le dossier'] },
      en: { x: ['A family file is assigned to you', 'A file is assigned to you', 'A family file is assigned to you.', 'Open the file'] },
      ar: { x: ['أُسند إليك ملف أسرة', 'أُسند إليك ملف', 'أُسند إليك ملف أسرة.', 'فتح الملف'] },
      es: { x: ['Se le asigna un expediente de familia', 'Se le asigna un expediente', 'Se le asigna un expediente de familia.', 'Abrir el expediente'] },
      pt: { x: ['É-lhe atribuído um processo de família', 'É-lhe atribuído um processo', 'É-lhe atribuído um processo de família.', 'Abrir o processo'] },
    },
  },
  // --- Equipe et recrutement --------------------------------------------------------------------------------------
  bienvenue_equipe: {
    repli: '/enseignant/journee',
    textes: {
      fr: { x: ['Bienvenue dans l’équipe', 'Bienvenue dans l’équipe', 'Bienvenue dans l’équipe. Il vous reste à configurer votre espace.', 'Configurer mon espace'] },
      en: { x: ['Welcome to the team', 'Welcome to the team', 'Welcome to the team. You still need to set up your space.', 'Set up my space'] },
      ar: { x: ['مرحبًا بك في الفريق', 'مرحبًا بك في الفريق', 'مرحبًا بك في الفريق. بقي عليك إعداد مساحتك.', 'إعداد مساحتي'] },
      es: { x: ['Le damos la bienvenida al equipo', 'Le damos la bienvenida al equipo', 'Le damos la bienvenida al equipo. Le queda configurar su espacio.', 'Configurar mi espacio'] },
      pt: { x: ['Boas-vindas à equipa', 'Boas-vindas à equipa', 'Damos-lhe as boas-vindas à equipa. Falta-lhe configurar o seu espaço.', 'Configurar o meu espaço'] },
    },
  },
  capacites_changees: {
    repli: '/admin',
    variante: capacites,
    textes: {
      fr: {
        x: ['Vos droits ont changé', 'Vos droits ont changé', 'Vos droits dans la direction ont changé.', 'Ouvrir l’application'],
        invitation: ['La direction vous invite dans son équipe', 'Une invitation à l’équipe', 'La direction vous invite à rejoindre son équipe. Répondez dans l’application.', 'Voir l’invitation'],
        acceptee: ['Votre invitation est acceptée', 'Invitation acceptée', 'Une personne a accepté votre invitation à l’équipe.', 'Ouvrir l’équipe'],
        refusee: ['Votre invitation est refusée', 'Invitation refusée', 'Une personne a refusé votre invitation à l’équipe.', 'Ouvrir l’équipe'],
      },
      en: {
        x: ['Your permissions changed', 'Your permissions changed', 'Your permissions in the management changed.', 'Open the app'],
        invitation: ['The management invites you to its team', 'An invitation to the team', 'The management invites you to join its team. Reply in the app.', 'View the invitation'],
        acceptee: ['Your invitation is accepted', 'Invitation accepted', 'A person accepted your invitation to the team.', 'Open the team'],
        refusee: ['Your invitation is declined', 'Invitation declined', 'A person declined your invitation to the team.', 'Open the team'],
      },
      ar: {
        x: ['تغيّرت صلاحياتك', 'تغيّرت صلاحياتك', 'تغيّرت صلاحياتك في الإدارة.', 'فتح التطبيق'],
        invitation: ['تدعوك الإدارة إلى فريقها', 'دعوة إلى الفريق', 'تدعوك الإدارة إلى الانضمام إلى فريقها. أجب في التطبيق.', 'عرض الدعوة'],
        acceptee: ['قُبلت دعوتك', 'قُبلت الدعوة', 'قبل شخص دعوتك إلى الفريق.', 'فتح الفريق'],
        refusee: ['رُفضت دعوتك', 'رُفضت الدعوة', 'رفض شخص دعوتك إلى الفريق.', 'فتح الفريق'],
      },
      es: {
        x: ['Sus permisos han cambiado', 'Sus permisos han cambiado', 'Sus permisos en la dirección han cambiado.', 'Abrir la aplicación'],
        invitation: ['La dirección le invita a su equipo', 'Una invitación al equipo', 'La dirección le invita a unirse a su equipo. Responda en la aplicación.', 'Ver la invitación'],
        acceptee: ['Su invitación ha sido aceptada', 'Invitación aceptada', 'Una persona ha aceptado su invitación al equipo.', 'Abrir el equipo'],
        refusee: ['Su invitación ha sido rechazada', 'Invitación rechazada', 'Una persona ha rechazado su invitación al equipo.', 'Abrir el equipo'],
      },
      pt: {
        x: ['As suas permissões mudaram', 'As suas permissões mudaram', 'As suas permissões na direção mudaram.', 'Abrir a aplicação'],
        invitation: ['A direção convida-o para a sua equipa', 'Um convite para a equipa', 'A direção convida-o a juntar-se à sua equipa. Responda na aplicação.', 'Ver o convite'],
        acceptee: ['O seu convite foi aceite', 'Convite aceite', 'Uma pessoa aceitou o seu convite para a equipa.', 'Abrir a equipa'],
        refusee: ['O seu convite foi recusado', 'Convite recusado', 'Uma pessoa recusou o seu convite para a equipa.', 'Abrir a equipa'],
      },
    },
  },
  candidature_enseignant_a_examiner: {
    repli: '/admin/personnes/candidatures',
    // H19-D (S2-7) : la notification porte le dossier du candidat ; le bouton le dit.
    variante: dossier,
    textes: {
      fr: {
        x: ['Une candidature est à examiner', 'Une candidature est à examiner', 'Une candidature d’enseignant est à examiner.', 'Ouvrir les candidatures'],
        dossier: ['Une candidature est à examiner', 'Une candidature est à examiner', 'Une candidature d’enseignant est à examiner.', 'Ouvrir la candidature'],
      },
      en: {
        x: ['An application is to be reviewed', 'An application is to be reviewed', 'A teacher application is waiting to be reviewed.', 'Open the applications'],
        dossier: ['An application is to be reviewed', 'An application is to be reviewed', 'A teacher application is waiting to be reviewed.', 'Open the application'],
      },
      ar: {
        x: ['طلب ترشّح ينتظر الدراسة', 'طلب ترشّح ينتظر الدراسة', 'طلب ترشّح معلم ينتظر الدراسة.', 'فتح الترشيحات'],
        dossier: ['طلب ترشّح ينتظر الدراسة', 'طلب ترشّح ينتظر الدراسة', 'طلب ترشّح معلم ينتظر الدراسة.', 'فتح الترشيح'],
      },
      es: {
        x: ['Una candidatura por examinar', 'Una candidatura por examinar', 'Hay una candidatura de profesor por examinar.', 'Abrir las candidaturas'],
        dossier: ['Una candidatura por examinar', 'Una candidatura por examinar', 'Hay una candidatura de profesor por examinar.', 'Abrir la candidatura'],
      },
      pt: {
        x: ['Uma candidatura a examinar', 'Uma candidatura a examinar', 'Há uma candidatura de professor a examinar.', 'Abrir as candidaturas'],
        dossier: ['Uma candidatura a examinar', 'Uma candidatura a examinar', 'Há uma candidatura de professor a examinar.', 'Abrir a candidatura'],
      },
    },
  },
  piece_identite_deposee: {
    repli: '/admin/personnes/candidatures',
    // H19-D (S2-7) : la notification porte le dossier du candidat ; le bouton le dit.
    variante: dossier,
    textes: {
      fr: {
        x: ['Une pièce d’identité est à vérifier', 'Une pièce d’identité est à vérifier', 'Une pièce d’identité est à vérifier.', 'Ouvrir les dossiers'],
        dossier: ['Une pièce d’identité est à vérifier', 'Une pièce d’identité est à vérifier', 'Une pièce d’identité est à vérifier.', 'Ouvrir le dossier'],
      },
      en: {
        x: ['An identity document is to be checked', 'An identity document is to be checked', 'An identity document is waiting to be checked.', 'Open the files'],
        dossier: ['An identity document is to be checked', 'An identity document is to be checked', 'An identity document is waiting to be checked.', 'Open the file'],
      },
      ar: {
        x: ['وثيقة هوية تنتظر التحقق', 'وثيقة هوية تنتظر التحقق', 'وثيقة هوية تنتظر التحقق.', 'فتح الملفات'],
        dossier: ['وثيقة هوية تنتظر التحقق', 'وثيقة هوية تنتظر التحقق', 'وثيقة هوية تنتظر التحقق.', 'فتح الملف'],
      },
      es: {
        x: ['Un documento de identidad por verificar', 'Un documento de identidad por verificar', 'Hay un documento de identidad por verificar.', 'Abrir los expedientes'],
        dossier: ['Un documento de identidad por verificar', 'Un documento de identidad por verificar', 'Hay un documento de identidad por verificar.', 'Abrir el expediente'],
      },
      pt: {
        x: ['Um documento de identidade a verificar', 'Um documento de identidade a verificar', 'Há um documento de identidade a verificar.', 'Abrir os processos'],
        dossier: ['Um documento de identidade a verificar', 'Um documento de identidade a verificar', 'Há um documento de identidade a verificar.', 'Abrir o processo'],
      },
    },
  },
  entretien_annule: {
    repli: '/admin/personnes/candidatures',
    // H19-D (S2-7) : la notification porte le dossier du candidat ; le bouton le dit.
    variante: dossier,
    textes: {
      fr: {
        x: ['Un entretien n’aura pas lieu', 'Un entretien n’aura pas lieu', 'L’entretien que vous meniez n’aura pas lieu. La raison est dans le dossier du candidat.', 'Ouvrir les candidatures'],
        dossier: ['Un entretien n’aura pas lieu', 'Un entretien n’aura pas lieu', 'L’entretien que vous meniez n’aura pas lieu. La raison est dans le dossier du candidat.', 'Ouvrir la candidature'],
      },
      en: {
        x: ['An interview will not take place', 'An interview will not take place', 'The interview you were leading will not take place. The reason is in the candidate’s file.', 'Open the applications'],
        dossier: ['An interview will not take place', 'An interview will not take place', 'The interview you were leading will not take place. The reason is in the candidate’s file.', 'Open the application'],
      },
      ar: {
        x: ['لن تُجرى مقابلة', 'لن تُجرى مقابلة', 'المقابلة التي كنت ستجريها لن تُجرى. تجد السبب في ملف المترشّح.', 'فتح الترشيحات'],
        dossier: ['لن تُجرى مقابلة', 'لن تُجرى مقابلة', 'المقابلة التي كنت ستجريها لن تُجرى. تجد السبب في ملف المترشّح.', 'فتح الترشيح'],
      },
      es: {
        x: ['Una entrevista no tendrá lugar', 'Una entrevista no tendrá lugar', 'La entrevista que usted dirigía no tendrá lugar. El motivo está en el expediente del candidato.', 'Abrir las candidaturas'],
        dossier: ['Una entrevista no tendrá lugar', 'Una entrevista no tendrá lugar', 'La entrevista que usted dirigía no tendrá lugar. El motivo está en el expediente del candidato.', 'Abrir la candidatura'],
      },
      pt: {
        x: ['Uma entrevista não se realizará', 'Uma entrevista não se realizará', 'A entrevista que conduzia não se realizará. O motivo está no processo do candidato.', 'Abrir as candidaturas'],
        dossier: ['Uma entrevista não se realizará', 'Uma entrevista não se realizará', 'A entrevista que conduzia não se realizará. O motivo está no processo do candidato.', 'Abrir a candidatura'],
      },
    },
  },
  versement_coordonnees_a_valider: {
    repli: '/comptable/paiements/beneficiaires',
    textes: {
      fr: { x: ['Des coordonnées de versement sont à valider', 'Coordonnées à valider', 'Des coordonnées de versement sont à valider.', 'Ouvrir les bénéficiaires'] },
      en: { x: ['Payout details are to be approved', 'Details to approve', 'Payout details are waiting to be approved.', 'Open the payees'] },
      ar: { x: ['بيانات تحويل تنتظر الاعتماد', 'بيانات تنتظر الاعتماد', 'بيانات تحويل تنتظر الاعتماد.', 'فتح المستفيدين'] },
      es: { x: ['Hay datos de cobro por validar', 'Datos por validar', 'Hay datos de cobro por validar.', 'Abrir los beneficiarios'] },
      pt: { x: ['Há dados de recebimento a validar', 'Dados a validar', 'Há dados de recebimento a validar.', 'Abrir os beneficiários'] },
    },
  },
  versement_coordonnees_validees: {
    repli: '/compte/paiements-recus',
    textes: {
      fr: { x: ['Vos coordonnées de versement sont validées', 'Coordonnées de versement validées', 'Vos coordonnées de versement sont validées.', 'Voir mes versements'] },
      en: { x: ['Your payout details are approved', 'Payout details approved', 'Your payout details are approved.', 'View my payouts'] },
      ar: { x: ['اعتُمدت بيانات تحويلك', 'اعتُمدت بيانات التحويل', 'اعتُمدت بيانات تحويلك.', 'عرض تحويلاتي'] },
      es: { x: ['Sus datos de cobro están validados', 'Datos de cobro validados', 'Sus datos de cobro están validados.', 'Ver mi paga'] },
      pt: { x: ['Os seus dados de recebimento estão validados', 'Dados de recebimento validados', 'Os seus dados de recebimento estão validados.', 'Ver os meus recebimentos'] },
    },
  },
}

/// Les modeles du quotidien dans une langue, composes avec l'avis de cette langue (salut, note, bouton).
export function quotidien(langue: LangueQuotidien, avis: Avis): Record<string, Fabrique> {
  const sortie: Record<string, Fabrique> = {}
  for (const [cle, e] of Object.entries(QUOTIDIEN)) {
    sortie[cle] = (d) => {
      const v = e.variante ? e.variante(d) : 'x'
      const [sujet, titre, phrase, bouton] = e.textes[langue][v] ?? e.textes[langue].x ?? Object.values(e.textes[langue])[0]
      return avis(d, sujet, titre, phrase, bouton, e.repli)
    }
  }
  return sortie
}
