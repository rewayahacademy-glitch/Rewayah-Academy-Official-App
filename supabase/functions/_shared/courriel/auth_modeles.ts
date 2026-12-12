// Les e-mails de Supabase Auth (lien de connexion, confirmation, invitation,
// changement d'adresse, nouveau mot de passe, reauthentification), composes
// avec le meme gabarit que la file (COURRIELS-1). Supabase les envoie lui-meme
// par le SMTP du projet (Workspace, support@) : on lui donne seulement le HTML.
// Les fichiers `supabase/templates/*.html` sont ecrits par
// `supabase/templates/generer.ts` ; `courriel_test.ts` verifie qu'ils sont a jour.
//
// Une langue par message : chaque fichier contient un `{{ if eq $l "en" }}` par
// langue ecrite (en, ar, es, pt) et le francais pour tout le reste. Supabase
// remplit `{{ .Data }}` avec le `user_metadata` du compte : l'application y
// inscrit `langue` (fr, en, ar, es, pt, ff…). Une langue non ecrite ici recoit
// le francais.
//
// SUJETS (PE-A1, 20/11/2026) : le sujet d'un e-mail Auth se regle dans le
// tableau de bord Supabase (Authentication > Emails), ou dans
// `supabase/config.toml` pour la pile locale. Supabase Auth lit le sujet comme
// un modele Go, avec les memes donnees que le corps (`.Data` = user_metadata) :
// `sujetAuth(nom)` le ramifie en trois langues (ar, en, fr ; es et pt = anglais,
// car Supabase refuse un sujet de plus de 255 caracteres). Le texte a coller est
// ecrit par `supabase/templates/generer.ts` dans `supabase/templates/sujets.txt`.
// NON PROUVE EN PRODUCTION : la ramification du sujet n'a ete executee que par le
// moteur de modeles Go de la bibliotheque standard (voir la PR), pas par
// Supabase Auth ; un premier envoi reel doit le confirmer.

import { APP, type Contenu, composer } from './gabarit.ts'

export const LANGUES_AUTH = ['en', 'ar', 'es', 'pt'] as const
export type LangueAuth = typeof LANGUES_AUTH[number]

const RAISON = 'Vous recevez cet e-mail parce qu’une demande a été faite avec cette adresse sur Rewayah Academy. Si ce n’est pas vous, ignorez-le : rien ne change sans ce lien.'
const RAISON_CODE = RAISON.replace('ce lien', 'ce code')

// ONBOARDING-BOUCLE (directeur, 14/11/2026) : le lien de connexion s'ouvre
// souvent dans un autre navigateur (appli Gmail) que celui du questionnaire.
// Le code a 6 chiffres se saisit dans le MEME navigateur : la connexion aboutit
// et les reponses du questionnaire sont retrouvees.
const CODE_LIEN = 'Le lien ne s’ouvre pas dans le bon navigateur ? Saisissez ce code sur l’écran de l’application où vous avez demandé le lien :'

function lien(sujet: string, titre: string, phrase: string, bouton: string, note: string, avecCode = false): Contenu {
  return {
    sujet, apercu: phrase, titre, raison: RAISON,
    blocs: [
      { type: 'texte', texte: 'Bonjour,' },
      { type: 'texte', texte: phrase },
      { type: 'bouton', libelle: bouton, href: '{{ .ConfirmationURL }}' },
      ...(avecCode ? [{ type: 'texte' as const, texte: CODE_LIEN }, { type: 'code' as const, code: '{{ .Token }}' }] : []),
      { type: 'note', texte: note },
      { type: 'lien', texte: 'Le bouton ne fonctionne pas ?', libelle: 'Ouvrir le lien', href: '{{ .ConfirmationURL }}' },
    ],
  }
}

