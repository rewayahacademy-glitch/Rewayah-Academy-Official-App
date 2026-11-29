-- GE V1-S-ANTIFUITE (29/11/2026) : DECISIONS-ARBITREES C1 et C1 bis, CONTRAT-V1 §3.6.
--
-- Directeur : empecher l'echange de numeros entre enseignants ou membres de la direction et les familles
-- (« l'admin ne fait pas partie »), archives retrouvables en cas de litige, « a consommer avec moderation pour ne
-- pas qu'on devienne paranos ».
--
-- Ce que fait le lot :
--   * `private.af_detecter` repere, par expressions regulieres (aucune IA), les numeros de telephone, adresses
--     e-mail, liens et pseudos de messageries externes dans un message ; `private.af_masquer` les remplace par le
--     signe convenu ⟦contact masqué⟧ ; `private.af_filtrer` decide si l'auteur est filtre et rend le texte a
--     enregistrer. Le filtre s'applique dans les DEUX sens des fils (`classe`, `eleve`, `dossier`) entre le
--     personnel (enseignant, associe, comptable) et les familles ou eleves : un enseignant qui ecrit a une famille,
--     et une famille qui ecrit a son enseignant (decision du pilote du 29/11/2026, par delegation de C1 bis). Jamais
--     au role `admin`, jamais a Praxis (compte officiel), jamais aux fils `candidature`, `remplacement`,
--     `profilPaiement`, jamais aux fils famille <-> direction (autre partie « equipe »).
--     Corrections de la relecture du 29/11/2026 (faux positifs : annees scolaires, listes de pages ou de versets,
--     « at school. Me », « madame.me », « @Yassine », « v.10 »...) et le signe court ⟦…⟧ quand le texte masque
--     depasserait 5000 signes (le message n'est jamais tronque).
--   * Delai de 8 secondes : l'application rejoue un envoi qui n'a pas repondu apres 1, 3 puis 8 secondes, sous la MEME
--     cle d'idempotence ; le rejeu retrouve le message deja enregistre (jamais un second masquage, jamais un second
--     signalement) et rend de nouveau `masque: true`. Tant que le serveur n'a pas repondu, l'ecran de l'expediteur
--     montre ce qu'il a tape ; le texte masque remplace la bulle locale a la reponse.
--   * `private.com_envoyer_message_interne` est retouchee par ancrage (seul lot autorise) : le texte passe par le
--     filtre juste avant l'INSERT ; `public.com_messages` enregistre le texte masque ; l'original va dans
--     `private.com_messages_originaux`. La reponse gagne `masque: true` (la porte humaine
--     `public.com_envoyer_message` rend la reponse de l'interne telle quelle : elle n'a pas besoin d'etre retouchee).
--   * `private.af_signalements` : un signalement par message masque ; l'expediteur est prevenu une seule fois
--     (`contact_masque`), les responsables sont prevenus (`fuite_signalee`) au plus une fois par expediteur, fil et
--     24 heures.
--   * Aucun blocage de compte, aucun message refuse. Si le filtre ou ses effets echouent, le message part tel quel et
--     l'echec est journalise (`private.ge_journal`, code `filtre_en_echec` ou `effets_en_echec`, avec l'original).
--   * Cinq fonctions publiques : lister_signalements_contact, lire_signalement_contact, traiter_signalement_contact,
--     lire_fil_litige (lecture tracee, motif obligatoire), echanges_enseignant_famille (jamais le texte).
--
-- Faux positifs ecartes avant detection : heures (18h30, 18:30), dates (28/11/2026, 2026-11-28, 28.11.2026),
-- numeros de verset et de page (2:255, page 604), prix groupes par milliers avec devise, matricules RA-26-4817,
-- references CAND-01482, noms de messageries cites seuls.
--
-- Position des passages masques (champ `masques`) : `debut` est la position du premier signe dans le texte
-- d'origine (1 = premier signe), `longueur` le nombre de signes.
--
-- FICHIER SANS EFFACEMENT. Sans BEGIN/COMMIT de premier niveau. Une ancre trouvee une seule fois, sinon echec.
-- A installer apres le socle `20261210115000` et apres tous les autres lots serveur (elle retouche l'envoi de tous
-- les messages) ; essai d'un message reel juste apres l'installation.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.ge_journal') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR pg_catalog.to_regclass('private.capacites_catalogue') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_reponse(boolean,text,jsonb,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_dernier_decideur(text,uuid,text[])') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_personne(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_responsables(text,uuid,jsonb,text,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : le socle 20261210115000 manque (journal, catalogues, garde ou notifications)';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.capacites_catalogue
       WHERE code IN ('messages.signalements_contact', 'messages.lire_litige', 'eleves.voir')) <> 3 THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : capacites messages.signalements_contact, messages.lire_litige ou eleves.voir absentes du catalogue';
  END IF;
  IF pg_catalog.to_regprocedure('private.com_envoyer_message_interne(uuid,text,uuid,uuid,text,uuid,boolean)') IS NULL
     OR pg_catalog.to_regclass('public.com_messages') IS NULL
     OR pg_catalog.to_regclass('private.comptes_officiels') IS NULL THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : la messagerie (com_envoyer_message_interne, com_messages, comptes_officiels) manque';
  END IF;
  IF pg_catalog.to_regclass('private.af_signalements') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : deja installe';
  END IF;
END
$preflight$;

-- ============================================================
-- 1. Tables (RLS active, aucun droit pour les roles de l'API)
-- ============================================================

CREATE TABLE private.com_messages_originaux (
  message_id uuid PRIMARY KEY REFERENCES public.com_messages (id),
  texte_original text NOT NULL,
  masques jsonb NOT NULL CHECK (pg_catalog.jsonb_typeof(masques) = 'array'),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.com_messages_originaux ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.com_messages_originaux FROM PUBLIC, anon, authenticated, service_role, agent_ro;

CREATE TABLE private.af_signalements (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  message_id uuid NOT NULL UNIQUE REFERENCES public.com_messages (id),
  fil_id uuid NOT NULL REFERENCES public.com_fils (id),
  auteur_id uuid NOT NULL REFERENCES public.profiles (id),
  foyer_id uuid,
  types text[] NOT NULL,
  nombre integer NOT NULL CHECK (nombre >= 1),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  traite_le timestamptz,
  traite_par uuid REFERENCES public.profiles (id),
  decision text CHECK (decision IN ('sans_suite', 'rappel_fait', 'a_suivre')),
  note text CHECK (note IS NULL OR pg_catalog.length(pg_catalog.btrim(note)) BETWEEN 3 AND 500),
  CONSTRAINT af_signalements_traite_coherent CHECK ((traite_le IS NULL) = (decision IS NULL))
);
CREATE INDEX af_signalements_cree_idx ON private.af_signalements (cree_le DESC, id DESC);
CREATE INDEX af_signalements_auteur_fil_idx ON private.af_signalements (auteur_id, fil_id, cree_le DESC);
ALTER TABLE private.af_signalements ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.af_signalements FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- Qui a deja ete prevenu une fois (« contact_masque ») : une ligne par expediteur.
CREATE TABLE private.af_prevenus (
  auteur_id uuid PRIMARY KEY REFERENCES public.profiles (id),
  prevenu_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.af_prevenus ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.af_prevenus FROM PUBLIC, anon, authenticated, service_role, agent_ro;

COMMENT ON TABLE private.com_messages_originaux IS
  'GE-ANTIFUITE (C1) : texte d''origine d''un message dont un contact a ete masque. Lisible par lire_signalement_contact et lire_fil_litige seulement (lecture tracee).';
COMMENT ON TABLE private.af_signalements IS
  'GE-ANTIFUITE (C1 bis) : un signalement par message dont un contact a ete masque ; traite par la direction.';

-- ============================================================
-- 2. Detection (fonctions pures, sans acces aux tables)
-- ============================================================

-- Positions de toutes les occurrences d'un motif : [{type, debut, longueur}]. Les 200 premieres sont rendues une a
-- une ; si p_bloc est vrai (detection), la 201e et tout ce qui la suit sont rendus d'un seul bloc jusqu'a la fin du
-- texte : un message qui repete un motif plus de 200 fois n'echappe pas au masque. Pour une neutralisation
-- (p_bloc faux) la suite est simplement laissee : au pire un faux positif de plus, jamais une fuite.
CREATE FUNCTION private.af_positions(p_texte text, p_motif text, p_type text, p_flags text DEFAULT 'i',
                                     p_bloc boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_n integer := 1;
  v_d integer;
  v_f integer;
  v_r jsonb := '[]'::jsonb;
BEGIN
  LOOP
    v_d := pg_catalog.regexp_instr(p_texte, p_motif, 1, v_n, 0, p_flags);
    EXIT WHEN v_d IS NULL OR v_d = 0;
    IF v_n > 200 THEN
      IF p_bloc THEN
        v_r := v_r || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
          'type', p_type, 'debut', v_d, 'longueur', pg_catalog.length(p_texte) - v_d + 1));
      END IF;
      EXIT;
    END IF;
    v_f := pg_catalog.regexp_instr(p_texte, p_motif, 1, v_n, 1, p_flags);
    v_r := v_r || pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('type', p_type, 'debut', v_d, 'longueur', v_f - v_d));
    v_n := v_n + 1;
  END LOOP;
  RETURN v_r;
END
$f$;

-- Remplace chaque occurrence par des caracteres de remplissage (chr(1)) de MEME longueur : les positions restent
-- celles du texte d'origine, et le remplissage ne ressemble a aucun motif.
CREATE FUNCTION private.af_neutraliser(p_texte text, p_motif text, p_flags text DEFAULT 'i')
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_t text := p_texte;
  e jsonb;
BEGIN
  FOR e IN SELECT x FROM pg_catalog.jsonb_array_elements(private.af_positions(p_texte, p_motif, 'x', p_flags)) AS x LOOP
    v_t := overlay(v_t PLACING pg_catalog.repeat(pg_catalog.chr(1), (e ->> 'longueur')::integer)
                              FROM (e ->> 'debut')::integer FOR (e ->> 'longueur')::integer);
  END LOOP;
  RETURN v_t;
END
$f$;

-- Le texte moins ce qui ressemble a un chiffre sans en etre un (annees scolaires, heures, dates, versets, prix,
-- matricules).
CREATE FUNCTION private.af_neutre(p_texte text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_d constant text := '[0-9٠-٩۰-۹]';
  -- une annee (1300 a 1599 pour l'hegire, 2000 a 2099), en chiffres latins, arabes orientaux ou persans
  v_an constant text := '(?:(?:1[3-5]|20)[0-9]{2}|(?:١[٣-٥]|٢٠)[٠-٩]{2}|(?:۱[۳-۵]|۲۰)[۰-۹]{2})';
  v_t text := p_texte;
BEGIN
  -- matricule RA-26-4817 et reference CAND-01482
  v_t := private.af_neutraliser(v_t, '\m(cand|ra)-[0-9][0-9-]*');
  -- annees scolaires : 2026-2027, 1447-1448, ٢٠٢٦-٢٠٢٧ (et 2026-2027-2028)
  v_t := private.af_neutraliser(v_t,
    pg_catalog.replace('(?<!#)', '#', v_d) || v_an || '(?:[-–]' || v_an || ')+' || pg_catalog.replace('(?!#)', '#', v_d));
  -- dates : 2026-11-28, 28.11.2026, 28 11 2026, 28/11/2026, 28/11
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)#{4}-#{2}-#{2}(?!#)', '#', v_d));
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)#{1,2}[-. /]#{1,2}[-. /]#{4}(?!#)', '#', v_d));
  -- 28/11 et 28/11/2026, mais pas un morceau de 06/12/34/56/78 (numero ecrit avec des barres)
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)(?<!/)#{1,2}/#{1,2}(/#{4})?(?!#)(?!/#)', '#', v_d));
  -- heures : 18h30, 18:30, 18 h 30, 18h
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)#{1,2} ?[hH:] ?#{2}(?!#)', '#', v_d));
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)#{1,2} ?h(?![a-z])', '#', v_d));
  -- versets : 2:255
  v_t := private.af_neutraliser(v_t, pg_catalog.replace('(?<!#)#{1,3} ?: ?#{1,3}(?!#)', '#', v_d));
  -- prix groupes par milliers, avec ou sans centimes, devise apres ou avant
  v_t := private.af_neutraliser(v_t, pg_catalog.replace(
    '(?<!#)#{1,3}([ .,]#{3})*(,#{1,2})? ?(\$|€|£|usd|eur|cad|dollars?|euros?|dh|mad|دولار|يورو|درهم|دراهم)', '#', v_d));
  v_t := private.af_neutraliser(v_t, pg_catalog.replace(
    '(\$|€|£) ?#{1,3}([ .,]#{3})*(,#{1,2})?(?!#)', '#', v_d));
  RETURN v_t;
