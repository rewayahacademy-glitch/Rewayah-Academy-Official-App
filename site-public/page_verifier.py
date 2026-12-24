"""La page publique « Verifier un document » : /fr/verifier.html, et la meme dans chaque langue du site.

On y arrive par le code carre d'un document (?c=CODE) ou par le pied de page, sans compte. Elle dit si Rewayah Academy a
emis ce document et montre ce qui doit y etre ecrit, pour comparer. Une phrase et quoi faire pour chaque reponse.

Elle s'ouvre sur un telephone, dans la rue, avec un reseau faible : son style est dans la page, ni la feuille du site
(285 Ko), ni ses mouvements, ni ses images. Hors du plan du site et sans indexation, comme la page de desinscription : ce
que rend un code n'a pas sa place dans un moteur de recherche.
"""
from __future__ import annotations

import html
import json

ROUTE = "/fr/verifier.html"
LIBELLE = "Vérifier un document"

DIRECTION = {"ar": "rtl"}

# Les trois tons d'une reponse : c'est vrai, attention, ne l'acceptez pas.
TONS = {"authentique": "oui", "expire": "attention", "remplace": "attention", "annule": "non", "altere": "non",
        "inconnu": "non", "trop": "attention", "panne": "attention"}

TEXTES: dict[str, dict] = {
    "fr": {
        "titre": "Vérifier un document",
        "intro": "Certificat, reçu, contrat ou carte de membre : saisissez le code écrit sur le document, "
                 "ou scannez son QR code.",
        "champ": "Code du document", "aide": "12 lettres et chiffres, par exemple 7K2M-9QXR-4TBD",
        "bouton": "Vérifier", "attente": "Vérification", "incomplet": "Un code a 12 lettres et chiffres. Recopiez-le en entier.",
        "sans_js": "Cette page a besoin de JavaScript pour lire le code. Sans lui, écrivez-nous depuis la page Contact.",
        "accueil": "Rewayah Academy, accueil", "contact": "Nous écrire", "langues": "Langue de la page",
        "etats": {
            "authentique": ["Document authentique", "Rewayah Academy a émis ce document. Comparez-le avec ces lignes : à la moindre "
                            "différence, ne l’acceptez pas et écrivez-nous. Du nom de famille, nous ne montrons que l’initiale."],
            "expire": ["Document échu", "Rewayah Academy a émis ce document, mais sa date est passée. Demandez à la personne son "
                       "document à jour."],
            "annule": ["Document annulé", "Rewayah Academy a annulé ce document. Ne l’acceptez pas, et demandez à la personne "
                       "un document valable."],
            "remplace": ["Document remplacé", "Un document plus récent a pris la place de celui-ci. Demandez à la personne de "
                         "vous montrer le nouveau."],
            "altere": ["Document altéré", "Ce code existe, mais son contenu ne correspond plus au sceau de Rewayah Academy. "
                       "Ne l’acceptez pas, et écrivez-nous."],
            "inconnu": ["Code inconnu", "Aucun document de Rewayah Academy ne porte ce code. Relisez-le signe par signe ; s’il "
                        "est bien recopié, ce document ne vient pas de nous."],
            "trop": ["Trop de vérifications", "Beaucoup de codes ont été vérifiés depuis votre connexion. Réessayez dans une heure."],
            "panne": ["La vérification n’a pas abouti", "Nous n’avons pas pu lire ce code. Cela ne dit rien du document : vérifiez "
                      "votre connexion, puis réessayez."],
        },
        "lignes": {"type": "Document", "nom": "Personne", "role": "Rôle", "matricule": "Matricule", "emis_le": "Émis le",
                   "valable": "Valable jusqu’au", "empreinte": "Empreinte", "annule": "Annulé le", "remplace": "Remplacé le"},
        "types": {"carte_membre": "Carte de membre", "certificat_inscription": "Certificat d’inscription",
                  "attestation_activite": "Attestation d’activité", "attestation_niveau": "Attestation de niveau",
                  "releve_seances": "Relevé de séances", "engagement_signe": "Engagement signé",
                  "recu_paiement": "Reçu de paiement", "releve_versements": "Relevé des versements", "lettre": "Lettre"},
        "roles": {"eleve": "Élève", "tuteur": "Tuteur", "tutrice": "Tutrice", "enseignant": "Enseignant",
                  "enseignante": "Enseignante", "equipe": "Équipe", "comptable": "Comptable", "controleur": "Contrôleur",
                  "controleuse": "Contrôleuse", "direction": "Direction"},
        "dates": "fr-FR",
    },
    "en": {
        "titre": "Verify a document",
        "intro": "Certificate, receipt, contract or membership card: enter the code printed on the document, or scan its QR code.",
        "champ": "Document code", "aide": "12 letters and digits, for example 7K2M-9QXR-4TBD",
        "bouton": "Verify", "attente": "Checking", "incomplet": "The code has 12 letters and digits. Please enter all of them.",
        "sans_js": "This page needs JavaScript to check a code. If you cannot turn it on, contact us from the Contact page.",
        "accueil": "Rewayah Academy, home", "contact": "Contact us", "langues": "Page language",
        "etats": {
            "authentique": ["Genuine document", "Rewayah Academy issued this document. Check it against the details below. If anything "
                            "differs, do not accept it, and contact us. We show only the first letter of the surname."],
            "expire": ["Expired document", "Rewayah Academy issued this document, but it has expired. Ask the holder for an "
                       "up-to-date one."],
            "annule": ["Cancelled document", "Rewayah Academy has cancelled this document. Do not accept it. Ask the holder for a "
                       "valid one."],
            "remplace": ["Replaced document", "This document has been replaced by a newer one. Ask the holder to show you the "
                         "latest version."],
            "altere": ["Altered document", "This code exists, but the document no longer matches Rewayah Academy's seal. Do not "
                       "accept it, and contact us."],
            "inconnu": ["Unknown code", "No Rewayah Academy document has this code. Check that you have entered it correctly. If you "
                        "have, the document did not come from us."],
            "trop": ["Too many checks", "Too many codes have been checked from your connection. Try again in an hour."],
            "panne": ["We could not check this code", "This tells you nothing about the document itself. Check your connection, then "
                      "try again."],
        },
        "lignes": {"type": "Document", "nom": "Name", "role": "Role", "matricule": "Member ID", "emis_le": "Issued on",
                   "valable": "Valid until", "empreinte": "Fingerprint", "annule": "Cancelled on", "remplace": "Replaced on"},
        "types": {"carte_membre": "Membership card", "certificat_inscription": "Certificate of enrolment",
                  "attestation_activite": "Confirmation of activity", "attestation_niveau": "Confirmation of level",
                  "releve_seances": "Statement of sessions", "engagement_signe": "Signed agreement",
                  "recu_paiement": "Payment receipt", "releve_versements": "Statement of payments", "lettre": "Letter"},
        "roles": {"eleve": "Student", "tuteur": "Guardian", "tutrice": "Guardian", "enseignant": "Teacher",
                  "enseignante": "Teacher", "equipe": "Team", "comptable": "Accountant", "controleur": "Reviewer",
                  "controleuse": "Reviewer", "direction": "Management"},
        "dates": "en-GB",
    },
    "ar": {
        "titre": "التحقق من وثيقة",
        "intro": "شهادة أو إيصال أو عقد أو بطاقة عضوية: أدخلوا الرمز المطبوع على الوثيقة، أو امسحوا رمز QR الذي تحمله.",
        "champ": "رمز الوثيقة", "aide": "12 خانة من الحروف والأرقام، مثل \u20667K2M-9QXR-4TBD\u2069",
        "bouton": "تحقّق", "attente": "جارٍ التحقّق", "incomplet": "الرمز 12 خانة من الحروف والأرقام. أدخلوه كاملًا.",
        "sans_js": "لا تعمل هذه الصفحة إلا بتفعيل JavaScript. وإن تعذّر ذلك، فراسلونا من صفحة التواصل.",
        "accueil": "أكاديمية الرواية، الصفحة الرئيسية", "contact": "راسلونا", "langues": "لغة الصفحة",
        "etats": {
            "authentique": ["وثيقة صحيحة", "هذه الوثيقة صادرة عن أكاديمية الرواية. قارنوها بالبيانات أدناه، فإن وجدتم أي اختلاف فلا "
                            "تقبلوها وراسلونا. ولا يظهر من اسم العائلة إلا حرفه الأول."],
            "expire": ["وثيقة منتهية الصلاحية", "هذه الوثيقة صادرة عن أكاديمية الرواية، لكن مدة صلاحيتها انتهت. اطلبوا من صاحبها "
                       "وثيقة سارية."],
            "annule": ["وثيقة ملغاة", "ألغت أكاديمية الرواية هذه الوثيقة. لا تقبلوها، واطلبوا من صاحبها وثيقة سارية."],
            "remplace": ["وثيقة حلّت محلّها أخرى", "صدرت وثيقة أحدث بدلًا من هذه. اطلبوا من صاحبها أن يطلعكم على الوثيقة الأحدث."],
            "altere": ["وثيقة مُعدَّلة", "الرمز صحيح، لكن محتوى الوثيقة لا يطابق ختم أكاديمية الرواية. لا تقبلوها وراسلونا."],
            "inconnu": ["رمز غير معروف", "لا توجد وثيقة صادرة عن أكاديمية الرواية بهذا الرمز. تأكّدوا من إدخاله كما هو، فإن كان "
                        "صحيحًا فالوثيقة ليست صادرة عنّا."],
            "trop": ["عمليات تحقّق كثيرة", "جرت من اتصالكم عمليات تحقّق كثيرة. أعيدوا المحاولة بعد ساعة."],
            "panne": ["تعذّر التحقّق", "لا يدلّ ذلك على شيء في شأن الوثيقة نفسها. تأكّدوا من اتصالكم بالإنترنت ثم أعيدوا المحاولة."],
        },
        "lignes": {"type": "الوثيقة", "nom": "الاسم", "role": "الصفة", "matricule": "رقم التسجيل", "emis_le": "تاريخ الإصدار",
                   "valable": "صالحة حتى", "empreinte": "البصمة", "annule": "تاريخ الإلغاء", "remplace": "تاريخ الاستبدال"},
        "types": {"carte_membre": "بطاقة عضوية", "certificat_inscription": "شهادة تسجيل",
                  "attestation_activite": "إفادة نشاط", "attestation_niveau": "إفادة مستوى",
                  "releve_seances": "كشف الحصص", "engagement_signe": "اتفاق موقَّع",
                  "recu_paiement": "إيصال سداد", "releve_versements": "كشف التحويلات", "lettre": "خطاب"},
        "roles": {"eleve": "طالب", "eleveFille": "طالبة", "comptableFemme": "محاسبة", "tuteur": "ولي أمر", "tutrice": "ولية أمر", "enseignant": "معلّم", "enseignante": "معلّمة",
                  "equipe": "الفريق", "comptable": "محاسب", "controleur": "مراقب", "controleuse": "مراقبة",
                  "direction": "الإدارة"},
        "dates": "ar-u-ca-gregory-nu-latn",
    },
    "es": {
        "titre": "Verificar un documento",
        "intro": "Certificado, recibo, contrato o carné de miembro: escriba el código que figura en el documento, o escanee su código "
                 "QR.",
        "champ": "Código del documento", "aide": "12 letras y cifras, por ejemplo 7K2M-9QXR-4TBD",
        "bouton": "Verificar", "attente": "Verificando", "incomplet": "Un código tiene 12 letras y cifras. Cópielo entero.",
        "sans_js": "Esta página necesita JavaScript para leer el código. Sin él, escríbanos desde la página de contacto.",
        "accueil": "Rewayah Academy, inicio", "contact": "Escribirnos", "langues": "Idioma de la página",
        "etats": {
            "authentique": ["Documento auténtico", "Rewayah Academy emitió este documento. Compárelo con estas líneas: ante la menor "
                            "diferencia, no lo acepte y escríbanos. Del apellido solo mostramos la inicial."],
            "expire": ["Documento caducado", "Rewayah Academy emitió este documento, pero su fecha ha pasado. Pida a la persona su "
                       "documento actualizado."],
            "annule": ["Documento anulado", "Rewayah Academy anuló este documento. No lo acepte, y pida a la persona uno válido."],
            "remplace": ["Documento reemplazado", "Un documento más reciente ocupa el lugar de este. Pida a la persona que le "
                         "muestre el nuevo."],
            "altere": ["Documento alterado", "Este código existe, pero su contenido ya no corresponde al sello de Rewayah Academy. "
                       "No lo acepte, y escríbanos."],
            "inconnu": ["Código desconocido", "Ningún documento de Rewayah Academy lleva este código. Revíselo signo por signo; si "
                        "está bien copiado, este documento no viene de nosotros."],
            "trop": ["Demasiadas verificaciones", "Se han verificado muchos códigos desde su conexión. Inténtelo de nuevo en una hora."],
            "panne": ["La verificación no se completó", "No hemos podido leer este código. Esto no dice nada del documento: "
                      "compruebe su conexión e inténtelo de nuevo."],
        },
        "lignes": {"type": "Documento", "nom": "Persona", "role": "Función", "matricule": "Matrícula", "emis_le": "Emitido el",
                   "valable": "Válido hasta", "empreinte": "Huella digital", "annule": "Anulado el", "remplace": "Reemplazado el"},
        "types": {"carte_membre": "Carné de miembro", "certificat_inscription": "Certificado de inscripción",
                  "attestation_activite": "Constancia de actividad", "attestation_niveau": "Constancia de nivel",
                  "releve_seances": "Registro de sesiones", "engagement_signe": "Compromiso firmado",
                  "recu_paiement": "Recibo de pago", "releve_versements": "Extracto de pagos", "lettre": "Carta"},
        "roles": {"eleve": "Alumno", "eleveFille": "Alumna", "tuteur": "Tutor", "tutrice": "Tutora", "enseignant": "Profesor",
                  "enseignante": "Profesora", "equipe": "Equipo", "comptable": "Contable", "controleur": "Supervisor",
                  "controleuse": "Supervisora", "direction": "Dirección"},
        "dates": "es-ES",
    },
    "pt": {
        "titre": "Verificar um documento",
        "intro": "Certificado, recibo, contrato ou cartão de membro: escreva o código que está no documento, ou leia o seu código QR.",
        "champ": "Código do documento", "aide": "12 letras e algarismos, por exemplo 7K2M-9QXR-4TBD",
        "bouton": "Verificar", "attente": "A verificar", "incomplet": "Um código tem 12 letras e algarismos. Copie-o por inteiro.",
        "sans_js": "Esta página precisa de JavaScript para ler o código. Sem ele, escreva-nos a partir da página de contacto.",
        "accueil": "Rewayah Academy, início", "contact": "Escrever-nos", "langues": "Idioma da página",
        "etats": {
            "authentique": ["Documento autêntico", "A Rewayah Academy emitiu este documento. Compare-o com estas linhas: à mínima "
                            "diferença, não o aceite e escreva-nos. Do apelido, mostramos apenas a inicial."],
            "expire": ["Documento caducado", "A Rewayah Academy emitiu este documento, mas a sua data passou. Peça à pessoa o "
                       "documento atualizado."],
            "annule": ["Documento anulado", "A Rewayah Academy anulou este documento. Não o aceite, e peça à pessoa um documento "
                       "válido."],
            "remplace": ["Documento substituído", "Um documento mais recente tomou o lugar deste. Peça à pessoa que lhe mostre o novo."],
            "altere": ["Documento alterado", "Este código existe, mas o seu conteúdo já não corresponde ao selo da Rewayah Academy. "
                       "Não o aceite, e escreva-nos."],
            "inconnu": ["Código desconhecido", "Nenhum documento da Rewayah Academy tem este código. Reveja-o sinal a sinal; se "
                        "estiver bem copiado, este documento não vem de nós."],
            "trop": ["Demasiadas verificações", "Muitos códigos foram verificados a partir da sua ligação. Tente de novo dentro de "
                     "uma hora."],
            "panne": ["A verificação não foi concluída", "Não conseguimos ler este código. Isto nada diz sobre o documento: "
                      "verifique a sua ligação e tente de novo."],
        },
        "lignes": {"type": "Documento", "nom": "Pessoa", "role": "Função", "matricule": "Matrícula", "emis_le": "Emitido em",
                   "valable": "Válido até", "empreinte": "Impressão digital", "annule": "Anulado em", "remplace": "Substituído em"},
        "types": {"carte_membre": "Cartão de membro", "certificat_inscription": "Certificado de inscrição",
                  "attestation_activite": "Declaração de atividade", "attestation_niveau": "Declaração de nível",
                  "releve_seances": "Registo de sessões", "engagement_signe": "Compromisso assinado",
                  "recu_paiement": "Recibo de pagamento", "releve_versements": "Extrato de pagamentos", "lettre": "Carta"},
        "roles": {"eleve": "Aluno", "eleveFille": "Aluna", "tuteur": "Tutor", "tutrice": "Tutora", "enseignant": "Professor",
                  "enseignante": "Professora", "equipe": "Equipa", "comptable": "Contabilista", "controleur": "Supervisor",
                  "controleuse": "Supervisora", "direction": "Direção"},
        "dates": "pt-PT",
    },
}