// COURRIELS-COMPLETS (directeur, 11/12/2026 : « tu sais qu'il y en a plus ») : les courriels de securite de
// Supabase Auth (documentation Supabase, « Security notification email templates » : password_changed,
// email_changed, phone_changed, identity_linked, identity_unlinked, mfa_factor_enrolled, mfa_factor_unenrolled).
// Ils ne partent que si la notification est activee dans le tableau de bord. Aucun lien a usage unique : ils disent
// ce qui a change, et quoi faire si ce n'est pas vous. Variables propres a chacun (documentation Supabase) :
// .Email, .OldEmail, .Phone, .OldPhone, .Provider, .FactorType.
export const NOTIFICATIONS_AUTH = [
  'password_changed_notification', 'email_changed_notification', 'phone_changed_notification',
  'identity_linked_notification', 'identity_unlinked_notification',
  'mfa_factor_enrolled_notification', 'mfa_factor_unenrolled_notification',
] as const
type NotificationAuth = typeof NOTIFICATIONS_AUTH[number]

/// La variable Supabase que chaque message doit porter (garde de `courriel_test.ts`).
export const VARIABLE_AUTH: Record<string, string> = {
  magic_link: '{{ .ConfirmationURL }}', confirmation: '{{ .ConfirmationURL }}', invite: '{{ .ConfirmationURL }}',
  recovery: '{{ .ConfirmationURL }}', email_change: '{{ .ConfirmationURL }}', reauthentication: '{{ .Token }}',
  password_changed_notification: '{{ .Email }}', email_changed_notification: '{{ .OldEmail }}',
  phone_changed_notification: '{{ .Phone }}', identity_linked_notification: '{{ .Provider }}',
  identity_unlinked_notification: '{{ .Provider }}', mfa_factor_enrolled_notification: '{{ .FactorType }}',
  mfa_factor_unenrolled_notification: '{{ .FactorType }}',
}

/// Les mots d'une langue pour les sept courriels de securite.
interface TextesNotifications {
  langue?: LangueAuth
  droiteAGauche?: boolean
  salut: string
  /// « Si c'est vous, il n'y a rien a faire. »
  siVous: string
  /// Quoi faire si ce n'est pas vous.
  pasVous: string
  /// Le lien vers l'application.
  ouvrir: [string, string]
  raison: string
  /// [sujet, phrase] par message.
  messages: Record<NotificationAuth, [string, string]>
}

function notifications(t: TextesNotifications): Record<string, Contenu> {
  const sortie: Record<string, Contenu> = {}
  for (const nom of NOTIFICATIONS_AUTH) {
    const [sujet, phrase] = t.messages[nom]
    sortie[nom] = {
      ...(t.langue ? { langue: t.langue, droiteAGauche: t.droiteAGauche ?? false } : {}),
      sujet, apercu: phrase, titre: sujet, raison: t.raison,
      blocs: [
        { type: 'texte', texte: t.salut },
        { type: 'texte', texte: phrase },
        { type: 'texte', texte: t.siVous },
        { type: 'note', texte: t.pasVous },
        { type: 'lien', texte: t.ouvrir[0], libelle: t.ouvrir[1], href: APP },
      ],
    }
  }
  return sortie
}

const TEXTES_NOTIFICATIONS_FR: TextesNotifications = {
  salut: 'Bonjour,',
  siVous: 'Si c’est vous, il n’y a rien à faire.',
  pasVous: 'Si ce n’est pas vous, répondez à cet e-mail pour prévenir la direction de Rewayah Academy.',
  ouvrir: ['Votre compte :', 'Ouvrir Rewayah Academy'],
  raison: 'Vous recevez cet e-mail parce qu’il concerne la sécurité de votre compte Rewayah Academy.',
  messages: {
    password_changed_notification: ['Votre mot de passe a été changé',
      'Le mot de passe de votre compte Rewayah Academy ({{ .Email }}) vient d’être changé.'],
    email_changed_notification: ['L’adresse e-mail de votre compte a été changée',
      'L’adresse e-mail de votre compte Rewayah Academy a été changée : {{ .OldEmail }} est remplacée par {{ .Email }}.'],
    phone_changed_notification: ['Le numéro de téléphone de votre compte a été changé',
      'Le numéro de téléphone de votre compte Rewayah Academy a été changé : {{ .OldPhone }} est remplacé par {{ .Phone }}.'],
    identity_linked_notification: ['Une méthode de connexion a été ajoutée à votre compte',
      'Une méthode de connexion ({{ .Provider }}) a été ajoutée à votre compte Rewayah Academy.'],
    identity_unlinked_notification: ['Une méthode de connexion a été retirée de votre compte',
      'Une méthode de connexion ({{ .Provider }}) a été retirée de votre compte Rewayah Academy.'],
    mfa_factor_enrolled_notification: ['Une méthode de vérification a été ajoutée à votre compte',
      'Une méthode de vérification ({{ .FactorType }}) a été ajoutée à votre compte Rewayah Academy.'],
    mfa_factor_unenrolled_notification: ['Une méthode de vérification a été retirée de votre compte',
      'Une méthode de vérification ({{ .FactorType }}) a été retirée de votre compte Rewayah Academy.'],
  },
}

