-- COURS EN DIRECT (directeur, 01/01/2027) : le guide de l'enseignant dit ce que l'application fait.
-- Plan : docs/current/COURS-EN-DIRECT-2027-01-01.md. Regle A7 : docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md.
--
-- Partie 10 du guide, version en ligne (2026-12-18), trois langues : la direction peut rejoindre une salle, visible, sous
-- le nom "Direction" ; la visite sans etre vu garde sa regle (chez une enseignante, toujours une femme). Un seul passage
-- remplace par langue ; empreintes relues en production le 01/01/2027. Aucun mot d'effacement. Rejouable.
-- Les lettres accentuees et arabes sont ecrites en codes (E'\u....').

UPDATE private.lettre_candidats_parties SET corps = pg_catalog.replace(corps,
  E'**Une visite de contr\u00F4le peut avoir lieu, sans pr\u00E9venir.** Un membre de la direction entre dans la salle. Vous ne le voyez pas, et il n''a ni micro ni cam\u00E9ra. Quand une enseignante donne son cours, la visite est toujours faite par une femme de l''\u00E9quipe, jamais par un homme.',
  E'**La direction peut rejoindre votre salle pendant un cours.** Elle appara\u00EEt alors sous le nom \u00AB Direction \u00BB : vous la voyez, vos \u00E9l\u00E8ves aussi. Elle peut vous aider, parler \u00E0 la classe ou, si votre connexion ne tient pas, confier ce cours \u00E0 un coll\u00E8gue. Votre classe reste la v\u00F4tre, et votre temps est compt\u00E9.\n\n**Une visite de contr\u00F4le peut aussi avoir lieu, sans pr\u00E9venir.** Ce visiteur, vous ne le voyez pas, et il n''a ni micro ni cam\u00E9ra. Quand une enseignante donne son cours, cette visite est toujours faite par une femme de l''\u00E9quipe, jamais par un homme.')
 WHERE langue = 'fr' AND version = '2026-12-18' AND code = 'p10' AND pg_catalog.md5(corps) = '363d9d98658216cfba4efde365d03bca';

UPDATE private.lettre_candidats_parties SET corps = pg_catalog.replace(corps,
  E'**A spot check can happen without notice.** A member of the management enters the room. You do not see them, and they have no microphone and no camera. When a woman is teaching, the visit is always made by a woman from the team, never by a man.',
  E'**The management can join your room during a lesson.** They appear under the name "Management", and both you and your students can see them. They can help you, speak to the class or, if your connection keeps failing, give that one lesson to a colleague. The class is still yours, and the time you taught is counted.\n\n**A spot check can also happen without notice.** You do not see that visitor, and they have no microphone and no camera. When a woman is teaching, the spot check is always made by a woman from the team, never by a man.')
 WHERE langue = 'en' AND version = '2026-12-18' AND code = 'p10' AND pg_catalog.md5(corps) = '7249c2a39e119e9765d846c1a865b217';

