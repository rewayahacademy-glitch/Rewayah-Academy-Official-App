// DIR-3 (19/12/2026) : le resume quotidien de la direction, modele `direction_resume_quotidien`.
//
// Objectif du directeur (plan d'harmonisation du 17/12/2026) : « Courriels recus par la direction : 1 resume par jour
// au plus ; l'urgent arrive en push. » Le serveur (`private.dir3_resume_passer`, migration 20261221400000) enfile, a
// l'heure locale de la personne, les faits de sa cloche depuis le resume precedent, groupes par sorte : pour chaque
// sorte un nombre et un lien vers la page ou la direction agit. Jamais un montant ni un nom : des nombres et des liens.
//
// Regle 7 du CLAUDE.md (un texte long se resume puis se tronque) : au-dela de `lignes_max` lignes (reglage
// `courriels.resume_direction.lignes`, 5 par defaut), le reste est compte en une phrase suivie de « Lire la suite », qui
// ouvre la cloche de la direction. Le courriel n'agit jamais (regle 3) : ses liens ouvrent des pages, rien d'autre.
//
// Une langue ecrite a la main par langue (COURRIELS-SANS-GOOGLE, 11/12/2026) ; une seule fabrique pour toutes, pour que
// les cinq lisent les memes donnees et posent les memes blocs (`modeles_parite_test.ts`).

import { APP, type Bloc } from './gabarit.ts'
import { bonjour, type Donnees, type Fabrique, type Parole } from './outils.ts'

export const MODELE_RESUME_DIRECTION = 'direction_resume_quotidien'

/// Les sortes que le serveur ecrit (`private.dir3_resume_sortes`), dans leur ordre d'affichage ; « autres » recoit
/// tout ce que le serveur ne classe pas, et toute sorte inconnue de ce fichier.
export const SORTES_RESUME = [
  'seances_reportees', 'seances_annulees', 'sans_enseignant', 'sorties_salle', 'retards', 'absences', 'remplacements',
  'classes_a_confier', 'argent', 'paie', 'admissions', 'demandes_creneaux', 'candidatures', 'pieces_identite',
  'messages_candidats', 'entretiens', 'suppressions', 'autres',
] as const
export type SorteResume = typeof SORTES_RESUME[number]

export interface MotsResumeDirection {
  /// Le sujet, avec le nombre de notifications du resume.
  sujet: (n: number) => string
  titre: string
  intro: string
  /// Un resume sans aucune ligne (le serveur n'en enfile jamais ; le modele reste lisible).
  vide: string
  /// Les seances reportees que personne n'a encore datees (directeur, 25/12/2026) : le sujet et l'introduction d'un
  /// resume qui ne contient que cela, et le libelle de la ligne.
  sujetDates: (n: number) => string
  introDates: (n: number) => string
  datesAFixer: string
  /// Une ligne : la sorte, puis son nombre.
  ligne: (libelle: string, n: number) => string
  /// Le lien court de chaque ligne.
  ouvrir: string
  /// Ce qui reste au-dela des lignes montrees : le nombre de notifications.
  plus: (n: number) => string
  lireLaSuite: string
  bouton: string
  note: string
  sortes: Record<SorteResume, string>
}