export const MODELES_AUTH: Record<string, Contenu> = {
  magic_link: lien('Votre lien de connexion à Rewayah Academy', 'Votre lien de connexion',
    'Voici votre lien pour vous connecter à Rewayah Academy.', 'Me connecter',
    'Le lien est valable une heure et ne sert qu’une fois.', true),
  confirmation: lien('Confirmez votre adresse e-mail', 'Confirmez votre adresse e-mail',
    'Pour terminer votre inscription à Rewayah Academy, confirmez votre adresse e-mail.', 'Confirmer mon adresse',
    'Le lien est valable une heure.'),
  invite: lien('Votre accès à Rewayah Academy', 'Votre accès est prêt',
    'La direction de Rewayah Academy a préparé votre accès. Ouvrez-le pour choisir comment vous connecter.',
    'Ouvrir mon accès', 'Le lien est valable une heure et ne sert qu’une fois.'),
  recovery: lien('Choisir un nouveau mot de passe', 'Choisir un nouveau mot de passe',
    'Une demande de nouveau mot de passe a été faite pour votre compte.', 'Choisir mon mot de passe',
    'Le lien est valable une heure. Votre mot de passe actuel reste valable tant que vous ne l’avez pas changé.'),
  email_change: lien('Confirmez votre nouvelle adresse e-mail', 'Confirmez votre nouvelle adresse',
    'Vous avez demandé à remplacer l’adresse de votre compte par {{ .NewEmail }}.', 'Confirmer le changement',
    'Tant que le changement n’est pas confirmé, votre adresse actuelle reste celle du compte.'),
  reauthentication: {
    sujet: 'Votre code de vérification', apercu: 'Le code à saisir pour confirmer votre action.',
    titre: 'Votre code de vérification', raison: RAISON_CODE,
    blocs: [
      { type: 'texte', texte: 'Bonjour,' },
      { type: 'texte', texte: 'Saisissez ce code dans l’application pour confirmer votre action :' },
      { type: 'code', code: '{{ .Token }}' },
      { type: 'note', texte: 'Le code est valable une heure. Ne le communiquez à personne : la direction ne vous le demandera jamais.' },
    ],
  },
  ...notifications(TEXTES_NOTIFICATIONS_FR),
}

/// Les mots d'une langue pour les six messages Auth.
interface TextesAuth {
  salut: string
  /// La question avant le lien de secours, et le mot du lien.
  copie: string
  ouvrir: string
  raison: string
  raisonCode: string
  /// Phrase avant le code a 6 chiffres du lien de connexion (magic_link).
  codeLien: string
  droiteAGauche?: boolean
  /// [sujet, titre, phrase, bouton, note] pour les cinq messages a lien.
  magic_link: [string, string, string, string, string]
  confirmation: [string, string, string, string, string]
  invite: [string, string, string, string, string]
  recovery: [string, string, string, string, string]
  email_change: [string, string, string, string, string]
  /// [sujet, apercu, phrase, note]
  reauthentication: [string, string, string, string]
}

