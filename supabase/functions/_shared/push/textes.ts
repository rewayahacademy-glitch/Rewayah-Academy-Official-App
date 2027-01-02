// PUSH-1 : les textes des notifications push, en francais, en arabe et (H25, 18/12/2026) en anglais ; depuis le
// 02/01/2027, tous aussi en espagnol et en portugais.
//
// Regle du garde-cap (le texte se lit sur un ecran verrouille) : jamais de nom
// de personne, jamais de montant, jamais de motif de signalement. Le detail se
// lit dans l'application, apres connexion. Vocabulaire : competence
// mots-rewayah (Classe, la direction, masculin generique, vouvoiement, pas de
// tiret long, aucun emoji, aucun code interne).
//
// Titre court (40 caracteres au plus), texte d'une phrase (120 au plus) qui dit
// le fait et le geste attendu.

/// Les langues de l'application, toutes completes depuis le 02/01/2027. Le peul (`ff`) n'a pas de textes ecrits
/// (`modeles_ecrits` faux) : il lit le francais, comme toute langue inconnue.
export type Langue = 'fr' | 'ar' | 'en' | 'es' | 'pt'

export interface TextePush {
  titre: string
  texte: string
}

export const TITRE = 'Rewayah Academy'

const STAFF = new Set(['direction', 'comptable'])
const estStaff = (p: string | null) => p !== null && STAFF.has(p)
const estFamille = (p: string | null) => p === 'foyer' || p === 'soi'

type Choix = (portee: string | null) => string
// H25 (18/12/2026) : chaque evenement a sa ligne anglaise, lue par toute personne de langue anglaise (avant ce lot,
// seuls cinq evenements l'avaient ; les autres partaient en francais). 02/01/2027 : chaque evenement a aussi ses lignes
// espagnole et portugaise ; toute autre langue (peul) se lit en francais.
type Ligne = { fr: string | Choix; ar: string | Choix; en: string | Choix; es: string | Choix; pt: string | Choix }