END
$f$;

-- Les passages a masquer, fusionnes et tries : [{type, debut, longueur}].
--
-- Compromis assumes (CONSIGNES : « a consommer avec moderation », pas de paranoia) :
--   * un numero sans prefixe (ni +, ni 00, ni 0 initial) n'est masque que s'il a 9 chiffres ou plus ET n'est pas une
--     suite de groupes de 1 a 4 chiffres separes par des espaces (versets, pages, notes, annees) ; « 6 12 34 56 78 »
--     est reconnu par une regle a part ; « 612 345 678 » ne l'est pas ;
--   * un nom de messagerie n'est masque avec ce qui le suit que si c'est un numero ou un identifiant de 5 signes ou
--     plus contenant un chiffre ou un tiret bas, ou un @pseudo ; zoom, signal, imo, snap et insta seuls ne sont plus
--     des declencheurs (mots courants) ;
--   * un @prenom seul n'est pas un pseudo (il faut un chiffre, un tiret bas ou un point dans l'identifiant).
CREATE FUNCTION private.af_detecter(p_texte text)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_d constant text := '[0-9٠-٩۰-۹]';
  v_z constant text := '[0٠۰]';
  v_dx constant text := '[0-9٠-٩۰-۹xX*•]';
  v_sep constant text := '[ .()' || pg_catalog.chr(160) || '-]';
  -- separateur d'un numero a prefixe : espace, point, tiret, parentheses ; « / » et « , » seulement colles aux chiffres
  v_sepp constant text := '(?:[ .()' || pg_catalog.chr(160) || '-]*|[/,])';
  v_n text;
  v_all jsonb := '[]'::jsonb;
  v_chiffres constant text :=
    '(?:zero|zéro|un|une|deux|trois|quatre|cinq|six|sept|huit|neuf|one|two|three|four|five|seven|eight|nine)';
  v_chiffres_ar constant text :=
    '(?:صفر|واحد|اثنين|اثنان|ثلاثة|ثلاث|أربعة|اربعة|خمسة|ستة|سبعة|ثمانية|تسعة)';
  v_local constant text := '[a-z0-9._-]+';
  v_tld constant text := '(?:com|net|org|fr|io|app|link|info|ma|dz|tn|uk|me|co)';
  v_tld_sur constant text := '(?:com|net|org|fr)';
  v_tld_nu constant text := '(?:com|net|org|io|app|link|info|fr|ma|dz|tn|eu|uk)';
  v_dot_mot constant text := '(?:\(dot\)|\[dot\]|\mdot\M|\mpoint\M)';
  v_arobase constant text := '(?:\(at\)|\[at\]|@)';
  v_at_mot constant text := '(?:\mat\M|\marobase\M|\marobaz\M)';
  v_fournisseur constant text :=
    '(?:gmail|googlemail|hotmail|outlook|yahoo|icloud|live|msn|aol|proton|protonmail|gmx|yandex|orange|free|wanadoo|sfr|laposte)';
  v_messageries constant text :=
    '(\mwhats? ?app\M|\mwatsap\M|\mwhatsap\M|\mtelegram(me)?\M|\minstagram\M|\msnapchat\M|'
    || '\mfacebook\M|\mmessenger\M|\mmessanger\M|\mtik ?tok\M|\mdiscord\M|\mskype\M|\mviber\M|\mwe ?chat\M|'
    || 'واتساب|واتس اب|واتس|تيليجرام|تليجرام|تلغرام|تيلغرام|سناب شات|انستغرام|انستقرام|إنستغرام|فيسبوك|فيس بوك|'
    || 'ماسنجر|تيك توك|تيكتوك|ديسكورد|سكايب|فايبر|وي شات|ويشات)';
  m jsonb;
  c jsonb;
  v_suite text;
  v_fin integer;
  v_id jsonb;
  r record;
  v_cur_d integer;
  v_cur_f integer;
  v_cur_t text;
  v_res jsonb := '[]'::jsonb;