function jeu(langue: LangueAuth, t: TextesAuth, n: TextesNotifications): Record<string, Contenu> {
  const base = { langue, droiteAGauche: t.droiteAGauche ?? false }
  const lien = ([sujet, titre, phrase, bouton, note]: [string, string, string, string, string], avecCode = false): Contenu => ({
    ...base, sujet, apercu: phrase, titre, raison: t.raison,
    blocs: [
      { type: 'texte', texte: t.salut },
      { type: 'texte', texte: phrase },
      { type: 'bouton', libelle: bouton, href: '{{ .ConfirmationURL }}' },
      ...(avecCode ? [{ type: 'texte' as const, texte: t.codeLien }, { type: 'code' as const, code: '{{ .Token }}' }] : []),
      { type: 'note', texte: note },
      { type: 'lien', texte: t.copie, libelle: t.ouvrir, href: '{{ .ConfirmationURL }}' },
    ],
  })
  const [rs, ra, rp, rn] = t.reauthentication
  return {
    magic_link: lien(t.magic_link, true),
    confirmation: lien(t.confirmation),
    invite: lien(t.invite),
    recovery: lien(t.recovery),
    email_change: lien(t.email_change),
    reauthentication: {
      ...base, sujet: rs, apercu: ra, titre: rs, raison: t.raisonCode,
      blocs: [
        { type: 'texte', texte: t.salut },
        { type: 'texte', texte: rp },
        { type: 'code', code: '{{ .Token }}' },
        { type: 'note', texte: rn },
      ],
    },
    ...notifications({ ...n, langue, droiteAGauche: t.droiteAGauche }),
  }
}