export const RESUME_DIRECTION: Record<'fr' | 'en' | 'ar' | 'es' | 'pt', MotsResumeDirection> = {
  fr: {
    sujet: (n) => `Le résumé du jour : ${n} ${n > 1 ? 'notifications' : 'notification'}`,
    titre: 'Le résumé du jour',
    intro: 'Voici ce que l’application vous a signalé ces dernières 24 heures.',
    vide: 'Rien de nouveau ces dernières 24 heures.',
    sujetDates: (n) => `Nouvelles dates à fixer : ${n}`,
    introDates: (n) =>
      n > 1 ? 'Des séances reportées attendent encore leur nouvelle date.' : 'Une séance reportée attend encore sa nouvelle date.',
    datesAFixer: 'Séances reportées sans nouvelle date',
    ligne: (l, n) => `${l} : ${n}`,
    ouvrir: 'Ouvrir',
    plus: (n) => n > 1 ? `Et ${n} autres notifications.` : 'Et une autre notification.',
    lireLaSuite: 'Lire la suite',
    bouton: 'Ouvrir les notifications',
    note: 'Les alertes urgentes n’attendent pas ce résumé : elles vous arrivent sur le moment.',
    sortes: {
      seances_reportees: 'Séances reportées',
      seances_annulees: 'Séances annulées',
      sans_enseignant: 'Séances commencées sans enseignant dans la salle',
      sorties_salle: 'Enseignants sortis de la salle pendant le cours',
      retards: 'Enseignants en retard',
      absences: 'Absences d’enseignants',
      remplacements: 'Remplacements',
      classes_a_confier: 'Classes à confier à un autre enseignant',
      argent: 'Paiements des familles',
      paie: 'Paie des enseignants',
      admissions: 'Demandes d’admission reçues',
      demandes_creneaux: 'Demandes de créneau',
      candidatures: 'Candidatures à examiner',
      pieces_identite: 'Pièces d’identité à vérifier',
      messages_candidats: 'Messages de candidats',
      entretiens: 'Entretiens',
      suppressions: 'Demandes de suppression de compte',
      autres: 'Autres notifications',
    },
  },
  en: {
    sujet: (n) => `Today’s summary: ${n} ${n === 1 ? 'notification' : 'notifications'}`,
    titre: 'Today’s summary',
    intro: 'Here is what the app reported to you over the last 24 hours.',
    vide: 'Nothing new over the last 24 hours.',
    sujetDates: (n) => `New dates to set: ${n}`,
    introDates: (n) =>
      n === 1 ? 'One postponed session still has no new date.' : 'Some postponed sessions still have no new date.',
    datesAFixer: 'Postponed sessions with no new date',
    ligne: (l, n) => `${l}: ${n}`,
    ouvrir: 'Open',
    plus: (n) => n === 1 ? 'And one more notification.' : `And ${n} more notifications.`,
    lireLaSuite: 'Read more',
    bouton: 'Open the notifications',
    note: 'Urgent alerts do not wait for this summary: they reach you as they happen.',
    sortes: {
      seances_reportees: 'Postponed sessions',
      seances_annulees: 'Cancelled sessions',
      sans_enseignant: 'Sessions started with no teacher in the room',
      sorties_salle: 'Teachers who left the room during the lesson',
      retards: 'Teachers running late',
      absences: 'Teacher absences',
      remplacements: 'Replacements',
      classes_a_confier: 'Classes to hand over to another teacher',
      argent: 'Family payments',
      paie: 'Teacher pay',
      admissions: 'Admission requests received',
      demandes_creneaux: 'Time slot requests',
      candidatures: 'Applications to review',
      pieces_identite: 'Identity documents to check',
      messages_candidats: 'Messages from candidates',
      entretiens: 'Interviews',
      suppressions: 'Account deletion requests',
      autres: 'Other notifications',
    },
  },
  ar: {
    sujet: (n) => `ملخص اليوم: عدد الإشعارات ${n}`,
    titre: 'ملخص اليوم',
    intro: 'هذا ما أبلغكم به التطبيق خلال الساعات الأربع والعشرين الماضية.',
    vide: 'لا جديد خلال الساعات الأربع والعشرين الماضية.',
    sujetDates: (n) => `مواعيد جديدة تنتظر التحديد: ${n}`,
    introDates: (n) =>
      n === 1 ? 'ما زالت حصة مؤجلة تنتظر موعدها الجديد.' : n === 2 ? 'ما زالت حصتان مؤجلتان تنتظران موعدهما الجديد.' : 'ما زالت حصص مؤجلة تنتظر موعدها الجديد.',
    datesAFixer: 'حصص مؤجلة بلا موعد جديد',
    ligne: (l, n) => `${l}: ${n}`,
    ouvrir: 'فتح',
    plus: (n) => `وإشعارات أخرى: ${n}.`,
    lireLaSuite: 'اقرأ المزيد',
    bouton: 'فتح الإشعارات',
    note: 'التنبيهات العاجلة لا تنتظر هذا الملخص: تصلكم في حينها.',
    sortes: {
      seances_reportees: 'حصص مؤجلة',
      seances_annulees: 'حصص ملغاة',
      sans_enseignant: 'حصص بدأت دون معلم في القاعة',
      sorties_salle: 'معلمون خرجوا من القاعة أثناء الدرس',
      retards: 'معلمون متأخرون',
      absences: 'غيابات المعلمين',
      remplacements: 'تعويضات',
      classes_a_confier: 'فصول يجب إسنادها إلى معلم آخر',
      argent: 'مدفوعات العائلات',
      paie: 'رواتب المعلمين',
      admissions: 'طلبات قبول واردة',
      demandes_creneaux: 'طلبات المواعيد',
      candidatures: 'طلبات ترشّح تنتظر الدراسة',
      pieces_identite: 'وثائق هوية تنتظر التحقق',
      messages_candidats: 'رسائل من المترشّحين',
      entretiens: 'المقابلات',
      suppressions: 'طلبات حذف حساب',
      autres: 'إشعارات أخرى',
    },
  },
  es: {
    sujet: (n) => `El resumen del día: ${n} ${n === 1 ? 'notificación' : 'notificaciones'}`,
    titre: 'El resumen del día',
    intro: 'Esto es lo que la aplicación le señaló en las últimas 24 horas.',
    vide: 'Nada nuevo en las últimas 24 horas.',
    sujetDates: (n) => `Nuevas fechas por fijar: ${n}`,
    introDates: (n) =>
      n === 1 ? 'Hay una sesión aplazada que sigue sin nueva fecha.' : 'Hay sesiones aplazadas que siguen sin nueva fecha.',
    datesAFixer: 'Sesiones aplazadas sin nueva fecha',
    ligne: (l, n) => `${l}: ${n}`,
    ouvrir: 'Abrir',
    plus: (n) => n === 1 ? 'Y una notificación más.' : `Y ${n} notificaciones más.`,
    lireLaSuite: 'Leer más',
    bouton: 'Abrir las notificaciones',
    note: 'Las alertas urgentes no esperan a este resumen: le llegan en el momento.',
    sortes: {
      seances_reportees: 'Sesiones aplazadas',
      seances_annulees: 'Sesiones canceladas',
      sans_enseignant: 'Sesiones empezadas sin profesor en la sala',
      sorties_salle: 'Profesores que salieron de la sala durante la clase',
      retards: 'Profesores con retraso',
      absences: 'Ausencias de profesores',
      remplacements: 'Sustituciones',
      classes_a_confier: 'Clases que hay que confiar a otro profesor',
      argent: 'Pagos de las familias',
      paie: 'Pago de los profesores',
      admissions: 'Solicitudes de admisión recibidas',
      demandes_creneaux: 'Solicitudes de horario',
      candidatures: 'Candidaturas por examinar',
      pieces_identite: 'Documentos de identidad por verificar',
      messages_candidats: 'Mensajes de candidatos',
      entretiens: 'Entrevistas',
      suppressions: 'Solicitudes de eliminación de cuenta',
      autres: 'Otras notificaciones',
    },
  },
  pt: {
    sujet: (n) => `O resumo do dia: ${n} ${n === 1 ? 'notificação' : 'notificações'}`,
    titre: 'O resumo do dia',
    intro: 'Eis o que a aplicação lhe assinalou nas últimas 24 horas.',
    vide: 'Nada de novo nas últimas 24 horas.',
    sujetDates: (n) => `Novas datas a definir: ${n}`,
    introDates: (n) =>
      n === 1 ? 'Há uma sessão adiada que continua sem nova data.' : 'Há sessões adiadas que continuam sem nova data.',
    datesAFixer: 'Sessões adiadas sem nova data',
    ligne: (l, n) => `${l}: ${n}`,
    ouvrir: 'Abrir',
    plus: (n) => n === 1 ? 'E mais uma notificação.' : `E mais ${n} notificações.`,
    lireLaSuite: 'Ler mais',
    bouton: 'Abrir as notificações',
    note: 'Os alertas urgentes não esperam por este resumo: chegam-lhe no momento.',
    sortes: {
      seances_reportees: 'Sessões adiadas',
      seances_annulees: 'Sessões canceladas',
      sans_enseignant: 'Sessões iniciadas sem professor na sala',
      sorties_salle: 'Professores que saíram da sala durante a aula',
      retards: 'Professores atrasados',
      absences: 'Ausências de professores',
      remplacements: 'Substituições',
      classes_a_confier: 'Turmas a confiar a outro professor',
      argent: 'Pagamentos das famílias',
      paie: 'Pagamento dos professores',
      admissions: 'Pedidos de admissão recebidos',
      demandes_creneaux: 'Pedidos de horário',
      candidatures: 'Candidaturas a examinar',
      pieces_identite: 'Documentos de identidade a verificar',
      messages_candidats: 'Mensagens de candidatos',
      entretiens: 'Entrevistas',
      suppressions: 'Pedidos de eliminação de conta',
      autres: 'Outras notificações',
    },
  },
}