# Ce que dit la page de plus : le code carre lu par la camera, les faits propres a chaque sorte de document, l'emetteur.
PLUS: dict[str, dict] = {
    "fr": {
        "scan": {
            "bouton": 'Scanner le QR code',
            "consigne": 'Placez le QR code du document dans le cadre.',
            "photo": 'Choisir une photo',
            "fermer": 'Fermer la caméra',
            "refus": 'La caméra n’a pas pu s’ouvrir. Autorisez-la pour ce site, ou choisissez une photo du QR code.',
            "rien": 'Aucun QR code lisible sur cette photo. Prenez-la de plus près, bien droite.',
            "autre": 'Ce QR code ne mène pas à Rewayah Academy : ce document ne vient pas de nous. Au moindre doute, écrivez-nous.',
        },
        "lignes": {
            "academie": 'Signé pour l’académie par',
            "academie_le": 'Signé par l’académie le',
            "etat_contrat": 'Contrat',
            "depuis": 'Collabore depuis le',
            "contrat_signe_le": 'Contrat signé le',
            "classes": 'Classes confiées',
            "periode": 'Période',
            "nombre_seances": 'Séances données',
            "heures": 'Heures (h:min)',
            "nombre_versements": 'Nombre de versements',
            "total": 'Total versé',
            "version": 'Version',
            "signe_le": 'Signé le',
            "langue": 'Langue',
            "membre_depuis": 'Membre depuis le',
            "rythme": 'Rythme',
            "reference": 'Référence',
            "montant": 'Montant payé',
            "paye_le": 'Payé le',
            "sans_fin": 'Sans date de fin',
            "verifie_le": 'Vérifié le',
            "empreinte": 'Empreinte du texte',
        },
        "rythme": '{n} × {minutes} minutes par semaine',
        "sortes": {
            "teacher_service_contract": 'Contrat de prestation d’enseignement',
            "family_service_contract": 'Contrat de la famille',
            "attestation_collaboration": 'Attestation de collaboration indépendante',
            "releve_activite": 'Relevé d’activité',
            "releve_versements": 'Relevé des versements',
            "teacher_nda": 'Contrat enseignant',
            "teacher_religious_framework": 'Cadre religieux et pédagogique',
            "teacher_conduct_code": 'Code de conduite de l’enseignant',
            "teacher_pay_conditions": 'Conditions de rémunération',
            "guardian_terms": 'Conditions du tuteur',
            "recording_and_control_notice": 'Enregistrement audio et visite de contrôle',
        },
        "etats_contrat": {"en_cours": 'En cours', "remplace": 'Remplacé par un plus récent', "fini": 'Terminé'},
        "periode": 'du {du} au {au}',
        "emetteur": 'Délivré par REWAYAH ACADEMY LTD, institution immatriculée au Royaume-Uni, n°\xa016624644.',
        "registre": 'Voir le registre officiel britannique',
    },
    "en": {
        "scan": {
            "bouton": 'Scan the QR code',
            "consigne": 'Point your camera at the QR code on the document.',
            "photo": 'Choose a photo',
            "fermer": 'Close the camera',
            "refus": 'We could not open the camera. Allow this site to use it, or choose a photo of the QR code.',
            "rien": 'We could not find a QR code in this photo. Take another one, closer and straight on.',
            "autre": 'This QR code does not belong to Rewayah Academy, so this document did not come from us. If in doubt, contact us.',
        },
        "lignes": {
            "academie": 'Signed for the academy by',
            "academie_le": 'Signed by the academy on',
            "etat_contrat": 'Contract',
            "depuis": 'Working with us since',
            "contrat_signe_le": 'Contract signed on',
            "classes": 'Classes assigned',
            "periode": 'Period',
            "nombre_seances": 'Sessions taught',
            "heures": 'Hours (h:min)',
            "nombre_versements": 'Number of payments',
            "total": 'Total paid',
            "version": 'Version',
            "signe_le": 'Signed on',
            "langue": 'Language',
            "membre_depuis": 'Member since',
            "rythme": 'Sessions',
            "reference": 'Reference',
            "montant": 'Amount paid',
            "paye_le": 'Paid on',
            "sans_fin": 'No end date',
            "verifie_le": 'Checked on',
            "empreinte": 'Digital fingerprint',
        },
        "rythme": '{n} × {minutes} minutes a week',
        "sortes": {
            "teacher_service_contract": 'Teaching services agreement',
            "family_service_contract": 'Family enrolment agreement',
            "attestation_collaboration": 'Independent contractor confirmation',
            "releve_activite": 'Statement of sessions',
            "releve_versements": 'Statement of payments',
            "teacher_nda": 'Teacher contract',
            "teacher_religious_framework": 'Religious and teaching framework',
            "teacher_conduct_code": 'Teacher code of conduct',
            "teacher_pay_conditions": 'Fees and payment',
            "guardian_terms": 'Terms for guardians',
            "recording_and_control_notice": 'Audio recording and quality visits',
        },
        "etats_contrat": {"en_cours": 'In force', "remplace": 'Replaced by a newer contract', "fini": 'Ended'},
        "periode": 'from {du} to {au}',
        "emetteur": 'Issued by REWAYAH ACADEMY LTD, an institution registered in the United Kingdom, No.\xa016624644.',
        "registre": 'View the official UK register',
    },
    "ar": {
        "scan": {
            "bouton": 'مسح رمز QR',
            "consigne": 'وجّهوا الكاميرا نحو رمز QR المطبوع على الوثيقة.',
            "photo": 'اختيار صورة',
            "fermer": 'إغلاق الكاميرا',
            "refus": 'تعذّر فتح الكاميرا. اسمحوا للموقع باستعمالها، أو اختاروا صورة لرمز QR.',
            "rien": 'لم نعثر على رمز QR واضح في هذه الصورة. التقطوا صورة أخرى من مسافة أقرب ومن غير ميل.',
            "autre": 'رمز QR هذا لا يخصّ أكاديمية الرواية، فالوثيقة ليست صادرة عنّا. وإن ساوركم شك فراسلونا.',
        },
        "lignes": {
            "academie": 'وقّعه عن الأكاديمية',
            "academie_le": 'تاريخ توقيع الأكاديمية',
            "etat_contrat": 'العقد',
            "depuis": 'بداية التعاون',
            "contrat_signe_le": 'تاريخ توقيع العقد',
            "classes": 'الفصول المسندة',
            "periode": 'المدة',
            "nombre_seances": 'عدد الحصص',
            "heures": 'الساعات (س:د)',
            "nombre_versements": 'عدد التحويلات',
            "total": 'مجموع المبالغ المحوّلة',
            "version": 'الإصدار',
            "signe_le": 'تاريخ التوقيع',
            "langue": 'اللغة',
            "membre_depuis": 'عضو منذ',
            "rythme": 'الحصص',
            "reference": 'المرجع',
            "montant": 'المبلغ المدفوع',
            "paye_le": 'تاريخ السداد',
            "sans_fin": 'غير محدّد المدة',
            "verifie_le": 'تاريخ التحقّق',
            "empreinte": 'البصمة الرقمية',
        },
        "rythme": '{n} × {minutes} دقيقة في الأسبوع',
        "sortes": {
            "teacher_service_contract": 'عقد تقديم خدمات تعليمية',
            "family_service_contract": 'عقد التسجيل',
            "attestation_collaboration": 'شهادة تعاون بصفة مستقلة',
            "releve_activite": 'كشف الحصص',
            "releve_versements": 'كشف التحويلات',
            "teacher_nda": 'عقد المعلم',
            "teacher_religious_framework": 'الإطار الديني والتربوي',
            "teacher_conduct_code": 'مدونة سلوك المعلم',
            "teacher_pay_conditions": 'أحكام المكافأة',
            "guardian_terms": 'شروط وليّ الأمر',
            "recording_and_control_notice": 'التسجيل الصوتي وزيارات المتابعة',
        },
        "etats_contrat": {"en_cours": 'سارٍ', "remplace": 'حلّ محلّه عقد أحدث', "fini": 'منتهٍ'},
        "periode": 'من {du} إلى {au}',
        "emetteur": 'صادرة عن أكاديمية الرواية (REWAYAH ACADEMY LTD)، مؤسسة مسجّلة في المملكة المتحدة، رقم\xa016624644.',
        "registre": 'السجل البريطاني الرسمي',
    },
    "es": {
        "scan": {
            "bouton": 'Escanear el código QR',
            "consigne": 'Coloque el código QR del documento dentro del marco.',
            "photo": 'Elegir una foto',
            "fermer": 'Cerrar la cámara',
            "refus": 'No se pudo abrir la cámara. Autorícela para este sitio, o elija una foto del código QR.',
            "rien": 'No hay ningún código QR legible en esta foto. Tómela de más cerca y bien recta.',
            "autre": 'Este código QR no lleva a Rewayah Academy: este documento no viene de nosotros. Ante la duda, escríbanos.',
        },
        "lignes": {
            "academie": 'Firmado en nombre de la academia por',
            "academie_le": 'Firmado por la academia el',
            "etat_contrat": 'Contrato',
            "depuis": 'Colabora desde el',
            "contrat_signe_le": 'Contrato firmado el',
            "classes": 'Clases confiadas',
            "periode": 'Periodo',
            "nombre_seances": 'Sesiones impartidas',
            "heures": 'Horas (h:min)',
            "nombre_versements": 'Número de pagos',
            "total": 'Total pagado',
            "version": 'Versión',
            "signe_le": 'Firmado el',
            "langue": 'Idioma',
            "membre_depuis": 'Miembro desde',
            "rythme": 'Ritmo',
            "reference": 'Referencia',
            "montant": 'Importe pagado',
            "paye_le": 'Pagado el',
            "sans_fin": 'Sin fecha de fin',
            "verifie_le": 'Verificado el',
            "empreinte": 'Huella digital',
        },
        "rythme": '{n} × {minutes} minutos por semana',
        "sortes": {
            "teacher_service_contract": 'Contrato de servicios de enseñanza',
            "family_service_contract": 'Contrato de la familia',
            "attestation_collaboration": 'Certificado de colaboración independiente',
            "releve_activite": 'Extracto de actividad',
            "releve_versements": 'Extracto de pagos',
            "teacher_nda": 'Contrato del profesor',
            "teacher_religious_framework": 'Marco religioso y pedagógico',
            "teacher_conduct_code": 'Código de conducta del profesor',
            "teacher_pay_conditions": 'Condiciones de remuneración',
            "guardian_terms": 'Condiciones del tutor',
            "recording_and_control_notice": 'Grabación de audio y visita de control',
        },
        "etats_contrat": {"en_cours": 'Vigente', "remplace": 'Sustituido por uno más reciente', "fini": 'Terminado'},
        "periode": 'del {du} al {au}',
        "emetteur": 'Emitido por REWAYAH ACADEMY LTD, institución registrada en el Reino Unido, n.º\xa016624644.',
        "registre": 'Ver el registro oficial británico',
    },
    "pt": {
        "scan": {
            "bouton": 'Ler o código QR',
            "consigne": 'Coloque o código QR do documento dentro da moldura.',
            "photo": 'Escolher uma fotografia',
            "fermer": 'Fechar a câmara',
            "refus": 'Não foi possível abrir a câmara. Autorize-a para este site, ou escolha uma fotografia do código QR.',
            "rien": 'Nenhum código QR legível nesta fotografia. Tire-a de mais perto e bem direita.',
            "autre": 'Este código QR não leva à Rewayah Academy: este documento não vem de nós. Em caso de dúvida, escreva-nos.',
        },
        "lignes": {
            "academie": 'Assinado pela academia por',
            "academie_le": 'Assinado pela academia em',
            "etat_contrat": 'Contrato',
            "depuis": 'Colabora desde',
            "contrat_signe_le": 'Contrato assinado em',
            "classes": 'Turmas confiadas',
            "periode": 'Período',
            "nombre_seances": 'Sessões dadas',
            "heures": 'Horas (h:min)',
            "nombre_versements": 'Número de pagamentos',
            "total": 'Total pago',
            "version": 'Versão',
            "signe_le": 'Assinado em',
            "langue": 'Língua',
            "membre_depuis": 'Membro desde',
            "rythme": 'Ritmo',
            "reference": 'Referência',
            "montant": 'Montante pago',
            "paye_le": 'Pago em',
            "sans_fin": 'Sem data de fim',
            "verifie_le": 'Verificado em',
            "empreinte": 'Impressão digital',
        },
        "rythme": '{n} × {minutes} minutos por semana',
        "sortes": {
            "teacher_service_contract": 'Contrato de serviços de ensino',
            "family_service_contract": 'Contrato da família',
            "attestation_collaboration": 'Certificado de colaboração independente',
            "releve_activite": 'Extrato de atividade',
            "releve_versements": 'Extrato de pagamentos',
            "teacher_nda": 'Contrato do professor',
            "teacher_religious_framework": 'Quadro religioso e pedagógico',
            "teacher_conduct_code": 'Código de conduta do professor',
            "teacher_pay_conditions": 'Condições de remuneração',
            "guardian_terms": 'Condições do tutor',
            "recording_and_control_notice": 'Gravação de áudio e visita de controlo',
        },
        "etats_contrat": {"en_cours": 'Em vigor', "remplace": 'Substituído por um mais recente', "fini": 'Terminado'},
        "periode": 'de {du} a {au}',
        "emetteur": 'Emitido pela REWAYAH ACADEMY LTD, instituição registada no Reino Unido, n.º\xa016624644.',
        "registre": 'Ver o registo oficial britânico',
    },
}
for _langue, _plus in PLUS.items():
    _lignes = _plus["lignes"]
    TEXTES[_langue] = {**TEXTES[_langue], **_plus, "lignes": {**TEXTES[_langue]["lignes"], **_lignes}}

