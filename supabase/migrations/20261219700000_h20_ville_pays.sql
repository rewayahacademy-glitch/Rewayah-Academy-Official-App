-- H20 (harmonisation du 17/12/2026) : la ville choisie et le pays declare disent la meme chose.
--
-- CONSTAT (production, lecture seule, 18/12/2026) : une personne a declare vivre dans un pays puis choisi une ville
-- homonyme d'un autre pays (Liberia, au Costa Rica, pour une personne qui vit au Liberia) ; son fuseau et son pays
-- d'enseignant ont suivi la ville, ses heures sont decalees de six heures. Environ 34 personnes ont une ville hors
-- du pays qu'elles ont declare.
--
-- CE QUI EST AJOUTE (rien n'est retire, aucune fonction existante n'est reecrite) :
--   1. public.lieux : trois colonnes de la reponse « Oui, c'est ma ville » (pays_confirme_le, pays_confirme_ville_id,
--      pays_confirme_declare). La reponse ne vaut que pour la ville et le pays declare qu'elle nomme : si la ville ou
--      le pays declare change, l'ecart se montre de nouveau.
--   2. private.fuseaux_pays : la table IANA des fuseaux a pays unique, la meme que celle de l'application
--      (lib/core/i18n/fuseaux_iana_pays.dart, 518 fuseaux) ; donnee de reference, aucune donnee de personne.
--   3. private.ecart_ville_pays(profil) : l'ecart, calcule une fois, au serveur. Pays de la ville = villes_ref par le
--      lieu retenu ; a defaut de ville, pays du fuseau de la candidature par la table IANA. Fuseau partage ou
--      generique : pas d'ecart. Pays declare = teacher_profiles.pays_residence, sinon celui de la candidature.
--   4. public.mon_ecart_ville_pays() : la personne lit son ecart (enseignant ou candidat enseignant).
--   5. public.confirmer_ma_ville(ville, pays declare) : « Oui, c'est ma ville ». Enregistre la ville par
--      public.enregistrer_ma_ville si elle n'est pas deja la sienne, puis ecrit la reponse sur le lieu, avec la date.
--   6. public.ecart_ville_pays_direction(candidature) : la direction lit l'ecart dans le dossier (meme garde que
--      public.lire_candidature) ; aucune fonction ne corrige a la place de la personne.
--   7. Declencheur lieux_candidature_fuseau : quand une personne change elle-meme sa ville, le fuseau de sa
--      candidature suit (les heures declarees de la candidature se relisent dans le bon fuseau). Il n'ecrit qu'au
--      geste de la personne ; la migration n'ecrit aucune donnee de personne.
--   8. Declencheur lieux_pays_confirme_suit : une nouvelle ville efface la reponse donnee pour l'ancienne.
--
-- MOTS D'EFFACEMENT : DROP 0, DELETE 0, TRUNCATE 0. Aucune donnee de personne ecrite (seule la table de reference des
-- fuseaux est remplie). Sans BEGIN ni COMMIT de premier niveau. Rejouable.
-- Preuve : supabase/tests/scenarios_h20_ville_pays.sql.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  -- La fonction qui enregistre la ville n'est pas touchee : on l'appelle telle qu'elle est installee.
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.enregistrer_ma_ville(bigint)');
  IF v_md5 IS DISTINCT FROM '502b5ec45363bd679a4e10a33c781ddd' THEN
    RAISE EXCEPTION 'H20 : public.enregistrer_ma_ville(bigint) absente ou changee (md5 %)', v_md5;
  END IF;
  IF pg_catalog.to_regclass('public.lieux') IS NULL OR pg_catalog.to_regclass('public.villes_ref') IS NULL
     OR pg_catalog.to_regclass('private.pays_iso_3166') IS NULL THEN
    RAISE EXCEPTION 'H20 : public.lieux, public.villes_ref ou private.pays_iso_3166 absente';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.candidatures'::pg_catalog.regclass AND a.attname = 'pays_residence'
                    AND NOT a.attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = 'public.candidatures'::pg_catalog.regclass AND a.attname = 'fuseau_iana'
                       AND NOT a.attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = 'public.teacher_profiles'::pg_catalog.regclass AND a.attname = 'pays_residence'
                       AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'H20 : pays declare introuvable (candidatures.pays_residence, fuseau_iana ou teacher_profiles.pays_residence)';
  END IF;
  IF pg_catalog.to_regprocedure('private.proprietaire_lieu()') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_acteur()') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_porteuse()') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_permis(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H20 : garde de la direction ou du lieu absente';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La reponse « Oui, c'est ma ville », ecrite sur le lieu
-- ---------------------------------------------------------------------------
ALTER TABLE public.lieux
  ADD COLUMN IF NOT EXISTS pays_confirme_le timestamptz,
  ADD COLUMN IF NOT EXISTS pays_confirme_ville_id bigint,
  ADD COLUMN IF NOT EXISTS pays_confirme_declare text;

DO $contrainte$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.lieux'::pg_catalog.regclass AND c.conname = 'lieux_pays_confirme_entier') THEN
    ALTER TABLE public.lieux ADD CONSTRAINT lieux_pays_confirme_entier CHECK (
      (pays_confirme_le IS NULL AND pays_confirme_ville_id IS NULL AND pays_confirme_declare IS NULL)
      OR (pays_confirme_le IS NOT NULL AND pays_confirme_ville_id IS NOT NULL
          AND pays_confirme_declare ~ '^[A-Z]{2}$'));
  END IF;
END
$contrainte$;

COMMENT ON COLUMN public.lieux.pays_confirme_le IS
  'H20 : date de la reponse « Oui, c''est ma ville » de la personne, quand sa ville est hors du pays qu''elle a declare.';
COMMENT ON COLUMN public.lieux.pays_confirme_ville_id IS
  'H20 : la ville confirmee ; la reponse ne vaut plus si la ville du lieu change.';
COMMENT ON COLUMN public.lieux.pays_confirme_declare IS
  'H20 : le pays declare au moment de la reponse (ISO 3166-1 alpha-2) ; la reponse ne vaut plus s''il change.';

-- ---------------------------------------------------------------------------
-- 2. La table IANA des fuseaux a pays unique (la meme que l'application)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS private.fuseaux_pays (
  fuseau text PRIMARY KEY,
  pays_code text NOT NULL CHECK (pays_code ~ '^[A-Z]{2}$')
);
ALTER TABLE private.fuseaux_pays ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.fuseaux_pays FROM PUBLIC, anon, authenticated;
COMMENT ON TABLE private.fuseaux_pays IS
  'H20 : pays de chaque fuseau IANA qui n''en a qu''un (zone.tab et anciens noms) ; copie de '
  'lib/core/i18n/fuseaux_iana_pays.dart (tool/fuseaux_pays/generer.py). Fuseau absent = partage ou generique.';

INSERT INTO private.fuseaux_pays (fuseau, pays_code) VALUES
  ('Africa/Abidjan', 'CI'), ('Africa/Accra', 'GH'), ('Africa/Addis_Ababa', 'ET'), ('Africa/Algiers', 'DZ'),
  ('Africa/Asmara', 'ER'), ('Africa/Bamako', 'ML'), ('Africa/Bangui', 'CF'), ('Africa/Banjul', 'GM'),
  ('Africa/Bissau', 'GW'), ('Africa/Blantyre', 'MW'), ('Africa/Brazzaville', 'CG'), ('Africa/Bujumbura', 'BI'),
  ('Africa/Cairo', 'EG'), ('Africa/Casablanca', 'MA'), ('Africa/Ceuta', 'ES'), ('Africa/Conakry', 'GN'),
  ('Africa/Dakar', 'SN'), ('Africa/Dar_es_Salaam', 'TZ'), ('Africa/Djibouti', 'DJ'), ('Africa/Douala', 'CM'),
  ('Africa/El_Aaiun', 'EH'), ('Africa/Freetown', 'SL'), ('Africa/Gaborone', 'BW'), ('Africa/Harare', 'ZW'),
  ('Africa/Johannesburg', 'ZA'), ('Africa/Juba', 'SS'), ('Africa/Kampala', 'UG'), ('Africa/Khartoum', 'SD'),
  ('Africa/Kigali', 'RW'), ('Africa/Kinshasa', 'CD'), ('Africa/Lagos', 'NG'), ('Africa/Libreville', 'GA'),
  ('Africa/Lome', 'TG'), ('Africa/Luanda', 'AO'), ('Africa/Lubumbashi', 'CD'), ('Africa/Lusaka', 'ZM'),
  ('Africa/Malabo', 'GQ'), ('Africa/Maputo', 'MZ'), ('Africa/Maseru', 'LS'), ('Africa/Mbabane', 'SZ'),
  ('Africa/Mogadishu', 'SO'), ('Africa/Monrovia', 'LR'), ('Africa/Nairobi', 'KE'), ('Africa/Ndjamena', 'TD'),
  ('Africa/Niamey', 'NE'), ('Africa/Nouakchott', 'MR'), ('Africa/Ouagadougou', 'BF'), ('Africa/Porto-Novo', 'BJ'),
  ('Africa/Sao_Tome', 'ST'), ('Africa/Tripoli', 'LY'), ('Africa/Tunis', 'TN'), ('Africa/Windhoek', 'NA'),
  ('America/Adak', 'US'), ('America/Anchorage', 'US'), ('America/Anguilla', 'AI'), ('America/Antigua', 'AG'),
  ('America/Araguaina', 'BR'), ('America/Argentina/Buenos_Aires', 'AR'), ('America/Argentina/Catamarca', 'AR'), ('America/Argentina/ComodRivadavia', 'AR'),
  ('America/Argentina/Cordoba', 'AR'), ('America/Argentina/Jujuy', 'AR'), ('America/Argentina/La_Rioja', 'AR'), ('America/Argentina/Mendoza', 'AR'),
  ('America/Argentina/Rio_Gallegos', 'AR'), ('America/Argentina/Salta', 'AR'), ('America/Argentina/San_Juan', 'AR'), ('America/Argentina/San_Luis', 'AR'),
  ('America/Argentina/Tucuman', 'AR'), ('America/Argentina/Ushuaia', 'AR'), ('America/Aruba', 'AW'), ('America/Asuncion', 'PY'),
  ('America/Atikokan', 'CA'), ('America/Atka', 'US'), ('America/Bahia', 'BR'), ('America/Bahia_Banderas', 'MX'),
  ('America/Barbados', 'BB'), ('America/Belem', 'BR'), ('America/Belize', 'BZ'), ('America/Blanc-Sablon', 'CA'),
  ('America/Boa_Vista', 'BR'), ('America/Bogota', 'CO'), ('America/Boise', 'US'), ('America/Buenos_Aires', 'AR'),
  ('America/Cambridge_Bay', 'CA'), ('America/Campo_Grande', 'BR'), ('America/Cancun', 'MX'), ('America/Caracas', 'VE'),
  ('America/Catamarca', 'AR'), ('America/Cayenne', 'GF'), ('America/Cayman', 'KY'), ('America/Chicago', 'US'),
  ('America/Chihuahua', 'MX'), ('America/Ciudad_Juarez', 'MX'), ('America/Cordoba', 'AR'), ('America/Costa_Rica', 'CR'),
  ('America/Coyhaique', 'CL'), ('America/Creston', 'CA'), ('America/Cuiaba', 'BR'), ('America/Curacao', 'CW'),
  ('America/Danmarkshavn', 'GL'), ('America/Dawson', 'CA'), ('America/Dawson_Creek', 'CA'), ('America/Denver', 'US'),
  ('America/Detroit', 'US'), ('America/Dominica', 'DM'), ('America/Edmonton', 'CA'), ('America/Eirunepe', 'BR'),
  ('America/El_Salvador', 'SV'), ('America/Ensenada', 'MX'), ('America/Fort_Nelson', 'CA'), ('America/Fort_Wayne', 'US'),
  ('America/Fortaleza', 'BR'), ('America/Glace_Bay', 'CA'), ('America/Godthab', 'GL'), ('America/Goose_Bay', 'CA'),
  ('America/Grand_Turk', 'TC'), ('America/Grenada', 'GD'), ('America/Guadeloupe', 'GP'), ('America/Guatemala', 'GT'),
  ('America/Guayaquil', 'EC'), ('America/Guyana', 'GY'), ('America/Halifax', 'CA'), ('America/Havana', 'CU'),
  ('America/Hermosillo', 'MX'), ('America/Indiana/Indianapolis', 'US'), ('America/Indiana/Knox', 'US'), ('America/Indiana/Marengo', 'US'),
  ('America/Indiana/Petersburg', 'US'), ('America/Indiana/Tell_City', 'US'), ('America/Indiana/Vevay', 'US'), ('America/Indiana/Vincennes', 'US'),
  ('America/Indiana/Winamac', 'US'), ('America/Indianapolis', 'US'), ('America/Inuvik', 'CA'), ('America/Iqaluit', 'CA'),
  ('America/Jamaica', 'JM'), ('America/Jujuy', 'AR'), ('America/Juneau', 'US'), ('America/Kentucky/Louisville', 'US'),
  ('America/Kentucky/Monticello', 'US'), ('America/Knox_IN', 'US'), ('America/Kralendijk', 'BQ'), ('America/La_Paz', 'BO'),
  ('America/Lima', 'PE'), ('America/Los_Angeles', 'US'), ('America/Louisville', 'US'), ('America/Lower_Princes', 'SX'),
  ('America/Maceio', 'BR'), ('America/Managua', 'NI'), ('America/Manaus', 'BR'), ('America/Marigot', 'MF'),
  ('America/Martinique', 'MQ'), ('America/Matamoros', 'MX'), ('America/Mazatlan', 'MX'), ('America/Mendoza', 'AR'),
  ('America/Menominee', 'US'), ('America/Merida', 'MX'), ('America/Metlakatla', 'US'), ('America/Mexico_City', 'MX'),
  ('America/Miquelon', 'PM'), ('America/Moncton', 'CA'), ('America/Monterrey', 'MX'), ('America/Montevideo', 'UY'),
  ('America/Montserrat', 'MS'), ('America/Nassau', 'BS'), ('America/New_York', 'US'), ('America/Nome', 'US'),
  ('America/Noronha', 'BR'), ('America/North_Dakota/Beulah', 'US'), ('America/North_Dakota/Center', 'US'), ('America/North_Dakota/New_Salem', 'US'),
  ('America/Nuuk', 'GL'), ('America/Ojinaga', 'MX'), ('America/Panama', 'PA'), ('America/Pangnirtung', 'CA'),
  ('America/Paramaribo', 'SR'), ('America/Phoenix', 'US'), ('America/Port-au-Prince', 'HT'), ('America/Port_of_Spain', 'TT'),
  ('America/Porto_Acre', 'BR'), ('America/Porto_Velho', 'BR'), ('America/Puerto_Rico', 'PR'), ('America/Punta_Arenas', 'CL'),
  ('America/Rainy_River', 'CA'), ('America/Rankin_Inlet', 'CA'), ('America/Recife', 'BR'), ('America/Regina', 'CA'),
  ('America/Resolute', 'CA'), ('America/Rio_Branco', 'BR'), ('America/Rosario', 'AR'), ('America/Santa_Isabel', 'MX'),
  ('America/Santarem', 'BR'), ('America/Santiago', 'CL'), ('America/Santo_Domingo', 'DO'), ('America/Sao_Paulo', 'BR'),
  ('America/Scoresbysund', 'GL'), ('America/Shiprock', 'US'), ('America/Sitka', 'US'), ('America/St_Barthelemy', 'BL'),
  ('America/St_Johns', 'CA'), ('America/St_Kitts', 'KN'), ('America/St_Lucia', 'LC'), ('America/St_Thomas', 'VI'),
  ('America/St_Vincent', 'VC'), ('America/Swift_Current', 'CA'), ('America/Tegucigalpa', 'HN'), ('America/Thule', 'GL'),
  ('America/Tijuana', 'MX'), ('America/Toronto', 'CA'), ('America/Tortola', 'VG'), ('America/Vancouver', 'CA'),
  ('America/Whitehorse', 'CA'), ('America/Winnipeg', 'CA'), ('America/Yakutat', 'US'), ('America/Yellowknife', 'CA'),
  ('Antarctica/Casey', 'AQ'), ('Antarctica/Davis', 'AQ'), ('Antarctica/DumontDUrville', 'AQ'), ('Antarctica/Macquarie', 'AU'),
  ('Antarctica/Mawson', 'AQ'), ('Antarctica/McMurdo', 'AQ'), ('Antarctica/Palmer', 'AQ'), ('Antarctica/Rothera', 'AQ'),
  ('Antarctica/Syowa', 'AQ'), ('Antarctica/Troll', 'AQ'), ('Antarctica/Vostok', 'AQ'), ('Arctic/Longyearbyen', 'SJ'),
  ('Asia/Aden', 'YE'), ('Asia/Almaty', 'KZ'), ('Asia/Amman', 'JO'), ('Asia/Anadyr', 'RU'),
  ('Asia/Aqtau', 'KZ'), ('Asia/Aqtobe', 'KZ'), ('Asia/Ashgabat', 'TM'), ('Asia/Ashkhabad', 'TM'),
  ('Asia/Atyrau', 'KZ'), ('Asia/Baghdad', 'IQ'), ('Asia/Bahrain', 'BH'), ('Asia/Baku', 'AZ'),
  ('Asia/Bangkok', 'TH'), ('Asia/Barnaul', 'RU'), ('Asia/Beirut', 'LB'), ('Asia/Bishkek', 'KG'),
  ('Asia/Brunei', 'BN'), ('Asia/Calcutta', 'IN'), ('Asia/Chita', 'RU'), ('Asia/Choibalsan', 'MN'),
  ('Asia/Chongqing', 'CN'), ('Asia/Chungking', 'CN'), ('Asia/Colombo', 'LK'), ('Asia/Dacca', 'BD'),
  ('Asia/Damascus', 'SY'), ('Asia/Dhaka', 'BD'), ('Asia/Dili', 'TL'), ('Asia/Dubai', 'AE'),
  ('Asia/Dushanbe', 'TJ'), ('Asia/Famagusta', 'CY'), ('Asia/Gaza', 'PS'), ('Asia/Harbin', 'CN'),
  ('Asia/Hebron', 'PS'), ('Asia/Ho_Chi_Minh', 'VN'), ('Asia/Hong_Kong', 'HK'), ('Asia/Hovd', 'MN'),
  ('Asia/Irkutsk', 'RU'), ('Asia/Istanbul', 'TR'), ('Asia/Jakarta', 'ID'), ('Asia/Jayapura', 'ID'),
  ('Asia/Jerusalem', 'IL'), ('Asia/Kabul', 'AF'), ('Asia/Kamchatka', 'RU'), ('Asia/Karachi', 'PK'),
  ('Asia/Kashgar', 'CN'), ('Asia/Kathmandu', 'NP'), ('Asia/Katmandu', 'NP'), ('Asia/Khandyga', 'RU'),
  ('Asia/Kolkata', 'IN'), ('Asia/Krasnoyarsk', 'RU'), ('Asia/Kuala_Lumpur', 'MY'), ('Asia/Kuching', 'MY'),
  ('Asia/Kuwait', 'KW'), ('Asia/Macao', 'MO'), ('Asia/Macau', 'MO'), ('Asia/Magadan', 'RU'),
  ('Asia/Makassar', 'ID'), ('Asia/Manila', 'PH'), ('Asia/Muscat', 'OM'), ('Asia/Nicosia', 'CY'),
  ('Asia/Novokuznetsk', 'RU'), ('Asia/Novosibirsk', 'RU'), ('Asia/Omsk', 'RU'), ('Asia/Oral', 'KZ'),
  ('Asia/Phnom_Penh', 'KH'), ('Asia/Pontianak', 'ID'), ('Asia/Pyongyang', 'KP'), ('Asia/Qatar', 'QA'),
  ('Asia/Qostanay', 'KZ'), ('Asia/Qyzylorda', 'KZ'), ('Asia/Riyadh', 'SA'), ('Asia/Saigon', 'VN'),
  ('Asia/Sakhalin', 'RU'), ('Asia/Samarkand', 'UZ'), ('Asia/Seoul', 'KR'), ('Asia/Shanghai', 'CN'),
  ('Asia/Singapore', 'SG'), ('Asia/Srednekolymsk', 'RU'), ('Asia/Taipei', 'TW'), ('Asia/Tashkent', 'UZ'),
  ('Asia/Tbilisi', 'GE'), ('Asia/Tehran', 'IR'), ('Asia/Tel_Aviv', 'IL'), ('Asia/Thimbu', 'BT'),
  ('Asia/Thimphu', 'BT'), ('Asia/Tokyo', 'JP'), ('Asia/Tomsk', 'RU'), ('Asia/Ujung_Pandang', 'ID'),
  ('Asia/Ulaanbaatar', 'MN'), ('Asia/Ulan_Bator', 'MN'), ('Asia/Urumqi', 'CN'), ('Asia/Ust-Nera', 'RU'),
  ('Asia/Vientiane', 'LA'), ('Asia/Vladivostok', 'RU'), ('Asia/Yakutsk', 'RU'), ('Asia/Yangon', 'MM'),
  ('Asia/Yekaterinburg', 'RU'), ('Asia/Yerevan', 'AM'), ('Atlantic/Azores', 'PT'), ('Atlantic/Bermuda', 'BM'),
  ('Atlantic/Canary', 'ES'), ('Atlantic/Cape_Verde', 'CV'), ('Atlantic/Faeroe', 'FO'), ('Atlantic/Faroe', 'FO'),
  ('Atlantic/Madeira', 'PT'), ('Atlantic/Reykjavik', 'IS'), ('Atlantic/South_Georgia', 'GS'), ('Atlantic/St_Helena', 'SH'),
  ('Atlantic/Stanley', 'FK'), ('Australia/ACT', 'AU'), ('Australia/Adelaide', 'AU'), ('Australia/Brisbane', 'AU'),
  ('Australia/Broken_Hill', 'AU'), ('Australia/Canberra', 'AU'), ('Australia/Currie', 'AU'), ('Australia/Darwin', 'AU'),
  ('Australia/Eucla', 'AU'), ('Australia/Hobart', 'AU'), ('Australia/LHI', 'AU'), ('Australia/Lindeman', 'AU'),
  ('Australia/Lord_Howe', 'AU'), ('Australia/Melbourne', 'AU'), ('Australia/NSW', 'AU'), ('Australia/North', 'AU'),
  ('Australia/Perth', 'AU'), ('Australia/Queensland', 'AU'), ('Australia/South', 'AU'), ('Australia/Sydney', 'AU'),
  ('Australia/Tasmania', 'AU'), ('Australia/Victoria', 'AU'), ('Australia/West', 'AU'), ('Australia/Yancowinna', 'AU'),
  ('Brazil/Acre', 'BR'), ('Brazil/DeNoronha', 'BR'), ('Brazil/East', 'BR'), ('Brazil/West', 'BR'),
  ('Canada/Atlantic', 'CA'), ('Canada/Central', 'CA'), ('Canada/Mountain', 'CA'), ('Canada/Newfoundland', 'CA'),
  ('Canada/Pacific', 'CA'), ('Canada/Saskatchewan', 'CA'), ('Canada/Yukon', 'CA'), ('Chile/Continental', 'CL'),
  ('Chile/EasterIsland', 'CL'), ('Cuba', 'CU'), ('Egypt', 'EG'), ('Eire', 'IE'),
  ('Europe/Amsterdam', 'NL'), ('Europe/Andorra', 'AD'), ('Europe/Astrakhan', 'RU'), ('Europe/Athens', 'GR'),
  ('Europe/Belgrade', 'RS'), ('Europe/Berlin', 'DE'), ('Europe/Bratislava', 'SK'), ('Europe/Brussels', 'BE'),
  ('Europe/Bucharest', 'RO'), ('Europe/Budapest', 'HU'), ('Europe/Busingen', 'DE'), ('Europe/Chisinau', 'MD'),
  ('Europe/Copenhagen', 'DK'), ('Europe/Dublin', 'IE'), ('Europe/Gibraltar', 'GI'), ('Europe/Guernsey', 'GG'),
  ('Europe/Helsinki', 'FI'), ('Europe/Isle_of_Man', 'IM'), ('Europe/Istanbul', 'TR'), ('Europe/Jersey', 'JE'),
  ('Europe/Kaliningrad', 'RU'), ('Europe/Kiev', 'UA'), ('Europe/Kirov', 'RU'), ('Europe/Kyiv', 'UA'),
  ('Europe/Lisbon', 'PT'), ('Europe/Ljubljana', 'SI'), ('Europe/London', 'GB'), ('Europe/Luxembourg', 'LU'),
  ('Europe/Madrid', 'ES'), ('Europe/Malta', 'MT'), ('Europe/Mariehamn', 'AX'), ('Europe/Minsk', 'BY'),
  ('Europe/Monaco', 'MC'), ('Europe/Moscow', 'RU'), ('Europe/Nicosia', 'CY'), ('Europe/Oslo', 'NO'),
  ('Europe/Paris', 'FR'), ('Europe/Podgorica', 'ME'), ('Europe/Prague', 'CZ'), ('Europe/Riga', 'LV'),
  ('Europe/Rome', 'IT'), ('Europe/Samara', 'RU'), ('Europe/San_Marino', 'SM'), ('Europe/Sarajevo', 'BA'),
  ('Europe/Saratov', 'RU'), ('Europe/Simferopol', 'UA'), ('Europe/Skopje', 'MK'), ('Europe/Sofia', 'BG'),
  ('Europe/Stockholm', 'SE'), ('Europe/Tallinn', 'EE'), ('Europe/Tirane', 'AL'), ('Europe/Tiraspol', 'MD'),
  ('Europe/Ulyanovsk', 'RU'), ('Europe/Uzhgorod', 'UA'), ('Europe/Vaduz', 'LI'), ('Europe/Vatican', 'VA'),
  ('Europe/Vienna', 'AT'), ('Europe/Vilnius', 'LT'), ('Europe/Volgograd', 'RU'), ('Europe/Warsaw', 'PL'),
  ('Europe/Zagreb', 'HR'), ('Europe/Zaporozhye', 'UA'), ('Europe/Zurich', 'CH'), ('Hongkong', 'HK'),
  ('Indian/Antananarivo', 'MG'), ('Indian/Chagos', 'IO'), ('Indian/Christmas', 'CX'), ('Indian/Cocos', 'CC'),
  ('Indian/Comoro', 'KM'), ('Indian/Kerguelen', 'TF'), ('Indian/Mahe', 'SC'), ('Indian/Maldives', 'MV'),
  ('Indian/Mauritius', 'MU'), ('Indian/Mayotte', 'YT'), ('Indian/Reunion', 'RE'), ('Iran', 'IR'),
  ('Israel', 'IL'), ('Jamaica', 'JM'), ('Kwajalein', 'MH'), ('Libya', 'LY'),
  ('Mexico/BajaNorte', 'MX'), ('Mexico/BajaSur', 'MX'), ('Mexico/General', 'MX'), ('NZ-CHAT', 'NZ'),
  ('Navajo', 'US'), ('PRC', 'CN'), ('Pacific/Apia', 'WS'), ('Pacific/Auckland', 'NZ'),
  ('Pacific/Bougainville', 'PG'), ('Pacific/Chatham', 'NZ'), ('Pacific/Chuuk', 'FM'), ('Pacific/Easter', 'CL'),
  ('Pacific/Efate', 'VU'), ('Pacific/Enderbury', 'KI'), ('Pacific/Fakaofo', 'TK'), ('Pacific/Fiji', 'FJ'),
  ('Pacific/Funafuti', 'TV'), ('Pacific/Galapagos', 'EC'), ('Pacific/Gambier', 'PF'), ('Pacific/Guadalcanal', 'SB'),
  ('Pacific/Guam', 'GU'), ('Pacific/Honolulu', 'US'), ('Pacific/Johnston', 'US'), ('Pacific/Kanton', 'KI'),
  ('Pacific/Kiritimati', 'KI'), ('Pacific/Kosrae', 'FM'), ('Pacific/Kwajalein', 'MH'), ('Pacific/Majuro', 'MH'),
  ('Pacific/Marquesas', 'PF'), ('Pacific/Midway', 'UM'), ('Pacific/Nauru', 'NR'), ('Pacific/Niue', 'NU'),
  ('Pacific/Norfolk', 'NF'), ('Pacific/Noumea', 'NC'), ('Pacific/Pago_Pago', 'AS'), ('Pacific/Palau', 'PW'),
  ('Pacific/Pitcairn', 'PN'), ('Pacific/Pohnpei', 'FM'), ('Pacific/Port_Moresby', 'PG'), ('Pacific/Rarotonga', 'CK'),
  ('Pacific/Saipan', 'MP'), ('Pacific/Tahiti', 'PF'), ('Pacific/Tarawa', 'KI'), ('Pacific/Tongatapu', 'TO'),
  ('Pacific/Wake', 'UM'), ('Pacific/Wallis', 'WF'), ('Poland', 'PL'), ('Portugal', 'PT'),
  ('ROC', 'TW'), ('ROK', 'KR'), ('Turkey', 'TR'), ('US/Alaska', 'US'),
  ('US/Aleutian', 'US'), ('US/Central', 'US'), ('US/East-Indiana', 'US'), ('US/Eastern', 'US'),
  ('US/Hawaii', 'US'), ('US/Indiana-Starke', 'US'), ('US/Michigan', 'US'), ('US/Mountain', 'US'),
  ('US/Pacific', 'US'), ('W-SU', 'RU')
ON CONFLICT (fuseau) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. L'ecart, calcule une fois
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.ecart_ville_pays(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_declare text;
  v_l public.lieux%ROWTYPE;
  v_ville_ar text;
  v_pays_ville text;
  v_source text;
  v_fuseau text;
  v_ecart boolean := false;
  v_confirme boolean := false;
BEGIN
  -- H20 : seul un compte enseignant (candidat compris) a un pays declare.
  IF p_profil IS NULL OR NOT EXISTS (
       SELECT 1 FROM public.profiles p
        WHERE p.id = p_profil AND p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL) THEN
    RETURN NULL;
  END IF;

  SELECT tp.pays_residence INTO v_declare FROM public.teacher_profiles tp
   WHERE tp.profile_id = p_profil AND tp.deleted_at IS NULL;
  IF v_declare IS NULL THEN
    SELECT c.pays_residence INTO v_declare FROM public.candidatures c
     WHERE c.profile_id = p_profil AND c.pays_residence IS NOT NULL
     ORDER BY c.recue_le DESC, c.id
     LIMIT 1;
  END IF;

  SELECT l.* INTO v_l FROM public.lieux l WHERE l.profil_id = p_profil;
  IF FOUND THEN
    SELECT v.nom_ar INTO v_ville_ar FROM public.villes_ref v WHERE v.id = v_l.ville_id;
    v_pays_ville := v_l.pays_code;
    v_source := 'ville';
    IF v_pays_ville IS NULL THEN
      SELECT f.pays_code INTO v_pays_ville FROM private.fuseaux_pays f WHERE f.fuseau = v_l.fuseau_iana;
    END IF;
  ELSE
    -- Sans ville choisie : le fuseau de la candidature (jamais le fuseau par defaut du profil d'enseignant).
    SELECT c.fuseau_iana INTO v_fuseau FROM public.candidatures c
     WHERE c.profile_id = p_profil AND c.fuseau_iana IS NOT NULL
     ORDER BY c.recue_le DESC, c.id
     LIMIT 1;
    SELECT f.pays_code INTO v_pays_ville FROM private.fuseaux_pays f WHERE f.fuseau = v_fuseau;
    v_source := 'fuseau';
  END IF;

  v_ecart := v_declare IS NOT NULL AND v_pays_ville IS NOT NULL AND v_pays_ville <> v_declare;
  v_confirme := v_ecart AND v_l.pays_confirme_le IS NOT NULL
    AND v_l.pays_confirme_ville_id IS NOT DISTINCT FROM v_l.ville_id
    AND v_l.pays_confirme_declare IS NOT DISTINCT FROM v_declare;

  RETURN pg_catalog.jsonb_build_object(
    'pays_declare', v_declare,
    'pays_ville', v_pays_ville,
    'source', v_source,
    'ville_id', v_l.ville_id,
    'ville', v_l.ville,
    'ville_ar', v_ville_ar,
    'ecart', v_ecart,
    'confirme_le', CASE WHEN v_confirme THEN v_l.pays_confirme_le END,
    'a_corriger', v_ecart AND NOT v_confirme);
END;
$function$;

REVOKE ALL ON FUNCTION private.ecart_ville_pays(uuid) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. La personne lit son ecart
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mon_ecart_ville_pays()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_role text;
  v_foyer uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'ecart non autorise' USING ERRCODE = '42501';
  END IF;
  SELECT p.p_role, p.p_foyer INTO v_role, v_foyer FROM private.proprietaire_lieu() p;
  -- H20 : une famille n'a aucun pays declare ; rien ne change pour elle.
  IF v_role IS DISTINCT FROM 'teacher' THEN
    RETURN NULL;
  END IF;
  RETURN private.ecart_ville_pays(auth.uid());
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. « Oui, c'est ma ville »
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.confirmer_ma_ville(p_ville_id bigint, p_pays_declare text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_foyer uuid;
  v_v public.villes_ref%ROWTYPE;
  v_l public.lieux%ROWTYPE;
  v_reponse jsonb;
  v_ecart jsonb;
  v_declare text := pg_catalog.upper(pg_catalog.btrim(p_pays_declare));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'ville non autorisee' USING ERRCODE = '42501';
  END IF;
  -- La garde du compte de public.enregistrer_ma_ville, recopiee : un compte valide, ou le candidat enseignant
  -- (compte `teacher` en `pending_kyc`, non supprime), pour son propre lieu seulement.
  IF NOT (coalesce(public.app_account_valid(), false)
          OR (public.app_role() = 'teacher'
              AND EXISTS (SELECT 1 FROM public.profiles p
                           WHERE p.id = v_uid AND p.role = 'teacher'::public.app_role
                             AND p.account_status = 'pending_kyc'::public.account_status
                             AND p.deleted_at IS NULL))) THEN
    RAISE EXCEPTION 'ville non autorisee' USING ERRCODE = '42501';
  END IF;
  SELECT p.p_role, p.p_foyer INTO v_role, v_foyer FROM private.proprietaire_lieu() p;
  IF v_role IS DISTINCT FROM 'teacher' THEN
    RAISE EXCEPTION 'seul un enseignant confirme sa ville hors de son pays' USING ERRCODE = '42501';
  END IF;
  IF v_declare = '' THEN
    v_declare := NULL;
  END IF;
  IF v_declare IS NOT NULL AND NOT EXISTS (SELECT 1 FROM private.pays_iso_3166 i WHERE i.code = v_declare) THEN
    RAISE EXCEPTION 'pays inconnu' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_v FROM public.villes_ref WHERE id = p_ville_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ville inconnue' USING ERRCODE = '22023';
  END IF;

  SELECT l.* INTO v_l FROM public.lieux l WHERE l.profil_id = v_uid;
  IF FOUND AND v_l.ville_id = v_v.id THEN
    -- Meme ville : on ne la reenregistre pas (la verification de la direction reste acquise).
    v_reponse := pg_catalog.jsonb_build_object(
      'ville', v_l.ville, 'pays_code', v_l.pays_code, 'fuseau_iana', v_l.fuseau_iana,
      'disponibilites_a_relire', false);
  ELSE
    -- Toutes les gardes du choix de ville (compte valide ou candidat, profil enseignant) sont celles-ci.
    v_reponse := public.enregistrer_ma_ville(v_v.id);
  END IF;

  IF v_declare IS NULL THEN
    v_declare := private.ecart_ville_pays(v_uid) ->> 'pays_declare';
  END IF;
  IF v_declare IS NOT NULL AND v_v.pays_code IS DISTINCT FROM v_declare THEN
    UPDATE public.lieux
       SET pays_confirme_le = pg_catalog.now(), pays_confirme_ville_id = v_v.id, pays_confirme_declare = v_declare
     WHERE profil_id = v_uid AND ville_id = v_v.id;
    PERFORM public.log_sensitive_access('lieu_pays_confirme', 'lieux', v_uid::text,
      pg_catalog.jsonb_build_object('ville_id', v_v.id, 'pays_ville', v_v.pays_code, 'pays_declare', v_declare));
  END IF;

  v_ecart := private.ecart_ville_pays(v_uid);
  RETURN v_reponse || pg_catalog.jsonb_build_object('ecart', v_ecart);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. La direction lit l'ecart dans le dossier (aucun geste a la place de la personne)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ecart_ville_pays_direction(p_candidature uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lecteur uuid;
  v_genre public.gender;
  v_super boolean;
  v_c public.candidatures%ROWTYPE;
BEGIN
  IF NOT coalesce((public.app_role() = 'admin' OR private.mission_porteuse()) AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'candidatures reservees a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT l.profile_id, l.genre, l.super_admin INTO v_lecteur, v_genre, v_super FROM private.mission_acteur() l;
  IF v_lecteur IS NULL OR NOT (v_super OR v_genre IS NOT NULL) THEN
    RAISE EXCEPTION 'genre du lecteur inconnu' USING ERRCODE = '42501';
  END IF;
  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_candidature;
  IF v_c.id IS NULL OR v_c.profile_id IS NULL THEN
    RETURN NULL;
  END IF;
  -- Meme portee que le dossier : hors portee, rien (le dossier lui-meme dit pourquoi).
  IF NOT (v_super OR v_c.genre = v_genre) OR NOT private.mission_permis(v_c.id, 'lire') THEN
    RETURN NULL;
  END IF;
  RETURN private.ecart_ville_pays(v_c.profile_id);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Le fuseau de la candidature suit la ville que la personne choisit
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.lieux_candidature_fuseau()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- H20 : les heures declarees d'une candidature se lisent dans ce fuseau ; il suit la ville choisie.
  IF NEW.profil_id IS NOT NULL AND NEW.fuseau_iana IS NOT NULL THEN
    UPDATE public.candidatures c
       SET fuseau_iana = NEW.fuseau_iana
     WHERE c.profile_id = NEW.profil_id
       AND c.fuseau_iana IS DISTINCT FROM NEW.fuseau_iana;
  END IF;
  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION private.lieux_candidature_fuseau() FROM PUBLIC, anon, authenticated;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.lieux'::pg_catalog.regclass AND t.tgname = 'lieux_candidature_fuseau'
                    AND NOT t.tgisinternal) THEN
    CREATE TRIGGER lieux_candidature_fuseau
      AFTER INSERT OR UPDATE OF fuseau_iana ON public.lieux
      FOR EACH ROW WHEN (NEW.profil_id IS NOT NULL)
      EXECUTE FUNCTION private.lieux_candidature_fuseau();
  END IF;
END
$declencheur$;

-- ---------------------------------------------------------------------------
-- 8. Une nouvelle ville efface la reponse « Oui, c'est ma ville » de l'ancienne
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.lieux_pays_confirme_suit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- H20 : la reponse vaut pour une ville ; une autre ville se confirme de nouveau.
  IF NEW.ville_id IS DISTINCT FROM OLD.ville_id THEN
    NEW.pays_confirme_le := NULL;
    NEW.pays_confirme_ville_id := NULL;
    NEW.pays_confirme_declare := NULL;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.lieux_pays_confirme_suit() FROM PUBLIC, anon, authenticated;

DO $declencheur_reponse$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.lieux'::pg_catalog.regclass AND t.tgname = 'lieux_pays_confirme_suit'
                    AND NOT t.tgisinternal) THEN
    CREATE TRIGGER lieux_pays_confirme_suit
      BEFORE UPDATE OF ville_id ON public.lieux
      FOR EACH ROW
      EXECUTE FUNCTION private.lieux_pays_confirme_suit();
  END IF;
END
$declencheur_reponse$;

-- ---------------------------------------------------------------------------
-- Droits : les trois portes publiques aux comptes connectes seulement
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.mon_ecart_ville_pays() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.confirmer_ma_ville(bigint, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.ecart_ville_pays_direction(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mon_ecart_ville_pays() TO authenticated;
GRANT EXECUTE ON FUNCTION public.confirmer_ma_ville(bigint, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ecart_ville_pays_direction(uuid) TO authenticated;

DO $postflight$
DECLARE
  v_f text;
  p pg_catalog.pg_proc%ROWTYPE;
  v_n integer;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.mon_ecart_ville_pays()', 'public.confirmer_ma_ville(bigint,text)',
                             'public.ecart_ville_pays_direction(uuid)', 'private.ecart_ville_pays(uuid)',
                             'private.lieux_candidature_fuseau()', 'private.lieux_pays_confirme_suit()'] LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v_f);
    IF p.oid IS NULL OR p.prosecdef IS DISTINCT FROM true
       OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
       OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H20 : % absente, sans search_path vide, ou ouverte a anon', v_f;
    END IF;
    IF v_f LIKE 'public.%' AND NOT pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H20 : % fermee aux comptes connectes', v_f;
    END IF;
    IF v_f LIKE 'private.%' AND pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H20 : % ouverte aux comptes connectes', v_f;
    END IF;
  END LOOP;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.fuseaux_pays'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('anon', 'private.fuseaux_pays', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'private.fuseaux_pays', 'SELECT') THEN
    RAISE EXCEPTION 'H20 : private.fuseaux_pays sans RLS ou lisible par un client';
  END IF;
  SELECT pg_catalog.count(*) INTO v_n FROM private.fuseaux_pays;
  IF v_n < 518 THEN
    RAISE EXCEPTION 'H20 : % fuseaux seulement dans private.fuseaux_pays (518 attendus)', v_n;
  END IF;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_attribute a
       WHERE a.attrelid = 'public.lieux'::pg_catalog.regclass AND NOT a.attisdropped
         AND a.attname IN ('pays_confirme_le', 'pays_confirme_ville_id', 'pays_confirme_declare')) <> 3 THEN
    RAISE EXCEPTION 'H20 : colonnes de la reponse absentes de public.lieux';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_trigger t
       WHERE t.tgrelid = 'public.lieux'::pg_catalog.regclass
         AND t.tgname IN ('lieux_candidature_fuseau', 'lieux_pays_confirme_suit')) <> 2 THEN
    RAISE EXCEPTION 'H20 : declencheurs lieux_candidature_fuseau ou lieux_pays_confirme_suit absents';
  END IF;
  -- La fonction qui enregistre la ville est restee la meme.
  IF (SELECT pg_catalog.md5(x.prosrc) FROM pg_catalog.pg_proc x
       WHERE x.oid = pg_catalog.to_regprocedure('public.enregistrer_ma_ville(bigint)'))
     IS DISTINCT FROM '502b5ec45363bd679a4e10a33c781ddd' THEN
    RAISE EXCEPTION 'H20 : public.enregistrer_ma_ville a change';
  END IF;
END
$postflight$;