/// Les textes au singulier, par evenement.
export const TEXTES: Record<string, Ligne> = {
  seance_annulee: {
    fr: 'Une séance est annulée : consultez le planning dans l\'application.',
    ar: 'أُلغيت حصة: اطّلعوا على الجدول في التطبيق.',
    en: 'A session is cancelled: check the schedule in the app.',
    es: 'Una sesión está anulada: consulte el calendario en la aplicación.',
    pt: 'Uma sessão está anulada: consulte o calendário na aplicação.',
  },
  seance_deplacee: {
    fr: 'Une séance est déplacée : consultez la nouvelle date dans l\'application.',
    ar: 'نُقلت حصة إلى موعد جديد: اطّلعوا عليه في التطبيق.',
    en: 'A session is moved: check the new date in the app.',
    es: 'Una sesión cambia de fecha: consulte la nueva en la aplicación.',
    pt: 'Uma sessão mudou de data: consulte a nova na aplicação.',
  },
  // Le code dit « enseignante » ; on ecrit toujours « enseignant absent ».
  enseignante_absente: {
    fr: (p) => estStaff(p)
      ? 'Un enseignant est absent : trouvez un remplaçant dans l\'application.'
      : 'L\'enseignant est absent pour une séance : suivez la suite dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'معلم غائب: ابحثوا عن بديل في التطبيق.'
      : 'المعلم غائب عن حصة: تابعوا المستجدات في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A teacher is absent: find a replacement in the app.'
      : 'The teacher is absent for a session: follow what happens next in the app.',
    es: (p) => estStaff(p)
      ? 'Un profesor está ausente: busque un sustituto en la aplicación.'
      : 'El profesor está ausente en una sesión: siga las novedades en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Um professor está ausente: procure um substituto na aplicação.'
      : 'O professor está ausente numa sessão: acompanhe as novidades na aplicação.',
  },
  remplacement_propose: {
    fr: 'Un remplacement vous est proposé : répondez dans l\'application.',
    ar: 'عُرض عليكم تعويض حصة: أجيبوا في التطبيق.',
    en: 'A replacement is offered to you: reply in the app.',
    es: 'Se le propone una sustitución: responda en la aplicación.',
    pt: 'É-lhe proposta uma substituição: responda na aplicação.',
  },
  // H17 (18/12/2026) : le remplacant retenu a sa propre phrase (portee « remplacant_maintenant » : la seance a
  // commence ; « remplacant » : elle est a venir) ; l'equipe garde la phrase generale.
  // COURS EN DIRECT (01/01/2027) : « remplace », a celui qui tenait le cours ; le nom se lit dans l'application.
  remplacement_pris: {
    fr: (p) => p === 'remplace'
      ? 'La direction a confié ce cours à quelqu\'un d\'autre : vous n\'avez plus à entrer dans la salle.'
      : p === 'remplacant_maintenant'
      ? 'La séance vous est confiée : entrez dans la salle maintenant, le cours a commencé.'
      : p === 'remplacant'
        ? 'Une séance vous est confiée en remplacement : consultez votre journée dans l\'application.'
        : 'Le remplacement est attribué : consultez votre journée dans l\'application.',
    ar: (p) => p === 'remplace'
      ? 'أسندت الإدارة هذه الحصة إلى غيركم، فلا حاجة إلى دخول القاعة.'
      : p === 'remplacant_maintenant'
      ? 'أُسندت إليكم الحصة: ادخلوا القاعة الآن، فقد بدأ الدرس.'
      : p === 'remplacant'
        ? 'أُسندت إليكم حصة تعويض: اطّلعوا على يومكم في التطبيق.'
        : 'أُسند التعويض: اطّلعوا على يومكم في التطبيق.',
    en: (p) => p === 'remplace'
      ? 'The management has asked someone else to teach this lesson: you no longer need to be in the room.'
      : p === 'remplacant_maintenant'
      ? 'The session is assigned to you: enter the room now, the lesson has started.'
      : p === 'remplacant'
      ? 'A session is assigned to you as a replacement: see your day in the app.'
      : 'The replacement is assigned: see your day in the app.',
    es: (p) => p === 'remplace'
      ? 'La dirección ha confiado esta clase a otra persona: ya no tiene que entrar en la sala.'
      : p === 'remplacant_maintenant'
      ? 'Se le confía la sesión: entre en la sala ahora, la sesión ya ha empezado.'
      : p === 'remplacant'
      ? 'Se le confía una sesión como sustituto: consulte su jornada en la aplicación.'
      : 'La sustitución ha sido asignada: consulte su jornada en la aplicación.',
    pt: (p) => p === 'remplace'
      ? 'A direção confiou esta aula a outra pessoa: já não precisa de entrar na sala.'
      : p === 'remplacant_maintenant'
      ? 'A sessão é-lhe confiada: entre na sala agora, a sessão já começou.'
      : p === 'remplacant'
      ? 'É-lhe confiada uma sessão como substituto: consulte o seu dia na aplicação.'
      : 'A substituição foi atribuída: consulte o seu dia na aplicação.',
  },
  remplacement_designe_admin: {
    fr: 'La direction vous a désigné pour un remplacement : consultez la séance dans l\'application.',
    ar: 'عيّنتكم الإدارة لتعويض حصة: اطّلعوا عليها في التطبيق.',
    en: 'The management has chosen you for a replacement: see the session in the app.',
    es: 'La dirección le ha designado para una sustitución: consulte la sesión en la aplicación.',
    pt: 'A direção designou-o para uma substituição: consulte a sessão na aplicação.',
  },
  remplacement_pre_alerte: {
    fr: 'Un remplacement se prépare : dites si vous êtes disponible dans l\'application.',
    ar: 'يجري التحضير لتعويض حصة: أعلنوا استعدادكم في التطبيق.',
    en: 'A replacement is being prepared: say whether you are available in the app.',
    es: 'Se prepara una sustitución: indique si está disponible en la aplicación.',
    pt: 'Está a preparar-se uma substituição: indique se está disponível na aplicação.',
  },
  remplacement_avertissement: {
    fr: 'Vous n\'êtes pas dans la salle : rejoignez-la maintenant.',
    ar: 'لستم في القاعة: انضموا إليها الآن.',
    en: 'You are not in the room: join it now.',
    es: 'No está en la sala: entre ahora.',
    pt: 'Não está na sala: entre agora.',
  },
  remplacement_inutile: {
    fr: 'Le remplacement n\'est plus nécessaire : merci de votre disponibilité.',
    ar: 'لم يعد التعويض ضروريًا: شكرًا لاستعدادكم.',
    en: 'The replacement is no longer needed: thank you for being available.',
    es: 'La sustitución ya no es necesaria: gracias por su disponibilidad.',
    pt: 'A substituição já não é necessária: obrigado pela sua disponibilidade.',
  },
  remplacement_personne_en_salle: {
    fr: 'Personne n\'est dans la salle d\'une classe : trouvez un remplaçant ou prévenez les familles.',
    ar: 'لا أحد في قاعة أحد الفصول: ابحثوا عن بديل أو أبلغوا الأسر.',
    en: 'Nobody is in the room of a class: find a replacement or inform the families.',
    es: 'No hay nadie en la sala de una clase: busque un sustituto o avise a las familias.',
    pt: 'Ninguém está na sala de uma turma: procure um substituto ou avise as famílias.',
  },
  // HORLOGE-ET-LIEU (I1, 13/11/2026) : l'annonce d'un changement d'heure (portee
  // `heure_ete`, `heure_hiver`, `heure_classe`) et le refus d'une conversion
  // (`conversion_refusee`, direction) ont leur propre texte, vrai et sans prenom ;
  // tout autre changement de creneau garde la phrase de l'horaire.
  creneau_change: {
    fr: (p) => p === 'heure_ete'
      ? 'L\'heure de votre cours change avec le passage à l\'heure d\'été. Ouvrez l\'application.'
      : p === 'heure_hiver'
      ? 'L\'heure de votre cours change avec le passage à l\'heure d\'hiver. Ouvrez l\'application.'
      : p === 'heure_classe'
      ? 'L\'heure de votre cours change avec un changement d\'heure. Ouvrez l\'application.'
      : p === 'conversion_refusee'
      ? 'Une classe n\'a pas pu passer à l\'heure de La Mecque : consultez les classes dans l\'application.'
      : 'L\'horaire de la classe change : consultez le nouvel horaire dans l\'application.',
    ar: (p) => p === 'heure_ete'
      ? 'تتغيّر ساعة حصتكم مع الانتقال إلى التوقيت الصيفي. افتحوا التطبيق.'
      : p === 'heure_hiver'
      ? 'تتغيّر ساعة حصتكم مع الانتقال إلى التوقيت الشتوي. افتحوا التطبيق.'
      : p === 'heure_classe'
      ? 'تتغيّر ساعة حصتكم بسبب تغيير الساعة. افتحوا التطبيق.'
      : p === 'conversion_refusee'
      ? 'تعذّر نقل فصل إلى توقيت مكة المكرمة: اطّلعوا على الفصول في التطبيق.'
      : 'تغيّر موعد الفصل: اطّلعوا على الموعد الجديد في التطبيق.',
    en: (p) => p === 'heure_ete'
      ? 'The time of your lesson changes with summer time. Open the app.'
      : p === 'heure_hiver'
      ? 'The time of your lesson changes with winter time. Open the app.'
      : p === 'heure_classe'
      ? 'The time of your lesson changes with a clock change. Open the app.'
      : p === 'conversion_refusee'
      ? 'A class could not move to Makkah time: check the classes in the app.'
      : 'The class schedule changes: check the new schedule in the app.',
    es: (p) => p === 'heure_ete'
      ? 'La hora de su clase cambia con el horario de verano. Abra la aplicación.'
      : p === 'heure_hiver'
      ? 'La hora de su clase cambia con el horario de invierno. Abra la aplicación.'
      : p === 'heure_classe'
      ? 'La hora de su clase cambia por un cambio de hora. Abra la aplicación.'
      : p === 'conversion_refusee'
      ? 'Una clase no ha podido pasar a la hora de La Meca: consulte las clases en la aplicación.'
      : 'Cambia el horario de la clase: consulte el nuevo horario en la aplicación.',
    pt: (p) => p === 'heure_ete'
      ? 'A hora da sua aula muda com a hora de verão. Abra a aplicação.'
      : p === 'heure_hiver'
      ? 'A hora da sua aula muda com a hora de inverno. Abra a aplicação.'
      : p === 'heure_classe'
      ? 'A hora da sua aula muda por causa de uma mudança de hora. Abra a aplicação.'
      : p === 'conversion_refusee'
      ? 'Uma turma não pôde passar para a hora de Meca: consulte as turmas na aplicação.'
      : 'O horário da turma mudou: consulte o novo horário na aplicação.',
  },
  // H18 (18/12/2026) : le tuteur, hors de la salle, recoit aussi ce push ; « restez-y » ne s'adresse qu'a l'eleve.
  titulaire_en_retard: {
    fr: (p) => estStaff(p)
      ? 'Un enseignant n\'est pas dans sa salle : un remplaçant est recherché.'
      : p === 'foyer'
      ? 'L\'enseignant n\'est pas encore dans la salle : un remplaçant est recherché.'
      : 'L\'enseignant n\'est pas dans la salle : restez-y, un remplaçant est recherché.',
    ar: (p) => estStaff(p)
      ? 'معلم ليس في قاعته: يجري البحث عن بديل.'
      : p === 'foyer'
      ? 'المعلم ليس في القاعة بعد: يجري البحث عن بديل.'
      : 'المعلم ليس في القاعة: ابقوا فيها، يجري البحث عن بديل.',
    en: (p) => estStaff(p)
      ? 'A teacher is not in their room: a replacement is being sought.'
      : p === 'foyer'
      ? 'The teacher is not in the room yet: a replacement is being sought.'
      : 'The teacher is not in the room: stay there, a replacement is being sought.',
    es: (p) => estStaff(p)
      ? 'Un profesor no está en su sala: se busca un sustituto.'
      : p === 'foyer'
      ? 'El profesor aún no está en la sala: se busca un sustituto.'
      : 'El profesor no está en la sala: quédese en ella, se busca un sustituto.',
    pt: (p) => estStaff(p)
      ? 'Um professor não está na sua sala: procura-se um substituto.'
      : p === 'foyer'
      ? 'O professor ainda não está na sala: procura-se um substituto.'
      : 'O professor não está na sala: fique nela, procura-se um substituto.',
  },
  // H18 : une seule phrase quand un remplacant prend le cours deja commence (le tuteur en push).
  remplacant_arrive: {
    fr: (p) => p === 'tenu_direction'
      ? 'La direction donne elle-même le cours d\'aujourd\'hui.'
      : p === 'soi'
      ? 'Un remplaçant arrive pour donner le cours : restez dans la salle.'
      : 'Un remplaçant arrive pour donner le cours.',
    ar: (p) => p === 'tenu_direction'
      ? 'تتولّى الإدارة بنفسها درس اليوم.'
      : p === 'soi'
      ? 'بديل في الطريق لإعطاء الدرس: ابقوا في القاعة.'
      : 'بديل في الطريق لإعطاء الدرس.',
    en: (p) => p === 'tenu_direction'
      ? 'Today\'s lesson is being taught by the management.'
      : p === 'soi'
      ? 'A replacement is coming to give the lesson: stay in the room.'
      : 'A replacement is coming to give the lesson.',
    es: (p) => p === 'tenu_direction'
      ? 'Hoy la clase la da la propia dirección.'
      : p === 'soi'
      ? 'Llega un profesor sustituto para dar la clase: quédese en la sala.'
      : 'Llega un profesor sustituto para dar la clase.',
    pt: (p) => p === 'tenu_direction'
      ? 'Hoje a aula é dada pela própria direção.'
      : p === 'soi'
      ? 'Chega um professor substituto para dar a aula: fique na sala.'
      : 'Chega um professor substituto para dar a aula.',
  },
  // H18 : la nouvelle date d'une seance reportee, fixee par l'enseignant, la direction ou l'application.
  seance_reportee_fixee: {
    fr: 'La séance reportée a sa nouvelle date : consultez-la dans l\'application.',
    ar: 'حُدّد الموعد الجديد للحصة المؤجّلة: اطّلعوا عليه في التطبيق.',
    en: 'The postponed session has its new date: see it in the app.',
    es: 'La sesión aplazada ya tiene nueva fecha: consúltela en la aplicación.',
    pt: 'A sessão adiada já tem nova data: consulte-a na aplicação.',
  },
  // Directeur, 25/12/2026 : personne n'a fixe la nouvelle date a temps. L'enseignant de la classe et la direction sont
  // relances, une seule fois ; l'application ne fixe jamais la date elle-meme, et la famille ne recoit rien.
  seance_reportee_sans_date: {
    fr: (p) => p === 'classe'
      ? 'Votre séance reportée attend toujours sa nouvelle date : fixez-la dans l\'application.'
      : 'Une séance reportée attend toujours sa nouvelle date : fixez-la dans le planning.',
    ar: (p) => p === 'classe'
      ? 'ما زالت حصتكم المؤجّلة تنتظر موعدها الجديد: حدّدوه في التطبيق.'
      : 'ما زالت حصة مؤجّلة تنتظر موعدها الجديد: حدّدوه في الجدول.',
    en: (p) => p === 'classe'
      ? 'Your postponed session still has no new date: set it in the app.'
      : 'A postponed session still has no new date: set it in the schedule.',
    es: (p) => p === 'classe'
      ? 'Su sesión aplazada sigue sin nueva fecha: fíjela en la aplicación.'
      : 'Una sesión aplazada sigue sin nueva fecha: fíjela en el calendario.',
    pt: (p) => p === 'classe'
      ? 'A sua sessão adiada continua sem nova data: defina-a na aplicação.'
      : 'Uma sessão adiada continua sem nova data: defina-a no calendário.',
  },
  seance_reportee: {
    fr: (p) => estStaff(p)
      ? 'Une séance est reportée : fixez la nouvelle date dans l\'application.'
      : 'Une séance est reportée : la nouvelle date sera donnée dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'أُجّلت حصة: حدّدوا الموعد الجديد في التطبيق.'
      : 'أُجّلت حصة: سيُعلَن الموعد الجديد في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A session is postponed: set the new date in the app.'
      : 'A session is postponed: the new date will be given in the app.',
    es: (p) => estStaff(p)
      ? 'Una sesión se aplaza: fije la nueva fecha en la aplicación.'
      : 'Una sesión se aplaza: la nueva fecha se indicará en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Uma sessão é adiada: defina a nova data na aplicação.'
      : 'Uma sessão é adiada: a nova data será indicada na aplicação.',
  },
  classe_validee: {
    fr: 'Votre classe est prête : consultez-la dans l\'application.',
    ar: 'فصلكم جاهز: اطّلعوا عليه في التطبيق.',
    en: 'Your class is ready: see it in the app.',
    es: 'Su clase está lista: consúltela en la aplicación.',
    pt: 'A sua turma está pronta: consulte-a na aplicação.',
  },
  classe_creee: {
    fr: 'Une nouvelle classe est créée : consultez-la dans l\'application.',
    ar: 'أُنشئ فصل جديد: اطّلعوا عليه في التطبيق.',
    en: 'A new class is created: see it in the app.',
    es: 'Se ha creado una clase nueva: consúltela en la aplicación.',
    pt: 'Foi criada uma nova turma: consulte-a na aplicação.',
  },
  classe_changee: {
    fr: 'La classe a changé : consultez les détails dans l\'application.',
    ar: 'طرأ تغيير على الفصل: اطّلعوا على التفاصيل في التطبيق.',
    en: 'The class has changed: see the details in the app.',
    es: 'La clase ha cambiado: consulte los detalles en la aplicación.',
    pt: 'A turma mudou: consulte os detalhes na aplicação.',
  },
  classe_supprimee: {
    fr: 'La classe est fermée : la direction vous donne la suite dans l\'application.',
    ar: 'أُغلق الفصل: تُعلمكم الإدارة بما يلي في التطبيق.',
    en: 'The class has closed: you will find what happens next in the app.',
    es: 'La clase se ha cerrado: la dirección le indica los próximos pasos en la aplicación.',
    pt: 'A turma foi encerrada: a direção indica-lhe os próximos passos na aplicação.',
  },
  // SUIVI-ATTENTE (S5, S8) : l'enseignant (portee « classe ») a sa propre
  // phrase et le geste « Me presenter » ; la famille et l'eleve adulte lisent
  // que l'enseignant est affecte. Aucun prenom, d'enfant ou d'enseignant.
  enseignant_affecte: {
    fr: (p) => p === 'classe'
      ? 'Une classe vous est confiée : présentez-vous aux familles dans l\'application.'
      : 'Un enseignant est affecté à la classe : consultez le suivi dans l\'application.',
    ar: (p) => p === 'classe'
      ? 'أُسند إليكم فصل: عرّفوا بأنفسكم للأسر في التطبيق.'
      : 'عُيّن معلم للفصل: اطّلعوا على المتابعة في التطبيق.',
    en: (p) => p === 'classe'
      ? 'A class is entrusted to you: introduce yourself to the families in the app.'
      : 'A teacher is assigned to the class: see the follow-up in the app.',
    es: (p) => p === 'classe'
      ? 'Se le confía una clase: preséntese a las familias en la aplicación.'
      : 'La clase ya tiene profesor: consulte el seguimiento en la aplicación.',
    pt: (p) => p === 'classe'
      ? 'É-lhe confiada uma turma: apresente-se às famílias na aplicação.'
      : 'A turma já tem professor: consulte o acompanhamento na aplicação.',
  },
  // SUIVI-ATTENTE (S8) : « Tout est pret », a la famille ou a l'eleve adulte ; jamais
  // a un enfant, aucun prenom.
  // CY-S1 (01/12/2026) : la veille du premier cours, a la famille ou a l'eleve adulte ; jamais a un enfant.
  premier_cours_demain: {
    fr: 'Le premier cours a lieu demain : retrouvez l\'heure dans l\'application.',
    ar: 'الحصة الأولى غدًا: اطّلعوا على الموعد في التطبيق.',
    en: 'The first lesson is tomorrow: find the time in the app.',
    es: 'La primera clase es mañana: consulte la hora en la aplicación.',
    pt: 'A primeira aula é amanhã: veja a hora na aplicação.',
  },
  tout_est_pret: {
    fr: 'Tout est prêt pour le premier cours : consultez le suivi dans l\'application.',
    ar: 'كل شيء جاهز للحصة الأولى: اطّلعوا على المتابعة في التطبيق.',
    en: 'Everything is ready for the first lesson: see the follow-up in the app.',
    es: 'Todo está listo para la primera clase: consulte el seguimiento en la aplicación.',
    pt: 'Tudo está pronto para a primeira aula: consulte o acompanhamento na aplicação.',
  },
  enseignant_change: {
    fr: 'L\'enseignant de la classe change : consultez la classe dans l\'application.',
    ar: 'تغيّر معلم الفصل: اطّلعوا على الفصل في التطبيق.',
    en: 'The teacher of the class changes: see the class in the app.',
    es: 'Cambia el profesor de la clase: consulte la clase en la aplicación.',
    pt: 'O professor da turma mudou: consulte a turma na aplicação.',
  },
  eleve_inscrit: {
    fr: (p) => estFamille(p)
      ? 'L\'inscription dans la classe est faite : consultez l\'horaire dans l\'application.'
      : estStaff(p)
      ? 'Un élève est inscrit dans une classe : consultez la classe dans l\'application.'
      : 'Un élève rejoint votre classe : consultez la liste dans l\'application.',
    ar: (p) => estFamille(p)
      ? 'تمّ التسجيل في الفصل: اطّلعوا على الموعد في التطبيق.'
      : estStaff(p)
      ? 'سُجّل طالب في فصل: اطّلعوا على الفصل في التطبيق.'
      : 'ينضم طالب إلى فصلكم: اطّلعوا على القائمة في التطبيق.',
    en: (p) => estFamille(p)
      ? 'The enrolment in the class is done: see the schedule in the app.'
      : estStaff(p)
      ? 'A student is enrolled in a class: see the class in the app.'
      : 'A student joins your class: see the list in the app.',
    es: (p) => estFamille(p)
      ? 'La inscripción en la clase está hecha: consulte el horario en la aplicación.'
      : estStaff(p)
      ? 'Un alumno se ha inscrito en una clase: consulte la clase en la aplicación.'
      : 'Un alumno se une a su clase: consulte la lista en la aplicación.',
    pt: (p) => estFamille(p)
      ? 'A inscrição na turma está feita: consulte o horário na aplicação.'
      : estStaff(p)
      ? 'Um aluno foi inscrito numa turma: consulte a turma na aplicação.'
      : 'Um aluno junta-se à sua turma: consulte a lista na aplicação.',
  },
  eleve_retire: {
    // Garde-cap, 07/11 : l'eleve adulte lui-meme (portee « soi »).
    fr: (p) => p === 'soi'
      ? 'Vous ne faites plus partie d\'une Classe.'
      : estFamille(p)
      ? 'Un élève du foyer quitte une classe : consultez le détail dans l\'application.'
      : estStaff(p)
      ? 'Un élève est retiré d\'une classe : consultez la classe dans l\'application.'
      : 'Un élève quitte votre classe : consultez la liste à jour dans l\'application.',
    ar: (p) => p === 'soi'
      ? 'لم تعودوا ضمن أحد الفصول.'
      : estFamille(p)
      ? 'غادر أحد طلاب الأسرة فصلًا: اطّلعوا على التفاصيل في التطبيق.'
      : estStaff(p)
      ? 'سُحب طالب من فصل: اطّلعوا على الفصل في التطبيق.'
      : 'يغادر طالب فصلكم: اطّلعوا على القائمة المحدّثة في التطبيق.',
    en: (p) => p === 'soi'
      ? 'You are no longer part of a Class.'
      : estFamille(p)
      ? 'A student of the household leaves a class: see the details in the app.'
      : estStaff(p)
      ? 'A student is removed from a class: see the class in the app.'
      : 'A student leaves your class: see the updated list in the app.',
    es: (p) => p === 'soi'
      ? 'Ya no forma parte de una clase.'
      : estFamille(p)
      ? 'Un alumno de la familia deja una clase: consulte el detalle en la aplicación.'
      : estStaff(p)
      ? 'Un alumno ha salido de una clase: consulte la clase en la aplicación.'
      : 'Un alumno deja su clase: consulte la lista actualizada en la aplicación.',
    pt: (p) => p === 'soi'
      ? 'Já não faz parte de uma turma.'
      : estFamille(p)
      ? 'Um aluno da família deixa uma turma: consulte o detalhe na aplicação.'
      : estStaff(p)
      ? 'Um aluno saiu de uma turma: consulte a turma na aplicação.'
      : 'Um aluno deixa a sua turma: consulte a lista atualizada na aplicação.',
  },
  demande_recue: {
    fr: (p) => estStaff(p)
      ? 'Une nouvelle demande d\'inscription est arrivée : examinez-la dans l\'application.'
      : 'Votre demande est bien reçue : suivez-la dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'وصل طلب تسجيل جديد: ادرسوه في التطبيق.'
      : 'وصل طلبكم: تابعوه في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A new enrolment request has arrived: review it in the app.'
      : 'Your request is received: follow it in the app.',
    es: (p) => estStaff(p)
      ? 'Ha llegado una nueva solicitud de inscripción: examínela en la aplicación.'
      : 'Hemos recibido su solicitud: sígala en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Chegou um novo pedido de inscrição: examine-o na aplicação.'
      : 'Recebemos o seu pedido: acompanhe-o na aplicação.',
  },
  demande_close: {
    fr: (p) => estStaff(p)
      ? 'Une demande est close : consultez-la dans l\'application.'
      : 'Votre demande est close : consultez la réponse dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'أُغلق طلب: اطّلعوا عليه في التطبيق.'
      : 'أُغلق طلبكم: اطّلعوا على الرد في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A request is closed: see it in the app.'
      : 'Your request is closed: see the answer in the app.',
    es: (p) => estStaff(p)
      ? 'Se ha cerrado una solicitud: consúltela en la aplicación.'
      : 'Su solicitud está cerrada: consulte la respuesta en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Um pedido foi encerrado: consulte-o na aplicação.'
      : 'O seu pedido está encerrado: consulte a resposta na aplicação.',
  },
  demande_presentation: {
    fr: 'Une demande de présentation est reçue : ouvrez-la dans l\'application.',
    ar: 'وصل طلب تقديم: افتحوه في التطبيق.',
    en: 'A presentation request is received: open it in the app.',
    es: 'Ha llegado una solicitud de presentación: ábrala en la aplicación.',
    pt: 'Chegou um pedido de apresentação: abra-o na aplicação.',
  },
  controle_mission_attribuee: {
    fr: 'Une mission de contrôle vous est attribuée : ouvrez-la dans l\'application.',
    ar: 'أُسندت إليكم مهمة مراقبة: افتحوها في التطبيق.',
    en: 'A check mission is assigned to you: open it in the app.',
    es: 'Se le asigna un encargo de supervisión: ábralo en la aplicación.',
    pt: 'Foi-lhe atribuída uma missão de supervisão: abra-a na aplicação.',
  },
  controle_mission_non_controlee: {
    fr: 'Une mission de contrôle n\'a pas été faite : consultez-la dans l\'application.',
    ar: 'بقيت مهمة مراقبة دون تحقق: اطّلعوا عليها في التطبيق.',
    en: 'A check mission was not done: see it in the app.',
    es: 'Un encargo de supervisión no se ha hecho: consúltelo en la aplicación.',
    pt: 'Uma missão de supervisão não foi feita: consulte-a na aplicação.',
  },
  // 01/01/2027 (portee « premier ») : l'eleve vient d'etre place dans une classe. Ni prenom ni somme sur un ecran verrouille.
  paiement_relance: {
    fr: (p) => p === 'premier'
      ? 'Une classe est trouvée : réglez le premier paiement pour confirmer la place et entrer en cours.'
      : 'Le paiement du mois arrive bientôt : réglez-le dans l\'application.',
    ar: (p) => p === 'premier'
      ? 'وجدنا لكم فصلًا: سدّدوا الدفعة الأولى لتأكيد المكان والدخول إلى الحصص.'
      : 'يحين قريبًا موعد دفعة الشهر: سدّدوها في التطبيق.',
    en: (p) => p === 'premier'
      ? 'A class has been found: make the first payment to confirm the place and join the lessons.'
      : 'The payment for the month is due soon: pay it in the app.',
    es: (p) => p === 'premier'
      ? 'Ya hay una clase: haga el primer pago para confirmar la plaza y entrar en clase.'
      : 'El pago del mes vence pronto: páguelo en la aplicación.',
    pt: (p) => p === 'premier'
      ? 'Já há uma turma: faça o primeiro pagamento para confirmar a vaga e entrar nas aulas.'
      : 'O pagamento do mês vence em breve: pague na aplicação.',
  },
  acces_suspendu_paiement: {
    fr: 'L\'accès à la classe est suspendu faute de paiement : réglez-le dans l\'application.',
    ar: 'أُوقف الوصول إلى الفصل لعدم وصول الدفعة: سدّدوها في التطبيق.',
    en: 'Access to the class is suspended for lack of payment: pay it in the app.',
    es: 'El acceso a la clase está suspendido por falta de pago: pague en la aplicación.',
    pt: 'O acesso à turma está suspenso por falta de pagamento: pague na aplicação.',
  },
  acces_retabli_paiement: {
    fr: 'Le paiement est arrivé : l\'accès à la classe est rétabli.',
    ar: 'وصلت الدفعة: أُعيد الوصول إلى الفصل.',
    en: 'The payment has arrived: access to the class is restored.',
    es: 'El pago ha llegado: ya puede volver a entrar en la clase.',
    pt: 'O pagamento chegou: o acesso à turma foi reposto.',
  },
  // PAIEMENT A VERIFIER (25/12/2026) : Stripe a encaisse une autre somme que celle demandee ; la famille ne paie pas deux
  // fois. Puis la verification est terminee.
  paiement_a_verifier: {
    fr: 'Votre paiement est à vérifier : ne payez pas une seconde fois, la direction s\'en occupe.',
    ar: 'لا تدفعوا مرة ثانية: وصلنا مبلغ من دفعتكم، والإدارة تتحقق منه.',
    en: 'Please don\'t pay again: we are checking the payment you made.',
    es: 'No pague otra vez: estamos comprobando el pago que ha hecho.',
    pt: 'Não pague outra vez: estamos a verificar o pagamento que fez.',
  },
  paiement_verifie: {
    fr: 'La vérification de votre paiement est terminée : voyez dans l\'application s\'il reste à payer.',
    ar: 'انتهينا من التحقق من دفعتكم: انظروا في التطبيق هل بقي عليكم شيء.',
    en: 'We have finished checking your payment: see in the app if anything is left to pay.',
    es: 'Hemos terminado de comprobar su pago: vea en la aplicación si queda algo por pagar.',
    pt: 'Terminámos de verificar o seu pagamento: veja na aplicação se falta pagar alguma coisa.',
  },
  paiement_recu: {
    fr: (p) => estStaff(p)
      ? 'Un paiement est arrivé : consultez-le dans l\'application.'
      : 'Votre paiement est arrivé : le solde est à jour dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'وصلت دفعة: اطّلعوا عليها في التطبيق.'
      : 'وصلت دفعتكم: الرصيد محدَّث في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A payment has arrived: see it in the app.'
      : 'Your payment has arrived: the balance is up to date in the app.',
    es: (p) => estStaff(p)
      ? 'Ha llegado un pago: consúltelo en la aplicación.'
      : 'Su pago ha llegado: el saldo está al día en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Chegou um pagamento: consulte-o na aplicação.'
      : 'O seu pagamento chegou: o saldo está atualizado na aplicação.',
  },
  remboursement_effectue: {
    fr: 'Un remboursement est effectué : le solde est à jour dans l\'application.',
    ar: 'تمّ استرداد مبلغ: الرصيد محدَّث في التطبيق.',
    en: 'A refund is made: the balance is up to date in the app.',
    es: 'Se ha hecho un reembolso: el saldo está al día en la aplicación.',
    pt: 'Foi feito um reembolso: o saldo está atualizado na aplicação.',
  },
  litige_ouvert: {
    fr: (p) => estStaff(p)
      ? 'Un paiement est contesté auprès de la banque : traitez la contestation dans l\'application.'
      : 'Un paiement est contesté auprès de la banque : consultez le détail dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'دفعة معترَض عليها لدى البنك: عالجوا الاعتراض في التطبيق.'
      : 'دفعة معترَض عليها لدى البنك: اطّلعوا على التفاصيل في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A payment is disputed with the bank: handle the dispute in the app.'
      : 'A payment is disputed with the bank: see the details in the app.',
    es: (p) => estStaff(p)
      ? 'Se ha impugnado un pago ante el banco: trate la impugnación en la aplicación.'
      : 'Se ha impugnado un pago ante el banco: consulte el detalle en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Um pagamento foi contestado junto do banco: trate a contestação na aplicação.'
      : 'Um pagamento foi contestado junto do banco: consulte o detalhe na aplicação.',
  },
  litige_clos: {
    fr: 'La contestation d\'un paiement est close : consultez l\'issue dans l\'application.',
    ar: 'أُغلق الاعتراض على دفعة: اطّلعوا على النتيجة في التطبيق.',
    en: 'The dispute over a payment is closed: see the outcome in the app.',
    es: 'La impugnación de un pago está cerrada: consulte el resultado en la aplicación.',
    pt: 'A contestação de um pagamento está encerrada: consulte o resultado na aplicação.',
  },
  // #Ra_staff (directeur, 14/11/2026) : l'equipe se nomme ainsi dans toute
  // interaction, isolee de gauche a droite.
  message_academie_eleve: {
    fr: '\u2066#Ra_staff\u2069 vous a écrit : lisez le message dans l\'application.',
    ar: 'كتب إليكم \u2066#Ra_staff\u2069: اقرؤوا الرسالة في التطبيق.',
    en: '\u2066#Ra_staff\u2069 wrote to you: read the message in the app.',
    es: '\u2066#Ra_staff\u2069 le ha escrito: lea el mensaje en la aplicación.',
    pt: '\u2066#Ra_staff\u2069 escreveu-lhe: leia a mensagem na aplicação.',
  },

  // Nouveaux evenements PUSH-1.
  admission_recue: {
    fr: 'Une nouvelle candidature est à examiner dans l\'application.',
    ar: 'طلب جديد بانتظار الدراسة في التطبيق.',
    en: 'A new application is waiting to be reviewed in the app.',
    es: 'Hay una nueva candidatura por examinar en la aplicación.',
    pt: 'Há uma nova candidatura por examinar na aplicação.',
  },
  candidature_enseignant_a_examiner: {
    fr: 'Une candidature d\'enseignant est à examiner dans l\'application.',
    ar: 'طلب انضمام معلم بانتظار الدراسة في التطبيق.',
    en: 'A teacher application is waiting to be reviewed in the app.',
    es: 'Hay una candidatura de profesor por examinar en la aplicación.',
    pt: 'Há uma candidatura de professor por examinar na aplicação.',
  },
  demande_horaire_recue: {
    fr: 'Une nouvelle demande d\'horaire est à examiner dans l\'application.',
    ar: 'طلب موعد جديد بانتظار الدراسة في التطبيق.',
    en: 'A new schedule request is waiting to be reviewed in the app.',
    es: 'Hay una nueva solicitud de horario por examinar en la aplicación.',
    pt: 'Há um novo pedido de horário por examinar na aplicação.',
  },
  creneau_personnalise_demande: {
    fr: 'Un horaire personnalisé est demandé : examinez la demande dans l\'application.',
    ar: 'طُلب موعد خاص: ادرسوا الطلب في التطبيق.',
    en: 'A custom schedule is requested: review the request in the app.',
    es: 'Se pide un horario personalizado: examine la solicitud en la aplicación.',
    pt: 'É pedido um horário personalizado: examine o pedido na aplicação.',
  },
  piece_identite_deposee: {
    fr: 'Une pièce d\'identité est déposée : vérifiez-la dans l\'application.',
    ar: 'أُودعت وثيقة هوية: تحقّقوا منها في التطبيق.',
    en: 'An identity document is submitted: check it in the app.',
    es: 'Ha llegado un documento de identidad: compruébelo en la aplicación.',
    pt: 'Chegou um documento de identificação: verifique-o na aplicação.',
  },
  signalement_eleve_recu: {
    fr: 'Un signalement attend votre décision dans l\'application.',
    ar: 'بلاغ بانتظار قراركم في التطبيق.',
    en: 'A report is awaiting your decision in the app.',
    es: 'Un aviso espera su decisión en la aplicación.',
    pt: 'Uma denúncia aguarda a sua decisão na aplicação.',
  },
  suppression_compte_demandee: {
    fr: 'Une suppression de compte est demandée : traitez la demande dans l\'application.',
    ar: 'طُلب حذف حساب: عالجوا الطلب في التطبيق.',
    en: 'An account deletion is requested: handle the request in the app.',
    es: 'Se pide la eliminación de una cuenta: trate la solicitud en la aplicación.',
    pt: 'É pedida a eliminação de uma conta: trate o pedido na aplicação.',
  },
  paiement_echoue: {
    fr: (p) => estStaff(p)
      ? 'Un paiement a échoué : consultez le détail dans l\'application.'
      : 'Votre paiement n\'a pas abouti : ouvrez l\'application et touchez Recharger.',
    ar: (p) => estStaff(p)
      ? 'تعذّر إتمام دفعة: اطّلعوا على التفاصيل في التطبيق.'
      : 'لم تكتمل دفعتكم: افتحوا التطبيق واضغطوا على «شحن».',
    en: (p) => estStaff(p)
      ? 'A payment did not go through: see the details in the app.'
      : 'Your payment did not go through: open the app and pay again.',
    es: (p) => estStaff(p)
      ? 'Un pago no se ha podido hacer: consulte el detalle en la aplicación.'
      : 'Su pago no se ha podido hacer: abra la aplicación y pague de nuevo.',
    pt: (p) => estStaff(p)
      ? 'Um pagamento falhou: consulte o detalhe na aplicação.'
      : 'O seu pagamento não foi concluído: abra a aplicação e pague de novo.',
  },
  versement_coordonnees_a_valider: {
    fr: 'Des coordonnées de versement sont à valider dans l\'application.',
    ar: 'بيانات تحويل بانتظار المصادقة في التطبيق.',
    en: 'Payout details are waiting to be validated in the app.',
    es: 'Hay unos datos de cobro por validar en la aplicación.',
    pt: 'Há dados de recebimento por validar na aplicação.',
  },
  // MESSAGERIE-PUSH (14/11/2026) : a la direction, quand un candidat ecrit.
  // LG-1 (22/12/2026) : la famille, l'enseignant, le candidat. Jamais le nom de qui ecrit, ni le texte.
  message_recu: {
    fr: 'Vous avez un nouveau message : lisez-le dans l\'application.',
    ar: 'لديكم رسالة جديدة: اقرؤوها في التطبيق.',
    en: 'You have a new message: read it in the app.',
    es: 'Tiene un mensaje nuevo: léalo en la aplicación.',
    pt: 'Tem uma nova mensagem: leia-a na aplicação.',
  },
  message_candidat_recu: {
    fr: 'Un candidat vous a écrit : lisez son message dans l\'application.',
    ar: 'كتب إليكم مرشّح: اقرؤوا رسالته في التطبيق.',
    en: 'A candidate wrote to you: read their message in the app.',
    es: 'Un candidato le ha escrito: lea su mensaje en la aplicación.',
    pt: 'Um candidato escreveu-lhe: leia a mensagem na aplicação.',
  },
  versement_coordonnees_validees: {
    fr: 'Vos coordonnées de versement sont validées : vérifiez-les dans l\'application.',
    ar: 'صودق على بيانات التحويل الخاصة بكم: راجعوها في التطبيق.',
    en: 'Your payout details are validated: check them in the app.',
    es: 'Sus datos de cobro están validados: compruébelos en la aplicación.',
    pt: 'Os seus dados de recebimento estão validados: verifique-os na aplicação.',
  },
  remboursement_demande: {
    // S2b : la famille lit la reponse a sa demande (la decision exacte : MOTIFS_ARGENT).
    fr: (p) => p === 'foyer'
      ? 'Votre demande de remboursement a une réponse : lisez-la dans l\'application.'
      : 'Un remboursement est demandé : traitez la demande dans l\'application.',
    ar: (p) => p === 'foyer'
      ? 'وصل الرد على طلب الاسترداد: اقرؤوه في التطبيق.'
      : 'طُلب استرداد مبلغ: عالجوا الطلب في التطبيق.',
    en: (p) => p === 'foyer'
      ? 'Your refund request has an answer: read it in the app.'
      : 'A refund is requested: handle the request in the app.',
    es: (p) => p === 'foyer'
      ? 'Su solicitud de reembolso tiene respuesta: léala en la aplicación.'
      : 'Se pide un reembolso: trate la solicitud en la aplicación.',
    pt: (p) => p === 'foyer'
      ? 'O seu pedido de reembolso tem resposta: leia-a na aplicação.'
      : 'É pedido um reembolso: trate o pedido na aplicação.',
  },
  remboursement_echec: {
    fr: 'Un remboursement n\'a pas abouti : consultez le détail dans l\'application.',
    ar: 'تعذّر إتمام استرداد: اطّلعوا على التفاصيل في التطبيق.',
    en: 'A refund did not go through: see the details in the app.',
    es: 'Un reembolso no ha llegado a hacerse: consulte el detalle en la aplicación.',
    pt: 'Um reembolso não foi concluído: consulte o detalhe na aplicação.',
  },
  // ALERTES-SERVEUR (11/12/2026) : a la direction, poses par le serveur. Ni nom ni montant sur l'ecran verrouille.
  // ABSENCE-ELEVE (01/01/2027) : a l'enseignant, puis (20261226402500) a la famille et a l'eleve adulte. Ni le nom de
  // l'eleve, ni le motif.
  eleve_absent_annonce: {
    fr: (p) => p === 'foyer' || p === 'soi'
      ? 'Du nouveau sur une absence annoncée : lisez-le dans l\'application.'
      : 'Une absence d\'élève change un de vos cours : voyez votre journée dans l\'application.',
    ar: (p) => p === 'foyer' || p === 'soi'
      ? 'لديكم جديد بشأن غياب مُبلَّغ عنه: اقرؤوه في التطبيق.'
      : 'غياب طالب يغيّر أحد دروسكم: اطّلعوا على يومكم في التطبيق.',
    en: (p) => p === 'foyer' || p === 'soi'
      ? 'There is news about an announced absence: read it in the app.'
      : 'A student absence changes one of your lessons: see your day in the app.',
    es: (p) => p === 'foyer' || p === 'soi'
      ? 'Hay novedades sobre una ausencia anunciada: léalas en la aplicación.'
      : 'La ausencia de un alumno cambia una de sus clases: vea su jornada en la aplicación.',
    pt: (p) => p === 'foyer' || p === 'soi'
      ? 'Há novidades sobre uma ausência anunciada: leia-as na aplicação.'
      : 'A ausência de um aluno altera uma das suas aulas: veja o seu dia na aplicação.',
  },
  enseignant_sorti_salle: {
    fr: 'Un enseignant est sorti de sa salle pendant son cours : voyez le planning dans l\'application.',
    ar: 'خرج معلّم من قاعته أثناء درسه: اطّلعوا على الجدول في التطبيق.',
    en: 'A teacher left their room during their lesson: see the schedule in the app.',
    es: 'Un profesor ha salido de su sala durante su clase: consulte el calendario en la aplicación.',
    pt: 'Um professor saiu da sua sala durante a aula: consulte o calendário na aplicação.',
  },
  paie_versement_manquant: {
    fr: 'Un versement de paie n\'est pas encore noté : notez-le dans l\'application.',
    ar: 'لم يُسجَّل بعدُ تحويل راتب: سجّلوه في التطبيق.',
    en: 'A pay transfer is not recorded yet: record it in the app.',
    es: 'Un envío de paga no está anotado todavía: anótelo en la aplicación.',
    pt: 'Um pagamento a um professor ainda não está registado: registe-o na aplicação.',
  },
  remboursement_du: {
    fr: 'Un premier mois payé est à rembourser : confirmez-le dans l\'application.',
    ar: 'شهر أول مدفوع يجب استرداده: أكّدوا الاسترداد في التطبيق.',
    en: 'A first paid month is to be refunded: confirm it in the app.',
    es: 'Hay que reembolsar un primer mes pagado: confírmelo en la aplicación.',
    pt: 'Há um primeiro mês pago a reembolsar: confirme-o na aplicação.',
  },
  // Surveillance (22/12/2026) : le sujet et le nombre se lisent dans l'application.
  application_souci: {
    fr: 'L\'application a relevé un souci : lisez lequel dans l\'application.',
    ar: 'رصد التطبيق مشكلة: اقرؤوا تفاصيلها في التطبيق.',
    en: 'The app has noticed a problem: read which one in the app.',
    es: 'La aplicación ha detectado un problema: vea cuál en la aplicación.',
    pt: 'A aplicação detetou um problema: veja qual na aplicação.',
  },
  // Le Studio (22/12/2026) : a la personne invitee, une mission ou un retour ; a la direction, un dossier qui lui est
  // laisse. Lequel se lit dans l'application.
  studio: {
    fr: (p) => estStaff(p)
      ? 'Un dossier vous est laissé : décidez dans l\'application.'
      : 'Du nouveau pour vous dans le Studio : lisez-le dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'تُرك لكم ملف: اتخذوا القرار في التطبيق.'
      : 'لديكم جديد في الاستوديو: اقرؤوه في التطبيق.',
    en: (p) => estStaff(p)
      ? 'A file is left to you: decide in the app.'
      : 'Something new for you in the Studio: read it in the app.',
    es: (p) => estStaff(p)
      ? 'Se le deja un expediente: decida en la aplicación.'
      : 'Hay algo nuevo para usted en el Studio: léalo en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Foi-lhe deixado um processo: decida na aplicação.'
      : 'Há novidades para si no Studio: leia-as na aplicação.',
  },
  // H13 (PR 2, migration 20261218600100) : la paie d'une seance examinee.
  // Ni nom, ni montant, ni phrase : le detail est dans l'application.
  paie_contestation_deposee: {
    fr: 'Un enseignant conteste la paie d\'une séance : examinez-la dans l\'application.',
    ar: 'يعترض معلّم على راتب حصة: ادرسوا الاعتراض في التطبيق.',
    en: 'A teacher disputes the pay of a session: review it in the app.',
    es: 'Un profesor impugna la paga de una sesión: examínela en la aplicación.',
    pt: 'Um professor contesta o pagamento de uma sessão: examine-o na aplicação.',
  },
  paie_cours_retenu: {
    fr: 'La paie d\'une de vos séances attend la décision de la direction : lisez pourquoi dans l\'application.',
    ar: 'راتب إحدى حصصك ينتظر قرار الإدارة: اقرأ السبب في التطبيق.',
    en: 'The pay of one of your sessions awaits the decision of the management: read why in the app.',
    es: 'La paga de una de sus sesiones espera la decisión de la dirección: lea el motivo en la aplicación.',
    pt: 'O pagamento de uma das suas sessões aguarda a decisão da direção: leia o motivo na aplicação.',
  },
  // H16-TER (19/12/2026, migration 20261221200000) : a la direction, une somme a manque a un
  // remboursement. Ni nom ni montant : le detail est dans Finance.
  somme_a_remettre: {
    fr: 'Une somme manquait pour rembourser une famille : voyez-la dans la Finance de l\'application.',
    ar: 'نقص مبلغ لرد ما دفعته أسرة: اطّلعوا عليه في قسم المالية في التطبيق.',
    en: 'An amount was missing to refund a family: see it in Finance in the app.',
    es: 'Faltaba dinero para reembolsar a una familia: véalo en Finanzas, en la aplicación.',
    pt: 'Faltava dinheiro para reembolsar uma família: veja em Finanças, na aplicação.',
  },
  paie_examen_decide: {
    fr: 'La direction a décidé de la paie d\'une de vos séances : lisez sa décision dans l\'application.',
    ar: 'قرّرت الإدارة بشأن راتب إحدى حصصك: اقرأ قرارها في التطبيق.',
    en: 'The management has decided on the pay of one of your sessions: read the decision in the app.',
    es: 'La dirección ha decidido sobre la paga de una de sus sesiones: lea su decisión en la aplicación.',
    pt: 'A direção decidiu sobre o pagamento de uma das suas sessões: leia a decisão na aplicação.',
  },
  // Un contrat attend sa signature : lequel, et avant quand, se lit dans l'application.
  contrat_a_signer: {
    fr: 'Votre contrat est prêt : lisez-le et signez-le dans l\'application.',
    ar: 'عقدكم جاهز: اقرؤوه ووقّعوه في التطبيق.',
    en: 'Your contract is ready: read it and sign it in the app.',
    es: 'Su contrato está listo: léalo y fírmelo en la aplicación.',
    pt: 'O seu contrato está pronto: leia-o e assine-o na aplicação.',
  },
  cahier_en_retard: {
    fr: (p) => estStaff(p)
      ? 'Un point de fin de séance est en retard : consultez-le dans l\'application.'
      : 'Le point de fin d\'une séance attend d\'être écrit : ouvrez-le dans l\'application.',
    ar: (p) => estStaff(p)
      ? 'ملخّص إحدى الحصص متأخر: اطّلعوا عليه في التطبيق.'
      : 'ملخّص إحدى حصصكم لم يُكتب بعد: افتحوه في التطبيق.',
    en: (p) => estStaff(p)
      ? 'An end-of-session check is late: see it in the app.'
      : 'The check for one of your sessions is waiting to be written: open it in the app.',
    es: (p) => estStaff(p)
      ? 'Un balance de sesión lleva retraso: consúltelo en la aplicación.'
      : 'El balance de una de sus sesiones está por escribir: ábralo en la aplicación.',
    pt: (p) => estStaff(p)
      ? 'Um balanço de sessão está em atraso: consulte-o na aplicação.'
      : 'O balanço de uma das suas sessões está por escrever: abra-o na aplicação.',
  },

  // PUSH-TEXTES (07/11/2026) : le recrutement. Les mots viennent des
  // notifications de l'application de ces evenements ; sur l'ecran verrouille
  // ni date ni heure ni nom (le detail se lit dans l'application). Le candidat
  // ne lit jamais un avis ni un compte rendu.
  bienvenue_equipe: {
    fr: 'Bienvenue dans l\'équipe : il vous reste à configurer votre espace dans l\'application.',
    ar: 'مرحبًا بكم في الفريق: بقي أن تهيّئوا مساحتكم في التطبيق.',
    en: 'Welcome to the team: you still need to set up your space in the app.',
    es: 'Le damos la bienvenida al equipo: solo le queda configurar su espacio en la aplicación.',
    pt: 'Damos-lhe as boas-vindas à equipa: só falta configurar o seu espaço na aplicação.',
  },
  // NOTIF-RETENU (08/11/2026) : le candidat admis en salle 2. Ni nom ni date.
  retenu_entretien: {
    // H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le dossier est accepte. La portee de la
    // notification dit si un moment d'entretien est vraiment ouvert (`moment_ouvert`) ; sinon (`sans_moment`, ou une
    // notification d'avant), la verite courte : ce n'est pas un appel automatique, la suite se lit dans l'application.
    fr: (p) => p === 'moment_ouvert'
      ? 'Votre dossier est accepté : choisissez le moment de votre entretien dans l\'application.'
      : 'Votre dossier est accepté. Ce n\'est pas un appel automatique à l\'entretien : lisez la suite dans l\'application.',
    ar: (p) => p === 'moment_ouvert'
      ? 'قُبل ملفكم: اختاروا موعد مقابلتكم في التطبيق.'
      : 'قُبل ملفكم، وهذا لا يعني دعوة تلقائية إلى المقابلة: اقرؤوا التفاصيل في التطبيق.',
    en: (p) => p === 'moment_ouvert'
      ? 'Your file is accepted: choose the time of your interview in the app.'
      : 'Your file is accepted. This is not an automatic call to an interview: read more in the app.',
    es: (p) => p === 'moment_ouvert'
      ? 'Su expediente está aceptado: elija el momento de su entrevista en la aplicación.'
      : 'Su expediente está aceptado. No supone una entrevista automática: lea lo que sigue en la aplicación.',
    pt: (p) => p === 'moment_ouvert'
      ? 'O seu processo está aceite: escolha o momento da sua entrevista na aplicação.'
      : 'O seu processo está aceite. Não significa uma entrevista automática: leia o que se segue na aplicação.',
  },
  // H4-BIS (18/12/2026, Q7 et Q8 du directeur) : le refus et la pause d'un candidat enseignant. Ni motif ni nom sur
  // l'ecran verrouille : la phrase du modele se lit dans l'application.
  candidature_refusee: {
    fr: 'L\'académie ne donne pas suite à votre candidature : le détail est dans l\'application.',
    ar: 'لن تمضي الأكاديمية في طلب ترشحكم: التفاصيل في التطبيق.',
    en: 'The academy is not taking your application further: the details are in the app.',
    es: 'La academia no sigue adelante con su candidatura: el detalle está en la aplicación.',
    pt: 'A academia não dá seguimento à sua candidatura: o detalhe está na aplicação.',
  },
  candidature_en_pause: {
    fr: 'Votre candidature est en pause : le détail est dans l\'application.',
    ar: 'طلب ترشحكم متوقف مؤقتًا: التفاصيل في التطبيق.',
    en: 'Your application is on hold: the details are in the app.',
    es: 'Su candidatura está en pausa: el detalle está en la aplicación.',
    pt: 'A sua candidatura está em pausa: o detalhe está na aplicação.',
  },
  // H14 (18/12/2026) : la notification d'essai, demandee par la personne elle-meme depuis ses reglages.
  push_essai: {
    fr: 'Notification d\'essai\u00a0: si vous la lisez, cet appareil reçoit bien vos alertes.',
    ar: 'إشعار تجريبي: إن قرأتموه فهذا الجهاز يستقبل تنبيهاتكم.',
    en: 'Test notification: if you can read it, this device receives your alerts.',
    es: 'Notificación de prueba: si la lee, este dispositivo recibe bien sus avisos.',
    pt: 'Notificação de teste: se a lê, este dispositivo recebe bem os seus alertas.',
  },
  entretien_reserve: {
    fr: (p) => estStaff(p)
      ? 'Un candidat a réservé un entretien que vous menez : consultez-le dans l\'application.'
      : 'Votre entretien est fixé : le jour et l\'heure sont dans « Faisons connaissance ».',
    ar: (p) => estStaff(p)
      ? 'حجز مترشح مقابلة تُجرونها: اطّلعوا عليها في التطبيق.'
      : 'حُدّد موعد مقابلتكم: اليوم والساعة في «لنتعارف».',
    en: (p) => estStaff(p)
      ? 'A candidate booked an interview that you lead: see it in the app.'
      : 'Your interview is set: the day and time are in "Let\'s get to know each other".',
    es: (p) => estStaff(p)
      ? 'Un candidato ha reservado una entrevista que dirige usted: consúltela en la aplicación.'
      : 'Su entrevista está fijada: el día y la hora están en «Conozcámonos».',
    pt: (p) => estStaff(p)
      ? 'Um candidato marcou uma entrevista conduzida por si: consulte-a na aplicação.'
      : 'A sua entrevista está marcada: o dia e a hora estão em «Vamos conhecer-nos».',
  },
  entretien_rappel: {
    fr: (p) => estStaff(p)
      ? 'Vous menez un entretien qui commence bientôt : ouvrez-le dans l\'application.'
      : 'Votre entretien approche : rejoignez-le depuis « Faisons connaissance ».',
    ar: (p) => estStaff(p)
      ? 'تُجرون مقابلة تبدأ قريبًا: افتحوها في التطبيق.'
      : 'تقترب مقابلتكم: انضمّوا إليها من «لنتعارف».',
    en: (p) => estStaff(p)
      ? 'You lead an interview that starts soon: open it in the app.'
      : 'Your interview is coming up: join it from "Let\'s get to know each other".',
    es: (p) => estStaff(p)
      ? 'Dirige una entrevista que empieza pronto: ábrala en la aplicación.'
      : 'Se acerca su entrevista: entre desde «Conozcámonos».',
    pt: (p) => estStaff(p)
      ? 'Conduz uma entrevista que começa em breve: abra-a na aplicação.'
      : 'A sua entrevista aproxima-se: entre a partir de «Vamos conhecer-nos».',
  },
  entretien_tenu: {
    fr: 'Votre entretien a bien eu lieu : la direction étudie votre candidature et vous écrit la suite.',
    ar: 'جرت مقابلتكم: تدرس الإدارة ترشحكم وتكتب إليكم بالخطوة التالية.',
    en: 'Your interview took place: the management is studying your application and will write to you.',
    es: 'Su entrevista se ha celebrado: la dirección estudia su candidatura y le escribirá.',
    pt: 'A sua entrevista realizou-se: a direção estuda a sua candidatura e vai escrever-lhe.',
  },
  entretien_a_replanifier: {
    fr: 'Votre entretien n\'a pas eu lieu : choisissez un autre moment dans l\'application.',
    ar: 'لم تُعقد مقابلتكم: اختاروا موعدًا آخر في التطبيق.',
    en: 'Your interview did not take place: choose another time in the app.',
    es: 'Su entrevista no se ha celebrado: elija otro momento en la aplicación.',
    pt: 'A sua entrevista não se realizou: escolha outro momento na aplicação.',
  },

  // CY-S2 (03/12/2026) : le cycle d'une demande de creneau. Memes mots que les
  // notifications de l'application (cle cy.notifications) ; ni prenom, ni
  // nombre de familles, ni heure sur l'ecran verrouille. Les alertes de la
  // direction sont regroupees dans l'application (une seule ligne mise a jour) :
  // le push part une fois, a la premiere, et sa phrase reste vraie quel que soit
  // le nombre.
  creneaux_nouvelles_demandes: {
    fr: 'Une nouvelle demande de créneau est à traiter : examinez-la dans l\'application.',
    ar: 'طلب موعد جديد بانتظار المعالجة: ادرسوه في التطبيق.',
    en: 'A new slot request is waiting to be handled: review it in the app.',
    es: 'Hay una nueva solicitud de horario por tratar: examínela en la aplicación.',
    pt: 'Há um novo pedido de horário por tratar: examine-o na aplicação.',
  },
  creneaux_classe_peut_ouvrir: {
    fr: 'Un créneau a assez de demandes : la classe peut se créer, même sans enseignant. Consultez-le dans l\'application.',
    ar: 'لموعدٍ طلبات كافية، ويمكن إنشاء الفصل حتى من دون معلم: اطّلعوا عليه في التطبيق.',
    en: 'A slot has enough requests: the class can be created, even without a teacher. See it in the app.',
    es: 'Un horario tiene bastantes solicitudes: la clase puede crearse, incluso sin profesor. Véalo en la aplicación.',
    pt: 'Um horário tem pedidos suficientes: a turma pode ser criada, mesmo sem professor. Veja-o na aplicação.',
  },
  creneaux_demande_attend: {
    fr: 'Une ou plusieurs demandes de créneau attendent leur prise en charge : ouvrez la liste dans l\'application.',
    ar: 'طلب موعد أو أكثر ينتظر التكفّل: افتحوا القائمة في التطبيق.',
    en: 'One or more slot requests are waiting to be taken in hand: open the list in the app.',
    es: 'Una o varias solicitudes de horario esperan a que alguien las trate: abra la lista en la aplicación.',
    pt: 'Um ou vários pedidos de horário aguardam que alguém os trate: abra a lista na aplicação.',
  },
  creneaux_resume_matin: {
    fr: 'Le point du matin sur les demandes de créneaux est prêt : consultez-le dans l\'application.',
    ar: 'ملخص الصباح لطلبات المواعيد جاهز: اطّلعوا عليه في التطبيق.',
    en: 'The morning summary of slot requests is ready: see it in the app.',
    es: 'El resumen de la mañana sobre las solicitudes de horario está listo: véalo en la aplicación.',
    pt: 'O resumo da manhã sobre os pedidos de horário está pronto: consulte-o na aplicação.',
  },
  creneaux_reponse_famille: {
    fr: 'Une famille a répondu au créneau proposé : consultez sa réponse dans l\'application.',
    ar: 'أجابت أسرة عن الموعد المقترح: اطّلعوا على جوابها في التطبيق.',
    en: 'A family answered the proposed slot: see their answer in the app.',
    es: 'Una familia ha respondido al horario propuesto: vea su respuesta en la aplicación.',
    pt: 'Uma família respondeu ao horário proposto: veja a resposta na aplicação.',
  },
  creneaux_demande_annulee: {
    fr: 'Une famille a retiré une demande déjà prise en charge : consultez la liste dans l\'application.',
    ar: 'سحبت أسرة طلبًا كان قيد المتابعة: اطّلعوا على القائمة في التطبيق.',
    en: 'A family withdrew a request already being handled: see the list in the app.',
    es: 'Una familia ha retirado una solicitud que ya se estaba tratando: vea la lista en la aplicación.',
    pt: 'Uma família retirou um pedido que já estava a ser tratado: veja a lista na aplicação.',
  },
  demande_prise_en_charge: {
    fr: 'La direction étudie votre demande de créneau : suivez-la dans l\'application.',
    ar: 'تدرس الإدارة طلب الموعد الخاص بكم: تابعوه في التطبيق.',
    en: 'The management is studying your slot request: follow it in the app.',
    es: 'La dirección estudia su solicitud de horario: sígala en la aplicación.',
    pt: 'A direção está a estudar o seu pedido de horário: acompanhe-o na aplicação.',
  },
  creneau_contre_propose: {
    fr: 'La direction vous propose un autre créneau : répondez dans l\'application avant l\'échéance.',
    ar: 'تقترح عليكم الإدارة موعدًا آخر: أجيبوا في التطبيق قبل انقضاء المهلة.',
    en: 'The management proposes another slot to you: reply in the app before the deadline.',
    es: 'La dirección le propone otro horario: responda en la aplicación antes de la fecha límite.',
    pt: 'A direção propõe-lhe outro horário: responda na aplicação antes da data-limite.',
  },
  places_disponibles: {
    // Les mots de la page de la famille (« Choisir un créneau ») ; jamais « vitrine » ni « places libres ».
    fr: 'Des créneaux sont ouverts\u00a0: choisissez-en un dans l\'application.',
    ar: 'توجد مواعيد مفتوحة: اختاروا واحدًا منها في التطبيق.',
    en: 'Slots are open: choose one in the app.',
    es: 'Hay horarios abiertos: elija uno en la aplicación.',
    pt: 'Há horários abertos: escolha um na aplicação.',
  },
}