export const MODELES_AUTH_LANGUES: Record<LangueAuth, Record<string, Contenu>> = {
  en: jeu('en', {
    codeLien: 'The link does not open in the right browser? Enter this code on the app screen where you asked for the link:',
    salut: 'Hello,',
    copie: 'The button does not work?',
    ouvrir: 'Open the link',
    raison: 'You are receiving this e-mail because a request was made with this address on Rewayah Academy. If it was not you, ignore it: nothing changes without this link.',
    raisonCode: 'You are receiving this e-mail because a request was made with this address on Rewayah Academy. If it was not you, ignore it: nothing changes without this code.',
    magic_link: ['Your sign-in link for Rewayah Academy', 'Your sign-in link',
      'Here is your link to sign in to Rewayah Academy.', 'Sign in', 'The link is valid for one hour and can only be used once.'],
    confirmation: ['Confirm your e-mail address', 'Confirm your e-mail address',
      'To finish your registration with Rewayah Academy, confirm your e-mail address.', 'Confirm my address',
      'The link is valid for one hour.'],
    invite: ['Your access to Rewayah Academy', 'Your access is ready',
      'The management of Rewayah Academy has prepared your access. Open it to choose how you sign in.',
      'Open my access', 'The link is valid for one hour and can only be used once.'],
    recovery: ['Choose a new password', 'Choose a new password',
      'A request for a new password was made for your account.', 'Choose my password',
      'The link is valid for one hour. Your current password stays valid until you change it.'],
    email_change: ['Confirm your new e-mail address', 'Confirm your new address',
      'You asked to replace your account’s address with {{ .NewEmail }}.', 'Confirm the change',
      'Until the change is confirmed, your current address remains the account’s address.'],
    reauthentication: ['Your verification code', 'The code to enter to confirm your action.',
      'Enter this code in the app to confirm your action:',
      'The code is valid for one hour. Do not share it with anyone: the management will never ask you for it.'],
  }, {
    salut: 'Hello,',
    siVous: 'If it was you, there is nothing to do.',
    pasVous: 'If it was not you, reply to this e-mail to let the management of Rewayah Academy know.',
    ouvrir: ['Your account:', 'Open Rewayah Academy'],
    raison: 'You are receiving this e-mail because it concerns the security of your Rewayah Academy account.',
    messages: {
      password_changed_notification: ['Your password was changed',
        'The password of your Rewayah Academy account ({{ .Email }}) has just been changed.'],
      email_changed_notification: ['Your account’s e-mail address was changed',
        'The e-mail address of your Rewayah Academy account was changed: {{ .OldEmail }} is replaced by {{ .Email }}.'],
      phone_changed_notification: ['Your account’s phone number was changed',
        'The phone number of your Rewayah Academy account was changed: {{ .OldPhone }} is replaced by {{ .Phone }}.'],
      identity_linked_notification: ['A sign-in method was added to your account',
        'A sign-in method ({{ .Provider }}) was added to your Rewayah Academy account.'],
      identity_unlinked_notification: ['A sign-in method was removed from your account',
        'A sign-in method ({{ .Provider }}) was removed from your Rewayah Academy account.'],
      mfa_factor_enrolled_notification: ['A verification method was added to your account',
        'A verification method ({{ .FactorType }}) was added to your Rewayah Academy account.'],
      mfa_factor_unenrolled_notification: ['A verification method was removed from your account',
        'A verification method ({{ .FactorType }}) was removed from your Rewayah Academy account.'],
    },
  }),
  ar: jeu('ar', {
    codeLien: 'الرابط لا يُفتح في المتصفح المناسب؟ أدخل هذا الرمز في شاشة التطبيق التي طلبتَ منها الرابط:',
    salut: 'مرحبًا،',
    copie: 'لا يعمل الزر؟',
    ouvrir: 'افتح الرابط',
    raison: 'وصلتك هذه الرسالة لأن طلبًا قُدّم بهذا العنوان في Rewayah Academy. إن لم تكن أنت، فتجاهلها: لا يتغير شيء دون هذا الرابط.',
    raisonCode: 'وصلتك هذه الرسالة لأن طلبًا قُدّم بهذا العنوان في Rewayah Academy. إن لم تكن أنت، فتجاهلها: لا يتغير شيء دون هذا الرمز.',
    droiteAGauche: true,
    magic_link: ['رابط تسجيل دخولك إلى Rewayah Academy', 'رابط تسجيل الدخول',
      'هذا هو رابطك لتسجيل الدخول إلى Rewayah Academy.', 'تسجيل الدخول', 'الرابط صالح لمدة ساعة ولا يُستعمل إلا مرة واحدة.'],
    confirmation: ['أكّد عنوان بريدك الإلكتروني', 'أكّد عنوان بريدك الإلكتروني',
      'لإتمام تسجيلك في Rewayah Academy، أكّد عنوان بريدك الإلكتروني.', 'تأكيد عنواني', 'الرابط صالح لمدة ساعة.'],
    invite: ['دخولك إلى Rewayah Academy', 'دخولك جاهز',
      'أعدّت إدارة Rewayah Academy دخولك. افتحه لتختار طريقة تسجيل الدخول.', 'فتح دخولي',
      'الرابط صالح لمدة ساعة ولا يُستعمل إلا مرة واحدة.'],
    recovery: ['اختيار كلمة مرور جديدة', 'اختيار كلمة مرور جديدة',
      'قُدّم طلب لكلمة مرور جديدة لحسابك.', 'اختيار كلمة المرور',
      'الرابط صالح لمدة ساعة. تبقى كلمة مرورك الحالية سارية ما لم تغيّرها.'],
    email_change: ['أكّد عنوان بريدك الإلكتروني الجديد', 'أكّد عنوانك الجديد',
      'طلبت استبدال عنوان حسابك بـ {{ .NewEmail }}.', 'تأكيد التغيير',
      'ما دام التغيير غير مؤكَّد، يبقى عنوانك الحالي هو عنوان الحساب.'],
    reauthentication: ['رمز التحقق الخاص بك', 'الرمز الذي تُدخله لتأكيد إجراءك.',
      'أدخل هذا الرمز في التطبيق لتأكيد إجراءك:',
      'الرمز صالح لمدة ساعة. لا تعطه لأحد: لن تطلبه منك الإدارة أبدًا.'],
  }, {
    salut: 'مرحبًا،',
    siVous: 'إن كنت أنت، فلا شيء عليك فعله.',
    pasVous: 'إن لم تكن أنت، فردّ على هذه الرسالة لإبلاغ إدارة Rewayah Academy.',
    ouvrir: ['حسابك:', 'فتح Rewayah Academy'],
    raison: 'وصلتك هذه الرسالة لأنها تتعلق بأمان حسابك في Rewayah Academy.',
    messages: {
      password_changed_notification: ['تغيّرت كلمة مرورك',
        'تغيّرت للتو كلمة مرور حسابك في Rewayah Academy ({{ .Email }}).'],
      email_changed_notification: ['تغيّر عنوان البريد الإلكتروني لحسابك',
        'تغيّر عنوان البريد الإلكتروني لحسابك في Rewayah Academy: حلّ {{ .Email }} محلّ {{ .OldEmail }}.'],
      phone_changed_notification: ['تغيّر رقم هاتف حسابك',
        'تغيّر رقم هاتف حسابك في Rewayah Academy: حلّ {{ .Phone }} محلّ {{ .OldPhone }}.'],
      identity_linked_notification: ['أُضيفت طريقة تسجيل دخول إلى حسابك',
        'أُضيفت طريقة تسجيل دخول ({{ .Provider }}) إلى حسابك في Rewayah Academy.'],
      identity_unlinked_notification: ['أُزيلت طريقة تسجيل دخول من حسابك',
        'أُزيلت طريقة تسجيل دخول ({{ .Provider }}) من حسابك في Rewayah Academy.'],
      mfa_factor_enrolled_notification: ['أُضيفت طريقة تحقق إلى حسابك',
        'أُضيفت طريقة تحقق ({{ .FactorType }}) إلى حسابك في Rewayah Academy.'],
      mfa_factor_unenrolled_notification: ['أُزيلت طريقة تحقق من حسابك',
        'أُزيلت طريقة تحقق ({{ .FactorType }}) من حسابك في Rewayah Academy.'],
    },
  }),
  es: jeu('es', {
    codeLien: '¿El enlace no se abre en el navegador correcto? Introduzca este código en la pantalla de la aplicación donde pidió el enlace:',
    salut: 'Hola,',
    copie: '¿No funciona el botón?',
    ouvrir: 'Abrir el enlace',
    raison: 'Recibe este correo electrónico porque se ha hecho una solicitud con esta dirección en Rewayah Academy. Si no ha sido usted, ignórelo: nada cambia sin este enlace.',
    raisonCode: 'Recibe este correo electrónico porque se ha hecho una solicitud con esta dirección en Rewayah Academy. Si no ha sido usted, ignórelo: nada cambia sin este código.',
    magic_link: ['Su enlace de acceso a Rewayah Academy', 'Su enlace de acceso',
      'Este es su enlace para iniciar sesión en Rewayah Academy.', 'Iniciar sesión',
      'El enlace es válido durante una hora y solo sirve una vez.'],
    confirmation: ['Confirme su dirección de correo electrónico', 'Confirme su dirección de correo electrónico',
      'Para terminar su registro en Rewayah Academy, confirme su dirección de correo electrónico.',
      'Confirmar mi dirección', 'El enlace es válido durante una hora.'],
    invite: ['Su acceso a Rewayah Academy', 'Su acceso está listo',
      'La dirección de Rewayah Academy ha preparado su acceso. Ábralo para elegir cómo iniciar sesión.',
      'Abrir mi acceso', 'El enlace es válido durante una hora y solo sirve una vez.'],
    recovery: ['Elija una nueva contraseña', 'Elija una nueva contraseña',
      'Se ha solicitado una nueva contraseña para su cuenta.', 'Elegir mi contraseña',
      'El enlace es válido durante una hora. Su contraseña actual sigue siendo válida mientras no la cambie.'],
    email_change: ['Confirme su nueva dirección de correo electrónico', 'Confirme su nueva dirección',
      'Ha solicitado sustituir la dirección de su cuenta por {{ .NewEmail }}.', 'Confirmar el cambio',
      'Mientras no se confirme el cambio, su dirección actual sigue siendo la de la cuenta.'],
    reauthentication: ['Su código de verificación', 'El código que debe introducir para confirmar su acción.',
      'Introduzca este código en la aplicación para confirmar su acción:',
      'El código es válido durante una hora. No se lo comunique a nadie: la dirección nunca se lo pedirá.'],
  }, {
    salut: 'Hola,',
    siVous: 'Si ha sido usted, no tiene nada que hacer.',
    pasVous: 'Si no ha sido usted, responda a este correo electrónico para avisar a la dirección de Rewayah Academy.',
    ouvrir: ['Su cuenta:', 'Abrir Rewayah Academy'],
    raison: 'Recibe este correo electrónico porque concierne a la seguridad de su cuenta de Rewayah Academy.',
    messages: {
      password_changed_notification: ['Su contraseña ha sido cambiada',
        'La contraseña de su cuenta de Rewayah Academy ({{ .Email }}) acaba de cambiarse.'],
      email_changed_notification: ['La dirección de correo de su cuenta ha sido cambiada',
        'La dirección de correo electrónico de su cuenta de Rewayah Academy ha sido cambiada: {{ .OldEmail }} se sustituye por {{ .Email }}.'],
      phone_changed_notification: ['El número de teléfono de su cuenta ha sido cambiado',
        'El número de teléfono de su cuenta de Rewayah Academy ha sido cambiado: {{ .OldPhone }} se sustituye por {{ .Phone }}.'],
      identity_linked_notification: ['Se ha añadido un método de acceso a su cuenta',
        'Se ha añadido un método de acceso ({{ .Provider }}) a su cuenta de Rewayah Academy.'],
      identity_unlinked_notification: ['Se ha retirado un método de acceso de su cuenta',
        'Se ha retirado un método de acceso ({{ .Provider }}) de su cuenta de Rewayah Academy.'],
      mfa_factor_enrolled_notification: ['Se ha añadido un método de verificación a su cuenta',
        'Se ha añadido un método de verificación ({{ .FactorType }}) a su cuenta de Rewayah Academy.'],
      mfa_factor_unenrolled_notification: ['Se ha retirado un método de verificación de su cuenta',
        'Se ha retirado un método de verificación ({{ .FactorType }}) de su cuenta de Rewayah Academy.'],
    },
  }),
  pt: jeu('pt', {
    codeLien: 'A ligação não abre no navegador certo? Introduza este código no ecrã da aplicação onde pediu a ligação:',
    salut: 'Olá,',
    copie: 'O botão não funciona?',
    ouvrir: 'Abrir a ligação',
    raison: 'Recebe este e-mail porque foi feito um pedido com este endereço na Rewayah Academy. Se não foi você, ignore-o: nada muda sem esta ligação.',
    raisonCode: 'Recebe este e-mail porque foi feito um pedido com este endereço na Rewayah Academy. Se não foi você, ignore-o: nada muda sem este código.',
    magic_link: ['A sua ligação de acesso à Rewayah Academy', 'A sua ligação de acesso',
      'Aqui está a sua ligação para iniciar sessão na Rewayah Academy.', 'Iniciar sessão',
      'A ligação é válida durante uma hora e só pode ser usada uma vez.'],
    confirmation: ['Confirme o seu endereço de e-mail', 'Confirme o seu endereço de e-mail',
      'Para concluir o seu registo na Rewayah Academy, confirme o seu endereço de e-mail.',
      'Confirmar o meu endereço', 'A ligação é válida durante uma hora.'],
    invite: ['O seu acesso à Rewayah Academy', 'O seu acesso está pronto',
      'A direção da Rewayah Academy preparou o seu acesso. Abra-o para escolher como iniciar sessão.',
      'Abrir o meu acesso', 'A ligação é válida durante uma hora e só pode ser usada uma vez.'],
    recovery: ['Escolha uma nova palavra-passe', 'Escolha uma nova palavra-passe',
      'Foi feito um pedido de nova palavra-passe para a sua conta.', 'Escolher a minha palavra-passe',
      'A ligação é válida durante uma hora. A sua palavra-passe atual continua válida enquanto não a alterar.'],
    email_change: ['Confirme o seu novo endereço de e-mail', 'Confirme o seu novo endereço',
      'Pediu para substituir o endereço da sua conta por {{ .NewEmail }}.', 'Confirmar a alteração',
      'Enquanto a alteração não for confirmada, o seu endereço atual continua a ser o da conta.'],
    reauthentication: ['O seu código de verificação', 'O código a introduzir para confirmar a sua ação.',
      'Introduza este código na aplicação para confirmar a sua ação:',
      'O código é válido durante uma hora. Não o partilhe com ninguém: a direção nunca lho pedirá.'],
  }, {
    salut: 'Olá,',
    siVous: 'Se foi você, não tem nada a fazer.',
    pasVous: 'Se não foi você, responda a este e-mail para avisar a direção da Rewayah Academy.',
    ouvrir: ['A sua conta:', 'Abrir a Rewayah Academy'],
    raison: 'Recebe este e-mail porque diz respeito à segurança da sua conta na Rewayah Academy.',
    messages: {
      password_changed_notification: ['A sua palavra-passe foi alterada',
        'A palavra-passe da sua conta na Rewayah Academy ({{ .Email }}) acabou de ser alterada.'],
      email_changed_notification: ['O endereço de e-mail da sua conta foi alterado',
        'O endereço de e-mail da sua conta na Rewayah Academy foi alterado: {{ .OldEmail }} é substituído por {{ .Email }}.'],
      phone_changed_notification: ['O número de telefone da sua conta foi alterado',
        'O número de telefone da sua conta na Rewayah Academy foi alterado: {{ .OldPhone }} é substituído por {{ .Phone }}.'],
      identity_linked_notification: ['Foi adicionado um método de acesso à sua conta',
        'Foi adicionado um método de acesso ({{ .Provider }}) à sua conta na Rewayah Academy.'],
      identity_unlinked_notification: ['Foi retirado um método de acesso da sua conta',
        'Foi retirado um método de acesso ({{ .Provider }}) da sua conta na Rewayah Academy.'],
      mfa_factor_enrolled_notification: ['Foi adicionado um método de verificação à sua conta',
        'Foi adicionado um método de verificação ({{ .FactorType }}) à sua conta na Rewayah Academy.'],
      mfa_factor_unenrolled_notification: ['Foi retirado um método de verificação da sua conta',
        'Foi retirado um método de verificação ({{ .FactorType }}) da sua conta na Rewayah Academy.'],
    },
  }),
}

