-- Les textes des contrats, version 2026-12-24, morceau 3 sur 3.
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
               AND (m.sorte, m.langue) IN (('family_service_contract', 'en'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-24', v.langue,
       v.corps,
       v.points::jsonb
  FROM (VALUES
  ('family_service_contract', 'en', $texte$This agreement is between Rewayah Academy and the person who enrols and pays: a parent, a guardian, or an adult student enrolling for themselves. The prices and time limits shown are those that apply on the day you sign.

1. Who this agreement is between
Rewayah Academy Ltd is a company registered in England and Wales (company number 16624644). Its registered office is at 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, United Kingdom. It is represented by {signataire}, {signataire_fonction}. You can reach us through the app's messages or at {contact}. In this agreement, "we" and "us" mean the academy.
You are {nom}, registration number {matricule}. The students you are enrolling are listed at the top of this agreement.

2. What we provide
We provide live online Quran lessons in our app, covering reading, recitation and memorisation, with the basic rules of tajwid.
A children's class (ages 6 to 17) has {seances_semaine} a week of {duree_enfant} each, with no more than {capacite_enfant} students. An adult class (ages 18 and over) has {seances_semaine} a week of {duree_adulte} each, with no more than {capacite_adulte} students. These times include the break. Private lessons are for one student, on request: up to {individuel_seances} a week of {individuel_duree} each. Their days, time and price are confirmed in writing before you pay.
Each class keeps the same days, time and teacher. If the teacher is away or late, a teacher we have vetted takes the session.
Our programme is taught in stages. We cannot promise that a student will reach a particular level by a particular date, as that also depends on their own work.

3. Who can enrol
A child must be enrolled by an adult who is responsible for them. By signing, you confirm that you are that adult, that you make the decisions and the payments, and that the information you give us is correct.
We never place anyone under 18 in an adult class. A student who turns 18 moves to the adult plan, and we will let you know beforehand.

4. Before the first lesson
You choose the days and time, then pay for the first month within {premier_paiement}. We put the class together and assign the teacher.
If no class starts, or if you withdraw your request before the first lesson, we refund the first month in full.

5. Price
In a class, the price is {prix_enfant} a month for a child and {prix_adulte} a month for an adult. For private lessons, it is {individuel_prix_enfant} a month for a child and {individuel_prix_adulte} a month for an adult. All prices are in {devise}. No tax is currently added, so the price you see is the price you pay. If tax ever has to be added in your country, we will show it before you pay. Your bank may apply its own exchange rate and charges.
Within one family, the second student enrolled receives a discount of {remise_2}, and each further student a discount of {remise_3}. The management may agree a reduced price, which is then shown in your account.
If a student starts partway through a month, you pay only for the sessions that remain.

6. Paying month by month
Each month is a separate purchase. Nothing is taken automatically: you make each payment yourself in the app, for up to {mois_max} at a time, and you see the price before you pay.
We send reminders before each month begins. If the month has not been paid for, the student can still attend for the first few days. Access to sessions then stops, on day {jour_suspension} of the month at the earliest. We hold the student's place until day {jour_place}, after which it may be offered to someone else. You are welcome back later, with no enrolment fee, in any class with a place available.
You do not owe us for a month that you have not paid for and the student has not attended. Just tell the management, and it will be cancelled.

7. Your right to cancel within {retractation}
You have {retractation} to change your mind, without giving a reason. This period starts the day after your first payment. To cancel, write to us in the app or at {contact}. You can use the message at the end of this agreement.
We will refund what you have paid, less any sessions already attended. The value of a session is the monthly price divided by {seances_mois}. We will refund you by the same payment method within 14 days of your message.
When you sign, we will ask you separately whether you want lessons to begin before this period ends.

8. Stopping lessons
You can stop at any time, for any reason and at no cost, by writing to us in the app or at {contact}. Lessons continue until the end of the month you have paid for, and then they stop. We will confirm this in writing, and your account stays open so that you can look back at past records.
We may also end this agreement by telling you {preavis_fin} in advance and explaining why. We will then refund anything you have paid for that the student has not attended. If anyone puts a student or teacher at risk, we may end it immediately.

9. Taking a break
A break lasts one full calendar month. Ask the management at least {pause_preavis} before the month begins. You can take up to {pause_max} of breaks in any {pause_fenetre}. You pay nothing during a break, and we keep the student's place.

10. Missed sessions, cancellations and closures
We do not refund sessions the student misses, because their place in the class has been kept for them. They catch up on their own from what the class covered.
If we or the teacher cancel a session, we still owe it to the student: we move it to another date for as long as they are enrolled. Once the {retractation} in clause 7 have passed, we do not refund its price. If you choose to stop before the new date, the session is neither moved nor refunded.
The academy closes for up to {fermeture_ramadan} at the end of Ramadan and for Eid al-Fitr, and for up to {fermeture_aid} around Eid al-Adha. We announce the dates in advance.

11. What we ask of students and families
Students should attend on time, in a quiet place, using a device with a camera and microphone. Everyone is expected to treat the teacher and the other students with respect.
No one may film, photograph or record a session, or share their account. Please contact the teacher only through the app. Teachers are not allowed to give you private contact details or accept money.

12. Keeping children safe
We check the identity of every teacher before giving them a class, and every teacher signs a code of conduct. Men teach boys and men, and women teach girls and women. There is one exception: to avoid losing a session, a teacher of the other gender may cover it on the day.
If anything worries you, write to us straight away. If a child is in immediate danger, call your local emergency services first.

13. Visits and recording
Someone from the academy may sit in on a live session to protect students and check the quality of teaching. They do not speak and they record nothing.
A parent may observe their own child's session, for up to {visites_parent} per session of {visite_parent_duree} each, with no microphone or camera. They hear the teacher and any students who speak, which may include yours.
We do not currently record sessions. If we ever wish to, we will first tell you why, how long recordings would be kept and who could listen to them, and we will ask for your consent.

14. Personal data
We use your data and the student's to provide lessons, follow progress, issue invoices, protect students and meet our legal obligations. We comply with UK data protection law (the UK GDPR and the Data Protection Act 2018) and, where it applies, the EU GDPR.
Taking Quran lessons may reveal a family's religion, which the law treats as especially sensitive information. We ask for your consent to this separately when you sign. You may withdraw it at any time, but we will then no longer be able to provide lessons.
We never make a child's information public or show it to other families. Within a class, students see one another's first names.
You may ask to see, correct, erase or restrict the use of this data, and we will reply within one month. You may also complain to the data protection authority in your country or, in the UK, to the ICO. We keep invoices and payment records for 6 years, as UK accounting law requires. The "Privacy" page explains the rest.

15. Our responsibilities to each other
We provide lessons with reasonable care and skill, as the law requires. If we fall short, you may ask us to repeat the session or reduce its price.
Neither of us is responsible for a loss of internet or power on the other's side, or for events beyond our reasonable control.
Nothing in this agreement limits your legal rights as a consumer.

16. Changes to the price or to this agreement
We will write to you at least {preavis_prix} before any new price or new version of this agreement applies. It will never affect a month you have already paid for. If you do not accept it, you can stop before it takes effect, at no cost.

17. Disputing a payment with your bank
Please write to us first: asking us for a refund costs you nothing. If you dispute a payment with your bank, access is suspended for the students concerned while the bank looks into it. If the bank decides in our favour, access is restored. If it decides in yours, the payment is returned to you, and the fee our payment provider charges us is added to your family's account.

18. If we disagree
Please write to us first. You will have a written reply within {reponse}.
This agreement is governed by the law of England and Wales. If you live elsewhere, you keep the protection of the mandatory rules of your own country and may bring a claim in its courts.

19. Languages
This agreement is available in English, French and Arabic. The version you sign is the one that binds you. If a sentence can be read in two ways, the meaning that favours you applies.

20. Signature and verification
We have already signed this agreement, through {signataire}, {signataire_fonction}. You sign it in the app by typing your full name. We record the date and time, the language you read it in and a digital fingerprint of the text.
Every printed copy carries a code and a QR code that anyone can check at rewayahacademy.com/en/verifier. The page confirms whether we issued the document, when we issued it and whether it is still valid. It does not show your contact details or any amounts.

Cancellation message you can use
"I have changed my mind and would like to cancel my enrolment. Student's first name: … Date of my first payment: … My name: … Date: …"$texte$,
   $points$[{"titre": "You pay month by month", "texte": "{prix_enfant} a month for a child, {prix_adulte} for an adult, in a class. Nothing is taken automatically."}, {"titre": "Private lessons, on request", "texte": "One student with the teacher, for up to {individuel_seances} of {individuel_duree} a week. {individuel_prix_enfant} a month for a child, {individuel_prix_adulte} for an adult."}, {"titre": "{retractation} to change your mind", "texte": "After your first payment, you can cancel without giving a reason. We refund what you have paid, less any sessions already attended."}, {"titre": "Stop whenever you like", "texte": "No cost and no reason needed. Lessons continue until the end of the month you have paid for."}, {"titre": "Sessions the student misses are not refunded", "texte": "Their place in the class has been kept for them. If we cancel a session, we still owe it to you and move it to another date."}, {"titre": "Children are protected", "texte": "We check teachers' identities, sit in on sessions and allow no private contact. Sessions are not currently recorded."}, {"titre": "Your legal rights are unaffected", "texte": "Nothing in this agreement limits the rights you have under the law of your country."}]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'en',
       '643fabdec84519b4189e8f1ee17e4d1f' || '9fb9900aaecebab77d3f7ee7ee679726',
       'ff9e358cace3b5c02a0be31e0fb0ee9d' || '71b627fcb6d29b3f9cdaa44f738a6448')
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

-- La version se pose avec ses trois langues. La poser ne demande rien a personne : elle remplace celle en vigueur quand la
-- direction la signe dans l'application. Le contrat de l'enseignant ne bouge pas.
DO $version$
DECLARE
  v_avant jsonb := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v);
  l text;
BEGIN
  IF (SELECT pg_catalog.count(*) FROM private.contrats_modeles m
       WHERE m.sorte = 'family_service_contract' AND m.version = '2026-12-24') <> 3 THEN
    RAISE EXCEPTION 'contrats : il manque une langue, rien n''est installe';
  END IF;
  INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES ('family_service_contract', '2026-12-24', NULL);
  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est installe.
  FOREACH l IN ARRAY ARRAY['fr', 'en', 'ar'] LOOP
    PERFORM private.contrat_rendre('family_service_contract', '2026-12-24', l, private.contrat_chiffres(), NULL, NULL);
  END LOOP;
  IF v_avant IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v WHERE (v.sorte, v.version) <> ('family_service_contract', '2026-12-24')) THEN
    RAISE EXCEPTION 'contrats : une autre version a bouge, rien n''est installe';
  END IF;
END
$version$;