export const GENERIQUE: Record<Langue, string> = {
  fr: 'Une nouvelle notification vous attend dans l\'application.',
  ar: 'إشعار جديد بانتظاركم في التطبيق.',
  en: 'A new notification is waiting for you in the app.',
  es: 'Tiene una notificación nueva en la aplicación.',
  pt: 'Tem uma nova notificação na aplicação.',
}

// ---------------------------------------------------------------------------
// Pluriel

/// Les formes d'un nom compte en arabe : deux (duel), 3 a 10 (pluriel),
/// 11 a 99 (singulier a l'accusatif), centaines rondes (singulier au genitif).
interface FormesAr {
  deux: string
  pluriel: (n: number) => string
  accusatif: (n: number) => string
  genitif: (n: number) => string
}

export function nombreAr(n: number, f: FormesAr): string {
  if (n === 2) return f.deux
  const r = n % 100
  if (r >= 3 && r <= 10) return f.pluriel(n)
  if (r >= 11 && r <= 99) return f.accusatif(n)
  // 100, 101, 102, 200... : le nom compte suit au genitif singulier.
  return f.genitif(n)
}

interface Pluriel {
  fr: (n: number, p: string | null) => string
  ar: (n: number, p: string | null) => string
  en: (n: number, p: string | null) => string
  es: (n: number, p: string | null) => string
  pt: (n: number, p: string | null) => string
}