# Le registre public ou n'importe qui retrouve l'academie par son numero.
REGISTRE = "https://find-and-update.company-information.service.gov.uk/company/16624644"

NOMS_LANGUES = {"fr": "Français", "ar": "العربية", "en": "English", "es": "Español", "pt": "Português"}

# Les jetons clairs de l'application (lib/core/theme/app_palette.dart), avec leur nom d'origine.
STYLE = """
@font-face{font-family:'DM Sans';src:url('%(a)s/dm-sans-latin.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0000-024F,U+2000-206F}
@font-face{font-family:'Plus Jakarta Sans';src:url('%(a)s/plus-jakarta-sans-latin.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0000-024F,U+2000-206F}
@font-face{font-family:'Noto Sans Arabic Site';src:url('%(a)s/noto-sans-arabic-site.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0600-06FF,U+200C-200F}
:root{--encre:#110E20;--douce:#655E70;--toile:#F1EFF4;--carte:#fff;--filet:#E3DEE9;--bord:#84798F;--violet:#8652E6;--lien:#6538E4;
--oui:#E4F4EB;--oui-encre:#175D3A;--attention:#FEF5E4;--attention-encre:#755200;--non:#FCE8ED;--non-encre:#921734;
--corps:'Plus Jakarta Sans','Noto Sans Arabic Site',system-ui,sans-serif;--titre:'DM Sans','Noto Sans Arabic Site',system-ui,sans-serif}
*{box-sizing:border-box}
body{margin:0;min-height:100vh;display:flex;flex-direction:column;background:var(--toile);color:var(--encre);font:400 16px/1.5 var(--corps)}
[hidden]{display:none!important}
header,main,footer{width:100%%;max-width:592px;margin-inline:auto;padding-inline:16px}
header{padding-block:32px 24px}
header a{display:inline-block;border-radius:8px}
header img{display:block;height:44px;width:auto}
main{flex:1}
h1,h2{font-family:var(--titre);font-weight:700;margin:0;text-wrap:balance}
h1{font-size:clamp(28px,7vw,36px);line-height:1.2}
h2{font-size:24px;line-height:1.25}
p{margin:12px 0 0}
form{margin-top:24px}
label{display:block;font-weight:600}
.aide{margin:4px 0 0;color:var(--douce);font-size:14px}.aide span{white-space:nowrap}
.saisie{display:flex;gap:12px;margin-top:12px}
input{flex:1;min-width:0;height:56px;padding:0 16px;border:1px solid var(--bord);border-radius:12px;background:var(--carte);color:var(--encre);
font:600 20px/1 var(--corps);font-variant-numeric:tabular-nums;text-transform:uppercase}
[dir=rtl] input{text-align:right}
button{height:56px;padding:0 24px;border:0;border-radius:12px;background:var(--violet);color:#fff;font:600 16px/1 var(--corps);cursor:pointer}
button:hover{background:#7843DA}
.second{width:100%%;margin-top:12px;display:flex;align-items:center;justify-content:center;gap:10px;background:var(--carte);color:var(--lien);border:1px solid var(--bord)}
.second:hover{background:#F7F5FE}
.second svg{width:22px;height:22px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.camera{margin-top:16px;padding:16px;border-radius:16px;background:var(--carte)}
.camera p{margin:0 0 12px}
.vue{position:relative;border-radius:12px;overflow:hidden;background:#110E20;aspect-ratio:1}
.vue video{display:block;width:100%%;height:100%%;object-fit:cover}
.vue::after{content:'';position:absolute;inset:14%%;border:3px solid #DCCAFD;border-radius:20px;box-shadow:0 0 0 100vmax rgba(17,14,32,.45)}
.photo{position:relative;overflow:hidden;height:56px;margin-top:12px;border-radius:12px}
.photo:focus-within{outline:3px solid var(--lien);outline-offset:3px}
.photo input{position:absolute;inset:0;width:100%%;height:100%%;opacity:0;cursor:pointer;font-size:0}
button[aria-busy=true]{cursor:progress}
button[aria-busy=true]::after{content:'';display:inline-block;width:14px;height:14px;margin-inline-start:10px;vertical-align:-2px;border:2px solid currentColor;
border-inline-end-color:transparent;border-radius:50%%;animation:tour .8s linear infinite}
@keyframes tour{to{transform:rotate(1turn)}}
:focus-visible{outline:3px solid var(--lien);outline-offset:3px}
.manque{margin:8px 0 0;color:var(--non-encre);font-weight:600}
.reponse{margin-top:32px;border-radius:16px;overflow:hidden;background:var(--carte)}
.reponse__tete{display:flex;align-items:flex-end;gap:20px;padding:24px 24px 0}
.reponse__tete>div{flex:1;padding-bottom:24px}
.porte{flex:none;width:72px;height:104px;border-radius:36px 36px 0 0;display:grid;place-items:center;background:var(--carte);color:inherit}
.porte svg{width:36px;height:36px;fill:none;stroke:currentColor;stroke-width:3;stroke-linecap:round;stroke-linejoin:round}
[data-ton=oui] .reponse__tete{background:var(--oui);color:var(--oui-encre)}
[data-ton=attention] .reponse__tete{background:var(--attention);color:var(--attention-encre)}
[data-ton=non] .reponse__tete{background:var(--non);color:var(--non-encre)}
.reponse__tete p{color:var(--encre);margin-top:8px}
.reponse h2:focus{outline:none}
dl{margin:0;padding:8px 24px}
dl>div{display:flex;flex-wrap:wrap;justify-content:space-between;gap:0 24px;padding:12px 0;border-top:1px solid var(--filet)}
dl>div:first-child{border-top:0}
dt{color:var(--douce)}
dd{margin:0;font-weight:600;font-variant-numeric:tabular-nums}
.long{font:400 13px/1.5 ui-monospace,monospace;overflow-wrap:anywhere}
.emetteur{margin:0;padding:4px 24px 12px;font-size:14px}
.suite{margin:0;padding:0 24px 24px}
dl[hidden]+.suite{padding-top:20px}
a{color:var(--lien)}
footer{padding-block:48px 32px;color:var(--douce);font-size:14px}
footer ul{display:flex;flex-wrap:wrap;gap:8px 20px;margin:0 0 16px;padding:0;list-style:none}
footer a{display:inline-block;padding-block:6px}
footer [aria-current]{color:var(--encre);font-weight:600;text-decoration:none}
@media(max-width:479px){.saisie{flex-direction:column}button{width:100%%}input{flex:none;width:100%%}.porte{width:60px;height:88px}.reponse__tete{gap:16px;padding:20px 20px 0}
dl{padding:8px 20px}.emetteur{padding:4px 20px 12px}.suite{padding:0 20px 20px}}
@media(prefers-reduced-motion:reduce){button[aria-busy=true]::after{animation-duration:3s}}
@media print{form,.camera,footer{display:none}}
"""