BEGIN
  IF p_texte IS NULL OR p_texte = '' THEN
    RETURN '[]'::jsonb;
  END IF;
  v_n := private.af_neutre(p_texte);

  -- telephone A : precede de 0, 00 ou « + » (indicatif), 8 chiffres ou plus (chiffres arabes et persans compris)
  v_all := v_all || private.af_positions(v_n,
    '(?<!' || v_d || ')\(?' || v_z || '(?:' || v_sepp || v_d || '){7,}', 'telephone', 'i', true);
  v_all := v_all || private.af_positions(v_n,
    '(?<!' || v_d || ')\+ ?\(?' || v_d || '(?:' || v_sepp || v_d || '){7,}', 'telephone', 'i', true);
  -- numero deguise par des x : +966 5x xxx xxxx
  v_all := v_all || private.af_positions(v_n,
    '(?<!' || v_d || ')\+ ?\(?' || v_d || '{1,3}\)?(?:' || v_sep || '*' || v_dx || '){6,}', 'telephone', 'i', true);
  -- telephone B : sans prefixe, 9 chiffres ou plus, sauf une suite de groupes de 1 a 4 chiffres separes par des espaces
  FOR c IN SELECT x FROM pg_catalog.jsonb_array_elements(private.af_positions(v_n,
      '(?<!' || v_d || ')\(?' || v_d || '(?:' || v_sep || '*' || v_d || '){8,}', 'telephone', 'i', true)) AS x LOOP
    IF NOT (pg_catalog.btrim(pg_catalog.substr(v_n, (c ->> 'debut')::integer, (c ->> 'longueur')::integer),
              ' ' || pg_catalog.chr(160))
            ~ ('^' || v_d || '{1,4}(?:[ ' || pg_catalog.chr(160) || ']' || v_d || '{1,4})+$')) THEN
      v_all := v_all || pg_catalog.jsonb_build_array(c);
    END IF;
  END LOOP;
  -- telephone C : mobile ecrit sans le zero initial, par paires : 6 12 34 56 78
  v_all := v_all || private.af_positions(v_n,
    '(?<!' || v_d || ')[5-7][ .-]' || v_d || '{2}(?:[ .-]' || v_d || '{2}){3}(?!' || v_d || ')', 'telephone', 'i', true);
  -- chiffres ecrits en toutes lettres : commence par zero et 8 mots de chiffre au moins, ou 10 mots au moins
  v_all := v_all || private.af_positions(v_n,
    '\m(?:zero|zéro)\M(?:[ ,.-]+\m' || v_chiffres || '\M){7,}', 'telephone', 'i', true);
  v_all := v_all || private.af_positions(v_n,
    '\m' || v_chiffres || '\M(?:[ ,.-]+\m' || v_chiffres || '\M){9,}', 'telephone', 'i', true);
  v_all := v_all || private.af_positions(v_n,
    'صفر(?:[ ,.-]+' || v_chiffres_ar || '){7,}', 'telephone', 'i', true);
  v_all := v_all || private.af_positions(v_n,
    v_chiffres_ar || '(?:[ ,.-]+' || v_chiffres_ar || '){9,}', 'telephone', 'i', true);

  -- courriel : forme normale
  v_all := v_all || private.af_positions(p_texte,
    '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}', 'courriel', 'i', true);
  -- courriel deguise avec un signe @, (at) ou [at] : points ecrits en mots, ou colles, ou espaces (extension sure)
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' *' || v_arobase || ' *[a-z0-9-]+ *' || v_dot_mot || ' *' || v_tld || '\M', 'courriel', 'i', true);
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' *' || v_arobase || ' *[a-z0-9-]+(?: *\. *[a-z0-9-]+)* *\. *' || v_tld_sur || '\M', 'courriel', 'i', true);
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' *' || v_arobase || ' *[a-z0-9-]+\.' || v_tld || '\M', 'courriel', 'i', true);
  -- courriel deguise avec le mot « at » ou « arobase » : un mot courant, donc plus strict. Le point doit etre un mot
  -- (dot, point) ; un point ecrit « . » ne compte que colle au domaine (jamais « at school. Me and ») ou avec un
  -- fournisseur connu et une extension sure.
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' +' || v_at_mot || ' +[a-z0-9-]+ *' || v_dot_mot || ' *' || v_tld || '\M', 'courriel', 'i', true);
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' +' || v_at_mot || ' +[a-z0-9-]+\.(?:com|net|org|fr|io|app|link|info|ma|dz|tn|uk)\M', 'courriel', 'i', true);
  v_all := v_all || private.af_positions(p_texte,
    v_local || ' +' || v_at_mot || ' +' || v_fournisseur || ' *\. *' || v_tld_sur || '\M', 'courriel', 'i', true);
  v_all := v_all || private.af_positions(p_texte, '\m(point|dot) +(com|net|org)\M', 'courriel', 'i', true);

  -- lien
  v_all := v_all || private.af_positions(p_texte, 'https?://[^[:space:]]+', 'lien', 'i', true);
  v_all := v_all || private.af_positions(p_texte, '\mwww\.[^[:space:]]+', 'lien', 'i', true);
  v_all := v_all || private.af_positions(p_texte,
    '\m(zoom\.us|discord\.gg|youtu\.be|t\.me|wa\.me|bit\.ly)(/[^[:space:]]*)?', 'lien', 'i', true);
  -- domaine nu : l'extension doit etre ecrite en minuscules (ou tout en majuscules), pour ne pas masquer
  -- « Bonjour.Me voila » ; au moins 2 signes avant le point ; .me et .co ne sont plus des extensions de domaine nu
  -- (« madame.me voici », « Merci.co ») ; wa.me et t.me restent masques ci-dessus.
  v_all := v_all || private.af_positions(p_texte,
    '(?<![A-Za-z0-9@.-])(?:[A-Za-z0-9-]+\.)*[A-Za-z0-9-]{2,}\.' || v_tld_nu || '(?![A-Za-z0-9])(/[^[:space:]]*)?',
    'lien', '', true);
  v_all := v_all || private.af_positions(p_texte,
    '(?<![A-Za-z0-9@.-])(?:[A-Z0-9-]+\.)*[A-Z0-9-]{2,}\.(?:COM|NET|ORG|IO|APP|LINK|INFO|FR|MA|DZ|TN|EU|UK)(?![A-Za-z0-9])(/[^[:space:]]*)?',
    'lien', '', true);

  -- pseudo : @identifiant avec un chiffre, un tiret bas ou un point au milieu (jamais un @prenom seul)
  v_all := v_all || private.af_positions(v_n,
    '(?<![A-Za-z0-9_.@])@(?=[A-Za-z0-9_]*[0-9_]|[A-Za-z0-9_]+\.[A-Za-z0-9_])[A-Za-z0-9_]{2}[A-Za-z0-9_.]*[A-Za-z0-9_]',
    'pseudo', 'i', true);

  -- pseudo : un nom de messagerie suivi, dans les 40 signes, d'un numero (6 chiffres ou plus), d'un @pseudo ou d'un
  -- identifiant de 5 signes ou plus contenant un chiffre ou un tiret bas. Le nom seul n'est pas masque.
  FOR m IN SELECT x FROM pg_catalog.jsonb_array_elements(private.af_positions(v_n, v_messageries, 'x')) AS x LOOP
    v_fin := (m ->> 'debut')::integer + (m ->> 'longueur')::integer;
    v_suite := pg_catalog.substr(v_n, v_fin, 40);
    FOR v_id IN SELECT x FROM pg_catalog.jsonb_array_elements(
      private.af_positions(v_suite, '\+?\(?' || v_d || '(' || v_sep || '*' || v_d || '){5,}', 'pseudo')
      || private.af_positions(v_suite, '(?<![A-Za-z0-9_.])@[A-Za-z0-9_.]{2,}[A-Za-z0-9_]', 'pseudo', '')
      || private.af_positions(v_suite,
           '(?<![A-Za-z0-9_.@])(?=[A-Za-z0-9_.]*[0-9_])[A-Za-z0-9_.]{4,}[A-Za-z0-9_]', 'pseudo', '')
    ) AS x LOOP
      v_all := v_all || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
        'type', 'pseudo', 'debut', (v_id ->> 'debut')::integer + v_fin - 1, 'longueur', (v_id ->> 'longueur')::integer));
    END LOOP;
  END LOOP;

  -- fusion des passages qui se chevauchent
  FOR r IN SELECT (x ->> 'type') AS t, (x ->> 'debut')::integer AS d, (x ->> 'longueur')::integer AS l
             FROM pg_catalog.jsonb_array_elements(v_all) AS x
            ORDER BY (x ->> 'debut')::integer, (x ->> 'longueur')::integer DESC LOOP
    IF v_cur_d IS NULL THEN
      v_cur_d := r.d; v_cur_f := r.d + r.l - 1; v_cur_t := r.t;
    ELSIF r.d <= v_cur_f THEN
      v_cur_f := GREATEST(v_cur_f, r.d + r.l - 1);
    ELSE
      v_res := v_res || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
        'type', v_cur_t, 'debut', v_cur_d, 'longueur', v_cur_f - v_cur_d + 1));
      v_cur_d := r.d; v_cur_f := r.d + r.l - 1; v_cur_t := r.t;
    END IF;
  END LOOP;
  IF v_cur_d IS NOT NULL THEN
    v_res := v_res || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'type', v_cur_t, 'debut', v_cur_d, 'longueur', v_cur_f - v_cur_d + 1));
  END IF;
  RETURN v_res;