const CANDIDATURES: Pluriel = {
  fr: (n) => `${n} nouvelles candidatures à examiner`,
  en: (n) => `${n} new applications to review`,
  es: (n) => `${n} candidaturas nuevas por examinar`,
  pt: (n) => `${n} novas candidaturas por examinar`,
  ar: (n) => nombreAr(n, {
    deux: 'طلبان جديدان بانتظار الدراسة',
    pluriel: (k) => `${k} طلبات جديدة بانتظار الدراسة`,
    accusatif: (k) => `${k} طلبًا جديدًا بانتظار الدراسة`,
    genitif: (k) => `${k} طلب جديد بانتظار الدراسة`,
  }),
}

const PIECES: Pluriel = {
  fr: (n) => `${n} pièces d'identité à vérifier`,
  en: (n) => `${n} identity documents to check`,
  es: (n) => `${n} documentos de identidad por comprobar`,
  pt: (n) => `${n} documentos de identificação por verificar`,
  ar: (n) => nombreAr(n, {
    deux: 'وثيقتا هوية بانتظار التحقق',
    pluriel: (k) => `${k} وثائق هوية بانتظار التحقق`,
    accusatif: (k) => `${k} وثيقة هوية بانتظار التحقق`,
    genitif: (k) => `${k} وثيقة هوية بانتظار التحقق`,
  }),
}

