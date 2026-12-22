-- CANAL-SUPPORTS (directeur, 23/12/2026 : « la bibliothèque va contenir après des supports payants qui ne sont pas la
-- propriété de l'académie, mais une collaboration »).
-- Une règle d'accès de plus pour un document de la Bibliothèque : « achat ». Elle est seule dans son fichier parce que
-- Postgres n'accepte pas qu'une valeur ajoutée serve dans la même transaction.
-- Tant qu'aucune porte ne la nomme, elle est fermée à tous sauf la direction : un document payant ne peut pas s'ouvrir
-- par oubli. La migration 20261226110000 l'ouvre à la famille qui a payé.
ALTER TYPE public.library_access_policy ADD VALUE IF NOT EXISTS 'achat';