END
$f$;

-- Le texte avec chaque passage remplace par le signe convenu. Le signe long est celui de l'ecran ; le signe court
-- (⟦…⟧) ne sert que si le texte masque depasserait 5000 signes (un passage de 8 chiffres devient plus long).
CREATE FUNCTION private.af_masquer(p_texte text, p_masques jsonb, p_signe text DEFAULT '⟦contact masqué⟧')
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_res text := '';
  v_pos integer := 1;
  e jsonb;
BEGIN
  FOR e IN SELECT x FROM pg_catalog.jsonb_array_elements(p_masques) AS x
            ORDER BY (x ->> 'debut')::integer LOOP
    v_res := v_res || pg_catalog.substr(p_texte, v_pos, (e ->> 'debut')::integer - v_pos) || p_signe;
    v_pos := (e ->> 'debut')::integer + (e ->> 'longueur')::integer;
  END LOOP;
  RETURN v_res || pg_catalog.substr(p_texte, v_pos);
END
$f$;

-- ============================================================
-- 3. Qui est filtre, filtre, effets
-- ============================================================

-- Filtre requis, dans les DEUX sens (decision du pilote du 29/11/2026, par delegation, DECISIONS-ARBITREES C1 bis :
-- « empecher l'echange de numeros entre enseignants ou membres de la direction et les familles ») :
--   * sens 1 : l'auteur est enseignant, associe ou comptable et le fil a, en face de lui, une famille ou un eleve ;
--   * sens 2 : l'auteur est un tuteur ou un eleve et le fil a, en face de lui, un enseignant, un associe ou un
--     comptable (profil nominatif) : la famille qui donne son numero a l'enseignant est masquee aussi.
-- Jamais : un compte officiel (Praxis) de l'un ou l'autre cote, le role `admin` (super administrateur), un fil dont
-- l'autre partie est « equipe » (famille <-> direction), les fils de candidature, de remplacement et de paiement.
CREATE FUNCTION private.af_filtre_requis(p_auteur uuid, p_role text, p_fil_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p_auteur)
     AND EXISTS (
       SELECT 1 FROM public.com_fils f
        WHERE f.id = p_fil_id
          AND f.type_objet NOT IN ('candidature', 'remplacement', 'profilPaiement')
          AND (
            (coalesce(p_role IN ('teacher', 'associe', 'accountant'), false)
             AND (f.partie_a_nature = 'foyer'
                  OR (f.partie_a_nature = 'profil' AND f.partie_a_id <> p_auteur
                      AND EXISTS (SELECT 1 FROM public.profiles x
                                   WHERE x.id = f.partie_a_id AND x.role::text IN ('guardian', 'student')))
                  OR (f.partie_b_nature = 'profil' AND f.partie_b_id <> p_auteur
                      AND EXISTS (SELECT 1 FROM public.profiles x
                                   WHERE x.id = f.partie_b_id AND x.role::text IN ('guardian', 'student')))))
            OR
            (coalesce(p_role IN ('guardian', 'student'), false)
             AND f.partie_b_nature = 'profil' AND f.partie_b_id <> p_auteur
             AND EXISTS (SELECT 1 FROM public.profiles x
                          WHERE x.id = f.partie_b_id AND x.role::text IN ('teacher', 'associe', 'accountant')
                            AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o2 WHERE o2.profile_id = x.id)))));
$f$;