const SIGNALEMENTS: Pluriel = {
  fr: (n) => `${n} signalements attendent votre décision`,
  en: (n) => `${n} reports are awaiting your decision`,
  es: (n) => `${n} avisos esperan su decisión`,
  pt: (n) => `${n} denúncias aguardam a sua decisão`,
  ar: (n) => nombreAr(n, {
    deux: 'بلاغان بانتظار قراركم',
    pluriel: (k) => `${k} بلاغات بانتظار قراركم`,
    accusatif: (k) => `${k} بلاغًا بانتظار قراركم`,
    genitif: (k) => `${k} بلاغ بانتظار قراركم`,
  }),
}

const PAIEMENTS_ECHOUES: Pluriel = {
  fr: (n) => `${n} paiements ont échoué : consultez le détail dans l'application`,
  en: (n) => `${n} payments did not go through: see the details in the app`,
  es: (n) => `${n} pagos no se han podido hacer: consulte el detalle en la aplicación`,
  pt: (n) => `${n} pagamentos falharam: consulte o detalhe na aplicação`,
  ar: (n) => nombreAr(n, {
    deux: 'تعذّر إتمام دفعتين: اطّلعوا على التفاصيل في التطبيق',
    pluriel: (k) => `تعذّر إتمام ${k} دفعات: اطّلعوا على التفاصيل في التطبيق`,
    accusatif: (k) => `تعذّر إتمام ${k} دفعةً: اطّلعوا على التفاصيل في التطبيق`,
    genitif: (k) => `تعذّر إتمام ${k} دفعة: اطّلعوا على التفاصيل في التطبيق`,
  }),
}

