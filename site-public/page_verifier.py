"""La page publique « Verifier un document » : /fr/verifier.html, et la meme dans chaque langue du site.

On y arrive par le code carre d'un document (?c=CODE) ou par le pied de page, sans compte. Elle dit si Rewayah Academy a
emis ce document et montre ce qui doit y etre ecrit, pour comparer. Une phrase et quoi faire pour chaque reponse.

Elle s'ouvre sur un telephone, dans la rue, avec un reseau faible : son style est dans la page, ni la feuille du site
(285 Ko), ni ses mouvements, ni ses images. Hors du plan du site et sans indexation, comme la page de desinscription : ce
que rend un code n'a pas sa place dans un moteur de recherche.

Un seul cadre, la porte, toujours a la meme place (directeur, 24/12/2026 : « les boutons en haut, la camera en bas, c'est
melange ») : ce qu'il faut chercher sur le papier, puis la camera, puis l'attente, puis la reponse. Le code tape vient juste
dessous. La camera ne s'ouvre qu'au geste ; elle se ferme des que la page n'est plus visible ou que la reponse s'affiche.
Rien ne part au serveur que les douze signes du code : ni image, ni photo, ni nom.
"""
from __future__ import annotations

import html
import json
import re

ROUTE = "/fr/verifier.html"
LIBELLE = "Vérifier un document"

DIRECTION = {"ar": "rtl"}