-- Le foyer d'un fil : la partie famille, ou le foyer de l'eleve adulte.
CREATE FUNCTION private.af_foyer_du_fil(p_fil_id uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT CASE WHEN f.partie_a_nature = 'foyer' THEN f.partie_a_id
              ELSE (SELECT x.household_id FROM public.profiles x
                     WHERE x.id IN (f.partie_a_id, f.partie_b_id) AND x.role::text IN ('guardian', 'student')
                     ORDER BY x.id LIMIT 1) END
    FROM public.com_fils f WHERE f.id = p_fil_id;
$f$;

-- Journalise un echec du filtre ou de ses effets, sans jamais lever d'exception.
CREATE FUNCTION private.af_echec(p_code text, p_auteur uuid, p_fil uuid, p_message uuid, p_sqlstate text,
                                 p_erreur text, p_details jsonb DEFAULT '{}'::jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
BEGIN
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, details)
  VALUES ('af_filtrer', p_auteur, 'message', p_message, 'refuse', p_code,
          pg_catalog.jsonb_build_object('fil', p_fil, 'sqlstate', p_sqlstate, 'erreur', p_erreur)
          || coalesce(p_details, '{}'::jsonb));
EXCEPTION WHEN OTHERS THEN
  NULL;
END
$f$;

-- Le filtre : rend {"texte": <a enregistrer>, "original": <texte nettoye>, "masques": [...], "filtre": bool}.
-- Ne leve jamais d'exception : en cas d'echec le texte part tel quel et l'echec est journalise.
CREATE FUNCTION private.af_filtrer(p_auteur uuid, p_role text, p_fil_id uuid, p_texte text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_o text := pg_catalog.btrim(p_texte);
  v_m jsonb;
  v_t text;
BEGIN
  IF v_o IS NULL OR v_o = '' OR NOT private.af_filtre_requis(p_auteur, p_role, p_fil_id) THEN
    RETURN pg_catalog.jsonb_build_object('texte', v_o, 'original', v_o, 'masques', '[]'::jsonb, 'filtre', false);
  END IF;
  v_m := private.af_detecter(v_o);
  IF pg_catalog.jsonb_array_length(v_m) = 0 THEN
    RETURN pg_catalog.jsonb_build_object('texte', v_o, 'original', v_o, 'masques', '[]'::jsonb, 'filtre', true);
  END IF;
  -- Un passage court (8 chiffres) devient plus long avec le signe : si le texte masque depasse la limite de 5000
  -- signes, on met le signe court, jamais plus long qu'un passage ; le message n'est JAMAIS tronque.
  v_t := private.af_masquer(v_o, v_m);
  IF pg_catalog.length(v_t) > 5000 THEN
    v_t := private.af_masquer(v_o, v_m, '⟦…⟧');
  END IF;
  RETURN pg_catalog.jsonb_build_object('texte', v_t, 'original', v_o, 'masques', v_m, 'filtre', true);
EXCEPTION WHEN OTHERS THEN
  PERFORM private.af_echec('filtre_en_echec', p_auteur, p_fil_id, NULL, SQLSTATE, SQLERRM);
  RETURN pg_catalog.jsonb_build_object('texte', v_o, 'original', v_o, 'masques', '[]'::jsonb, 'filtre', false, 'echec', true);
END
$f$;

-- Les effets d'un message masque, apres son enregistrement : original archive, signalement, journal, prevenir
-- l'expediteur une fois, prevenir les responsables. Ne leve jamais d'exception : en cas d'echec, l'original est
-- conserve dans le journal.
CREATE FUNCTION private.af_enregistrer(p_message uuid, p_auteur uuid, p_role text, p_fil_id uuid, p_filtre jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_masques jsonb := p_filtre -> 'masques';
  v_types text[];
  v_nombre integer := pg_catalog.jsonb_array_length(p_filtre -> 'masques');
  v_foyer uuid;
  v_deja boolean;
  v_n integer;
  v_dest text;
  v_prenom text;
BEGIN
  BEGIN
    v_types := ARRAY(SELECT DISTINCT x ->> 'type' FROM pg_catalog.jsonb_array_elements(v_masques) AS x ORDER BY 1);
    v_foyer := private.af_foyer_du_fil(p_fil_id);
    INSERT INTO private.com_messages_originaux (message_id, texte_original, masques)
    VALUES (p_message, p_filtre ->> 'original', v_masques);
    v_deja := EXISTS (SELECT 1 FROM private.af_signalements s
                       WHERE s.auteur_id = p_auteur AND s.fil_id = p_fil_id
                         AND s.cree_le > pg_catalog.clock_timestamp() - interval '24 hours');
    INSERT INTO private.af_signalements (message_id, fil_id, auteur_id, foyer_id, types, nombre)
    VALUES (p_message, p_fil_id, p_auteur, v_foyer, v_types, v_nombre);
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
    VALUES ('af_masquer', p_auteur, 'message', p_message, v_foyer, 'fait', 'contact_masque',
            pg_catalog.jsonb_build_object('types', pg_catalog.to_jsonb(v_types), 'nombre', v_nombre, 'fil', p_fil_id));
    -- l'expediteur est prevenu une seule fois
    INSERT INTO private.af_prevenus (auteur_id) VALUES (p_auteur) ON CONFLICT (auteur_id) DO NOTHING;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    IF v_n = 1 THEN
      -- destinations acceptees par le CHECK de notifications (20261210115500)
      v_dest := CASE p_role WHEN 'teacher' THEN '/enseignant/classes'
                            WHEN 'guardian' THEN '/tuteur'
                            WHEN 'student' THEN '/eleve'
                            ELSE '/admin/equipe/signalements-contact' END;
      PERFORM private.ge_notifier_personne(p_auteur, 'contact_masque', '{}'::jsonb, v_dest, p_fil_id::text);
    END IF;
    -- les responsables : au plus une fois par expediteur, fil et 24 heures (« a consommer avec moderation »)
    IF NOT v_deja THEN
      SELECT x.first_name INTO v_prenom FROM public.profiles x WHERE x.id = p_auteur;
      PERFORM private.ge_notifier_responsables('fuite_signalee', v_foyer,
        pg_catalog.jsonb_build_object('prenom', v_prenom, 'types', pg_catalog.to_jsonb(v_types), 'nombre', v_nombre),
        '/admin/equipe/signalements-contact', p_message::text);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.af_echec('effets_en_echec', p_auteur, p_fil_id, p_message, SQLSTATE, SQLERRM,
      pg_catalog.jsonb_build_object('original', p_filtre ->> 'original', 'masques', v_masques));
  END;
END
$f$;

-- ============================================================
-- 4. Retouche par ancrage de private.com_envoyer_message_interne (seul lot autorise)
-- ============================================================

DO $retouche$
DECLARE
  v_def text;
  v_ancres text[] := ARRAY[
    E'  v_le timestamptz;\nBEGIN\n  PERFORM 1 FROM public.com_fils f WHERE f.id = p_fil_id FOR UPDATE;',
    E'  INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte)\n  VALUES (p_fil_id, p_auteur, p_cle_idempotence, pg_catalog.btrim(p_texte))',
    E'    PERFORM public.log_sensitive_access(''com_envoyer_message'', ''com_messages'', v_id::text, ''{}''::jsonb);\n  END IF;\n  RETURN pg_catalog.jsonb_build_object(''id'', v_id, ''envoye_le'', v_le);'];
  v_neuves text[] := ARRAY[
    E'  v_le timestamptz;\n  v_af jsonb;\nBEGIN\n  PERFORM 1 FROM public.com_fils f WHERE f.id = p_fil_id FOR UPDATE;',
    E'  v_af := private.af_filtrer(p_auteur, p_role, p_fil_id, p_texte);\n  INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte)\n  VALUES (p_fil_id, p_auteur, p_cle_idempotence, pg_catalog.btrim(v_af ->> ''texte''))',
    E'    PERFORM public.log_sensitive_access(''com_envoyer_message'', ''com_messages'', v_id::text, ''{}''::jsonb);\n    IF pg_catalog.jsonb_array_length(v_af -> ''masques'') > 0 THEN\n      PERFORM private.af_enregistrer(v_id, p_auteur, p_role, p_fil_id, v_af);\n    END IF;\n  END IF;\n  RETURN pg_catalog.jsonb_build_object(''id'', v_id, ''envoye_le'', v_le)\n    || CASE WHEN pg_catalog.jsonb_array_length(v_af -> ''masques'') > 0\n            THEN ''{"masque": true}''::jsonb ELSE ''{}''::jsonb END;'];
  i integer;
  v_n integer;
BEGIN
  v_def := pg_catalog.pg_get_functiondef(
    'private.com_envoyer_message_interne(uuid,text,uuid,uuid,text,uuid,boolean)'::regprocedure);
  IF pg_catalog.strpos(v_def, 'private.af_filtrer') > 0 THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : com_envoyer_message_interne est deja retouchee';
  END IF;
  FOR i IN 1 .. 3 LOOP
    v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancres[i], '')))
           / pg_catalog.length(v_ancres[i]);
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'GE-ANTIFUITE : ancre % trouvee % fois dans com_envoyer_message_interne (une attendue)', i, v_n;
    END IF;
    v_def := pg_catalog.replace(v_def, v_ancres[i], v_neuves[i]);
  END LOOP;
  EXECUTE v_def;