const CONVERSATIONS: Pluriel = {
  fr: (n) => `${n} conversations ont un nouveau message : lisez-les dans l'application`,
  en: (n) => `${n} conversations have a new message: read them in the app`,
  es: (n) => `${n} conversaciones tienen un mensaje nuevo: léalas en la aplicación`,
  pt: (n) => `${n} conversas têm uma nova mensagem: leia-as na aplicação`,
  ar: (n) => nombreAr(n, {
    deux: 'محادثتان فيهما رسالة جديدة: اقرؤوهما في التطبيق',
    pluriel: (k) => `${k} محادثات فيها رسالة جديدة: اقرؤوها في التطبيق`,
    accusatif: (k) => `${k} محادثةً فيها رسالة جديدة: اقرؤوها في التطبيق`,
    genitif: (k) => `${k} محادثة فيها رسالة جديدة: اقرؤوها في التطبيق`,
  }),
}
const MESSAGES_CANDIDATS: Pluriel = {
  fr: (n) => `${n} candidats vous ont écrit : lisez leurs messages dans l'application`,
  en: (n) => `${n} candidates wrote to you: read their messages in the app`,
  es: (n) => `${n} candidatos le han escrito: lea sus mensajes en la aplicación`,
  pt: (n) => `${n} candidatos escreveram-lhe: leia as mensagens na aplicação`,
  ar: (n) => nombreAr(n, {
    deux: 'كتب إليكم مرشّحان: اقرؤوا رسائلهما في التطبيق',
    pluriel: (k) => `كتب إليكم ${k} مرشّحين: اقرؤوا رسائلهم في التطبيق`,
    accusatif: (k) => `كتب إليكم ${k} مرشّحًا: اقرؤوا رسائلهم في التطبيق`,
    genitif: (k) => `كتب إليكم ${k} مرشّح: اقرؤوا رسائلهم في التطبيق`,
  }),
}