UPDATE private.lettre_candidats_parties SET corps = pg_catalog.replace(corps,
  E'**\u0648\u0642\u062F \u062A\u062D\u062F\u062B \u0632\u064A\u0627\u0631\u0629 \u0631\u0642\u0627\u0628\u064A\u0629 \u062F\u0648\u0646 \u0625\u0634\u0639\u0627\u0631.** \u064A\u062F\u062E\u0644 \u0623\u062D\u062F \u0623\u0639\u0636\u0627\u0621 \u0627\u0644\u0625\u062F\u0627\u0631\u0629 \u0627\u0644\u0642\u0627\u0639\u0629 \u062F\u0648\u0646 \u0623\u0646 \u062A\u0631\u0627\u0647\u060C \u0648\u062F\u0648\u0646 \u0645\u064A\u0643\u0631\u0648\u0641\u0648\u0646 \u0648\u0644\u0627 \u0643\u0627\u0645\u064A\u0631\u0627. \u0648\u0625\u0630\u0627 \u0643\u0627\u0646\u062A \u0627\u0644\u0645\u062F\u0631\u0651\u0633\u0629 \u0627\u0645\u0631\u0623\u0629\u060C \u0641\u0627\u0644\u0632\u0627\u0626\u0631 \u062F\u0627\u0626\u0645\u064B\u0627 \u0627\u0645\u0631\u0623\u0629 \u0645\u0646 \u0627\u0644\u0641\u0631\u064A\u0642\u060C \u0648\u0644\u0627 \u064A\u062F\u062E\u0644 \u0631\u062C\u0644 \u0623\u0628\u062F\u064B\u0627.',
  E'**\u0648\u0644\u0644\u0625\u062F\u0627\u0631\u0629 \u0623\u0646 \u062A\u0646\u0636\u0645 \u0625\u0644\u0649 \u0642\u0627\u0639\u062A\u0643 \u0623\u062B\u0646\u0627\u0621 \u0627\u0644\u062F\u0631\u0633.** \u064A\u0638\u0647\u0631 \u0627\u0633\u0645\u0647\u0627 \u062D\u064A\u0646\u0647\u0627 \u00AB\u0627\u0644\u0625\u062F\u0627\u0631\u0629\u00BB\u060C \u0641\u062A\u0631\u0627\u0647\u0627 \u0623\u0646\u062A \u0648\u064A\u0631\u0627\u0647\u0627 \u0637\u0644\u0627\u0628\u0643. \u0642\u062F \u062A\u0633\u0627\u0639\u062F\u0643 \u0623\u0648 \u062A\u062E\u0627\u0637\u0628 \u0627\u0644\u0641\u0635\u0644\u060C \u0648\u0625\u0630\u0627 \u062A\u0643\u0631\u0631 \u0627\u0646\u0642\u0637\u0627\u0639 \u0627\u062A\u0635\u0627\u0644\u0643 \u0623\u0633\u0646\u062F\u062A \u0647\u0630\u0627 \u0627\u0644\u062F\u0631\u0633 \u0648\u062D\u062F\u0647 \u0625\u0644\u0649 \u0632\u0645\u064A\u0644 \u0644\u0643. \u0648\u064A\u0628\u0642\u0649 \u0627\u0644\u0641\u0635\u0644 \u0641\u0635\u0644\u0643\u060C \u0648\u064A\u064F\u062D\u0633\u0628 \u0644\u0643 \u0648\u0642\u062A\u0643.\n\n**\u0648\u0642\u062F \u062A\u062D\u062F\u062B \u0623\u064A\u0636\u064B\u0627 \u0632\u064A\u0627\u0631\u0629 \u0631\u0642\u0627\u0628\u064A\u0629 \u062F\u0648\u0646 \u0625\u0634\u0639\u0627\u0631.** \u0647\u0630\u0627 \u0627\u0644\u0632\u0627\u0626\u0631 \u0644\u0627 \u062A\u0631\u0627\u0647\u060C \u0648\u0644\u0627 \u0645\u064A\u0643\u0631\u0648\u0641\u0648\u0646 \u0644\u0647 \u0648\u0644\u0627 \u0643\u0627\u0645\u064A\u0631\u0627. \u0648\u0625\u0630\u0627 \u0643\u0627\u0646\u062A \u0627\u0644\u0645\u062F\u0631\u0651\u0633\u0629 \u0627\u0645\u0631\u0623\u0629\u060C \u0641\u0627\u0644\u0632\u0627\u0626\u0631 \u0641\u064A \u0647\u0630\u0647 \u0627\u0644\u0632\u064A\u0627\u0631\u0629 \u062F\u0627\u0626\u0645\u064B\u0627 \u0627\u0645\u0631\u0623\u0629 \u0645\u0646 \u0627\u0644\u0641\u0631\u064A\u0642\u060C \u0648\u0644\u0627 \u064A\u0642\u0648\u0645 \u0628\u0647\u0627 \u0631\u062C\u0644 \u0623\u0628\u062F\u064B\u0627.')
 WHERE langue = 'ar' AND version = '2026-12-18' AND code = 'p10' AND pg_catalog.md5(corps) = '6d490497de815743be23c63ac5acb067';

DO $controle$
BEGIN
  IF (SELECT pg_catalog.count(*) FROM private.lettre_candidats_parties
       WHERE version = '2026-12-18' AND code = 'p10'
         AND (corps LIKE E'%\u00AB Direction \u00BB%' OR corps LIKE '%"Management"%' OR corps LIKE E'%\u00AB\u0627\u0644\u0625\u062F\u0627\u0631\u0629\u00BB%')) <> 3 THEN
    RAISE EXCEPTION 'guide : la partie 10 n''a pas ete reecrite dans les trois langues';
  END IF;
END
$controle$;