END
$retouche$;

-- ============================================================
-- 5. Lectures et gestes de la direction
-- ============================================================

-- Curseur opaque : base64url de « <cree_le UTC>|<uuid> ».
CREATE FUNCTION private.af_curseur_ecrire(p_le timestamptz, p_id uuid)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $f$
  SELECT pg_catalog.translate(
           pg_catalog.regexp_replace(
             pg_catalog.encode(pg_catalog.convert_to(
               pg_catalog.to_char(p_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || p_id::text, 'UTF8'),
               'base64'), '[[:space:]=]', '', 'g'),
           '+/', '-_');
$f$;

CREATE FUNCTION private.af_curseur_lire(p_curseur text)
RETURNS TABLE (le timestamptz, id uuid)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_b text;
  v_t text;
BEGIN
  BEGIN
    v_b := pg_catalog.translate(p_curseur, '-_', '+/');
    v_b := pg_catalog.rpad(v_b, pg_catalog.length(v_b) + (4 - pg_catalog.length(v_b) % 4) % 4, '=');
    v_t := pg_catalog.convert_from(pg_catalog.decode(v_b, 'base64'), 'UTF8');
    le := pg_catalog.split_part(v_t, '|', 1)::timestamptz;
    id := pg_catalog.split_part(v_t, '|', 2)::uuid;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : curseur illisible' USING ERRCODE = '22023';
  END;
  RETURN NEXT;
END
$f$;

CREATE FUNCTION public.lister_signalements_contact(
  p_vue text DEFAULT 'ouverts', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_acteur uuid;
  v_taille integer;
  v_c_le timestamptz;
  v_c_id uuid;
  v_total integer;
  v_lignes jsonb;
  v_suivant text;
  v_plus boolean;
  v_masque boolean;
BEGIN
  v_acteur := private.exiger_capacite('messages.signalements_contact');
  IF p_vue IS NULL OR p_vue NOT IN ('ouverts', 'traites', 'tous') THEN
    RAISE EXCEPTION 'GE-ANTIFUITE : vue inconnue' USING ERRCODE = '22023';
  END IF;
  v_taille := LEAST(GREATEST(coalesce(p_taille, 50), 1), 100);
  v_masque := coalesce(public.agent_identite_masquee(), false);
  IF p_curseur IS NOT NULL THEN
    SELECT c.le, c.id INTO v_c_le, v_c_id FROM private.af_curseur_lire(p_curseur) c;
  END IF;
  SELECT pg_catalog.count(*) INTO v_total FROM private.af_signalements s
   WHERE p_vue = 'tous'
      OR (p_vue = 'ouverts' AND (s.traite_le IS NULL OR s.decision = 'a_suivre'))
      OR (p_vue = 'traites' AND s.traite_le IS NOT NULL AND s.decision <> 'a_suivre');
  WITH page AS (
    SELECT s.* FROM private.af_signalements s
     WHERE (p_vue = 'tous'
            OR (p_vue = 'ouverts' AND (s.traite_le IS NULL OR s.decision = 'a_suivre'))
            OR (p_vue = 'traites' AND s.traite_le IS NOT NULL AND s.decision <> 'a_suivre'))
       AND (p_curseur IS NULL OR (s.cree_le, s.id) < (v_c_le, v_c_id))
     ORDER BY s.cree_le DESC, s.id DESC
     LIMIT v_taille + 1
  ), numerotee AS (
    SELECT p.*, pg_catalog.row_number() OVER (ORDER BY p.cree_le DESC, p.id DESC) AS rang FROM page p
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', n.id, 'messageId', n.message_id, 'filId', n.fil_id, 'foyerId', n.foyer_id,
           'types', pg_catalog.to_jsonb(n.types), 'nombre', n.nombre, 'creeLe', n.cree_le,
           'traiteLe', n.traite_le, 'decision', n.decision, 'note', n.note,
           'auteur', pg_catalog.jsonb_build_object(
             'id', n.auteur_id,
             'prenom', CASE WHEN v_masque THEN NULL ELSE a.first_name END,
             'nom', CASE WHEN v_masque THEN NULL ELSE a.last_name END,
             'role', a.role::text))
         ORDER BY n.rang) FILTER (WHERE n.rang <= v_taille), '[]'::jsonb),
         pg_catalog.bool_or(n.rang > v_taille)
    INTO v_lignes, v_plus
    FROM numerotee n JOIN public.profiles a ON a.id = n.auteur_id;
  IF coalesce(v_plus, false) THEN
    SELECT private.af_curseur_ecrire(x.cree_le, x.id) INTO v_suivant
      FROM private.af_signalements x
     WHERE x.id = ((v_lignes -> (pg_catalog.jsonb_array_length(v_lignes) - 1)) ->> 'id')::uuid;
  END IF;
  RETURN pg_catalog.jsonb_build_object('lignes', v_lignes, 'total', v_total, 'suivant', v_suivant, 'taille', v_taille);
END
$f$;

CREATE FUNCTION public.lire_signalement_contact(p_id uuid, p_motif text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_acteur uuid;
  s private.af_signalements%ROWTYPE;
  o private.com_messages_originaux%ROWTYPE;
  m public.com_messages%ROWTYPE;
  v_motif text := pg_catalog.btrim(p_motif);
BEGIN
  v_acteur := private.exiger_capacite('messages.signalements_contact');
  IF v_motif IS NULL OR pg_catalog.length(v_motif) NOT BETWEEN 3 AND 500 THEN
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code)
    VALUES ('lire_signalement_contact', v_acteur, 'message', NULL, 'refuse', 'motif_requis');
    RETURN private.ge_reponse(false, 'motif_requis', '{}'::jsonb, '{}'::jsonb);
  END IF;
  SELECT * INTO s FROM private.af_signalements WHERE id = p_id;
  IF NOT FOUND THEN
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code)
    VALUES ('lire_signalement_contact', v_acteur, 'message', NULL, 'refuse', 'introuvable');
    RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'signalement'), '{}'::jsonb);
  END IF;
  SELECT * INTO m FROM public.com_messages WHERE id = s.message_id;
  SELECT * INTO o FROM private.com_messages_originaux WHERE message_id = s.message_id;
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
  VALUES ('lire_signalement_contact', v_acteur, 'message', s.message_id, s.foyer_id, 'fait', 'fait', v_motif,
          pg_catalog.jsonb_build_object('signalement', s.id, 'fil', s.fil_id));
  PERFORM public.log_sensitive_access('signalement_contact_lu', 'com_messages', s.message_id::text,
    pg_catalog.jsonb_build_object('motif', v_motif, 'signalement', s.id));
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object(
    'signalementId', s.id, 'messageId', s.message_id, 'filId', s.fil_id, 'foyerId', s.foyer_id,
    'auteurId', s.auteur_id, 'envoyeLe', m.envoye_le, 'types', pg_catalog.to_jsonb(s.types),
    'texteEnregistre', m.texte, 'texteOriginal', o.texte_original, 'masques', o.masques));
END
$f$;