/// Le HTML d'un message Auth dans une langue (le francais si `langue` est absente).
export function htmlAuthDans(nom: string, langue?: LangueAuth): string {
  const c = langue ? MODELES_AUTH_LANGUES[langue][nom] : MODELES_AUTH[nom]
  return composer(c).html
}

/// Limite de Supabase Auth pour un sujet : 255 caracteres (12/12/2026).
export const SUJET_AUTH_MAX = 255

/// Le sujet d'un message pour Supabase Auth, sur une seule ligne : trois langues
/// (arabe, anglais, francais par defaut) ; es et pt recoivent l'anglais, car cinq
/// langues depassent 255 caracteres. Le corps reste dans les cinq langues.
/// Aucun caractere que le moteur de modeles echapperait (' " & < >).
export function sujetAuth(nom: string): string {
  return `{{$l := printf "%v" .Data.langue}}{{if eq $l "ar"}}${MODELES_AUTH_LANGUES.ar[nom].sujet}`
    + `{{else if eq $l "en" "es" "pt"}}${MODELES_AUTH_LANGUES.en[nom].sujet}`
    + `{{else}}${MODELES_AUTH[nom].sujet}{{end}}`
}

/// Le fichier Supabase d'un message : une branche Go-template par langue
/// ecrite, le francais en repli. `$l` vaut "" quand le compte n'a pas de langue.
export function htmlAuth(nom: string): string {
  const branches = LANGUES_AUTH.map((l, i) =>
    `{{ ${i === 0 ? 'if' : 'else if'} eq $l "${l}" }}${htmlAuthDans(nom, l)}`).join('')
  return `{{ $l := "" }}{{ if .Data }}{{ $l = printf "%v" .Data.langue }}{{ end }}${branches}{{ else }}${htmlAuthDans(nom)}{{ end }}`
}

/// Le fichier `supabase/templates/sujets.txt` : pour chaque message, son nom
/// entre crochets puis la ligne exacte a coller dans le champ « Subject ».
export function sujetsAuthTexte(): string {
  return '# Sujets des e-mails Supabase Auth, une ligne par message (PE-A1, 20/11/2026).\n'
    + '# Ecrit par supabase/templates/generer.ts : ne pas modifier a la main.\n'
    + Object.keys(MODELES_AUTH).map((nom) => `\n[${nom}]\n${sujetAuth(nom)}\n`).join('')
}