const GENERIQUE_PLURIEL: Pluriel = {
  fr: (n) => `${n} nouvelles notifications vous attendent dans l'application`,
  en: (n) => `${n} new notifications are waiting for you in the app`,
  es: (n) => `${n} notificaciones nuevas le esperan en la aplicación`,
  pt: (n) => `${n} novas notificações à sua espera na aplicação`,
  ar: (n) => nombreAr(n, {
    deux: 'إشعاران جديدان بانتظاركم في التطبيق',
    pluriel: (k) => `${k} إشعارات جديدة بانتظاركم في التطبيق`,
    accusatif: (k) => `${k} إشعارًا جديدًا بانتظاركم في التطبيق`,
    genitif: (k) => `${k} إشعار جديد بانتظاركم في التطبيق`,
  }),
}

/// Le pluriel par evenement ; les autres evenements regroupes prennent le
/// pluriel generique.
export const PLURIELS: Record<string, Pluriel> = {
  admission_recue: CANDIDATURES,
  candidature_enseignant_a_examiner: CANDIDATURES,
  demande_horaire_recue: CANDIDATURES,
  piece_identite_deposee: PIECES,
  signalement_eleve_recu: SIGNALEMENTS,
  message_candidat_recu: MESSAGES_CANDIDATS,
  message_recu: CONVERSATIONS,
}

function lireChoix(c: string | Choix, portee: string | null): string {
  return typeof c === 'string' ? c : c(portee)
}

// H23 (18/12/2026) : le jour et l'heure de la seance, dans le fuseau de la personne, tels que le serveur les pose
// dans `debut_local` (« AAAA-MM-JJTHH:MM:SS », migration 20261220300000). Les noms des jours et des mois sont ceux
// de l'application (chiffres latins), sans annee pour tenir sur un ecran verrouille.
const JOURS: Record<Langue, string[]> = {
  fr: ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi'],
  ar: ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'],
  en: ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'],
  es: ['domingo', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado'],
  pt: ['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado'],
}
const MOIS: Record<Langue, string[]> = {
  fr: ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre',
    'décembre'],
  ar: ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'],
  en: ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November',
    'December'],
  es: ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre',
    'diciembre'],
  pt: ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro',
    'dezembro'],
}

// H25 (18/12/2026) : l'heure dite est celle de La Mecque faute de fuseau enregistre (le serveur pose alors
// `heure_mecque`, migration 20261220700000) ; le texte le dit, avec les mots de l'application (« 21:00 a La Mecque »).
const A_LA_MECQUE: Record<Langue, string> = {
  fr: ' à La Mecque',
  ar: ' بتوقيت مكة المكرمة',
  en: ' Makkah time',
  // H28 : les mots des courriels de ces langues (« hora de La Meca », « hora de Meca »).
  es: ', hora de La Meca',
  pt: ', hora de Meca',
}

/// « samedi 19 décembre à 19:00 » (« السبت 19 ديسمبر الساعة 19:00 », « Saturday 19 December at 19:00 », H28 :
/// « sábado 19 de diciembre a las 19:00 », « sábado, 19 de dezembro, às 19:00 ») ; suivi de « à La Mecque » quand
/// `mecque` (H25) ; nul quand la valeur manque ou est illisible.
export function quandDuPush(debutLocal: string | null | undefined, l: Langue, mecque = false): string | null {
  if (typeof debutLocal !== 'string') return null
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(debutLocal)
  if (!m) return null
  const [a, mo, j, h, mi] = m.slice(1).map(Number)
  if (mo < 1 || mo > 12 || j < 1 || j > 31 || h > 23 || mi > 59) return null
  const date = new Date(Date.UTC(a, mo - 1, j))
  if (date.getUTCMonth() !== mo - 1 || date.getUTCDate() !== j) return null
  const heure = `${m[4]}:${m[5]}`
  const jour = JOURS[l][date.getUTCDay()]
  const quand = l === 'ar'
    ? `${jour} ${j} ${MOIS.ar[mo - 1]} الساعة ${heure}`
    : l === 'en'
    ? `${jour} ${j} ${MOIS.en[mo - 1]} at ${heure}`
    : l === 'es'
    ? `${jour} ${j} de ${MOIS.es[mo - 1]} a las ${heure}`
    : l === 'pt'
    ? `${jour}, ${j} de ${MOIS.pt[mo - 1]}, às ${heure}`
    : `${jour} ${j} ${MOIS.fr[mo - 1]} à ${heure}`
  return mecque ? quand + A_LA_MECQUE[l] : quand
}

/// H23 : la proposition de remplacement dit le jour et l'heure quand le serveur les donne. H25 : le remplacant retenu
/// d'une seance a venir aussi (portee « remplacant » ; « maintenant » reste sans date), et la designation par la
/// direction. Les autres evenements gardent leur phrase. H28 : en espagnol et en portugais aussi (« la sustitución del
/// sábado... », « a substituição de sábado... » : la date apres « de », qui convient a tous les jours de la semaine).
function texteDate(evenement: string, portee: string | null, l: Langue, quand: string): string | null {
  if (evenement === 'remplacement_propose') {
    return l === 'ar'
      ? `عُرض عليكم تعويض حصة يوم ${quand}: أجيبوا في التطبيق.`
      : l === 'en'
      ? `A replacement is offered to you on ${quand}: reply in the app.`
      : l === 'es'
      ? `Se le propone la sustitución del ${quand}: responda en la aplicación.`
      : l === 'pt'
      ? `É-lhe proposta a substituição de ${quand}: responda na aplicação.`
      : `Un remplacement vous est proposé le ${quand} : répondez dans l'application.`
  }
  if (evenement === 'remplacement_pris' && portee === 'remplacant') {
    return l === 'ar'
      ? `أُسندت إليكم حصة تعويض يوم ${quand}: اطّلعوا على يومكم في التطبيق.`
      : l === 'en'
      ? `A session is assigned to you as a replacement on ${quand}: see your day in the app.`
      : l === 'es'
      ? `Se le confía como sustituto la sesión del ${quand}: consulte su jornada.`
      : l === 'pt'
      ? `É-lhe confiada como substituto a sessão de ${quand}: consulte o seu dia.`
      : `Une séance vous est confiée en remplacement le ${quand} : consultez votre journée.`
  }
  if (evenement === 'remplacement_designe_admin') {
    return l === 'ar'
      ? `عيّنتكم الإدارة لتعويض حصة يوم ${quand}: اطّلعوا عليها في التطبيق.`
      : l === 'en'
      ? `The management chose you for a replacement on ${quand}: see the session in the app.`
      : l === 'es'
      ? `La dirección le designa como sustituto el ${quand}: consulte la sesión.`
      : l === 'pt'
      ? `A direção designou-o para a substituição de ${quand}: consulte a sessão.`
      : `La direction vous a désigné pour un remplacement le ${quand} : consultez la séance.`
  }
  return null
}

// H27 (19/12/2026) : une seance annulee dit pourquoi dans le push, avec la phrase des ecrans (H26, etat.motifs). Le code
// vient de la file (public.push_reserver, motif_code) : un motif connu se dit ; le texte libre de la direction ne part
// jamais sur un ecran verrouille (il peut nommer une personne) : le push dit qu'il est ecrit dans l'application. Un code
// inconnu (serveur plus recent) garde la phrase generale.
// H28 (19/12/2026) : en espagnol et en portugais aussi, avec les mots des courriels de H27-BIS (« La clase está
// cerrada », « A turma está encerrada »).
export const MOTIFS_ANNULATION: Record<string, Record<Langue, string>> = {
  classe_fermee: {
    fr: 'Une séance est annulée : la classe est fermée.',
    ar: 'أُلغيت حصة: الفصل مغلق.',
    en: 'A session is cancelled: the class is closed.',
    es: 'Una sesión está anulada: la clase está cerrada.',
    pt: 'Uma sessão está anulada: a turma está encerrada.',
  },
  // Le meme fait, pour un cours individuel (migration 20261226371200).
  cours_arrete: {
    fr: 'Une séance est annulée : le cours individuel est arrêté.',
    ar: 'أُلغيت حصة: توقفت الدروس الفردية.',
    en: 'A session is cancelled: the private lessons have ended.',
    es: 'Una sesión está anulada: las clases individuales han terminado.',
    pt: 'Uma sessão está anulada: as aulas individuais terminaram.',
  },
  acces_suspendu: {
    fr: 'Une séance est annulée : l\'accès aux cours est suspendu.',
    ar: 'أُلغيت حصة: الدخول إلى الدروس معلّق.',
    en: 'A session is cancelled: access to the lessons is suspended.',
    es: 'Una sesión está anulada: el acceso a las clases está suspendido.',
    pt: 'Uma sessão está anulada: o acesso às aulas está suspenso.',
  },
  aucun_eleve: {
    fr: 'Une séance est annulée : aucun élève n\'est inscrit.',
    ar: 'أُلغيت حصة: لا طالب مسجّل.',
    en: 'A session is cancelled: no student is enrolled.',
    es: 'Una sesión está anulada: no hay ningún alumno inscrito.',
    pt: 'Uma sessão está anulada: não há nenhum aluno inscrito.',
  },
  libre: {
    fr: 'Une séance est annulée : le motif est écrit dans l\'application.',
    ar: 'أُلغيت حصة: السبب مكتوب في التطبيق.',
    en: 'A session is cancelled: the reason is written in the app.',
    es: 'Una sesión está anulada: el motivo está escrito en la aplicación.',
    pt: 'Uma sessão está anulada: o motivo está escrito na aplicação.',
  },
}