CREATE FUNCTION public.traiter_signalement_contact(p_id uuid, p_decision text, p_note text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_note text := NULLIF(pg_catalog.btrim(p_note), '');
  s private.af_signalements%ROWTYPE;
BEGIN
  v_o := private.ge_ouvrir('traiter_signalement_contact', p_cle,
           pg_catalog.jsonb_build_object('id', p_id, 'decision', p_decision, 'note', v_note), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  IF p_decision IS NULL OR p_decision NOT IN ('sans_suite', 'rappel_fait', 'a_suivre') THEN
    RETURN private.ge_refuser('traiter_signalement_contact', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'decision'), 'message', NULL);
  END IF;
  IF v_note IS NOT NULL AND pg_catalog.length(v_note) NOT BETWEEN 3 AND 500 THEN
    RETURN private.ge_refuser('traiter_signalement_contact', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'note'), 'message', NULL);
  END IF;
  SELECT * INTO s FROM private.af_signalements WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('traiter_signalement_contact', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'signalement'), 'message', NULL);
  END IF;
  -- relu apres le verrou : une decision definitive est deja la
  IF s.traite_le IS NOT NULL AND s.decision <> 'a_suivre' THEN
    IF s.traite_par = v_acteur AND s.decision = p_decision THEN
      RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('id', s.id));
    END IF;
    RETURN private.ge_refuser('traiter_signalement_contact', v_o, 'deja_decide',
             private.ge_dernier_decideur('message', s.message_id, ARRAY['traiter_signalement_contact']),
             'message', s.message_id);
  END IF;
  UPDATE private.af_signalements
     SET traite_le = pg_catalog.clock_timestamp(), traite_par = v_acteur, decision = p_decision, note = v_note
   WHERE id = s.id;
  RETURN private.ge_conclure('traiter_signalement_contact', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('id', s.id, 'decision', p_decision),
           'message', s.message_id, s.foyer_id, v_note,
           pg_catalog.jsonb_build_object('decision', p_decision, 'signalement', s.id));
END
$f$;

-- Un fil a, en face du personnel, une famille ou un eleve (meme critere que le filtre, sans l'auteur).
CREATE FUNCTION public.lire_fil_litige(
  p_fil uuid, p_motif text, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(p_motif);
  v_taille integer;
  f public.com_fils%ROWTYPE;
  v_c_le timestamptz;
  v_c_id uuid;
  v_lignes jsonb;
  v_plus boolean;
  v_suivant text;
  v_foyer uuid;
BEGIN
  v_acteur := private.exiger_capacite('messages.lire_litige');
  IF v_motif IS NULL OR pg_catalog.length(v_motif) NOT BETWEEN 3 AND 500 THEN
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code)
    VALUES ('lire_fil_litige', v_acteur, 'message', p_fil, 'refuse', 'motif_requis');
    RETURN private.ge_reponse(false, 'motif_requis', '{}'::jsonb, '{}'::jsonb);
  END IF;
  v_taille := LEAST(GREATEST(coalesce(p_taille, 50), 1), 100);
  SELECT * INTO f FROM public.com_fils x
   WHERE x.id = p_fil
     AND x.type_objet NOT IN ('candidature', 'remplacement', 'profilPaiement')
     AND (x.partie_a_nature = 'foyer'
          OR EXISTS (SELECT 1 FROM public.profiles y
                      WHERE y.id IN (x.partie_a_id, x.partie_b_id) AND y.role::text IN ('guardian', 'student')));
  IF NOT FOUND THEN
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code)
    VALUES ('lire_fil_litige', v_acteur, 'message', p_fil, 'refuse', 'introuvable');
    RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'fil'), '{}'::jsonb);
  END IF;
  IF p_curseur IS NOT NULL THEN
    SELECT c.le, c.id INTO v_c_le, v_c_id FROM private.af_curseur_lire(p_curseur) c;
  END IF;
  v_foyer := private.af_foyer_du_fil(f.id);
  WITH page AS (
    SELECT m.* FROM public.com_messages m
     WHERE m.fil_id = f.id AND (p_curseur IS NULL OR (m.envoye_le, m.id) > (v_c_le, v_c_id))
     ORDER BY m.envoye_le, m.id
     LIMIT v_taille + 1
  ), numerotee AS (
    SELECT p.*, pg_catalog.row_number() OVER (ORDER BY p.envoye_le, p.id) AS rang FROM page p
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', n.id, 'envoyeLe', n.envoye_le, 'texte', n.texte,
           'texteOriginal', o.texte_original, 'masque', o.message_id IS NOT NULL,
           'auteur', pg_catalog.jsonb_build_object('id', n.auteur_id, 'prenom', a.first_name, 'role', a.role::text))
         ORDER BY n.rang) FILTER (WHERE n.rang <= v_taille), '[]'::jsonb),
         pg_catalog.bool_or(n.rang > v_taille)
    INTO v_lignes, v_plus
    FROM numerotee n JOIN public.profiles a ON a.id = n.auteur_id
    LEFT JOIN private.com_messages_originaux o ON o.message_id = n.id;
  IF coalesce(v_plus, false) THEN
    SELECT private.af_curseur_ecrire(x.envoye_le, x.id) INTO v_suivant
      FROM public.com_messages x
     WHERE x.id = ((v_lignes -> (pg_catalog.jsonb_array_length(v_lignes) - 1)) ->> 'id')::uuid;
  END IF;
  -- chaque appel est trace : journal des gestes et journal d'audit
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
  VALUES ('lire_fil_litige', v_acteur, 'message', f.id, v_foyer, 'fait', 'fait', v_motif,
          pg_catalog.jsonb_build_object('fil', f.id, 'messages', pg_catalog.jsonb_array_length(v_lignes)));
  PERFORM public.log_sensitive_access('fil_lu_sur_litige', 'com_fils', f.id::text,
    pg_catalog.jsonb_build_object('motif', v_motif));
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object(
    'filId', f.id, 'typeObjet', f.type_objet, 'foyerId', v_foyer,
    'lignes', v_lignes, 'suivant', v_suivant, 'taille', v_taille));
END
$f$;

CREATE FUNCTION public.echanges_enseignant_famille(p_foyer uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_acteur uuid;
  v_masque boolean;
BEGIN
  v_acteur := private.exiger_capacite('eleves.voir');
  v_masque := coalesce(public.agent_identite_masquee(), false);
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'fil', f.id,
             'enseignant', pg_catalog.jsonb_build_object(
               'id', t.id,
               'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
               'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END),
             'nombre', (SELECT pg_catalog.count(*) FROM public.com_messages m WHERE m.fil_id = f.id),
             'dernierLe', f.dernier_message_le)
           ORDER BY f.dernier_message_le DESC NULLS LAST, f.id)
      FROM public.com_fils f
      JOIN public.profiles t ON t.id = f.partie_b_id AND t.role::text = 'teacher'
     WHERE f.partie_b_nature = 'profil'
       AND f.type_objet NOT IN ('candidature', 'remplacement', 'profilPaiement')
       AND ((f.partie_a_nature = 'foyer' AND f.partie_a_id = p_foyer)
            OR (f.partie_a_nature = 'profil'
                AND EXISTS (SELECT 1 FROM public.profiles e
                             WHERE e.id = f.partie_a_id AND e.household_id = p_foyer AND e.role::text = 'student')))
  ), '[]'::jsonb);
END
$f$;

-- ============================================================
-- 6. Droits, commentaires, catalogue des gestes
-- ============================================================

DO $droits$
DECLARE
  f regprocedure;
BEGIN
  -- fonctions privees : aucun droit pour les roles de l'API
  FOREACH f IN ARRAY ARRAY[
    'private.af_positions(text,text,text,text,boolean)'::regprocedure,
    'private.af_neutraliser(text,text,text)'::regprocedure,
    'private.af_neutre(text)'::regprocedure,
    'private.af_detecter(text)'::regprocedure,
    'private.af_masquer(text,jsonb,text)'::regprocedure,
    'private.af_filtre_requis(uuid,text,uuid)'::regprocedure,
    'private.af_foyer_du_fil(uuid)'::regprocedure,
    'private.af_echec(text,uuid,uuid,uuid,text,text,jsonb)'::regprocedure,
    'private.af_filtrer(uuid,text,uuid,text)'::regprocedure,
    'private.af_enregistrer(uuid,uuid,text,uuid,jsonb)'::regprocedure,
    'private.af_curseur_ecrire(timestamptz,uuid)'::regprocedure,
    'private.af_curseur_lire(text)'::regprocedure] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', f);
  END LOOP;
  -- fonctions publiques : authenticated seulement
  FOREACH f IN ARRAY ARRAY[
    'public.lister_signalements_contact(text,text,integer)'::regprocedure,
    'public.lire_signalement_contact(uuid,text)'::regprocedure,
    'public.traiter_signalement_contact(uuid,text,text,uuid)'::regprocedure,
    'public.lire_fil_litige(uuid,text,text,integer)'::regprocedure,
    'public.echanges_enseignant_famille(uuid)'::regprocedure] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.lister_signalements_contact(text,text,integer) IS
  'V1-S-ANTIFUITE: guard_type=CAPACITE:messages.signalements_contact; owner=postgres; search_path=""; date=2026-11-29. Lecture : liste des messages dont un contact a ete masque, sans le texte.';
