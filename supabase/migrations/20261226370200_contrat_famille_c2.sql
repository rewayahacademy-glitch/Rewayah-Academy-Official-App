-- Les textes des contrats, version 2026-12-24, morceau 2 sur 3.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit. Le dernier bloc compare l'empreinte de chaque texte : mal recopie, rien n'est installe.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-24'
               AND (m.sorte, m.langue) IN (('family_service_contract', 'fr'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-24', v.langue,
       v.corps,
       v.points::jsonb
  FROM (VALUES
  ('family_service_contract', 'fr', $texte$Ce contrat lie l'académie et la personne qui inscrit et qui paie : un parent, un tuteur, ou un élève adulte pour lui-même. Il est écrit pour être compris sans juriste. Les nombres qu'il contient sont ceux du jour de la signature.

1. Les deux parties
L'académie : Rewayah Academy Ltd, société enregistrée en Angleterre et au pays de Galles sous le numéro 16624644. Son siège est au 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, Royaume-Uni. Elle est représentée par {signataire}, {signataire_fonction}. On la joint dans les messages de l'application ou à {contact}.
Vous : {nom}, matricule {matricule}. Les élèves que vous inscrivez sont écrits en tête de ce contrat.

2. Ce que l'académie fournit
Des cours de Coran en ligne et en direct, dans l'application de l'académie : lire, réciter, mémoriser, avec les règles simples du tajwid.
Une classe d'enfants (6 à 17 ans) a {seances_semaine} par semaine, de {duree_enfant}, et {capacite_enfant} élèves au plus. Une classe d'adultes (18 ans et plus) a {seances_semaine} par semaine, de {duree_adulte}, et {capacite_adulte} élèves au plus. La pause est comprise. Un cours individuel se donne à un seul élève, sur demande : {individuel_seances} par semaine au plus, de {individuel_duree} chacune. Ses jours, son heure et son prix sont écrits avant que vous payiez.
Une classe garde les mêmes jours, la même heure et le même enseignant. Si l'enseignant est absent ou en retard, un remplaçant vérifié par l'académie donne la séance.
L'académie suit un programme par étapes. Elle ne promet pas un niveau à une date : cela dépend aussi du travail de l'élève.

3. L'élève et l'adulte responsable
Un enfant est inscrit par un adulte qui en a la responsabilité. En signant, vous déclarez que c'est votre cas. Cet adulte décide, paie et donne des informations exactes.
Aucun mineur n'est placé dans une classe d'adultes. Un élève qui a 18 ans passe à la formule adulte ; vous êtes prévenu avant.

4. Avant le premier cours
Vous choisissez les jours et l'heure, puis vous payez le premier mois sous {premier_paiement}. L'académie forme la classe et désigne l'enseignant.
Si aucune classe ne commence, ou si vous retirez votre demande avant le premier cours, le premier mois vous est rendu en entier.

5. Le prix
En classe : {prix_enfant} par mois pour un enfant, {prix_adulte} pour un adulte. En cours individuel : {individuel_prix_enfant} par mois pour un enfant, {individuel_prix_adulte} pour un adulte. La monnaie est : {devise}. Aujourd'hui, aucune taxe n'est ajoutée : le prix affiché est le prix que vous payez. Si une taxe devait s'ajouter dans votre pays, elle serait affichée avant que vous payiez. Votre banque peut appliquer son taux de change et ses frais.
Dans une même famille, le deuxième inscrit a une remise de {remise_2}, et chaque inscrit suivant une remise de {remise_3}. La direction peut accorder un prix réduit ; il est alors écrit dans votre espace.
Si l'élève commence en cours de mois, vous payez seulement les séances qui restent.

6. Payer mois par mois
Chaque mois est un achat à part. Rien n'est prélevé automatiquement : vous payez vous-même dans l'application, {mois_max} à la fois au plus, et le prix du mois est affiché avant que vous payiez.
L'académie vous envoie des rappels avant le début du mois. Si le mois n'est pas payé, l'élève suit encore ses cours les premiers jours. Au plus tôt le {jour_suspension} du mois, l'accès aux séances s'arrête. La place est gardée jusqu'au {jour_place} ; ensuite, elle peut être donnée à un autre élève. Vous pouvez revenir plus tard, sans frais d'inscription, dans une classe qui a une place.
Un mois que vous n'avez pas payé et que l'élève n'a pas suivi n'est pas dû : dites-le à la direction, qui l'annule.

7. Changer d'avis dans les {retractation}
Vous avez {retractation} pour changer d'avis, sans donner de raison. Ce délai commence le lendemain de votre premier paiement. Écrivez-nous dans l'application ou à {contact} ; un modèle de message est à la fin de ce contrat.
L'académie vous rend ce que vous avez payé, moins les séances déjà suivies. Une séance vaut le prix du mois divisé par {seances_mois}. L'argent revient sur le moyen de paiement utilisé, au plus tard 14 jours après votre message.
Au moment de signer, une question à part vous demande si vous voulez que les cours commencent sans attendre la fin de ce délai.

8. Arrêter
Vous pouvez arrêter quand vous voulez, sans raison et sans frais. Écrivez-nous dans l'application ou à {contact}. Les cours continuent jusqu'à la fin du mois déjà payé, puis tout s'arrête. L'académie vous confirme l'arrêt par écrit, et votre espace reste ouvert pour relire l'historique.
L'académie peut arrêter aussi, {preavis_fin} avant, en vous disant pourquoi. Elle vous rend alors ce que vous avez payé et que l'élève n'a pas suivi. Si une personne met un élève ou un enseignant en danger, l'arrêt est immédiat.

9. Faire une pause
Une pause dure un mois civil entier. Demandez-la à la direction au moins {pause_preavis} avant le début du mois. Vous pouvez avoir jusqu'à {pause_max} de pause sur {pause_fenetre}. Pendant la pause, vous ne payez pas et la place est gardée.

10. Absences, séances annulées et fermetures
Une séance que l'élève a manquée n'est pas remboursée : sa place est tenue dans une classe fixe. Il rattrape seul, avec ce que la classe a vu.
Une séance annulée par l'académie ou par l'enseignant reste due à l'élève : elle est reportée à une autre date, tant qu'il est inscrit. Passé les {retractation} de l'article 7, son prix n'est pas rendu. Si vous arrêtez de vous-même avant la nouvelle date, la séance n'est ni reportée ni remboursée.
L'académie ferme {fermeture_ramadan} au plus à la fin du Ramadan et pour l'Aïd al-Fitr, et {fermeture_aid} au plus autour de l'Aïd al-Adha. Elle annonce les dates à l'avance.

11. Ce que l'élève et sa famille respectent
L'élève est présent et à l'heure, dans un endroit calme, avec un appareil qui a une caméra et un micro. Chacun parle avec respect à l'enseignant et aux autres élèves.
Personne ne filme, ne photographie et n'enregistre une séance. Personne ne prête son compte. Vous écrivez à l'enseignant dans l'application seulement : il n'a pas le droit de vous donner un contact privé, ni de recevoir de l'argent.

12. La protection des enfants
L'académie vérifie l'identité de chaque enseignant avant de lui confier une classe, et chaque enseignant signe un code de conduite. Les hommes enseignent aux garçons et aux hommes, les femmes aux filles et aux femmes. Une seule exception : pour sauver une séance, un remplaçant de l'autre genre peut la donner ce jour-là.
Si quelque chose vous inquiète, écrivez-nous tout de suite. Si un enfant est en danger immédiat, appelez d'abord les secours de votre pays.

13. Les visites et l'enregistrement
Une personne de l'académie peut suivre une séance en direct, pour protéger les élèves et suivre la qualité des cours. Elle ne parle pas et n'enregistre rien.
Un parent peut observer la séance de son enfant : {visites_parent} au plus par séance, de {visite_parent_duree} chacune, sans micro ni caméra. Il entend l'enseignant et les élèves qui parlent, donc aussi les vôtres.
Aujourd'hui, l'académie n'enregistre pas les séances. Si elle veut le faire un jour, elle vous dira avant pourquoi, combien de temps et qui peut écouter, et elle vous demandera votre accord.

14. Vos informations et celles de l'élève
L'académie utilise ces informations pour donner les cours, suivre la progression, facturer, protéger les élèves et respecter la loi. Elle suit la loi britannique sur la protection des données (UK GDPR et Data Protection Act 2018) et, quand il s'applique, le RGPD européen.
Suivre des cours de Coran peut révéler la religion d'une famille, une information que la loi protège spécialement. Votre accord vous est demandé à part, au moment de signer. Vous pouvez le retirer à tout moment ; l'académie ne pourra alors plus donner les cours.
Les informations d'un enfant ne sont jamais publiques, ni montrées aux autres familles. Dans une classe, les élèves voient le prénom des autres.
Vous pouvez demander à voir, corriger, effacer ou limiter ces informations : l'académie répond sous un mois. Vous pouvez aussi vous plaindre à l'autorité de votre pays ou, au Royaume-Uni, à l'ICO. Les factures et les paiements sont gardés 6 ans, comme le demande la loi comptable britannique. Le texte « Confidentialité » explique le reste.

15. Ce dont chacun répond
L'académie donne ses cours avec soin et compétence, comme la loi le demande. Si ce n'est pas le cas, vous pouvez demander que la séance soit refaite ou que son prix soit réduit.
Personne ne répond d'une coupure d'internet ou d'électricité chez l'autre, ni d'un événement qu'il ne pouvait pas empêcher.
Rien dans ce contrat ne limite les droits que la loi vous donne comme consommateur.

16. Si un prix ou ce contrat change
Un nouveau prix ou une nouvelle version vous est écrit au moins {preavis_prix} avant. Il ne touche jamais un mois déjà payé. S'il ne vous convient pas, vous arrêtez avant sa date, sans frais.

17. Contester un paiement auprès de sa banque
Écrivez-nous d'abord : une demande de remboursement auprès de l'académie ne coûte rien. Si vous contestez un paiement auprès de votre banque, l'accès des élèves concernés est suspendu pendant l'examen. Si la banque donne raison à l'académie, l'accès revient. Si elle vous donne raison, le paiement vous est rendu, et les frais que le prestataire de paiement facture à l'académie sont ajoutés au compte de votre famille.

18. En cas de désaccord
Écrivez-nous d'abord. L'académie répond par écrit sous {reponse}.
Ce contrat suit le droit d'Angleterre et du pays de Galles. Si vous vivez ailleurs, vous gardez la protection des règles obligatoires de votre pays, et vous pouvez saisir ses tribunaux.

19. Les langues
Ce contrat existe en français, en anglais et en arabe. La version que vous signez est celle qui vous engage. Si une phrase peut se comprendre de deux façons, c'est le sens le plus favorable pour vous qui compte.

20. Signatures et vérification
L'académie a signé ce texte la première, par {signataire}, {signataire_fonction}. Vous signez dans l'application en écrivant votre nom complet. Le serveur note la date, l'heure, la langue lue et l'empreinte du texte.
Chaque exemplaire imprimé porte un code et un QR. Toute personne peut les essayer sur rewayahacademy.com/fr/verifier : la page dit si l'académie a délivré ce papier, à quelle date, et s'il est toujours valable. Elle ne montre ni vos coordonnées, ni vos montants.

Modèle de message pour changer d'avis
« Je change d'avis et j'annule mon inscription. Prénom de l'élève : … Date de mon premier paiement : … Mon nom : … Date : … »$texte$,
   $points$[{"titre": "Vous payez mois par mois", "texte": "{prix_enfant} par mois pour un enfant, {prix_adulte} pour un adulte, en classe. Rien n'est prélevé automatiquement."}, {"titre": "Le cours individuel, sur demande", "texte": "Un seul élève avec l'enseignant : {individuel_seances} de {individuel_duree} au plus par semaine. {individuel_prix_enfant} par mois pour un enfant, {individuel_prix_adulte} pour un adulte."}, {"titre": "{retractation} pour changer d'avis", "texte": "Après votre premier paiement, vous pouvez annuler sans raison. Nous vous rendons ce que vous avez payé, moins les séances déjà suivies."}, {"titre": "Vous arrêtez quand vous voulez", "texte": "Sans frais et sans raison. Les cours continuent jusqu'à la fin du mois payé."}, {"titre": "Une séance manquée par l'élève n'est pas remboursée", "texte": "Sa place est tenue dans une classe fixe. Une séance que nous annulons reste due : elle est reportée à une autre date."}, {"titre": "Les enfants sont protégés", "texte": "L'identité des enseignants est vérifiée, des séances sont visitées, aucun contact privé n'est permis. Aujourd'hui, les séances ne sont pas enregistrées."}, {"titre": "Vos droits restent entiers", "texte": "Rien dans ce contrat ne limite les droits que la loi de votre pays vous donne."}]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'fr',
       '3eb2ab01d56a3ad49722fe3b2dc04b10' || 'c6103e4458e910766ffbff914e475ed8',
       'e0584f433bc484e79c331783bd923464' || '1f0d3b8a27b00054b9f88902b3c71c3d')
    ) AS a(sorte, langue, corps, points)
    LEFT JOIN private.contrats_modeles m ON m.sorte = a.sorte AND m.langue = a.langue AND m.version = '2026-12-24'
   WHERE pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(m.corps, 'UTF8')), 'hex') IS DISTINCT FROM a.corps
      OR pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(coalesce(
           (SELECT pg_catalog.string_agg((p.v ->> 'titre') || E'\n' || (p.v ->> 'texte'), E'\n\n' ORDER BY p.n)
              FROM pg_catalog.jsonb_array_elements(m.points) WITH ORDINALITY AS p(v, n)), ''), 'UTF8')), 'hex')
         IS DISTINCT FROM a.points;
  IF v_faux IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : texte mal recopie (%), rien n''est installe', v_faux;
  END IF;
END
$controle$;