/// S2b : l'argent rendu se dit tel quel, jamais « faute de paiement ». Le code vient de la file (motif_code).
export const MOTIFS_ARGENT: Record<string, Record<string, Record<Langue, string>>> = {
  acces_suspendu_paiement: {
    remboursement: {
      fr: 'Votre mois est remboursé : l\'accès à la classe est suspendu.',
      ar: 'أُعيد إليكم مبلغ الشهر، فتوقّف الدخول إلى الفصل.',
      en: 'Your month has been refunded: access to the class is suspended.',
      es: 'Su mes está reembolsado: el acceso a la clase queda suspendido.',
      pt: 'O seu mês foi reembolsado: o acesso à turma fica suspenso.',
    },
  },
  remboursement_demande: {
    acceptee: {
      fr: 'Votre remboursement est accepté : voyez la suite dans l\'application.',
      ar: 'وافقت الإدارة على طلب الاسترداد: التفاصيل في التطبيق.',
      en: 'Your refund has been approved: see what happens next in the app.',
      es: 'Su reembolso está aceptado: vea los próximos pasos en la aplicación.',
      pt: 'O seu reembolso foi aceite: veja os próximos passos na aplicação.',
    },
    refusee: {
      fr: 'Votre remboursement n\'est pas accepté : lisez le motif dans l\'application.',
      ar: 'لم توافق الإدارة على طلب الاسترداد: السبب في التطبيق.',
      en: 'Your refund was not approved: read the reason in the app.',
      es: 'Su reembolso no está aceptado: lea el motivo en la aplicación.',
      pt: 'O seu reembolso não foi aceite: leia o motivo na aplicação.',
    },
    // La banque a refuse l'envoi : l'argent n'est pas arrive.
    echec: {
      fr: 'Votre remboursement n\'a pas abouti, l\'académie s\'en occupe : voyez le détail dans l\'application.',
      ar: 'لم يكتمل ردّ المبلغ إليكم، والأكاديمية تتولّى الأمر: التفاصيل في التطبيق.',
      en: 'Your refund did not go through and the academy is taking care of it: see the details in the app.',
      es: 'Su reembolso no ha llegado a hacerse y la academia se ocupa de ello: vea el detalle en la aplicación.',
      pt: 'O seu reembolso não foi concluído e a academia está a tratar disso: veja o detalhe na aplicação.',
    },
  },
}

/// Les memes evenements quand ce qui est pret est un cours individuel (`format` de la notification) : jamais « classe ».
export const TEXTES_INDIVIDUEL: Record<string, Ligne> = {
  // 01/01/2027 : la premiere demande seulement porte le format.
  paiement_relance: {
    fr: 'Le cours individuel est trouvé : réglez le premier paiement pour confirmer la place et entrer en cours.',
    ar: 'حُدّدت مواعيد الدروس الفردية: سدّدوا الدفعة الأولى لتأكيدها وبدء الحصص.',
    en: 'The private lessons are arranged: make the first payment to confirm them and start.',
    es: 'Ya hay clases individuales: haga el primer pago para confirmarlas y empezar.',
    pt: 'Já há aulas individuais: faça o primeiro pagamento para as confirmar e começar.',
  },
  classe_validee: {
    fr: 'Votre cours individuel est prêt : consultez-le dans l\'application.',
    ar: 'دروسكم الفردية جاهزة: اطّلعوا عليها في التطبيق.',
    en: 'Your private lessons are ready: see them in the app.',
    es: 'Sus clases individuales están listas: consúltelas en la aplicación.',
    pt: 'As suas aulas individuais estão prontas: consulte-as na aplicação.',
  },
  enseignant_affecte: {
    fr: (p) => p === 'classe'
      ? 'Un cours individuel vous est confié : l\'élève, les jours et l\'heure sont dans l\'application.'
      : 'Un enseignant est affecté au cours individuel : consultez le suivi dans l\'application.',
    ar: (p) => p === 'classe'
      ? 'أُسندت إليكم دروس فردية: الطالب والأيام والساعة في التطبيق.'
      : 'صار للدروس الفردية معلم: اطّلعوا على المتابعة في التطبيق.',
    en: (p) => p === 'classe'
      ? 'You have a new private student: the name, days and time are in the app.'
      : 'The private lessons have a teacher: see the follow-up in the app.',
    es: (p) => p === 'classe'
      ? 'Tiene un nuevo alumno particular: el nombre, los días y la hora están en la aplicación.'
      : 'Las clases individuales ya tienen profesor: consulte el seguimiento en la aplicación.',
    pt: (p) => p === 'classe'
      ? 'Tem um novo aluno particular: o nome, os dias e a hora estão na aplicação.'
      : 'As aulas individuais já têm professor: consulte o acompanhamento na aplicação.',
  },
  enseignant_change: {
    fr: 'L\'enseignant du cours individuel change : consultez le cours dans l\'application.',
    ar: 'تغيّر معلم الدروس الفردية: اطّلعوا عليها في التطبيق.',
    en: 'The teacher for the private lessons changes: see the app.',
    es: 'Cambia el profesor de las clases individuales: consúltelo en la aplicación.',
    pt: 'Muda o professor das aulas individuais: consulte na aplicação.',
  },
  eleve_inscrit: {
    fr: (p) => p === 'classe'
      ? 'Un élève est inscrit à un de vos cours individuels : consultez-le dans l\'application.'
      : 'L\'inscription au cours individuel est faite : consultez l\'horaire dans l\'application.',
    ar: (p) => p === 'classe'
      ? 'انضم طالب إلى دروسكم الفردية: اطّلعوا عليها في التطبيق.'
      : 'تمّ التسجيل في الدروس الفردية: اطّلعوا على الموعد في التطبيق.',
    en: (p) => p === 'classe'
      ? 'A student has joined your private lessons: see them in the app.'
      : 'Registration for the private lessons is done: see the times in the app.',
    es: (p) => p === 'classe'
      ? 'Un alumno se ha inscrito en sus clases individuales: consúltelas en la aplicación.'
      : 'La inscripción en las clases individuales está hecha: consulte el horario en la aplicación.',
    pt: (p) => p === 'classe'
      ? 'Um aluno inscreveu-se nas suas aulas individuais: consulte-as na aplicação.'
      : 'A inscrição nas aulas individuais está feita: consulte o horário na aplicação.',
  },
  eleve_retire: {
    fr: (p) => p === 'classe'
      ? 'Un élève ne suit plus un de vos cours individuels : consultez l\'application.'
      : 'Le cours individuel n\'est plus suivi : consultez le détail dans l\'application.',
    ar: (p) => p === 'classe'
      ? 'لم يعد أحد طلابكم يتابع دروسه الفردية: اطّلعوا على التطبيق.'
      : 'توقفت متابعة الدروس الفردية: اطّلعوا على التفاصيل في التطبيق.',
    en: (p) => p === 'classe'
      ? 'One of your private students has left: see the app.'
      : 'The private lessons are no longer taken: see the details in the app.',
    es: (p) => p === 'classe'
      ? 'Un alumno deja sus clases individuales: consulte la aplicación.'
      : 'Ya no se siguen las clases individuales: consulte el detalle en la aplicación.',
    pt: (p) => p === 'classe'
      ? 'Um aluno deixa as suas aulas individuais: consulte a aplicação.'
      : 'As aulas individuais já não são seguidas: consulte o detalhe na aplicação.',
  },
  creneau_change: {
    fr: 'L\'horaire du cours individuel change : consultez le nouvel horaire dans l\'application.',
    ar: 'تغيّر موعد الدروس الفردية: اطّلعوا على الموعد الجديد في التطبيق.',
    en: 'The time of the private lessons changes: check the new time in the app.',
    es: 'Cambia el horario de las clases individuales: consúltelo en la aplicación.',
    pt: 'Muda o horário das aulas individuais: consulte-o na aplicação.',
  },
  classe_supprimee: {
    fr: 'Le cours individuel est arrêté : la direction vous donne la suite dans l\'application.',
    ar: 'توقفت الدروس الفردية: تُعلمكم الإدارة بما يلي في التطبيق.',
    en: 'The private lessons have ended: you will find what happens next in the app.',
    es: 'Las clases individuales han terminado: la dirección le indica los próximos pasos en la aplicación.',
    pt: 'As aulas individuais terminaram: a direção indica-lhe os próximos passos na aplicação.',
  },
  tout_est_pret: {
    fr: 'Tout est prêt pour le premier cours individuel : consultez le suivi dans l\'application.',
    ar: 'كل شيء جاهز لأول درس فردي: اطّلعوا على المتابعة في التطبيق.',
    en: 'Everything is ready for the first private lesson: see the follow-up in the app.',
    es: 'Todo está listo para la primera clase individual: consulte el seguimiento en la aplicación.',
    pt: 'Tudo está pronto para a primeira aula individual: consulte o acompanhamento na aplicação.',
  },
}

/// Le titre et le texte d'un push, en francais, en arabe ou en anglais, en espagnol ou en portugais ; toute autre
/// langue tombe en francais.
/// `nombre` > 1 avec une etiquette : texte au pluriel avec le nombre.
/// `debutLocal` (H23) : le jour et l'heure de la seance chez la personne, dits par les textes du remplacement ;
/// `heureMecque` (H25) : cette heure est celle de La Mecque, faute de fuseau enregistre.
/// `motifCode` (H27) : pourquoi une seance annulee (MOTIFS_ANNULATION).
/// `format` : « individuel » quand il s'agit d'un cours individuel (TEXTES_INDIVIDUEL).
export function texteDuPush(
  evenement: string,
  portee: string | null,
  langue: string | null,
  nombre: number,
  tag: string | null = null,
  debutLocal: string | null = null,
  heureMecque = false,
  motifCode: string | null = null,
  format: string | null = null,
): TextePush {
  const l: Langue = langue === 'ar' || langue === 'en' || langue === 'es' || langue === 'pt' ? langue : 'fr'
  const n = Number.isFinite(nombre) ? Math.floor(nombre) : 1
  if (n > 1 && tag) {
    let pl = PLURIELS[evenement]
    if (!pl && evenement === 'paiement_echoue' && estStaff(portee)) pl = PAIEMENTS_ECHOUES
    pl ??= GENERIQUE_PLURIEL
    return { titre: TITRE, texte: `${pl[l](n, portee)}.` }
  }
  const motif = evenement === 'seance_annulee' && motifCode && Object.hasOwn(MOTIFS_ANNULATION, motifCode)
    ? MOTIFS_ANNULATION[motifCode]
    : undefined
  if (motif) return { titre: TITRE, texte: motif[l] }
  const argent = motifCode && Object.hasOwn(MOTIFS_ARGENT, evenement) && Object.hasOwn(MOTIFS_ARGENT[evenement], motifCode)
    ? MOTIFS_ARGENT[evenement][motifCode]
    : undefined
  if (argent) return { titre: TITRE, texte: argent[l] }
  const quand = quandDuPush(debutLocal, l, heureMecque === true)
  const avecDate = quand ? texteDate(evenement, portee, l, quand) : null
  if (avecDate) return { titre: TITRE, texte: avecDate }
  // Un changement d'heure du pays (portee « heure_… ») a deja sa phrase, qui dit « votre cours ».
  const heure = evenement === 'creneau_change' && /^(heure_|conversion_)/.test(portee ?? '')
  const ligne = (format === 'individuel' && !heure ? TEXTES_INDIVIDUEL[evenement] : undefined) ?? TEXTES[evenement]
  return { titre: TITRE, texte: ligne ? lireChoix(ligne[l], portee) : GENERIQUE[l] }
}