COMMENT ON FUNCTION public.lire_signalement_contact(uuid,text) IS
  'V1-S-ANTIFUITE: guard_type=CAPACITE:messages.signalements_contact; owner=postgres; search_path=""; date=2026-11-29. Lecture tracee (motif obligatoire) : texte enregistre et texte original.';
COMMENT ON FUNCTION public.traiter_signalement_contact(uuid,text,text,uuid) IS
  'V1-S-ANTIFUITE: guard_type=CAPACITE:messages.signalements_contact; owner=postgres; search_path=""; date=2026-11-29. Geste : clore ou garder a suivre un signalement de contact.';
COMMENT ON FUNCTION public.lire_fil_litige(uuid,text,text,integer) IS
  'V1-S-ANTIFUITE: guard_type=CAPACITE:messages.lire_litige; owner=postgres; search_path=""; date=2026-11-29. Lecture tracee (motif obligatoire) d''un fil enseignant-famille, sur litige ou signalement.';
COMMENT ON FUNCTION public.echanges_enseignant_famille(uuid) IS
  'V1-S-ANTIFUITE: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; date=2026-11-29. Lecture : fils enseignant-famille d''un foyer (nombre et date, jamais le texte).';

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
 ('lister_signalements_contact', 'messages.signalements_contact', 'messages',
  'Lister les messages où un contact a été masqué',
  '[{"nom":"p_vue","type":"text","requis":false,"sens":"ouverts, traites ou tous"},{"nom":"p_curseur","type":"text","requis":false,"sens":"page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 à 100"}]'::jsonb,
  true, 'agir', 'V1-S-ANTIFUITE'),
 ('lire_signalement_contact', 'messages.signalements_contact', 'messages',
  'Lire le message d''origine d''un signalement de contact, avec un motif (lecture tracée)',
  '[{"nom":"p_id","type":"uuid","requis":true,"sens":"le signalement"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi (3 à 500 signes)"}]'::jsonb,
  true, 'jamais', 'V1-S-ANTIFUITE'),
 ('traiter_signalement_contact', 'messages.signalements_contact', 'messages',
  'Clore un signalement de contact, ou le garder à suivre',
  '[{"nom":"p_id","type":"uuid","requis":true,"sens":"le signalement"},{"nom":"p_decision","type":"text","requis":true,"sens":"sans_suite, rappel_fait ou a_suivre"},{"nom":"p_note","type":"text","requis":false,"sens":"note interne"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::jsonb,
  false, 'jamais', 'V1-S-ANTIFUITE'),
 ('lire_fil_litige', 'messages.lire_litige', 'messages',
  'Lire un fil enseignant-famille sur litige, avec un motif (lecture tracée)',
  '[{"nom":"p_fil","type":"uuid","requis":true,"sens":"le fil"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi (3 à 500 signes)"},{"nom":"p_curseur","type":"text","requis":false,"sens":"page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 à 100"}]'::jsonb,
  true, 'jamais', 'V1-S-ANTIFUITE'),
 ('echanges_enseignant_famille', 'eleves.voir', 'eleves',
  'Voir combien d''échanges une famille a eus avec chaque enseignant, sans le texte',
  '[{"nom":"p_foyer","type":"uuid","requis":true,"sens":"le foyer"}]'::jsonb,
  true, 'agir', 'V1-S-ANTIFUITE')
ON CONFLICT (nom) DO NOTHING;

-- ============================================================
-- 7. Postflight : prouver proprietaire, search_path, droits, RLS, retouche
-- ============================================================

DO $postflight$
DECLARE
  f regprocedure;
  t regclass;
  v_def text;
BEGIN
  FOREACH f IN ARRAY ARRAY[
    'private.af_positions(text,text,text,text,boolean)'::regprocedure,
    'private.af_neutraliser(text,text,text)'::regprocedure,
    'private.af_neutre(text)'::regprocedure,
    'private.af_detecter(text)'::regprocedure,
    'private.af_masquer(text,jsonb,text)'::regprocedure,
    'private.af_filtre_requis(uuid,text,uuid)'::regprocedure,
    'private.af_foyer_du_fil(uuid)'::regprocedure,
    'private.af_echec(text,uuid,uuid,uuid,text,text,jsonb)'::regprocedure,
    'private.af_filtrer(uuid,text,uuid,text)'::regprocedure,
    'private.af_enregistrer(uuid,uuid,text,uuid,jsonb)'::regprocedure,
    'private.af_curseur_ecrire(timestamptz,uuid)'::regprocedure,
    'private.af_curseur_lire(text)'::regprocedure,
    'public.lister_signalements_contact(text,text,integer)'::regprocedure,
    'public.lire_signalement_contact(uuid,text)'::regprocedure,
    'public.traiter_signalement_contact(uuid,text,text,uuid)'::regprocedure,
    'public.lire_fil_litige(uuid,text,text,integer)'::regprocedure,
    'public.echanges_enseignant_famille(uuid)'::regprocedure] LOOP
    IF (SELECT pg_catalog.pg_get_userbyid(p.proowner) FROM pg_catalog.pg_proc p WHERE p.oid = f) <> 'postgres' THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : % n''a pas postgres pour proprietaire', f;
    END IF;
    IF NOT coalesce((SELECT p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = f), false) THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : % n''a pas search_path vide', f;
    END IF;
    IF pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : % executable par anon, service_role ou agent_ro', f;
    END IF;
    IF pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE') <> (SELECT n.nspname = 'public' FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace WHERE p.oid = f) THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : droit d''authenticated inattendu sur %', f;
    END IF;
  END LOOP;
  FOREACH t IN ARRAY ARRAY['private.com_messages_originaux'::regclass, 'private.af_signalements'::regclass,
                           'private.af_prevenus'::regclass] LOOP
    IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = t) THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : RLS absente sur %', t;
    END IF;
    IF pg_catalog.has_table_privilege('anon', t, 'SELECT') OR pg_catalog.has_table_privilege('authenticated', t, 'SELECT')
       OR pg_catalog.has_table_privilege('service_role', t, 'SELECT') OR pg_catalog.has_table_privilege('agent_ro', t, 'SELECT') THEN
      RAISE EXCEPTION 'GE-ANTIFUITE postflight : table % lisible par un role de l''API', t;
    END IF;
  END LOOP;
  v_def := pg_catalog.pg_get_functiondef(
    'private.com_envoyer_message_interne(uuid,text,uuid,uuid,text,uuid,boolean)'::regprocedure);
  IF pg_catalog.strpos(v_def, 'private.af_filtrer') = 0 OR pg_catalog.strpos(v_def, 'private.af_enregistrer') = 0 THEN
    RAISE EXCEPTION 'GE-ANTIFUITE postflight : com_envoyer_message_interne n''est pas retouchee';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated',
       'private.com_envoyer_message_interne(uuid,text,uuid,uuid,text,uuid,boolean)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon',
       'private.com_envoyer_message_interne(uuid,text,uuid,uuid,text,uuid,boolean)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'GE-ANTIFUITE postflight : com_envoyer_message_interne est devenue executable par l''API';
  END IF;
END
$postflight$;