/// La cloche de la direction : la page de « Lire la suite », du bouton, et de toute ligne au lien illisible.
export const CLOCHE_DIRECTION = '/admin/notifications'
/// Le nombre de lignes quand le serveur n'en dit rien (reglage `courriels.resume_direction.lignes`).
export const LIGNES_RESUME_DEFAUT = 5
/// La page ou la direction fixe une nouvelle date.
export const PLANNING_DIRECTION = '/admin/operations/planning'

/// Un lien du resume : une page de la direction (`/admin/...`), par le fragment de l'application ; sinon la cloche.
function lienDirection(chemin: unknown): string {
  const c = typeof chemin === 'string' && /^\/admin(\/[a-z0-9_-]+)*$/.test(chemin) ? chemin : CLOCHE_DIRECTION
  return `${APP}/#${c}`
}

interface Groupe {
  sorte: SorteResume
  nombre: number
  href: string
}

/// Les groupes du serveur, dans son ordre ; une sorte inconnue rejoint « autres » ; deux groupes de la meme sorte
/// s'additionnent (leur lien devient la cloche s'ils menaient a deux pages).
export function groupesDuResume(d: Donnees): Groupe[] {
  const brut = Array.isArray(d.groupes) ? d.groupes : []
  const vus = new Map<SorteResume, Groupe>()
  for (const g of brut) {
    if (typeof g !== 'object' || g === null) continue
    const o = g as Record<string, unknown>
    const nombre = typeof o.nombre === 'number' && Number.isInteger(o.nombre) && o.nombre > 0 ? o.nombre : 0
    if (nombre === 0) continue
    const sorte = (SORTES_RESUME as readonly string[]).includes(o.sorte as string) ? o.sorte as SorteResume : 'autres'
    const href = sorte === 'autres' && o.sorte !== 'autres' ? lienDirection(CLOCHE_DIRECTION) : lienDirection(o.lien)
    const deja = vus.get(sorte)
    if (deja) {
      deja.nombre += nombre
      if (deja.href !== href) deja.href = lienDirection(CLOCHE_DIRECTION)
    } else {
      vus.set(sorte, { sorte, nombre, href })
    }
  }
  return [...vus.values()]
}