# Un signe par ton : coche, horloge, croix. Le mot du titre dit deja l'etat, le signe le repete.
SIGNES = {
    "oui": '<path d="M5 13l5 5L20 7"/>',
    "attention": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    "non": '<path d="M6 6l12 12M18 6L6 18"/>',
}

SCRIPT = r"""
(function(){
var R=JSON.parse(document.getElementById('reglages').textContent),T=R.textes,d=document,
F=d.querySelector('form'),I=d.getElementById('code'),B=F.querySelector('button'),M=d.getElementById('manque'),Z=d.getElementById('reponse');
// Le meme code que celui que lit le serveur : O se lit 0, I et L se lisent 1, tirets et espaces ignores.
function lire(s){return String(s||'').toUpperCase().replace(/[^0-9A-Z]/g,'').replace(/O/g,'0').replace(/[IL]/g,'1')}
function grouper(c){return c.replace(/(.{4})(?=.)/g,'$1-')}
function date(s){var p=/^(\d{4})-(\d\d)-(\d\d)$/.exec(s||'');if(!p)return null;
 return new Intl.DateTimeFormat(T.dates,{day:'numeric',month:'long',year:'numeric',timeZone:'UTC'}).format(new Date(Date.UTC(+p[1],p[2]-1,+p[3])))}
function role(r){var k=r.fait==='equipe'&&r.fonction&&T.roles[r.fonction]?r.fonction:r.fait;
 var f=r.genre==='female'&&{eleve:'eleveFille',tuteur:'tutrice',enseignant:'enseignante',comptable:'comptableFemme',controleur:'controleuse'}[k];
 return T.roles[f]||T.roles[k]}
function langue(c){if(!c)return null;try{var n=new Intl.DisplayNames(T.dates,{type:'language'}).of(c);return n.charAt(0).toUpperCase()+n.slice(1)}catch(e){return c}}
function somme(f){if(!f.devise||f.total_mineur==null)return null;var v=f.total_mineur/100;
 return new Intl.NumberFormat(T.dates,{style:'currency',currency:f.devise,currencyDisplay:'narrowSymbol',minimumFractionDigits:v%1?2:0}).format(v)}
function heures(m){return m==null?null:Math.floor(m/60)+':'+('0'+m%60).slice(-2)}
function dessiner(etat,r){
 var ton=R.tons[etat],t=T.etats[etat],L=T.lignes,lignes=[];
 if(r&&etat!=='inconnu'&&etat!=='altere'){
  var f=r.faits||{},n=function(k){return[L[k],date(f[k])]};
  lignes.push([L.type,T.sortes[f.sorte]||T.types[r.type]]);
  if(r.prenom)lignes.push([L.nom,r.prenom+(r.initiale?' '+r.initiale+'.':'')],[L.role,role(r)],[L.matricule,r.matricule,1]);
  lignes.push([L.emis_le,date(r.emis_le)]);
  lignes.push(n('signe_le'),[L.version,f.version,1],[L.langue,langue(f.langue)],n('membre_depuis'),
   [L.rythme,f.seances&&f.minutes?T.rythme.replace('{n}',f.seances).replace('{minutes}',f.minutes):null],
   [L.montant,somme(f)],n('paye_le'),[L.reference,f.reference,1],
   [L.academie,f.academie_signataire],[L.academie_le,date(f.academie_signe_le)],[L.etat_contrat,T.etats_contrat[f.etat_contrat]],
   n('depuis'),n('contrat_signe_le'),[L.classes,f.classes],
   [L.periode,f.du&&f.au?T.periode.replace('{du}',date(f.du)).replace('{au}',date(f.au)):null],
   [L.nombre_seances,f.nombre_seances],[L.heures,heures(f.duree_minutes),1],[L.nombre_versements,f.nombre_versements],
   [L.total,(f.totaux||[]).map(function(x){return somme({devise:x.devise,total_mineur:x.montant_mineur})}).join(' + ')]);
  if(etat==='authentique')lignes.push([L.valable,r.valable_jusqu_au?date(r.valable_jusqu_au):L.sans_fin]);
  else if(r.valable_jusqu_au)lignes.push([L.valable,date(r.valable_jusqu_au)]);
  if(L[etat]&&r.clos_le)lignes.push([L[etat],date(r.clos_le)]);
  // L'empreinte telle que le papier la porte ; un papier qui n'en porte pas n'a pas cette ligne.
  if(f.empreinte_texte)lignes.push([L.empreinte,f.empreinte_texte,2]);
  lignes.push([L.verifie_le,new Intl.DateTimeFormat(T.dates,{day:'numeric',month:'long',year:'numeric',hour:'2-digit',minute:'2-digit'}).format(new Date())]);
 }
 Z.dataset.ton=ton;Z.dataset.etat=etat;
 Z.querySelector('.porte svg').innerHTML=R.signes[ton];
 Z.querySelector('h2').textContent=t[0];Z.querySelector('.reponse__tete p').textContent=t[1];
 var dl=Z.querySelector('dl');dl.textContent='';
 lignes.forEach(function(l){if(!l[1])return;var v=d.createElement('div'),a=d.createElement('dt'),b=d.createElement('dd');
  a.textContent=l[0];b.textContent=l[1];if(l[2])b.dir='ltr';else b.dir='auto';if(l[2]===2)b.className='long';v.append(a,b);dl.append(v)});
 dl.hidden=!dl.children.length;
 Z.querySelector('.emetteur').hidden=dl.hidden;
 Z.querySelector('.suite').hidden=!(etat==='authentique'||etat==='altere'||etat==='inconnu');
 Z.hidden=false;d.title=t[0]+' | Rewayah Academy';Z.querySelector('h2').focus({preventScroll:true});
 Z.scrollIntoView({block:'nearest'})}
function verifier(){
 var c=lire(I.value);M.hidden=c.length===12;I.setAttribute('aria-invalid',c.length!==12);
 if(c.length!==12){Z.hidden=true;I.focus();return}
 I.value=grouper(c);
 if(B.getAttribute('aria-busy')==='true')return;
 B.setAttribute('aria-busy','true');B.firstChild.nodeValue=T.attente;
 var x=new AbortController(),m=setTimeout(function(){x.abort()},12000);
 (R.url?fetch(R.url,{method:'POST',signal:x.signal,headers:R.entetes,
  body:JSON.stringify({p_code:c})}):Promise.reject())
 .then(function(r){if(r.status===429)return{etat:'trop'};if(!r.ok)throw 0;return r.json()})
 .then(function(r){if(!r||!T.etats[r.etat])throw 0;dessiner(r.etat,r)})
 .catch(function(){dessiner('panne')})
 .then(function(){clearTimeout(m);B.removeAttribute('aria-busy');B.firstChild.nodeValue=T.bouton})}
// Le code carre d'un document : l'adresse de cette page et son code. Tout autre code carre n'est pas de nous.
var C=d.querySelector('.camera'),V=C.querySelector('video'),S=d.getElementById('scanner'),A=C.querySelector('p'),P=C.querySelector('input'),flux=null,tour=0;
function duCode(x){try{var u=new URL(x);return/(^|\.)rewayahacademy\.com$/.test(u.hostname)&&/\/verifier(\.html)?$/.test(u.pathname)?lire(u.searchParams.get('c')).slice(0,12):''}
 catch(e){return lire(x).length===12?lire(x):''}}
function charger(){return window.lireQr?Promise.resolve():new Promise(function(ok,non){var j=d.createElement('script');j.src=R.lecteur;j.onload=ok;j.onerror=non;d.head.append(j)})}
function fermer(){clearTimeout(tour);if(flux)flux.getTracks().forEach(function(p){p.stop()});flux=null;V.srcObject=null;C.hidden=true;S.setAttribute('aria-expanded','false')}
function dire(m){A.textContent=m;V.parentNode.hidden=!flux}
function voir(source,l,h,cote){var e=Math.min(1,(cote||1000)/Math.max(l,h)),k=d.createElement('canvas');k.width=l*e;k.height=h*e;
 var g=k.getContext('2d',{willReadFrequently:true});g.drawImage(source,0,0,k.width,k.height);return window.lireQr(g.getImageData(0,0,k.width,k.height))}
function trouve(x){var c=duCode(x);if(c.length===12){fermer();I.value=grouper(c);verifier()}else{if(flux)flux.getTracks().forEach(function(p){p.stop()});flux=null;dire(T.scan.autre)}}
function regarder(){if(!flux)return;var x=V.videoWidth?voir(V,V.videoWidth,V.videoHeight):null;if(x)trouve(x);else tour=setTimeout(regarder,120)}
function ouvrir(){
 if(!C.hidden){fermer();return}
 // La reponse d'avant ne doit pas passer pour celle du papier qu'on scanne.
 Z.hidden=true;I.value='';C.hidden=false;S.setAttribute('aria-expanded','true');dire(T.scan.consigne);
 var m=navigator.mediaDevices;
 Promise.all([charger(),m&&m.getUserMedia?m.getUserMedia({audio:false,video:{facingMode:'environment',width:{ideal:1280}}}):Promise.reject()])
 .then(function(r){if(C.hidden){r[1].getTracks().forEach(function(p){p.stop()});return}
  flux=r[1];V.srcObject=flux;dire(T.scan.consigne);return V.play().then(regarder)})
 .catch(function(){if(!C.hidden)dire(T.scan.refus)})}
S.addEventListener('click',ouvrir);C.querySelector('button').addEventListener('click',function(){fermer();S.focus()});
P.addEventListener('change',function(){var f=P.files[0];if(!f)return;P.value='';
 Promise.all([charger(),createImageBitmap(f)]).then(function(r){var x=null;
  [1000,1800,3000,600].forEach(function(k){x=x||voir(r[1],r[1].width,r[1].height,k)});if(x)trouve(x);else dire(T.scan.rien)}).catch(function(){dire(T.scan.rien)})});
d.addEventListener('visibilitychange',function(){if(d.hidden&&flux)fermer()});
F.addEventListener('submit',function(e){e.preventDefault();verifier()});
F.hidden=false;
var q=new URLSearchParams(location.search).get('c');
if(q){I.value=grouper(lire(q).slice(0,12));
 d.querySelectorAll('footer [hreflang]').forEach(function(a){a.href+='?c='+encodeURIComponent(lire(q).slice(0,12))});verifier()}
})();
"""