# Les trois tons d'une reponse : c'est vrai, attention, ne l'acceptez pas.
TONS = {"authentique": "oui", "expire": "attention", "remplace": "attention", "annule": "non", "altere": "non",
        "inconnu": "non", "ailleurs": "non", "trop": "attention", "panne": "attention", "hors": "attention"}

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
        # Qui, quoi, quand. Entre crochets : seulement si le papier porte un nom.
        "phrases": {
            "authentique": 'Rewayah Academy a délivré ce document[ à {nom}] le {emis}.',
            "expire": 'Rewayah Academy a délivré ce document[ à {nom}] le {emis}. Il était valable jusqu’au {fin} : demandez à la personne son document à jour.',
            "annule": 'Rewayah Academy a annulé ce document le {clos}. Ne l’acceptez pas.',
            "remplace": 'Un document plus récent a pris sa place le {clos}. Demandez à la personne de vous le montrer.',
        },
        "etats_page": {
            "ailleurs": ['Ce n’est pas le bon QR code', 'Celui de nos papiers mène à cette page. S’il n’y en a pas d’autre sur ce papier, il ne vient pas de nous. Au moindre doute, écrivez-nous.'],
            "hors": ['Pas de connexion', 'Nous n’avons pas pu vérifier ce code. Cela ne dit rien du papier. Nous réessayons dès que votre connexion revient.'],
        },
        "scan": {
            "intro": 'Scannez le QR code du papier : nous vous disons s’il vient vraiment de nous.',
            "billet": 'Vérifiez ce document',
            "champ": 'Ou écrivez le code du papier',
            "bouton": 'Scanner le QR code',
            "consigne": 'Placez le QR code dans le cadre.',
            "photo": 'Choisir une photo',
            "depose": 'Vous pouvez aussi déposer une photo ici.',
            "fermer": 'Fermer la caméra',
            "lampe": 'Allumer la lampe',
            "eteindre": 'Éteindre la lampe',
            "discret": 'La caméra ne sert qu’à lire le code. Aucune image n’est envoyée.',
            "attente": ['Nous vérifions ce code', 'Un instant, la réponse arrive', 'La connexion est lente, nous essayons encore'],
            "lecture": 'Nous lisons la photo',
            "coupe": ['Pas de connexion', 'Le lecteur n’a pas pu se charger. Retrouvez du réseau, puis réessayez.'],
            "refus": ['La caméra est bloquée', 'Autorisez-la pour ce site dans les réglages du navigateur, ou choisissez une photo du QR code.'],
            "prise": ['La caméra est déjà prise', 'Une autre application s’en sert. Fermez-la, puis réessayez.'],
            "sans": ['Aucune caméra sur cet appareil', 'Choisissez une photo du QR code, ou écrivez le code du papier juste dessous.'],
            "ordinateur": ['Cet ordinateur n’a pas de caméra', 'Scannez ce code avec votre téléphone : la même page s’y ouvre. Ou écrivez le code du papier.'],
            "rien": ['Aucun QR code sur cette photo', 'Prenez-en une autre, de plus près et bien droite, ou écrivez le code du papier.'],
            "essayer": 'Réessayer',
            "autre": 'Vérifier un autre document',
            "comparer": 'Comparez avec le papier',
            "difference": 'Si une ligne diffère du papier, ne l’acceptez pas.',
            "initiale": 'Du nom de famille, nous ne montrons que l’initiale.',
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
        "phrases": {
            "authentique": 'Rewayah Academy issued this document[ to {nom}] on {emis}.',
            "expire": 'Rewayah Academy issued this document[ to {nom}] on {emis}. It was valid until {fin}: ask the holder for an up-to-date one.',
            "annule": 'Rewayah Academy cancelled this document on {clos}. Do not accept it.',
            "remplace": 'A newer document replaced this one on {clos}. Ask the holder to show it to you.',
        },
        "etats_page": {
            "ailleurs": ['This is not the right QR code', 'The one on our documents leads to this page. If there is no other QR code on this paper, it did not come from us. If in doubt, contact us.'],
            "hors": ['No connection', 'We could not check this code. That says nothing about the paper itself. We will try again as soon as you are back online.'],
        },
        "scan": {
            "intro": 'Scan the QR code on the paper and we will tell you whether it really came from us.',
            "billet": 'Verify this document',
            "champ": 'Or type the code from the paper',
            "bouton": 'Scan the QR code',
            "consigne": 'Place the QR code inside the frame.',
            "photo": 'Choose a photo',
            "depose": 'You can also drop a photo here.',
            "fermer": 'Close the camera',
            "lampe": 'Turn on the torch',
            "eteindre": 'Turn off the torch',
            "discret": 'The camera is only used to read the code. No image is ever sent.',
            "attente": ['We are checking this code', 'Just a moment, the answer is on its way', 'The connection is slow. We are still trying'],
            "lecture": 'Reading the photo',
            "coupe": ['No connection', 'The scanner could not load. Get back online, then try again.'],
            "refus": ['The camera is blocked', 'Allow this site to use it in your browser settings, or choose a photo of the QR code.'],
            "prise": ['The camera is in use', 'Another app is using it. Close that app, then try again.'],
            "sans": ['No camera on this device', 'Choose a photo of the QR code, or type the code from the paper below.'],
            "ordinateur": ['This computer has no camera', 'Scan this code with your phone to open the same page there. Or type the code from the paper.'],
            "rien": ['No QR code in this photo', 'Take another one, closer and straight on, or type the code from the paper.'],
            "essayer": 'Try again',
            "autre": 'Verify another document',
            "comparer": 'Check these details against the paper',
            "difference": 'If any line differs from the paper, do not accept it.',
            "initiale": 'We show only the first letter of the surname.',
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
        "phrases": {
            "authentique": 'أصدرت أكاديمية الرواية هذه الوثيقة[ باسم {nom}] في {emis}.',
            "expire": 'أصدرت أكاديمية الرواية هذه الوثيقة[ باسم {nom}] في {emis}، وكانت صالحة حتى {fin}. اطلبوا من صاحبها وثيقة سارية.',
            "annule": 'ألغت أكاديمية الرواية هذه الوثيقة في {clos}. لا تقبلوها.',
            "remplace": 'حلّت محلّها وثيقة أحدث في {clos}. اطلبوا من صاحبها أن يطلعكم عليها.',
        },
        "etats_page": {
            "ailleurs": ['ليس هذا هو الرمز المطلوب', 'رمز QR في وثائقنا يقود إلى هذه الصفحة. فإن لم يكن على الورقة رمز غيره فهي ليست صادرة عنّا. وإن ساوركم شك فراسلونا.'],
            "hors": ['لا يوجد اتصال بالإنترنت', 'لم نتمكّن من التحقّق من الرمز، ولا يدلّ ذلك على شيء في شأن الورقة. سنعيد المحاولة فور عودة الاتصال.'],
        },
        "scan": {
            "intro": 'امسحوا رمز QR المطبوع على الورقة، نخبركم هل صدرت عنّا حقًّا.',
            "billet": 'للتحقّق من هذه الوثيقة',
            "champ": 'أو اكتبوا رمز الورقة',
            "bouton": 'مسح رمز QR',
            "consigne": 'ضعوا رمز QR داخل الإطار.',
            "photo": 'اختيار صورة',
            "depose": 'ويمكنكم إفلات صورة هنا.',
            "fermer": 'إغلاق الكاميرا',
            "lampe": 'تشغيل المصباح',
            "eteindre": 'إطفاء المصباح',
            "discret": 'الكاميرا تقرأ الرمز فقط، ولا تُرسَل أي صورة.',
            "attente": ['نتحقّق من هذا الرمز', 'لحظة من فضلكم، الجواب في الطريق', 'الاتصال بطيء، وما زلنا نحاول'],
            "lecture": 'نقرأ الصورة',
            "coupe": ['لا يوجد اتصال بالإنترنت', 'لم يُحمَّل قارئ الرموز. استعيدوا الاتصال ثم أعيدوا المحاولة.'],
            "refus": ['الكاميرا محجوبة', 'اسمحوا لهذا الموقع باستعمالها من إعدادات المتصفّح، أو اختاروا صورة لرمز QR.'],
            "prise": ['الكاميرا مشغولة', 'يستعملها تطبيق آخر. أغلقوه ثم أعيدوا المحاولة.'],
            "sans": ['لا توجد كاميرا في هذا الجهاز', 'اختاروا صورة لرمز QR، أو اكتبوا رمز الورقة في الخانة أدناه.'],
            "ordinateur": ['لا توجد كاميرا في هذا الحاسوب', 'امسحوا هذا الرمز بهاتفكم فتُفتح الصفحة نفسها عليه، أو اكتبوا رمز الورقة.'],
            "rien": ['لا يظهر رمز QR في هذه الصورة', 'التقطوا صورة أخرى من مسافة أقرب ومن غير ميل، أو اكتبوا رمز الورقة.'],
            "essayer": 'إعادة المحاولة',
            "autre": 'التحقق من وثيقة أخرى',
            "comparer": 'قارنوا بما كُتب على الورقة',
            "difference": 'إن وجدتم سطرًا يخالف ما في الورقة فلا تقبلوها.',
            "initiale": 'ولا يظهر من اسم العائلة إلا حرفه الأول.',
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
        "phrases": {
            "authentique": 'Rewayah Academy emitió este documento[ a nombre de {nom}] el {emis}.',
            "expire": 'Rewayah Academy emitió este documento[ a nombre de {nom}] el {emis}. Era válido hasta el {fin}: pida a la persona su documento actualizado.',
            "annule": 'Rewayah Academy anuló este documento el {clos}. No lo acepte.',
            "remplace": 'Un documento más reciente ocupó su lugar el {clos}. Pida a la persona que se lo muestre.',
        },
        "etats_page": {
            "ailleurs": ['Este no es el código QR correcto', 'El de nuestros documentos lleva a esta página. Si en el papel no hay otro, no viene de nosotros. Ante la menor duda, escríbanos.'],
            "hors": ['Sin conexión', 'No hemos podido verificar este código. Eso no dice nada del papel. Volveremos a intentarlo en cuanto recupere la conexión.'],
        },
        "scan": {
            "intro": 'Escanee el código QR del papel y le diremos si de verdad viene de nosotros.',
            "billet": 'Verify this document',
            "champ": 'O escriba el código del papel',
            "bouton": 'Escanear el código QR',
            "consigne": 'Coloque el código QR dentro del marco.',
            "photo": 'Elegir una foto',
            "depose": 'También puede soltar una foto aquí.',
            "fermer": 'Cerrar la cámara',
            "lampe": 'Encender la linterna',
            "eteindre": 'Apagar la linterna',
            "discret": 'La cámara solo sirve para leer el código. No se envía ninguna imagen.',
            "attente": ['Estamos verificando este código', 'Un momento, la respuesta está en camino', 'La conexión es lenta, seguimos intentándolo'],
            "lecture": 'Estamos leyendo la foto',
            "coupe": ['Sin conexión', 'El lector no se ha podido cargar. Recupere la conexión e inténtelo de nuevo.'],
            "refus": ['La cámara está bloqueada', 'Autorícela para este sitio en los ajustes del navegador, o elija una foto del código QR.'],
            "prise": ['La cámara está ocupada', 'Otra aplicación la está usando. Ciérrela e inténtelo de nuevo.'],
            "sans": ['Este dispositivo no tiene cámara', 'Elija una foto del código QR, o escriba el código del papel aquí debajo.'],
            "ordinateur": ['Este ordenador no tiene cámara', 'Escanee este código con su teléfono: se abrirá en él esta misma página. O escriba el código del papel.'],
            "rien": ['No hay ningún código QR en esta foto', 'Haga otra, de más cerca y bien recta, o escriba el código del papel.'],
            "essayer": 'Reintentar',
            "autre": 'Verificar otro documento',
            "comparer": 'Compare con el papel',
            "difference": 'Si alguna línea no coincide con el papel, no lo acepte.',
            "initiale": 'Del apellido solo mostramos la inicial.',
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
        "phrases": {
            "authentique": 'A Rewayah Academy emitiu este documento[ em nome de {nom}] em {emis}.',
            "expire": 'A Rewayah Academy emitiu este documento[ em nome de {nom}] em {emis}. Era válido até {fin}: peça à pessoa o documento atualizado.',
            "annule": 'A Rewayah Academy anulou este documento em {clos}. Não o aceite.',
            "remplace": 'Um documento mais recente tomou o seu lugar em {clos}. Peça à pessoa que lho mostre.',
        },
        "etats_page": {
            "ailleurs": ['Este não é o código QR certo', 'O dos nossos documentos leva a esta página. Se não houver outro no papel, este não vem de nós. Em caso de dúvida, escreva-nos.'],
            "hors": ['Sem ligação', 'Não conseguimos verificar este código. Isso nada diz sobre o papel. Voltamos a tentar assim que a ligação regressar.'],
        },
        "scan": {
            "intro": 'Leia o código QR do papel e dizemos-lhe se vem mesmo de nós.',
            "billet": 'Verify this document',
            "champ": 'Ou escreva o código do papel',
            "bouton": 'Ler o código QR',
            "consigne": 'Coloque o código QR dentro da moldura.',
            "photo": 'Escolher uma fotografia',
            "depose": 'Também pode largar uma fotografia aqui.',
            "fermer": 'Fechar a câmara',
            "lampe": 'Ligar a lanterna',
            "eteindre": 'Desligar a lanterna',
            "discret": 'A câmara só serve para ler o código. Nenhuma imagem é enviada.',
            "attente": ['Estamos a verificar este código', 'Um momento, a resposta está a chegar', 'A ligação está lenta, continuamos a tentar'],
            "lecture": 'Estamos a ler a fotografia',
            "coupe": ['Sem ligação', 'O leitor não carregou. Recupere a ligação e tente de novo.'],
            "refus": ['A câmara está bloqueada', 'Autorize-a para este site nas definições do navegador, ou escolha uma fotografia do código QR.'],
            "prise": ['A câmara está ocupada', 'Outra aplicação está a usá-la. Feche-a e tente de novo.'],
            "sans": ['Este aparelho não tem câmara', 'Escolha uma fotografia do código QR, ou escreva o código do papel aqui em baixo.'],
            "ordinateur": ['Este computador não tem câmara', 'Leia este código com o seu telemóvel: a mesma página abre-se nele. Ou escreva o código do papel.'],
            "rien": ['Não há código QR nesta fotografia', 'Tire outra, de mais perto e bem direita, ou escreva o código do papel.'],
            "essayer": 'Tentar de novo',
            "autre": 'Verificar outro documento',
            "comparer": 'Compare com o papel',
            "difference": 'Se alguma linha for diferente do papel, não o aceite.',
            "initiale": 'Do apelido, mostramos apenas a inicial.',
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
    _base = TEXTES[_langue]
    TEXTES[_langue] = {**_base, **{k: v for k, v in _plus.items() if k != "etats_page"}, "lignes": {**_base["lignes"], **_plus["lignes"]},
                       "etats": {**_base["etats"], **_plus["etats_page"]}}

# Le registre public ou n'importe qui retrouve l'academie par son numero.
REGISTRE = "https://find-and-update.company-information.service.gov.uk/company/16624644"

NOMS_LANGUES = {"fr": "Français", "ar": "العربية", "en": "English", "es": "Español", "pt": "Português"}

# Les jetons clairs de l'application (lib/core/theme/app_palette.dart), avec leur nom d'origine.
STYLE = """
@font-face{font-family:'DM Sans';src:url('%(a)s/dm-sans-latin.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0000-024F,U+2000-206F}
@font-face{font-family:'Plus Jakarta Sans';src:url('%(a)s/plus-jakarta-sans-latin.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0000-024F,U+2000-206F}
@font-face{font-family:'Noto Sans Arabic Site';src:url('%(a)s/noto-sans-arabic-site.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0600-06FF,U+200C-200F}
@font-face{font-family:'RA Langue';src:url('%(a)s/noto-sans-arabic-langue.woff2') format('woff2');font-weight:400 700;font-display:swap;unicode-range:U+0600-06FF}
:root{--encre:#110E20;--douce:#655E70;--toile:#F1EFF4;--carte:#fff;--filet:#E3DEE9;--bord:#84798F;--violet:#8652E6;--lien:#6538E4;--lavande:#DCCAFD;
--oui:#E4F4EB;--oui-encre:#175D3A;--attention:#FEF5E4;--attention-encre:#755200;--non:#FCE8ED;--non-encre:#921734;
--corps:'Plus Jakarta Sans','Noto Sans Arabic Site',system-ui,sans-serif;--titre:'DM Sans','Noto Sans Arabic Site',system-ui,sans-serif;
--h:clamp(300px,46svh,420px);--r:calc(50vw - 16px)}
*{box-sizing:border-box}
body{margin:0;min-height:100svh;display:flex;flex-direction:column;background:var(--toile);color:var(--encre);font:400 1.0625rem/1.5 var(--corps)}
[hidden]{display:none!important}
header,main,footer{width:100%%;max-width:1152px;margin-inline:auto;padding-inline:16px}
header{padding-block:10px}
header a{display:inline-block;border-radius:8px}
header img{display:block;height:36px;width:auto}
h1,h2,h3{margin:0;font-family:var(--titre);font-weight:600;letter-spacing:-.02em;text-wrap:balance}
[lang=ar] :is(h1,h2,h3){letter-spacing:0}
h1{font-size:min(12.5vw,clamp(1.875rem,9vw,2.375rem));line-height:1.1}
p{margin:0}
main{flex:1;display:grid;grid-template-columns:minmax(0,1fr);align-content:start;gap:12px;padding-bottom:16px}
.intro{margin-top:8px;text-wrap:pretty}
/* Un seul cadre : chaque panneau s'y pose au meme endroit et s'ouvre comme la porte, de bas en haut. */
.cadre{display:grid;grid-template-columns:minmax(0,1fr);align-items:start}
.cadre>*{grid-area:1/1}
.arche{position:relative;min-height:var(--h);border-radius:var(--r) var(--r) 28px 28px;overflow:hidden;display:grid;grid-template-columns:minmax(0,1fr);justify-items:center;align-content:end;gap:14px;padding:84px 24px 16px;text-align:center}
.depose{outline:4px solid var(--lien);outline-offset:4px}
button{display:inline-flex;align-items:center;justify-content:center;gap:10px;min-height:56px;padding:8px 24px;border:0;border-radius:99px;background:var(--violet);color:#fff;font:600 1.0625rem/1.2 var(--corps);cursor:pointer;-webkit-tap-highlight-color:transparent}
button:active{scale:.97}
.clair{background:#fff;color:var(--encre)}
.contour{background:none;color:var(--encre);box-shadow:inset 0 0 0 2px var(--bord)}
.nu{min-height:48px;background:none;color:inherit;text-decoration:underline;text-underline-offset:4px}
@media(hover:hover){button:hover{background:#6538E4}.clair:hover{background:var(--lavande)}.contour:hover{background:#fff}.nu:hover{background:none;text-decoration-thickness:2px}}
.i{width:24px;height:24px;flex:none;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
:focus-visible{outline:3px solid var(--lien);outline-offset:3px}
.arche:not(.message) :focus-visible{outline-color:#fff}
button[aria-busy=true]{cursor:progress}
button[aria-busy=true] .i{animation:tour .8s linear infinite}
/* Ce qu'on cherche : la bande imprimee sur les papiers de l'academie. */
.invite,.attente{background:var(--violet);color:#fff}
.billet{position:relative;display:flex;width:min(280px,100%%);border-radius:12px;background:var(--lavande);color:var(--encre);text-align:start}
.billet>div{flex:1;min-width:0;padding-inline-start:14px;display:grid;align-content:center;justify-items:start;gap:4px;line-height:1.25}
.billet b{font:600 14px/1.25 var(--titre)}
.billet span{overflow:clip;font-weight:600;font-size:15px;font-variant-numeric:tabular-nums;white-space:nowrap}
.qr{display:block;margin:10px;padding:8px;border-radius:8px;background:#fff}
.qr svg{display:block;width:72px;height:72px}
.coins{position:absolute;pointer-events:none}
.coins path{fill:none;stroke:#fff;stroke-width:5;stroke-linecap:round;stroke-linejoin:round;vector-effect:non-scaling-stroke}
.billet .coins{inset-block:-12px;inset-inline-end:-12px;width:132px;height:calc(100%% + 24px);transition:width .4s}
.attente .coins{width:calc(100%% + 24px)}
.attente p{min-height:118px;padding-top:12px;overflow:clip}
.tourne{position:absolute;inset:0;width:100%%;height:100%%}
.tourne path{fill:none;stroke:#fff;stroke-width:6;stroke-linecap:round;stroke-dasharray:22 78;animation:court 1.4s linear infinite}
/* La camera, au meme endroit. */
.visee{padding:0;background:var(--encre);color:#fff;align-content:stretch;grid-template-rows:minmax(0,1fr) auto}
.visee video{position:absolute;inset:0;width:100%%;height:100%%;object-fit:cover}
.visee .coins{position:relative;align-self:center;width:min(200px,54%%);aspect-ratio:1;margin-top:28px}
.coins .bord{display:none}.visee .bord{display:block;stroke:var(--encre);stroke-width:8;opacity:.6}
.barre{position:relative;width:100%%;display:flex;align-items:center;gap:12px;padding:12px 16px;padding-inline-start:24px;background:var(--encre);text-align:start}
.barre p{flex:1;font-weight:600;line-height:1.3}
.rond{width:52px;height:52px;min-height:0;padding:0;flex:none}
.rond[aria-pressed=true]{background:var(--lavande)}
/* Un empechement : il ne dit rien du papier. */
.message{background:var(--lavande);align-content:center;padding-block:max(72px,4rem) 24px}
.message h2{font-size:1.5rem;line-height:1.2}
.message p{max-width:34ch;text-wrap:balance}
.gestes{display:flex;flex-wrap:wrap;justify-content:center;gap:8px}
.encore[hidden]+.contour{background:var(--violet);color:#fff;box-shadow:none}
.message>.qr{margin:0;padding:18px;border-radius:18px}.message>.qr svg{width:200px;height:200px}
/* La reponse, au meme endroit. */
.reponse{border-radius:var(--r) var(--r) 28px 28px;overflow:hidden;background:var(--carte)}
.verdict{min-height:var(--h);display:grid;grid-template-columns:minmax(0,1fr);justify-items:center;align-content:center;gap:10px;padding:32px 24px 24px;text-align:center}
.verdict h2{font-size:1.75rem;line-height:1.15}
.verdict h2:focus{outline:none}
.verdict p{max-width:min(32ch,100%%);overflow-wrap:anywhere;color:var(--encre);text-wrap:balance}
.verdict b,.sujet{font-weight:600}
.porte{width:68px;height:84px;border-radius:34px 34px 6px 6px;display:grid;place-items:center;background:var(--carte)}
.porte svg{width:36px;height:36px;fill:none;stroke:currentColor;stroke-width:3;stroke-linecap:round;stroke-linejoin:round}
[data-ton=oui] .verdict{background:var(--oui);color:var(--oui-encre)}
[data-ton=attention] .verdict{background:var(--attention);color:var(--attention-encre)}
[data-ton=non] .verdict{background:var(--non);color:var(--non-encre)}
.lignes{padding:20px 24px 24px}
.lignes h3{font-size:1.125rem}
dl{margin:0}
dl>div{display:flex;flex-wrap:wrap;gap:0 16px;padding:12px 0;border-top:1px solid var(--filet)}
dl>div:first-child{border-top:0}
dt{color:var(--douce)}
dd{margin:0;margin-inline-start:auto;overflow-wrap:anywhere;font-weight:600;font-variant-numeric:tabular-nums}
.long{margin:0;font:400 .8125rem/1.5 ui-monospace,monospace;overflow-wrap:anywhere}
.difference{padding-block:12px;font-weight:600;border-top:1px solid var(--filet)}
.anonyme .nomme{display:none}
.emetteur{font-size:.9375rem}
.difference a{white-space:nowrap}
.discret,.aide,footer{color:var(--douce);font-size:.9375rem;line-height:1.4}
.discret{margin-top:-4px;text-align:center;text-wrap:balance}
/* Le code tape, juste dessous. */
form{display:grid;grid-template-columns:minmax(0,1fr);gap:8px}
label{font-weight:600}
.saisie{display:flex;flex-wrap:wrap;gap:8px}
input{flex:1 1 12rem;min-width:0;height:3.5rem;padding:0 16px;border:2px solid var(--bord);border-radius:99px;background:var(--carte);color:var(--encre);font:600 min(8vw,max(1rem,min(1.125rem,4.8vw)))/1 var(--corps);font-variant-numeric:tabular-nums;text-transform:uppercase;scroll-margin-block:96px}
.saisie button{flex:1 0 auto;padding-inline:20px}
[dir=rtl] input{text-align:right}
.aide span{white-space:nowrap}
.manque{color:var(--non-encre);font-weight:600}
.sr{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%%)}
a{color:var(--lien)}
footer{padding-block:20px 24px}
footer ul{display:flex;flex-wrap:wrap;gap:0 15px;margin:0;padding:0;list-style:none}
footer a{display:inline-block;padding-block:12px}
footer a[lang=ar]:not([aria-current]){font-family:'RA Langue',system-ui,sans-serif}
footer [aria-current]{color:var(--encre);font-weight:600;text-decoration:none}
[data-vue=reponse]>.discret,[data-vue=attente]>.discret,main:not([data-vue=reponse])>.autre{visibility:hidden}
@keyframes ouvre{from{clip-path:inset(var(--part,100%%) 0 0 round 50%% 50%% 0 0/24%% 24%% 0 0)}to{clip-path:inset(-25%% 0 0 round 50%% 50%% 0 0/24%% 24%% 0 0)}}
@keyframes monte{from{transform:translateY(110%%)}}
@keyframes court{to{stroke-dashoffset:-100}}
@keyframes tour{to{transform:rotate(1turn)}}
@media(prefers-reduced-motion:no-preference){html{scroll-behavior:smooth}.ouvre{z-index:1;animation:ouvre .4s cubic-bezier(.45,.1,.45,1)}.monte{display:block;animation:monte .33s cubic-bezier(.2,0,0,1) both}}
@media(prefers-reduced-motion:reduce){.tourne path{animation-duration:4s}.coins{transition:none!important}}
@media(max-width:839px){[data-vue=reponse]:not([data-etat=inconnu]) form,[data-vue=reponse]>.discret,main:not([data-vue=reponse])>.autre{display:none}.autre{width:100%%}.large{display:none}}
@media(max-width:359px){.billet>div{padding-inline-start:10px}.billet span{font-size:13px}.qr{margin:8px;padding:6px}.qr svg{width:60px;height:60px}.billet .coins{width:112px}.attente .coins{width:calc(100%% + 24px)}.arche:not(.visee){padding-inline:20px}.barre{padding-inline:18px 14px}}
@media(min-width:840px){
:root{--h:min(600px,calc(100svh - 200px));--r:min(260px,22vw)}
header{padding-block:28px 0}header img{height:44px}
main{grid-template-columns:minmax(0,1fr) min(520px,44vw);grid-template-rows:auto auto 1fr auto;column-gap:clamp(40px,7vw,96px);row-gap:16px;align-items:start;padding-block:32px 40px}
.tete{padding-top:clamp(0px,9svh,88px)}
.cadre{grid-column:2;grid-row:1/span 3}
.discret{grid-column:2;grid-row:4;margin:0}
.autre{grid-column:2;grid-row:4;justify-self:center}
h1{font-size:min(5.5vw,clamp(3rem,5.4vw,4.5rem));line-height:1.04}
.intro{margin-top:16px;font-size:1.25rem;max-width:32ch}
form{max-width:480px;margin-top:16px}
.arche{padding:96px 40px 40px;gap:20px;align-content:center}
.attente p{font-size:1.1875rem}
.visee{padding:0}.visee .coins{width:260px}.barre{padding-block:16px;padding-inline:32px 24px}
.message p{font-size:1.125rem}
.verdict{min-height:calc(var(--h)*.6);padding:56px 40px 32px}.verdict h2{font-size:2.125rem}.verdict p{font-size:1.125rem}
.lignes{padding:24px 40px 32px}
}
@media(min-width:1100px){
input{flex-basis:15.5rem;height:4rem;font-size:1.375rem;padding-inline:28px}.saisie button{min-height:4rem;padding-inline:32px;flex-grow:0}
.billet{width:min(372px,100%%);border-radius:18px;margin-bottom:12px}.billet>div{padding-inline-start:22px;gap:6px}
.billet b{font-size:19px}.billet span{font-size:20px}.billet .qr{margin:14px;padding:10px}.billet .qr svg{width:104px;height:104px}
.billet .coins{inset-block:-16px;inset-inline-end:-16px;width:184px;height:calc(100%% + 32px)}.attente .coins{width:calc(100%% + 32px)}
}
@media print{form,.autre,.discret,footer,header a::after{display:none}}
"""

# Un signe par ton : coche, horloge, croix. Le mot du titre dit deja l'etat, le signe le repete.
SIGNES = {
    "oui": '<path d="M5 13l5 5L20 7"/>',
    "attention": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    "non": '<path d="M6 6l12 12M18 6L6 18"/>',
}

ICONES = {
    "scan": "M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16",
    "lampe": "M9 3h6v4l-1.5 3v11h-3V10L9 7zM12 13v2",
    "fermer": "M6 6l12 12M18 6L6 18",
}
_COINS = "M4 44V24A20 20 0 0 1 24 4H44M156 4h20a20 20 0 0 1 20 20v20M196 156v20a20 20 0 0 1-20 20h-20M44 196H24a20 20 0 0 1-20-20v-20"
COINS = f'<svg class="coins" viewBox="0 0 200 200" preserveAspectRatio="none" aria-hidden="true"><path class="bord" d="{_COINS}"/><path d="{_COINS}"/></svg>'

# L'adresse courte de la page, en code carre : sur la bande qu'on montre en exemple, et en grand sur un ordinateur sans camera,
# pour continuer sur le telephone. Traces verifies par le lecteur de la page (tests/test_verifier.py) : 29 modules de cote.
CODES_CARRES = {
    "fr": "M0 0.5h7m3 0h1m3 0h2m1 0h4m1 0h7M0 1.5h1m5 0h1m2 0h1m4 0h2m2 0h1m1 0h1m1 0h1m5 0h1M0 2.5h1m1 0h3m1 0h1m2 0h1m1 0h2m1 0h1m1 0h3m3 0h1m1 0h3m1 0h1M0 3.5h1m1 0h3m1 0h1m2 0h1m1 0h1m2 0h1m3 0h1m1 0h1m1 0h1m1 0h3m1 0h1M0 4.5h1m1 0h3m1 0h1m2 0h1m3 0h1m1 0h2m1 0h1m3 0h1m1 0h3m1 0h1M0 5.5h1m5 0h1m1 0h2m4 0h2m1 0h1m1 0h1m2 0h1m5 0h1M0 6.5h7m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h7M17 7.5h2m1 0h1M0 8.5h1m2 0h1m1 0h2m1 0h4m4 0h1m2 0h1m1 0h1m1 0h1M0 9.5h1m4 0h1m2 0h4m1 0h1m2 0h1m3 0h1m1 0h1m2 0h1m2 0h1M1 10.5h4m1 0h2m3 0h1m1 0h2m1 0h2m1 0h1m2 0h6M0 11.5h2m1 0h1m1 0h1m1 0h2m1 0h6m2 0h2m6 0h2M1 12.5h2m1 0h1m1 0h1m1 0h2m1 0h1m2 0h4m2 0h3m2 0h1m1 0h2M3 13.5h1m1 0h1m2 0h1m2 0h3m5 0h3M0 14.5h2m2 0h3m1 0h2m3 0h2m1 0h2m4 0h1m2 0h4M1 15.5h2m2 0h1m1 0h2m1 0h1m1 0h1m4 0h4m4 0h1m1 0h1M2 16.5h2m1 0h3m2 0h1m2 0h1m2 0h6m1 0h1m3 0h1M4 17.5h1m5 0h5m1 0h2m3 0h3m1 0h1m2 0h1M0 18.5h1m1 0h2m1 0h2m1 0h2m1 0h2m1 0h1m2 0h1m5 0h2m2 0h2M2 19.5h1m1 0h1m2 0h1m6 0h2m1 0h2m2 0h2m4 0h2M0 20.5h1m1 0h1m3 0h2m2 0h1m5 0h1m3 0h5m1 0h1M8 21.5h2m4 0h1m1 0h2m1 0h2m3 0h1m1 0h3M0 22.5h7m3 0h1m1 0h1m4 0h1m2 0h1m1 0h1m1 0h1m2 0h1M0 23.5h1m5 0h1m1 0h1m2 0h1m2 0h1m1 0h1m3 0h1m3 0h5M0 24.5h1m1 0h3m1 0h1m2 0h2m1 0h1m4 0h1m2 0h5m2 0h2M0 25.5h1m1 0h3m1 0h1m1 0h3m2 0h1m3 0h4m1 0h6M0 26.5h1m1 0h3m1 0h1m2 0h1m1 0h1m2 0h1m3 0h1m5 0h3m1 0h1M0 27.5h1m5 0h1m3 0h2m1 0h2m1 0h2m1 0h3m1 0h2m2 0h1M0 28.5h7m1 0h3m2 0h3m1 0h2m1 0h2m2 0h1m2 0h1",
    "ar": "M0 0.5h7m3 0h5m3 0h1m1 0h1m1 0h7M0 1.5h1m5 0h1m1 0h1m2 0h2m1 0h1m1 0h2m2 0h1m1 0h1m5 0h1M0 2.5h1m1 0h3m1 0h1m1 0h5m1 0h2m2 0h1m3 0h1m1 0h3m1 0h1M0 3.5h1m1 0h3m1 0h1m1 0h6m1 0h3m1 0h1m2 0h1m1 0h3m1 0h1M0 4.5h1m1 0h3m1 0h1m2 0h2m3 0h1m1 0h1m1 0h3m1 0h1m1 0h3m1 0h1M0 5.5h1m5 0h1m2 0h1m1 0h1m1 0h1m3 0h2m1 0h1m1 0h1m5 0h1M0 6.5h7m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h7M8 7.5h1m1 0h1m1 0h1m2 0h2m3 0h1M0 8.5h1m5 0h1m1 0h1m2 0h2m2 0h1m1 0h1m1 0h1m1 0h2m2 0h3M1 9.5h2m1 0h1m2 0h1m1 0h2m3 0h2m1 0h3m1 0h1m1 0h2m1 0h2M2 10.5h1m1 0h1m1 0h1m2 0h2m1 0h1m2 0h3m2 0h5M2 11.5h2m1 0h1m4 0h1m1 0h1m7 0h2m2 0h2M0 12.5h1m3 0h1m1 0h3m1 0h1m1 0h3m1 0h1m2 0h2m1 0h2m4 0h1M1 13.5h2m4 0h1m3 0h3m1 0h6m1 0h3m2 0h2M0 14.5h1m3 0h3m3 0h1m2 0h3m5 0h1m1 0h1m1 0h2M1 15.5h1m3 0h1m3 0h2m1 0h5m4 0h4m1 0h1m1 0h1M1 16.5h2m1 0h1m1 0h2m6 0h5m4 0h1m1 0h2M0 17.5h1m1 0h1m1 0h2m1 0h1m1 0h1m1 0h1m3 0h6m1 0h3m1 0h3M0 18.5h3m3 0h1m1 0h3m2 0h3m3 0h1m1 0h1m2 0h2m2 0h1M0 19.5h1m2 0h2m2 0h4m1 0h1m1 0h1m1 0h1m6 0h2M0 20.5h1m3 0h3m2 0h3m3 0h1m1 0h1m2 0h5m1 0h3M8 21.5h2m1 0h1m1 0h1m1 0h1m2 0h1m1 0h1m3 0h2M0 22.5h7m2 0h1m2 0h4m2 0h3m1 0h1m1 0h3M0 23.5h1m5 0h1m3 0h1m1 0h2m1 0h2m2 0h2m3 0h1m3 0h1M0 24.5h1m1 0h3m1 0h1m3 0h2m1 0h1m1 0h1m3 0h7m2 0h1M0 25.5h1m1 0h3m1 0h1m2 0h1m1 0h1m1 0h1m1 0h2m2 0h3m3 0h2m1 0h1M0 26.5h1m1 0h3m1 0h1m3 0h2m1 0h6m2 0h7M0 27.5h1m5 0h1m2 0h2m1 0h4m2 0h1m3 0h1m2 0h2m1 0h1M0 28.5h7m1 0h2m1 0h1m2 0h1m2 0h3m4 0h3",
    "en": "M0 0.5h7m2 0h1m1 0h1m2 0h2m1 0h4m1 0h7M0 1.5h1m5 0h1m2 0h4m1 0h2m2 0h1m1 0h1m1 0h1m5 0h1M0 2.5h1m1 0h3m1 0h1m2 0h2m3 0h1m1 0h3m3 0h1m1 0h3m1 0h1M0 3.5h1m1 0h3m1 0h1m2 0h1m1 0h2m1 0h1m3 0h1m1 0h1m1 0h1m1 0h3m1 0h1M0 4.5h1m1 0h3m1 0h1m6 0h1m1 0h2m1 0h1m3 0h1m1 0h3m1 0h1M0 5.5h1m5 0h1m1 0h2m4 0h2m1 0h1m1 0h1m2 0h1m5 0h1M0 6.5h7m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h7M11 7.5h2m4 0h2m1 0h1M0 8.5h1m2 0h1m1 0h2m1 0h3m1 0h1m3 0h1m2 0h1m1 0h1m1 0h1M2 9.5h4m2 0h1m2 0h3m2 0h1m3 0h1m1 0h1m2 0h1m2 0h1M0 10.5h3m1 0h1m1 0h2m2 0h5m1 0h2m1 0h1m2 0h6M0 11.5h2m1 0h2m3 0h1m1 0h1m1 0h4m2 0h2m6 0h2M0 12.5h5m1 0h1m1 0h4m2 0h4m2 0h3m2 0h1m1 0h2M1 13.5h2m2 0h1m1 0h1m3 0h1m1 0h1m5 0h3M2 14.5h1m1 0h1m1 0h1m2 0h1m2 0h3m1 0h2m4 0h1m2 0h4M0 15.5h1m1 0h4m5 0h1m5 0h4m4 0h1m1 0h1M2 16.5h2m2 0h1m1 0h1m2 0h1m1 0h1m2 0h6m1 0h1m3 0h1M4 17.5h2m4 0h1m1 0h3m1 0h2m3 0h3m1 0h1m2 0h1M0 18.5h1m4 0h3m2 0h1m1 0h1m1 0h1m2 0h1m5 0h2m2 0h2M2 19.5h4m3 0h2m1 0h1m1 0h2m1 0h2m2 0h2m4 0h2M0 20.5h1m3 0h1m1 0h1m1 0h4m4 0h1m3 0h5m1 0h1M8 21.5h1m5 0h1m1 0h2m1 0h2m3 0h1m1 0h3M0 22.5h7m2 0h2m9 0h1m1 0h1m1 0h1m2 0h1M0 23.5h1m5 0h1m1 0h1m5 0h1m1 0h1m1 0h1m1 0h1m3 0h5M0 24.5h1m1 0h3m1 0h1m2 0h1m2 0h1m4 0h1m2 0h5m2 0h2M0 25.5h1m1 0h3m1 0h1m1 0h1m1 0h2m1 0h1m5 0h2m1 0h6M0 26.5h1m1 0h3m1 0h1m3 0h1m2 0h2m9 0h3m1 0h1M0 27.5h1m5 0h1m2 0h2m5 0h2m1 0h3m1 0h2m2 0h1M0 28.5h7m1 0h2m4 0h2m1 0h2m1 0h2m2 0h1m2 0h1",
    "es": "M0 0.5h7m1 0h1m2 0h1m4 0h4m2 0h7M0 1.5h1m5 0h1m1 0h2m1 0h2m3 0h1m1 0h1m3 0h1m5 0h1M0 2.5h1m1 0h3m1 0h1m2 0h1m3 0h2m1 0h1m2 0h1m2 0h1m1 0h3m1 0h1M0 3.5h1m1 0h3m1 0h1m1 0h1m2 0h4m2 0h1m1 0h2m1 0h1m1 0h3m1 0h1M0 4.5h1m1 0h3m1 0h1m2 0h3m3 0h3m1 0h1m2 0h1m1 0h3m1 0h1M0 5.5h1m5 0h1m2 0h3m4 0h2m1 0h2m1 0h1m5 0h1M0 6.5h7m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h7M8 7.5h2m2 0h1m1 0h5M0 8.5h1m1 0h2m1 0h3m2 0h1m2 0h1m2 0h3m3 0h1m2 0h1m1 0h2M0 9.5h1m1 0h1m4 0h2m1 0h2m4 0h5m1 0h3m3 0h1M0 10.5h2m1 0h1m1 0h2m1 0h1m1 0h1m3 0h1m1 0h1m1 0h1m3 0h1m3 0h2M0 11.5h2m2 0h2m2 0h2m3 0h1m2 0h1m1 0h5m5 0h1M1 12.5h1m4 0h2m1 0h2m1 0h1m4 0h1m7 0h2M0 13.5h1m1 0h4m1 0h1m1 0h1m2 0h5m2 0h1m2 0h1m3 0h3M0 14.5h2m1 0h2m1 0h6m2 0h1m1 0h1m1 0h2m2 0h3m1 0h3M0 15.5h1m3 0h1m2 0h4m2 0h1m6 0h1m2 0h2m2 0h1M2 16.5h1m1 0h4m1 0h1m1 0h2m3 0h1m3 0h2m2 0h2m1 0h1M1 17.5h2m2 0h1m2 0h1m3 0h2m1 0h1m1 0h1m2 0h1m2 0h1m1 0h3M0 18.5h1m5 0h1m8 0h3m2 0h5m1 0h1M5 19.5h1m1 0h4m5 0h3m1 0h1m5 0h1M1 20.5h1m4 0h1m1 0h2m3 0h1m2 0h11M8 21.5h2m2 0h3m1 0h1m1 0h1m1 0h1m3 0h5M0 22.5h7m1 0h2m3 0h1m3 0h4m1 0h1m1 0h2m1 0h1M0 23.5h1m5 0h1m1 0h2m1 0h2m2 0h1m2 0h1m1 0h1m3 0h2M0 24.5h1m1 0h3m1 0h1m3 0h2m2 0h4m2 0h5m1 0h1M0 25.5h1m1 0h3m1 0h1m1 0h2m1 0h2m1 0h6m1 0h1m1 0h3m2 0h1M0 26.5h1m1 0h3m1 0h1m1 0h1m1 0h1m2 0h1m3 0h1m1 0h1m3 0h1m2 0h1m1 0h1M0 27.5h1m5 0h1m3 0h1m2 0h2m1 0h1m3 0h2m3 0h1m1 0h1M0 28.5h7m1 0h1m2 0h2m1 0h2m3 0h3m1 0h1m1 0h1m1 0h1",
    "pt": "M0 0.5h7m5 0h3m3 0h1m1 0h1m1 0h7M0 1.5h1m5 0h1m1 0h1m3 0h1m1 0h1m1 0h2m2 0h1m1 0h1m5 0h1M0 2.5h1m1 0h3m1 0h1m1 0h2m1 0h1m2 0h2m2 0h1m3 0h1m1 0h3m1 0h1M0 3.5h1m1 0h3m1 0h1m1 0h2m1 0h1m1 0h1m1 0h3m1 0h1m2 0h1m1 0h3m1 0h1M0 4.5h1m1 0h3m1 0h1m3 0h1m1 0h1m1 0h1m1 0h1m1 0h3m1 0h1m1 0h3m1 0h1M0 5.5h1m5 0h1m3 0h2m1 0h1m3 0h2m1 0h1m1 0h1m5 0h1M0 6.5h7m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h1m1 0h7M8 7.5h1m2 0h2m2 0h2m3 0h1M0 8.5h1m5 0h1m1 0h2m5 0h1m1 0h1m1 0h1m1 0h2m2 0h3M1 9.5h2m1 0h1m2 0h3m2 0h1m1 0h2m1 0h3m1 0h1m1 0h2m1 0h2M4 10.5h1m1 0h2m2 0h2m3 0h3m2 0h5M1 11.5h2m1 0h1m3 0h1m1 0h1m1 0h1m7 0h2m2 0h2M1 12.5h1m2 0h3m1 0h2m1 0h1m1 0h2m1 0h1m2 0h2m1 0h2m4 0h1M1 13.5h4m3 0h3m2 0h1m1 0h6m1 0h3m2 0h2M2 14.5h2m2 0h1m2 0h1m1 0h1m1 0h3m5 0h1m1 0h1m1 0h2M0 15.5h1m2 0h1m4 0h1m2 0h6m4 0h4m1 0h1m1 0h1M0 16.5h2m2 0h3m1 0h2m1 0h1m2 0h5m4 0h1m1 0h2M0 17.5h2m1 0h2m2 0h2m1 0h1m4 0h6m1 0h3m1 0h3M0 18.5h2m1 0h1m2 0h4m2 0h4m3 0h1m1 0h1m2 0h2m2 0h1M0 19.5h1m2 0h1m3 0h1m2 0h1m3 0h1m1 0h1m6 0h2M0 20.5h1m2 0h2m1 0h1m1 0h3m4 0h1m1 0h1m2 0h5m1 0h3M8 21.5h4m1 0h1m1 0h1m4 0h1m3 0h2M0 22.5h7m5 0h4m2 0h3m1 0h1m1 0h3M0 23.5h1m5 0h1m5 0h2m1 0h2m1 0h3m3 0h1m3 0h1M0 24.5h1m1 0h3m1 0h1m2 0h1m1 0h1m1 0h1m1 0h1m3 0h7m2 0h1M0 25.5h1m1 0h3m1 0h1m2 0h5m1 0h2m2 0h3m3 0h2m1 0h1M0 26.5h1m1 0h3m1 0h1m6 0h1m1 0h2m4 0h7M0 27.5h1m5 0h1m4 0h2m1 0h2m2 0h1m3 0h1m2 0h2m1 0h1M0 28.5h7m1 0h1m1 0h1m1 0h1m4 0h3m4 0h3",
}

SCRIPT = r"""
(function(){
var d=document,R=JSON.parse(d.getElementById('reglages').textContent),T=R.textes,X=T.scan;
function $(s){return d.querySelector(s)}
var H=$('main'),C=$('.cadre'),F=$('form'),I=$('#code'),B=F.querySelector('button'),M=$('#manque'),Z=$('.reponse'),V=$('video'),P=$('#photo'),L=$('#lampe'),A=$('[role=status]'),
S=$('#scanner'),titre=d.title,vue=null,depart='invite',flux=null,tour=0,ouvrant=0,occupe=0,dernier='',minuteurs=[];
// Le meme code que celui que lit le serveur : O se lit 0, I et L se lisent 1, tirets et espaces ignores.
function lire(s){return String(s||'').toUpperCase().replace(/[^0-9A-Z]/g,'').replace(/O/g,'0').replace(/[IL]/g,'1')}
function grouper(c){return c.replace(/(.{4})(?=.)/g,'$1-')}
function date(s){var p=/^(\d{4})-(\d\d)-(\d\d)$/.exec(s||'');if(!p)return null;
 return new Intl.DateTimeFormat(T.dates,{day:'numeric',month:'long',year:'numeric',timeZone:'UTC'}).format(new Date(Date.UTC(+p[1],p[2]-1,+p[3]))).replace(/^1 (?=[a-zé]+ \d)/,'1er ').replace(/ /g,'\u00a0')}
function role(r){var k=r.fait==='equipe'&&r.fonction&&T.roles[r.fonction]?r.fonction:r.fait;
 var f=r.genre==='female'&&{eleve:'eleveFille',tuteur:'tutrice',enseignant:'enseignante',comptable:'comptableFemme',controleur:'controleuse'}[k];
 return T.roles[f]||T.roles[k]}
function langue(c){if(!c)return null;try{var n=new Intl.DisplayNames(T.dates,{type:'language'}).of(c);return n.charAt(0).toUpperCase()+n.slice(1)}catch(e){return c}}
function somme(f){if(!f.devise||f.total_mineur==null)return null;var v=f.total_mineur/100;
 return new Intl.NumberFormat(T.dates,{style:'currency',currency:f.devise,currencyDisplay:'narrowSymbol',minimumFractionDigits:v%1?2:0}).format(v)}
function heures(m){return m==null?null:Math.floor(m/60)+':'+('0'+m%60).slice(-2)}
function pause(ms){return new Promise(function(f){setTimeout(f,ms)})}
// Un seul panneau a la fois. Le nouveau s'ouvre par-dessus l'ancien, qui ne s'efface qu'ensuite : jamais un vide.
function montrer(nom){
 var neuf=C.querySelector('.'+nom),vieux=vue;H.dataset.vue=nom;
 if(neuf===vieux)return neuf;
 vue=neuf;neuf.hidden=false;var b=neuf.getBoundingClientRect();neuf.style.setProperty('--part',Math.min(100,Math.round((innerHeight-b.top)/b.height*100))+'%');neuf.classList.add('ouvre');
 if(vieux){vieux.classList.remove('ouvre');vieux.inert=true;setTimeout(function(){vieux.inert=false;if(vue!==vieux)vieux.hidden=true;if(!flux)V.srcObject=null},420)}
 return neuf}
// Le trait blanc de l'attente court sur le bord de l'arche, a sa vraie taille.
function attendre(){var W=montrer('attente'),l=W.clientWidth-6,h=W.clientHeight-6,r=Math.min(parseFloat(getComputedStyle(W).borderTopLeftRadius)-3,l/2);
 W.querySelector('path').setAttribute('d','M3 '+(h-22)+'V'+(3+r)+'a'+r+' '+r+' 0 0 1 '+r+' '+-r+'h'+(l-2*r)+'a'+r+' '+r+' 0 0 1 '+r+' '+r+'V'+(h-22)+'a25 25 0 0 1 -25 25H28a25 25 0 0 1 -25 -25z');return W}
function monter(el,mot){var x=d.createElement('span');x.className='monte';x.textContent=mot;el.replaceChildren(x)}
function annoncer(mot){A.textContent=mot}
// Un modele de phrase : ses valeurs en gras, jamais du HTML ; ce qui est entre crochets ne se dit que si le papier porte un nom.
function phrase(el,modele,v){
 modele=modele.replace(/\[([^\]]*)\]/,v.nom?'$1':'');el.textContent='';
 modele.split(/(\{\w+\})/).forEach(function(x){var k=/^\{(\w+)\}$/.exec(x);if(!k){el.append(x);return}var b=d.createElement('b');b.dir='auto';b.textContent=v[k[1]];el.append(b)})}
function dessiner(etat,r){
 var ton=R.tons[etat],t=T.etats[etat],N=T.lignes,lignes=[],f=r&&r.faits||{},nom=r&&r.prenom?r.prenom+(r.initiale?'\u00a0'+r.initiale+'.':''):'';
 var v={nom:nom,emis:r&&date(r.emis_le),clos:r&&date(r.clos_le),fin:r&&date(r.valable_jusqu_au)},m=T.phrases[etat],p=Z.querySelector('.phrase'),sujet=Z.querySelector('.sujet');
 if(m&&(m.replace(/\[.*?\]/,'').match(/\{\w+\}/g)||[]).every(function(k){return v[k.slice(1,-1)]}))phrase(p,m,v);else p.textContent=t[1];
 if(r&&r.type){
  var n=function(k){return[N[k],date(f[k])]};
  if(nom)lignes.push([N.nom,nom],[N.role,role(r)],[N.matricule,r.matricule,1]);
  lignes.push([N.emis_le,v.emis],n('signe_le'),[N.version,f.version,1],[N.langue,langue(f.langue)],n('membre_depuis'),
   [N.rythme,f.seances&&f.minutes?T.rythme.replace('{n}',f.seances).replace('{minutes}',f.minutes):null],
   [N.montant,somme(f)],n('paye_le'),[N.reference,f.reference,1],
   [N.academie,f.academie_signataire],[N.academie_le,date(f.academie_signe_le)],[N.etat_contrat,T.etats_contrat[f.etat_contrat]],
   n('depuis'),n('contrat_signe_le'),[N.classes,f.classes],
   [N.periode,f.du&&f.au?T.periode.replace('{du}',date(f.du)).replace('{au}',date(f.au)):null],
   [N.nombre_seances,f.nombre_seances],[N.heures,heures(f.duree_minutes),1],[N.nombre_versements,f.nombre_versements],
   [N.total,(f.totaux||[]).map(function(x){return somme({devise:x.devise,total_mineur:x.montant_mineur})}).join(' + ')]);
  if(etat==='authentique')lignes.push([N.valable,v.fin||N.sans_fin]);else if(v.fin)lignes.push([N.valable,v.fin]);
  if(N[etat]&&v.clos)lignes.push([N[etat],v.clos]);
  // L'empreinte telle que le papier la porte ; un papier qui n'en porte pas n'a pas cette ligne.
  if(f.empreinte_texte)lignes.push([N.empreinte,f.empreinte_texte,2]);
  lignes.push([N.verifie_le,new Intl.DateTimeFormat(T.dates,{day:'numeric',month:'long',year:'numeric',hour:'2-digit',minute:'2-digit'}).format(new Date())]);
 }
 // Sous le titre : la sorte de papier, ou le code qu'on a lu, isole de gauche a droite.
 sujet.textContent=r&&r.type?T.sortes[f.sorte]||T.types[r.type]:etat==='ailleurs'?'':grouper(dernier);sujet.dir=r&&r.type?'auto':'ltr';sujet.hidden=!sujet.textContent;
 Z.dataset.ton=ton;H.dataset.etat=etat;$('.autre').classList.toggle('contour',/^(hors|panne|inconnu)$/.test(etat));
 Z.querySelector('.porte svg').innerHTML=R.signes[ton];
 Z.querySelector('h2').textContent=t[0];
 var dl=Z.querySelector('dl');dl.textContent='';
 lignes.forEach(function(l){if(!l[1])return;var x=d.createElement('div'),a=d.createElement('dt'),b=d.createElement('dd');
  a.textContent=l[0];b.textContent=l[1];b.dir=l[2]?'ltr':'auto';if(l[2]===2)b.className='long';x.append(a,b);dl.append(x)});
 Z.querySelector('.lignes').hidden=!lignes.length;
 Z.classList.toggle('anonyme',!nom);
 Z.querySelector('.suite').hidden=!/^(altere|inconnu|ailleurs)$/.test(etat);
 Z.querySelector('.encore').hidden=!/^(hors|panne)$/.test(etat);
 montrer('reponse');annoncer('');d.title=t[0]+titre.slice(titre.lastIndexOf(' | '));Z.querySelector('h2').focus({preventScroll:true});scrollTo({top:0})}
function verifier(c){
 M.hidden=c.length===12;I.setAttribute('aria-invalid',c.length!==12);
 if(c.length!==12){I.focus();return}
 if(occupe)return;
 occupe=1;dernier=c;I.value=grouper(c);I.blur();B.setAttribute('aria-busy','true');
 d.querySelectorAll('footer [hreflang]').forEach(function(a){a.href=a.pathname+'?c='+c});
 var W=attendre(),x=new AbortController(),fin=setTimeout(function(){x.abort()},12000);
 scrollTo({top:0});monter(W.querySelector('.billet span'),grouper(c));
 // L'attente parle tout de suite, puis au bout d'une seconde, puis de quatre : jamais un cadre muet.
 minuteurs=[0,1000,4000].map(function(ms,i){return setTimeout(function(){monter(W.querySelector('p'),X.attente[i]);annoncer(X.attente[i])},ms)});
 Promise.all([R.url?fetch(R.url,{method:'POST',signal:x.signal,headers:R.entetes,body:JSON.stringify({p_code:c})})
  .then(function(r){if(r.status===429)return{etat:'trop'};if(!r.ok)throw 0;return r.json()}):Promise.reject(),pause(500)])
 .then(function(r){r=r[0];if(!r||!T.etats[r.etat])throw 0;dessiner(r.etat,r)})
 .catch(function(){return pause(400).then(function(){dessiner(navigator.onLine===false?'hors':'panne')})})
 .then(function(){occupe=0;clearTimeout(fin);minuteurs.forEach(clearTimeout);B.removeAttribute('aria-busy')})}
// Un empechement : la phrase, et les gestes qui restent.
function avis(k){
 var W=montrer('message'),large=k==='sans'&&matchMedia('(min-width:840px)').matches,t=large?X.ordinateur:X[k];
 W.querySelector('h2').textContent=t[0];W.querySelector('p').textContent=t[1];
 W.querySelector('.encore').hidden=k==='sans'||k==='rien';W.querySelector('.qr').hidden=!large;annoncer(t[0]+'. '+t[1])}
// Le code carre d'un document : l'adresse de cette page et son code. Tout autre code carre n'est pas de nous.
function duCode(x){try{var u=new URL(x);return/(^|\.)rewayahacademy\.com$/.test(u.hostname)&&/\/verifier(\.html)?$/.test(u.pathname)?lire(u.searchParams.get('c')).slice(0,12):''}
 catch(e){return lire(x).length===12?lire(x):''}}
// Le navigateur lit lui-meme les codes carres (Android) ; ailleurs, le lecteur du site se charge au premier geste.
var lecteur=null;
function preparer(){return lecteur=lecteur||('BarcodeDetector' in window?BarcodeDetector.getSupportedFormats().then(function(f){if(f.indexOf('qr_code')<0)throw 0;
  var n=new BarcodeDetector({formats:['qr_code']});return function(source){return n.detect(source).then(function(r){return r[0]?r[0].rawValue:null})}}):Promise.reject())
 .catch(function(){return new Promise(function(ok,non){var j=d.createElement('script');j.src=R.lecteur;j.onload=ok;j.onerror=function(){lecteur=null;non({name:'coupe'})};d.head.append(j)})
  .then(function(){return function(source,l,h,cote){var e=Math.min(1,(cote||1000)/Math.max(l,h)),k=d.createElement('canvas');k.width=l*e;k.height=h*e;
   var g=k.getContext('2d',{willReadFrequently:true});g.drawImage(source,0,0,k.width,k.height);return Promise.resolve(window.lireQr(g.getImageData(0,0,k.width,k.height)))}})})}
function eteindre(){clearTimeout(tour);V.pause();if(flux)flux.getTracks().forEach(function(p){p.stop()});flux=null;L.hidden=true}
function accueil(){d.title=titre;if(depart==='invite')montrer('invite');else avis(depart)}
function trouve(x){eteindre();if(navigator.vibrate)navigator.vibrate(40);var c=duCode(x);if(c.length===12)verifier(c);else dessiner('ailleurs')}
function regarder(lit){if(!flux)return;(V.videoWidth?lit(V,V.videoWidth,V.videoHeight):Promise.resolve()).catch(function(){}).then(function(x){if(!flux)return;if(x)trouve(x);else tour=setTimeout(regarder,120,lit)})}
function ouvrir(){
 if(flux||ouvrant)return;ouvrant=1;S.setAttribute('aria-busy','true');
 Promise.all([preparer(),navigator.mediaDevices.getUserMedia({audio:false,video:{facingMode:'environment',width:{ideal:1280}}})])
 .then(function(r){flux=r[1];if(d.hidden){eteindre();return}
  V.srcObject=flux;return V.play().then(function(){montrer('visee');C.scrollIntoView({block:'nearest'});annoncer(X.consigne);
   var piste=flux.getVideoTracks()[0];L.hidden=!(piste.getCapabilities&&piste.getCapabilities().torch);L.setAttribute('aria-pressed','false');L.setAttribute('aria-label',X.lampe);regarder(r[0])})})
 .catch(function(e){eteindre();avis({NotAllowedError:'refus',SecurityError:'refus',NotReadableError:'prise',AbortError:'prise',coupe:'coupe'}[e&&e.name]||'sans')})
 .then(function(){ouvrant=0;S.removeAttribute('aria-busy')})}
function lirePhoto(f){if(!f||occupe)return;eteindre();var W=attendre();W.querySelector('.billet span').textContent='';monter(W.querySelector('p'),X.lecture);annoncer(X.lecture);
 Promise.all([preparer(),Promise.resolve(f).then(function(f){return createImageBitmap(f)}),pause(500)]).then(function(r){
  return[1000,1800,3000,600].reduce(function(p,k){return p.then(function(x){return x||r[0](r[1],r[1].width,r[1].height,k)})},Promise.resolve())})
 .then(function(x){if(x)trouve(x);else avis('rien')}).catch(function(e){avis(e&&e.name==='coupe'?'coupe':'rien')})}
S.onclick=ouvrir;$('.visee .fermer').onclick=function(){eteindre();accueil();S.focus()};
$('.message .encore').onclick=ouvrir;Z.querySelector('.encore').onclick=function(){verifier(dernier)};
$('.autre').onclick=function(){I.value=dernier='';history.replaceState(null,'',location.pathname);accueil();scrollTo({top:0});S.focus({preventScroll:true})};
L.onclick=function(){var oui=L.getAttribute('aria-pressed')!=='true';flux.getVideoTracks()[0].applyConstraints({advanced:[{torch:oui}]}).then(function(){L.setAttribute('aria-pressed',oui);L.setAttribute('aria-label',oui?X.eteindre:X.lampe)},function(){})};
d.querySelectorAll('.choisir').forEach(function(b){b.onclick=function(){P.click()}});
P.onchange=function(){lirePhoto(P.files[0]);P.value=''};
['dragover','dragleave','drop'].forEach(function(n){C.addEventListener(n,function(e){e.preventDefault();C.classList.toggle('depose',n==='dragover');if(n==='drop')lirePhoto(e.dataTransfer.files[0])})});
d.addEventListener('visibilitychange',function(){if(d.hidden&&flux){eteindre();accueil()}});
// La connexion revient : la verification reprend seule.
addEventListener('online',function(){if(vue===Z&&/^(hors|panne)$/.test(H.dataset.etat)&&dernier)verifier(dernier)});
F.onsubmit=function(e){e.preventDefault();eteindre();verifier(lire(I.value))};
C.hidden=F.hidden=$('.discret').hidden=false;
var q=lire(new URLSearchParams(location.search).get('c')).slice(0,12);
if(q){I.value=grouper(q);verifier(q)}
if(q.length!==12){montrer('invite');
 var m=navigator.mediaDevices;(m&&m.getUserMedia?m.enumerateDevices():Promise.resolve([])).then(function(l){if(!l.some(function(x){return x.kind==='videoinput'})){depart='sans';if(vue.classList.contains('invite'))avis('sans')}},function(){})}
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


def serrer(texte: str) -> str:
    """La feuille et le script sans leurs commentaires ni leurs retraits : la page s'ouvre dans la rue, chaque octet compte."""
    texte = re.sub(r"^\s*//.*\n", "", re.sub(r"/\*.*?\*/\n?", "", texte, flags=re.S), flags=re.M)
    return re.sub(r"\n\s+", "\n", texte).strip()


def page(langue: str, disponibles: list[str], source: dict | None, assets: str) -> str:
    """La page dans une langue. Sans [source] (construction locale), elle s'ouvre et dit qu'elle n'a pas pu verifier."""
    t = TEXTES[langue]
    x = t["scan"]
    e = lambda s: html.escape(s, quote=True)  # noqa: E731
    ico = lambda n: f'<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path d="{ICONES[n]}"/></svg>'  # noqa: E731
    # Un mot court ne reste pas seul au bout d'une ligne : « Vérifier / un document ».
    titre = e(t["titre"]).rsplit(" ", 1)
    aide = e(t["aide"]).replace(EXEMPLE, f"<span>{EXEMPLE}</span>")   # un code se lit d'un bloc : jamais coupe en fin de ligne
    sens = DIRECTION.get(langue, "ltr")
    # Sans source publiable, la page ne nomme ni adresse, ni cle, ni en-tete : elle dit que la verification n'a pas abouti.
    entetes = {"apikey": source["cle"], "Content-Type": "application/json", "Accept": "application/json"} if source else {}
    dits = ("attente", "lecture", "coupe", "refus", "prise", "sans", "ordinateur", "rien", "consigne", "lampe", "eteindre")
    reglages = {"url": source["url"] if source else "", "entetes": entetes, "tons": TONS, "signes": SIGNES,
                "lecteur": f"{assets}/lecteur-qr.js",
                "textes": {**{k: t[k] for k in ("etats", "phrases", "lignes", "types", "roles", "dates", "sortes", "rythme", "etats_contrat", "periode")},
                           "scan": {k: x[k] for k in dits}}}
    donnees = json.dumps(reglages, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    marque = "أكاديمية الرواية" if langue == "ar" else "Rewayah Academy"
    logo = "logo-horizontal-rtl.svg" if sens == "rtl" else "logo-horizontal.svg"
    langues = "".join(
        f'<li><a href="{adresse(l)}" hreflang="{l}" lang="{l}" dir="{DIRECTION.get(l, "ltr")}"'
        f'{" aria-current=" + chr(34) + "page" + chr(34) if l == langue else ""}>{NOMS_LANGUES[l]}</a></li>'
        for l in disponibles if l in TEXTES)
    carre = '<span class="qr"><svg viewBox="0 0 29 29" shape-rendering="crispEdges" aria-hidden="true"><use href="#carre"/></svg></span>'
    # La bande telle qu'elle est imprimee : les papiers existent en francais, en arabe et en anglais.
    imprimee = "" if langue in ("fr", "ar", "en") else ' lang="en"'
    billet = lambda code: (f'<div class="billet" aria-hidden="true"><div><b{imprimee}>{e(x["billet"])}</b><span dir="ltr">{code}</span></div>{carre}{COINS}</div>')  # noqa: E731
    choisir = lambda classe: f'<button type="button" class="{classe} choisir">{e(x["photo"])}</button>'  # noqa: E731
    encore = lambda icone: f'<button type="button" class="encore">{icone}{e(x["essayer"])}</button>'  # noqa: E731
    return (
        f'<!doctype html><html lang="{langue}" dir="{sens}"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        '<meta name="color-scheme" content="light"><meta name="theme-color" content="#F1EFF4">'
        '<meta name="robots" content="noindex,follow"><meta name="referrer" content="no-referrer">'
        f'<link rel="icon" type="image/svg+xml" href="{assets}/symbole.svg">'
        f'<meta name="description" content="{e(t["intro"])} {marque}.">'
        f'<style>{serrer(STYLE % {"a": assets})}</style><title>{e(t["titre"])} | {marque}</title></head><body>'
        f'<svg hidden><path id="carre" d="{CODES_CARRES[langue]}" fill="none" stroke="#110E20"/></svg>'
        f'<header><a href="/{langue}/" aria-label="{e(t["accueil"])}"><img src="{assets}/{logo}" width="1027" height="287" alt=""></a></header>'
        f'<main id="contenu"><div class="tete"><h1>{chr(160).join(titre)}</h1><p class="intro">{e(x["intro"])}</p>'
        f'<noscript><p><strong>{e(t["sans_js"])}</strong> <a href="/{langue}/contact">{e(t["contact"])}</a></p></noscript></div>'
        '<section class="cadre" hidden>'
        f'<div class="arche invite" hidden>{billet(EXEMPLE)}<button type="button" class="clair" id="scanner">{ico("scan")}{e(x["bouton"])}</button>'
        f'{choisir("nu")}<p class="large">{e(x["depose"])}</p></div>'
        f'<div class="arche visee" hidden><video playsinline muted></video>{COINS}<div class="barre"><p>{e(x["consigne"])}</p>'
        f'<button type="button" class="clair rond" id="lampe" aria-pressed="false" aria-label="{e(x["lampe"])}" hidden>{ico("lampe")}</button>'
        f'<button type="button" class="clair rond fermer" aria-label="{e(x["fermer"])}">{ico("fermer")}</button></div></div>'
        f'<div class="arche attente" hidden><svg class="tourne" aria-hidden="true"><path pathLength="100"/></svg>{billet("")}<p></p></div>'
        f'<div class="arche message" hidden>{carre}<h2></h2><p></p><div class="gestes">{encore(ico("scan"))}{choisir("contour")}</div></div>'
        '<article class="reponse" hidden><div class="verdict"><span class="porte" aria-hidden="true"><svg viewBox="0 0 24 24"></svg></span>'
        f'<h2 tabindex="-1"></h2><p class="sujet"></p><p class="phrase"></p>{encore("")}'
        f'<p class="suite"><a href="/{langue}/contact">{e(t["contact"])}</a></p></div>'
        f'<div class="lignes"><h3 class="nomme">{e(x["comparer"])}</h3><dl></dl><p class="difference nomme">{e(x["difference"])} <a href="/{langue}/contact">{e(t["contact"])}</a></p>'
        f'<p class="emetteur"><span class="nomme">{e(x["initiale"])} </span>{e(t["emetteur"])} <a href="{REGISTRE}" rel="noopener" target="_blank">{e(t["registre"])}</a></p></div></article></section>'
        f'<p class="discret" hidden>{e(x["discret"])}</p>'
        f'<button type="button" class="autre">{ico("scan")}{e(x["autre"])}</button>'
        f'<form hidden novalidate><label for="code">{e(x["champ"])}</label>'
        '<div class="saisie"><input id="code" name="c" dir="ltr" maxlength="24" autocomplete="off" autocapitalize="characters" '
        'autocorrect="off" spellcheck="false" enterkeyhint="go" aria-describedby="aide manque" required>'
        f'<button type="submit">{e(t["bouton"])}</button></div>'
        f'<p class="manque" id="manque" role="alert" hidden>{e(t["incomplet"])}</p><p class="aide" id="aide">{aide}</p></form>'
        '<input type="file" id="photo" accept="image/*" hidden><p class="sr" role="status"></p></main>'
        f'<footer><nav aria-label="{e(t["langues"])}"><ul>{langues}</ul></nav>REWAYAH ACADEMY LTD, n°\u00a016624644</footer>'
        f'<script type="application/json" id="reglages">{donnees}</script><script>{serrer(SCRIPT)}</script></body></html>')