/// Le modele `direction_resume_quotidien` dans une langue.
export function resumeDirection(langue: keyof typeof RESUME_DIRECTION, p: Parole): Record<string, Fabrique> {
  const m = RESUME_DIRECTION[langue]
  const fabrique: Fabrique = (d) => {
    const groupes = groupesDuResume(d)
    const max = typeof d.lignes_max === 'number' && Number.isInteger(d.lignes_max) && d.lignes_max >= 1
        && d.lignes_max <= 20
      ? d.lignes_max
      : LIGNES_RESUME_DEFAUT
    const total = groupes.reduce((s, g) => s + g.nombre, 0)
    const montres = groupes.length > max ? groupes.slice(0, max) : groupes
    // Ce qui attend un geste, chaque jour tant que la date manque : la premiere ligne, hors du compte des notifications.
    const dates = typeof d.dates_a_fixer === 'number' && Number.isInteger(d.dates_a_fixer) && d.dates_a_fixer > 0
      ? d.dates_a_fixer
      : 0
    const reste = groupes.slice(montres.length).reduce((s, g) => s + g.nombre, 0)
    const lignes = montres.map((g) => m.ligne(m.sortes[g.sorte], g.nombre))
    const ligneDates = m.ligne(m.datesAFixer, dates)
    const toutes = dates > 0 ? [ligneDates, ...lignes] : lignes
    const cloche = lienDirection(CLOCHE_DIRECTION)
    const blocs: Bloc[] = [
      { type: 'texte', texte: bonjour(d, p) },
      { type: 'texte', texte: groupes.length > 0 ? m.intro : dates > 0 ? m.introDates(dates) : m.vide },
      ...(dates > 0
        ? [{ type: 'ligne', texte: ligneDates, libelle: m.ouvrir, href: lienDirection(PLANNING_DIRECTION) } as Bloc]
        : []),
      ...montres.map((g, i): Bloc => ({ type: 'ligne', texte: lignes[i], libelle: m.ouvrir, href: g.href })),
      reste > 0
        ? { type: 'lien', texte: m.plus(reste), libelle: m.lireLaSuite, href: cloche }
        : { type: 'bouton', libelle: m.bouton, href: cloche },
      { type: 'note', texte: m.note },
    ]
    return {
      sujet: total > 0 ? m.sujet(total) : dates > 0 ? m.sujetDates(dates) : m.titre,
      apercu: toutes.length > 0 ? toutes.slice(0, 3).join(' · ') : m.vide,
      titre: m.titre,
      blocs,
    }
  }
  return { [MODELE_RESUME_DIRECTION]: fabrique }
}