EXEMPLE = "7K2M-9QXR-4TBD"   # le code montre sous le champ, dans les cinq langues


def source_verification(source_avis: dict | None) -> dict | None:
    """La meme base et la meme cle publique que les avis lus par la page Avis, a la porte de la verification."""
    if not source_avis:
        return None
    return {"url": source_avis["url"].rsplit("/", 1)[0] + "/verifier_document", "cle": source_avis["cle"]}


def adresse(langue: str) -> str:
    return f"/{langue}/verifier.html"


def page(langue: str, disponibles: list[str], source: dict | None, assets: str) -> str:
    """La page dans une langue. Sans [source] (construction locale), elle s'ouvre et dit qu'elle n'a pas pu verifier."""
    t = TEXTES[langue]
    e = lambda s: html.escape(s, quote=True)  # noqa: E731
    aide = e(t["aide"]).replace(EXEMPLE, f"<span>{EXEMPLE}</span>")   # un code se lit d'un bloc : jamais coupe en fin de ligne
    sens = DIRECTION.get(langue, "ltr")
    # Sans source publiable, la page ne nomme ni adresse, ni cle, ni en-tete : elle dit que la verification n'a pas abouti.
    entetes = {"apikey": source["cle"], "Content-Type": "application/json", "Accept": "application/json"} if source else {}
    reglages = {"url": source["url"] if source else "", "entetes": entetes, "tons": TONS, "signes": SIGNES,
                "lecteur": f"{assets}/lecteur-qr.js",
                "textes": {k: t[k] for k in ("bouton", "attente", "etats", "lignes", "types", "roles", "dates",
                                                 "sortes", "rythme", "scan", "etats_contrat", "periode")}}
    donnees = json.dumps(reglages, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    marque = "أكاديمية الرواية" if langue == "ar" else "Rewayah Academy"
    logo = "logo-horizontal-rtl.svg" if sens == "rtl" else "logo-horizontal.svg"
    langues = "".join(
        f'<li><a href="{adresse(l)}" hreflang="{l}" lang="{l}" dir="{DIRECTION.get(l, "ltr")}"'
        f'{" aria-current=" + chr(34) + "page" + chr(34) if l == langue else ""}>{NOMS_LANGUES[l]}</a></li>'
        for l in disponibles if l in TEXTES)
    return (
        f'<!doctype html><html lang="{langue}" dir="{sens}"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        '<meta name="color-scheme" content="light"><meta name="theme-color" content="#F1EFF4">'
        '<meta name="robots" content="noindex,follow"><meta name="referrer" content="no-referrer">'
        f'<link rel="icon" type="image/svg+xml" href="{assets}/symbole.svg">'
        f'<meta name="description" content="{e(t["intro"])} {marque}.">'
        f'<style>{(STYLE % {"a": assets}).strip()}</style><title>{e(t["titre"])} | {marque}</title></head><body>'
        f'<header><a href="/{langue}/" aria-label="{e(t["accueil"])}"><img src="{assets}/{logo}" width="1027" height="287" alt=""></a></header>'
        f'<main id="contenu"><h1>{e(t["titre"])}</h1><p>{e(t["intro"])}</p>'
        f'<noscript><p><strong>{e(t["sans_js"])}</strong> <a href="/{langue}/contact">{e(t["contact"])}</a></p></noscript>'
        f'<form hidden novalidate><label for="code">{e(t["champ"])}</label><p class="aide" id="aide">{aide}</p>'
        '<div class="saisie"><input id="code" name="c" dir="ltr" maxlength="24" autocomplete="off" autocapitalize="characters" '
        'autocorrect="off" spellcheck="false" aria-describedby="aide manque" required>'
        f'<button type="submit">{e(t["bouton"])}</button></div>'
        f'<p class="manque" id="manque" role="alert" hidden>{e(t["incomplet"])}</p>'
        '<button type="button" class="second" id="scanner" aria-expanded="false" aria-controls="camera">'
        '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16"/></svg>'
        f'{e(t["scan"]["bouton"])}</button></form>'
        '<section class="camera" id="camera" hidden><p role="status"></p><div class="vue" hidden><video playsinline muted></video></div>'
        f'<label class="second photo">{e(t["scan"]["photo"])}<input type="file" accept="image/*"></label>'
        f'<button type="button" class="second">{e(t["scan"]["fermer"])}</button></section>'
        '<section class="reponse" id="reponse" aria-live="polite" hidden><div class="reponse__tete"><div><h2 tabindex="-1"></h2><p></p></div>'
        '<span class="porte" aria-hidden="true"><svg viewBox="0 0 24 24"></svg></span></div><dl></dl>'
        f'<p class="emetteur">{e(t["emetteur"])} <a href="{REGISTRE}" rel="noopener" target="_blank">{e(t["registre"])}</a></p>'
        f'<p class="suite"><a href="/{langue}/contact">{e(t["contact"])}</a></p></section></main>'
        f'<footer><nav aria-label="{e(t["langues"])}"><ul>{langues}</ul></nav>REWAYAH ACADEMY LTD, n°\u00a016624644</footer>'
        f'<script type="application/json" id="reglages">{donnees}</script><script>{SCRIPT.strip()}</script></body></html>')
