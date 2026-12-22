-- CANAL-SUPPORTS (directeur, 23/12/2026) : les supports payants de la Bibliothèque, dans un canal d'argent à part.
--   « Je veux que les paiements des cours aillent dans un canal à part […] que ces revenus de ces supports additionnels
--   […] ne se mélangent pas aux revenus principaux. » « Un seul paiement peut activer le support, ou bien le bundle, pour
--   toute la famille sur tous les appareils. C'est valable aussi pour un élève. »
--
-- Ce que pose ce fichier :
--   1. des tables à part (private.supports_*) : ni la commande d'un cours, ni le solde d'un élève, ni la trésorerie des
--      cours ne sont touchés, et rien ici n'écrit chez eux ;
--   2. l'achat ouvre un droit au FOYER, sans date de fin : toute la famille, tous les appareils. Un adulte seul est le
--      titulaire de son propre foyer. Un mois de cours impayé ne ferme jamais un support acheté ;
--   3. les trois portes de lecture (liste, fichier, politique de table) connaissent la règle « achat » ;
--   4. le prix et la part du partenaire sont figés sur la commande au moment de l'achat ;
--   5. seul l'événement signé du second compte Stripe ouvre un droit. Un remboursement complet ou une contestation le
--      ferme ; une contestation gagnée le rouvre.
-- Aucune donnée de personne n'est modifiée. Sans offre en vente, rien ne change pour personne.

-- 1. Tables -----------------------------------------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS private.supports_partenaires (
    id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
    nom text NOT NULL CONSTRAINT supports_partenaires_nom CHECK (pg_catalog.length(pg_catalog.btrim(nom)) BETWEEN 1 AND 120),
    part_pct numeric(5, 2) NOT NULL CONSTRAINT supports_partenaires_part CHECK (part_pct BETWEEN 0 AND 100),
    cree_par uuid,
    cree_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
    maj_le timestamptz NOT NULL DEFAULT pg_catalog.now()
);
ALTER TABLE private.supports_partenaires ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_partenaires FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_partenaires IS
  'Avec qui un support payant est vendu, et la part qui lui revient (en pourcentage du prix payé).';

CREATE TABLE IF NOT EXISTS private.supports_offres (
    id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
    titre text NOT NULL CONSTRAINT supports_offres_titre CHECK (pg_catalog.length(pg_catalog.btrim(titre)) BETWEEN 1 AND 200),
    description text CONSTRAINT supports_offres_description CHECK (pg_catalog.length(description) <= 4000),
    prix_mineur bigint NOT NULL CONSTRAINT supports_offres_prix CHECK (prix_mineur BETWEEN 100 AND 100000),
    devise text NOT NULL DEFAULT 'USD' CONSTRAINT supports_offres_devise CHECK (devise = 'USD'),
    partenaire_id uuid REFERENCES private.supports_partenaires (id),
    etat text NOT NULL DEFAULT 'brouillon' CONSTRAINT supports_offres_etat CHECK (etat IN ('brouillon', 'en_vente', 'retiree')),
    ordre integer NOT NULL DEFAULT 0,
    cree_par uuid,
    cree_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
    maj_le timestamptz NOT NULL DEFAULT pg_catalog.now()
);
ALTER TABLE private.supports_offres ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_offres FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_offres IS
  'Ce qui se vend : un support seul ou un pack (plusieurs supports). Le prix est celui de la direction, en centimes.';

CREATE TABLE IF NOT EXISTS private.supports_offres_contenu (
    offre_id uuid NOT NULL REFERENCES private.supports_offres (id),
    resource_id uuid NOT NULL REFERENCES public.library_resource (id),
    extrait_id uuid REFERENCES public.library_resource (id),
    rang integer NOT NULL DEFAULT 0,
    retire_le timestamptz,
    PRIMARY KEY (offre_id, resource_id),
    CONSTRAINT supports_offres_contenu_extrait CHECK (extrait_id IS DISTINCT FROM resource_id)
);
CREATE INDEX IF NOT EXISTS supports_offres_partenaire_idx ON private.supports_offres (partenaire_id);
CREATE INDEX IF NOT EXISTS supports_offres_contenu_resource ON private.supports_offres_contenu (resource_id);
CREATE INDEX IF NOT EXISTS supports_offres_contenu_extrait_idx ON private.supports_offres_contenu (extrait_id);
ALTER TABLE private.supports_offres_contenu ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_offres_contenu FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_offres_contenu IS
  'Les supports d''une offre, chacun avec son extrait : un document ordinaire de la Bibliothèque, ouvert à tous.';

CREATE TABLE IF NOT EXISTS private.supports_commandes (
    id uuid PRIMARY KEY,
    reference text NOT NULL UNIQUE,
    offre_id uuid NOT NULL REFERENCES private.supports_offres (id),
    acheteur uuid NOT NULL REFERENCES public.profiles (id),
    household_id uuid NOT NULL REFERENCES public.households (id),
    cle uuid NOT NULL,
    titre text NOT NULL,
    contenu uuid[] NOT NULL CONSTRAINT supports_commandes_contenu CHECK (pg_catalog.cardinality(contenu) BETWEEN 1 AND 50),
    prix_mineur bigint NOT NULL CONSTRAINT supports_commandes_prix CHECK (prix_mineur > 0),
    devise text NOT NULL,
    partenaire_id uuid REFERENCES private.supports_partenaires (id),
    part_pct numeric(5, 2) NOT NULL DEFAULT 0 CONSTRAINT supports_commandes_part CHECK (part_pct BETWEEN 0 AND 100),
    acces_immediat_le timestamptz NOT NULL,
    etat text NOT NULL DEFAULT 'preparation'
      CONSTRAINT supports_commandes_etat CHECK (etat IN ('preparation', 'attente', 'payee', 'echouee', 'perimee', 'remboursee')),
    motif text,
    session_prestataire text UNIQUE,
    paiement_prestataire text UNIQUE,
    environnement text CONSTRAINT supports_commandes_environnement CHECK (environnement IN ('test', 'live')),
    rembourse_mineur bigint NOT NULL DEFAULT 0 CONSTRAINT supports_commandes_rembourse CHECK (rembourse_mineur >= 0),
    conteste_le timestamptz,
    cree_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
    payee_le timestamptz,
    CONSTRAINT supports_commandes_cle UNIQUE (acheteur, cle)
);
CREATE INDEX IF NOT EXISTS supports_commandes_foyer ON private.supports_commandes (household_id);
CREATE INDEX IF NOT EXISTS supports_commandes_offre ON private.supports_commandes (offre_id);
CREATE INDEX IF NOT EXISTS supports_commandes_partenaire ON private.supports_commandes (partenaire_id);
CREATE INDEX IF NOT EXISTS supports_commandes_payee ON private.supports_commandes (payee_le);
ALTER TABLE private.supports_commandes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_commandes FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_commandes IS
  'Un achat de support. Titre, contenu, prix et part du partenaire sont figés à l''achat. Jamais mêlé aux paiements des cours.';

CREATE TABLE IF NOT EXISTS private.supports_droits (
    commande_id uuid NOT NULL REFERENCES private.supports_commandes (id),
    resource_id uuid NOT NULL REFERENCES public.library_resource (id),
    household_id uuid NOT NULL REFERENCES public.households (id),
    ouvert_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
    ferme_le timestamptz,
    ferme_motif text CONSTRAINT supports_droits_motif CHECK (ferme_motif IN ('remboursement', 'contestation')),
    PRIMARY KEY (commande_id, resource_id),
    CONSTRAINT supports_droits_ferme CHECK ((ferme_le IS NULL) = (ferme_motif IS NULL))
);
CREATE INDEX IF NOT EXISTS supports_droits_foyer ON private.supports_droits (household_id, resource_id) WHERE ferme_le IS NULL;
CREATE INDEX IF NOT EXISTS supports_droits_resource ON private.supports_droits (resource_id);
ALTER TABLE private.supports_droits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_droits FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_droits IS
  'Ce qu''un foyer a acheté : ouvert à toute la famille, sans date de fin.';

CREATE TABLE IF NOT EXISTS private.supports_evenements (
    environnement text NOT NULL CONSTRAINT supports_evenements_environnement CHECK (environnement IN ('test', 'live')),
    evenement_id text NOT NULL CONSTRAINT supports_evenements_id CHECK (pg_catalog.length(evenement_id) BETWEEN 1 AND 255),
    type text NOT NULL,
    commande_id uuid REFERENCES private.supports_commandes (id),
    issue text NOT NULL,
    recu_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
    PRIMARY KEY (environnement, evenement_id)
);
CREATE INDEX IF NOT EXISTS supports_evenements_commande ON private.supports_evenements (commande_id);
ALTER TABLE private.supports_evenements ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.supports_evenements FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.supports_evenements IS
  'Les événements du second compte Stripe, un par ligne : un événement rejoué n''a jamais deux effets.';

-- 2. Les portes -------------------------------------------------------------------------------------------------------

-- Le foyer de l'appelant (lu dans son jeton) a-t-il acheté ce support ?
CREATE OR REPLACE FUNCTION private.support_achete(p_resource_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM private.supports_droits d
                  WHERE d.resource_id = p_resource_id AND d.ferme_le IS NULL
                    AND d.household_id = public.app_household_id());
$function$;
REVOKE ALL ON FUNCTION private.support_achete(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.support_achete(uuid) TO authenticated;

-- Un support « achat » se lit : par la famille qui l'a payé ; par l'enseignant d'une classe à laquelle la direction l'a
-- attribué, pour l'enseigner. Personne d'autre (la direction passe par ailleurs).
CREATE OR REPLACE FUNCTION private.support_achat_lisible(p_resource_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (public.app_role() IN ('guardian', 'student') AND private.support_achete(p_resource_id))
    OR (public.app_role() = 'teacher'
        AND EXISTS (SELECT 1 FROM public.library_resource_groupe lrg
                      JOIN public.mes_groupes_v mg ON mg.groupe_id = lrg.groupe_id
                     WHERE lrg.resource_id = p_resource_id)), false);
$function$;
REVOKE ALL ON FUNCTION private.support_achat_lisible(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.support_achat_lisible(uuid) TO authenticated;

-- Le support est-il dans une offre en vente ? (sa vignette se montre alors avant l'achat)
CREATE OR REPLACE FUNCTION private.support_en_vente(p_resource_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM private.supports_offres_contenu c
                   JOIN private.supports_offres o ON o.id = c.offre_id AND o.etat = 'en_vente'
                  WHERE c.resource_id = p_resource_id AND c.retire_le IS NULL);
$function$;
REVOKE ALL ON FUNCTION private.support_en_vente(uuid) FROM PUBLIC, anon, authenticated;

-- Porte 1 : la liste. Reprise de 20261123921000, avec la seule règle « achat » en plus.
CREATE OR REPLACE FUNCTION private.n4_ressource_lisible(p_resource_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT public.app_account_valid()
       AND (
         public.app_role() = 'admin'
         OR (
           r.archived_at IS NULL
           AND r.current_version_id IS NOT NULL
           AND (
             (r.access_policy = 'publique' OR (r.access_policy = 'inscrits' AND public.app_role() IN ('admin', 'accountant', 'controller', 'teacher', 'guardian', 'student')))
             OR (r.access_policy = 'achat' AND private.support_achat_lisible(r.id))
             OR (
               r.access_policy IN ('groupe_assigne', 'enseignant_seul')
               AND EXISTS (
                 SELECT 1
                   FROM public.library_resource_groupe lrg
                  WHERE lrg.resource_id = r.id
                    AND private.acces_paye_groupe(lrg.groupe_id)
                    AND (
                      (
                        public.app_role() = 'teacher'
                        AND EXISTS (
                          SELECT 1 FROM public.mes_groupes_v mg
                           WHERE mg.groupe_id = lrg.groupe_id
                        )
                      )
                      OR (
                        public.app_role() IN ('guardian', 'student')
                        AND r.access_policy = 'groupe_assigne'
                        AND EXISTS (
                          SELECT 1 FROM public.mes_groupes_famille_v mg
                           WHERE mg.groupe_id = lrg.groupe_id
                        )
                      )
                    )
               )
             )
           )
         )
       )
       -- Le Coran reste ouvert a tout compte valide, paye ou non (regle du
       -- 04/11/2026, 20261104600000, arbitrage de l'architecte sur la revue I3) :
       -- l'exception porte sur l'identifiant du seul Coran seme, pas sur le type.
       -- CANAL-SUPPORTS : un support achete non plus ne depend pas du mois de cours.
       AND (private.acces_paye_appelant() OR r.id = private.coran_id() OR r.access_policy = 'achat')
       AND private.tranche_autorisee(r.tranches)
      FROM public.library_resource r
     WHERE r.id = p_resource_id
  ), false);
$function$;

-- Porte 2 : le fichier. Reprise de l'état en production, avec la seule règle « achat » en plus.
CREATE OR REPLACE FUNCTION public.autoriser_lecture_version(p_resource_version_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
declare
  v_role public.app_role;
  v_resource_id uuid;
  v_access_policy public.library_access_policy;
  v_asset_id uuid;
  v_numero_version integer;
  v_key text;
begin
  -- Keep this positive, null-safe role/account gate as the first executable
  -- statement: it is the F86 ROLE_POSITIVE_TEMPLATE.
  if not coalesce(
    public.app_account_valid()
      and public.app_role() in ('admin', 'accountant', 'controller', 'teacher', 'guardian', 'student'),
    false
  ) then
    raise exception 'lecture refusee' using errcode = '42501';
  end if;

  v_role := public.app_role();

  -- BIBLIOTHEQUE-UNE (D1) : la tranche d'age du document.
  if not private.tranche_autorisee_version(p_resource_version_id) then
    raise exception 'lecture refusee' using errcode = '42501';
  end if;

  -- Lot (B), 02/11/2026 : sans acces paye, pas de ressource. CANAL-SUPPORTS : un support achete n'en depend pas ; la
  -- requete qui suit verifie l'achat lui-meme.
  if not private.acces_paye_appelant()
     and not exists (select 1 from public.resource_version v
                       join public.library_resource r on r.id = v.resource_id and r.access_policy = 'achat'
                      where v.id = p_resource_version_id) then
    raise exception 'lecture refusee' using errcode = '42501';
  end if;

  select r.id, r.access_policy, da.id, v.numero_version, da.cle_stockage
    into v_resource_id, v_access_policy, v_asset_id, v_numero_version, v_key
    from public.resource_version v
    join public.library_resource r
      on r.id = v.resource_id
     and r.current_version_id = v.id
     and r.archived_at is null
    join public.download_asset da
      on da.id = v.download_asset_id
     and da.resource_version_id = v.id
    join public.library_version_rights rights
      on rights.resource_version_id = v.id
     and rights.approuve
     and 'application' = any(rights.usages)
     and (rights.expire_le is null or rights.expire_le > clock_timestamp())
    left join private.library_rights_proofs proof
      on proof.id = rights.preuve_id
     and proof.resource_version_id = v.id
     and proof.resource_id = r.id
   where v.id = p_resource_version_id
     and v.statut = 'publiee'
     and (rights.preuve_id is null or proof.statut = 'confirmee')
     and (
       v_role = 'admin'
       or (
         (r.access_policy = 'publique' OR (r.access_policy = 'inscrits' AND v_role IN ('admin', 'accountant', 'controller', 'teacher', 'guardian', 'student')))  -- BE-2a-2
       )
       or (r.access_policy = 'achat' and private.support_achat_lisible(r.id))
       or (
         r.access_policy in ('groupe_assigne', 'enseignant_seul')
         and exists (
           select 1
             from public.library_resource_groupe lrg
             join public.groupes g on g.id = lrg.groupe_id
            where lrg.resource_id = r.id
              and g.ended_at is null
              and (
                g.teacher_id = auth.uid()
                or (
                  r.access_policy = 'groupe_assigne'
                  and exists (
                    select 1
                      from public.groupe_membres m
                     where m.groupe_id = g.id
                       and m.left_at is null
                       and (m.student_id = auth.uid() or public.est_du_foyer(m.student_id))
                  )
                )
              )
         )
       )
     );

  if not found or v_key is null or v_key !~ (
    '^supports/' || v_asset_id::text || '/' || v_numero_version::text
      || '/[A-Za-z0-9][A-Za-z0-9._-]{0,127}$'
  ) then
    raise exception 'lecture refusee' using errcode = '42501';
  end if;

  perform public.log_sensitive_access(
    'library_read',
    'resource_version',
    p_resource_version_id::text,
    jsonb_build_object('resource_id', v_resource_id, 'operation', 'lecture')
  );

  return v_key;
end;
$function$;

-- Porte 3 : la politique de la table.
ALTER POLICY library_resource_lecture ON public.library_resource
USING (
  (SELECT public.app_account_valid())
  AND (
    (SELECT public.app_role()) = 'admin'::public.app_role
    OR (
      archived_at IS NULL AND current_version_id IS NOT NULL
      AND (
        access_policy = 'publique'::public.library_access_policy
        OR (access_policy = 'inscrits'::public.library_access_policy
            AND (SELECT public.app_role()) = ANY (ARRAY['admin'::public.app_role, 'accountant'::public.app_role,
                 'controller'::public.app_role, 'teacher'::public.app_role, 'guardian'::public.app_role,
                 'student'::public.app_role]))
        OR (access_policy = 'achat'::public.library_access_policy AND private.support_achat_lisible(id))
        OR (access_policy = ANY (ARRAY['groupe_assigne'::public.library_access_policy,
                                       'enseignant_seul'::public.library_access_policy])
            AND EXISTS (
              SELECT 1 FROM public.library_resource_groupe lrg
               WHERE lrg.resource_id = library_resource.id
                 AND (((SELECT public.app_role()) = 'teacher'::public.app_role
                       AND EXISTS (SELECT 1 FROM public.mes_groupes_v mg WHERE mg.groupe_id = lrg.groupe_id))
                      OR ((SELECT public.app_role()) = ANY (ARRAY['guardian'::public.app_role, 'student'::public.app_role])
                          AND library_resource.access_policy = 'groupe_assigne'::public.library_access_policy
                          AND EXISTS (SELECT 1 FROM public.mes_groupes_famille_v mg WHERE mg.groupe_id = lrg.groupe_id)))))
      )
    )
  )
  AND (private.acces_paye_appelant() OR id = private.coran_id()
       OR access_policy = 'achat'::public.library_access_policy)
  AND private.tranche_autorisee(tranches)
);

-- La vignette d'un support en vente se montre avant l'achat ; le fichier, jamais.
CREATE OR REPLACE FUNCTION public.bibliotheque_vignettes_autorisees(p_ids uuid[])
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'BibliothequeNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_ids IS NULL OR pg_catalog.cardinality(p_ids) NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'BibliothequeFiltreInvalide' USING ERRCODE = '22023';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', r.id, 'cle', r.vignette_cle)
                                ORDER BY r.id)
      FROM public.library_resource r
     WHERE r.id = ANY (p_ids)
       AND r.vignette_cle IS NOT NULL
       AND (private.n4_ressource_lisible(r.id)
            OR (public.app_role() IN ('guardian', 'student') AND r.archived_at IS NULL
                AND private.support_en_vente(r.id)))
  ), '[]'::jsonb);
END;
$function$;

-- Un support en vente reste payant, et un support vendu ne se retire pas aux familles qui l'ont payé.
CREATE OR REPLACE FUNCTION private.support_vendu_garde()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.access_policy IS DISTINCT FROM OLD.access_policy AND OLD.access_policy = 'achat'
     AND private.support_en_vente(OLD.id) THEN
    RAISE EXCEPTION 'support en vente : retirez d''abord l''offre' USING ERRCODE = '55000';
  END IF;
  IF NEW.archived_at IS NOT NULL AND OLD.archived_at IS NULL
     AND (private.support_en_vente(OLD.id)
          OR EXISTS (SELECT 1 FROM private.supports_droits d WHERE d.resource_id = OLD.id AND d.ferme_le IS NULL)) THEN
    RAISE EXCEPTION 'support vendu : des familles l''ont payé' USING ERRCODE = '55000';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.support_vendu_garde() FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE TRIGGER support_vendu_garde BEFORE UPDATE OF access_policy, archived_at ON public.library_resource
  FOR EACH ROW EXECUTE FUNCTION private.support_vendu_garde();

-- 3. La famille -------------------------------------------------------------------------------------------------------

-- Ce qui se vend, et ce que le foyer a déjà. Un enfant voit l'offre et l'extrait, jamais le prix : c'est son parent qui
-- achète.
CREATE OR REPLACE FUNCTION public.supports_en_vente()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_titulaire boolean := private.bf1_est_titulaire();
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() IN ('guardian', 'student'), false) THEN
    RAISE EXCEPTION 'reserve aux familles' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', o.id, 'titre', o.titre, 'description', o.description,
             'peutAcheter', v_titulaire,
             'prixMineur', CASE WHEN v_titulaire THEN o.prix_mineur END,
             'devise', CASE WHEN v_titulaire THEN o.devise END,
             'possede', x.n > 0 AND x.n = x.eus, 'dejaEus', x.eus,
             'contenu', x.contenu) ORDER BY o.ordre, o.titre, o.id)
      FROM private.supports_offres o
      CROSS JOIN LATERAL (
        SELECT pg_catalog.count(*) AS n,
               pg_catalog.count(*) FILTER (WHERE private.support_achete(r.id)) AS eus,
               pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'id', r.id, 'titre', r.title, 'description', r.description, 'type', r.resource_type::text,
                 'vignette', r.vignette_cle IS NOT NULL, 'possede', private.support_achete(r.id),
                 'extrait', CASE WHEN private.n4_ressource_lisible(c.extrait_id) THEN c.extrait_id END)
                 ORDER BY c.rang, r.title) AS contenu
          FROM private.supports_offres_contenu c
          JOIN public.library_resource r ON r.id = c.resource_id AND r.archived_at IS NULL
         WHERE c.offre_id = o.id AND c.retire_le IS NULL) x
     WHERE o.etat = 'en_vente' AND x.n > 0), '[]'::jsonb);
END;
$function$;

CREATE OR REPLACE FUNCTION private.support_commande_json(p_commande uuid)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'commandeId', c.id, 'reference', c.reference, 'titre', c.titre, 'etat', c.etat, 'motif', c.motif,
           'prixMineur', c.prix_mineur, 'devise', c.devise, 'rembourseMineur', c.rembourse_mineur,
           'creeLe', c.cree_le, 'payeeLe', c.payee_le, 'contenu', pg_catalog.to_jsonb(c.contenu))
    FROM private.supports_commandes c WHERE c.id = p_commande;
$function$;
REVOKE ALL ON FUNCTION private.support_commande_json(uuid) FROM PUBLIC, anon, authenticated;

-- Commander. Même clé, même commande. Le prix vient de l'offre, jamais de l'application. L'accord d'accès immédiat est
-- daté : un contenu numérique ouvert tout de suite ne se rend plus au bout de 14 jours.
CREATE OR REPLACE FUNCTION public.support_commander(p_offre uuid, p_cle uuid, p_acces_immediat boolean)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c private.supports_commandes;
  v_o private.supports_offres;
  v_contenu uuid[];
  v_id uuid := pg_catalog.gen_random_uuid();
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'achat reserve au titulaire du foyer' USING ERRCODE = '42501';
  END IF;
  IF p_offre IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'offre ou cle absente' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('support:' || public.app_household_id()::text, 0));
  SELECT * INTO v_c FROM private.supports_commandes WHERE acheteur = auth.uid() AND cle = p_cle;
  IF v_c.id IS NULL THEN
    IF p_acces_immediat IS NOT TRUE THEN
      RAISE EXCEPTION 'accord d''acces immediat requis' USING ERRCODE = '22023';
    END IF;
    SELECT * INTO v_o FROM private.supports_offres WHERE id = p_offre AND etat = 'en_vente';
    IF v_o.id IS NULL THEN
      RAISE EXCEPTION 'offre introuvable' USING ERRCODE = 'P0002';
    END IF;
    SELECT pg_catalog.array_agg(c.resource_id ORDER BY c.rang, c.resource_id) INTO v_contenu
      FROM private.supports_offres_contenu c
      JOIN public.library_resource r ON r.id = c.resource_id AND r.archived_at IS NULL
     WHERE c.offre_id = v_o.id AND c.retire_le IS NULL;
    IF v_contenu IS NULL THEN
      RAISE EXCEPTION 'offre vide' USING ERRCODE = 'P0002';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_contenu) x(id) WHERE NOT private.support_achete(x.id)) THEN
      RAISE EXCEPTION 'deja achete' USING ERRCODE = '23505';
    END IF;
    INSERT INTO private.supports_commandes
      (id, reference, offre_id, acheteur, household_id, cle, titre, contenu, prix_mineur, devise, partenaire_id, part_pct,
       acces_immediat_le)
    VALUES (v_id, 'RWS-' || pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_id::text), 1, 8)), v_o.id, auth.uid(),
            public.app_household_id(), p_cle, v_o.titre, v_contenu, v_o.prix_mineur, v_o.devise, v_o.partenaire_id,
            coalesce((SELECT p.part_pct FROM private.supports_partenaires p WHERE p.id = v_o.partenaire_id), 0),
            pg_catalog.clock_timestamp())
    RETURNING * INTO v_c;
    PERFORM public.log_sensitive_access('support_commande', 'supports_commandes', v_c.id::text,
      pg_catalog.jsonb_build_object('prix_mineur', v_c.prix_mineur, 'devise', v_c.devise, 'offre', v_c.offre_id));
  ELSIF v_c.offre_id <> p_offre THEN
    RAISE EXCEPTION 'cle deja utilisee pour un autre achat' USING ERRCODE = '22023';
  END IF;
  RETURN private.support_commande_json(v_c.id) || pg_catalog.jsonb_build_object('session', v_c.session_prestataire);
END;
$function$;

CREATE OR REPLACE FUNCTION public.supports_mes_achats()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'achats reserves au titulaire du foyer' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(private.support_commande_json(c.id) ORDER BY c.payee_le DESC, c.id)
      FROM private.supports_commandes c
     WHERE c.household_id = public.app_household_id() AND c.payee_le IS NOT NULL), '[]'::jsonb);
END;
$function$;

-- 4. Le serveur de paiement (clé de service seule) ----------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.support_commande_service(p_commande uuid, p_acheteur uuid)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.support_commande_json(c.id) || pg_catalog.jsonb_build_object('session', c.session_prestataire)
    FROM private.supports_commandes c WHERE c.id = p_commande AND c.acheteur = p_acheteur;
$function$;

-- Note la session ouverte chez Stripe. [p_ancienne] : la session qu'elle remplace, déjà fermée chez Stripe.
CREATE OR REPLACE FUNCTION public.support_attacher_session(p_commande uuid, p_acheteur uuid, p_ancienne text, p_session text,
                                                           p_environnement text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF p_session IS NULL OR p_environnement IS NULL OR p_environnement NOT IN ('test', 'live') THEN
    RAISE EXCEPTION 'session invalide' USING ERRCODE = '22023';
  END IF;
  UPDATE private.supports_commandes
     SET session_prestataire = p_session, environnement = p_environnement, etat = 'attente', motif = NULL
   WHERE id = p_commande AND acheteur = p_acheteur AND etat IN ('preparation', 'attente', 'perimee')
     AND (session_prestataire IS NOT DISTINCT FROM p_ancienne OR session_prestataire = p_session);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;
END;
$function$;

-- Un événement du second compte Stripe : le paiement, son échec, l'expiration, le remboursement, la contestation.
CREATE OR REPLACE FUNCTION public.support_evenement_stripe(p_evenement text, p_type text, p_environnement text,
    p_commande uuid, p_session text, p_paiement text, p_statut text, p_montant bigint, p_devise text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c private.supports_commandes;
  v_issue text := 'ignore';
BEGIN
  IF p_evenement IS NULL OR p_type IS NULL OR p_environnement IS NULL OR p_environnement NOT IN ('test', 'live') THEN
    RAISE EXCEPTION 'evenement invalide' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.supports_evenements (environnement, evenement_id, type, issue)
  VALUES (p_environnement, p_evenement, p_type, 'en_cours') ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN
    RETURN 'doublon';
  END IF;

  IF p_type LIKE 'checkout.session.%' THEN
    SELECT * INTO v_c FROM private.supports_commandes
     WHERE id = p_commande AND session_prestataire = p_session FOR UPDATE;
  ELSIF p_paiement IS NOT NULL THEN
    SELECT * INTO v_c FROM private.supports_commandes WHERE paiement_prestataire = p_paiement FOR UPDATE;
  END IF;

  IF v_c.id IS NULL THEN
    v_issue := 'commande_inconnue';
  ELSIF v_c.environnement IS DISTINCT FROM p_environnement THEN
    v_issue := 'environnement_different';
  ELSIF p_type IN ('checkout.session.completed', 'checkout.session.async_payment_succeeded') THEN
    IF p_statut IS DISTINCT FROM 'paid' THEN
      v_issue := 'paiement_en_attente';
    ELSIF v_c.etat IN ('payee', 'remboursee') THEN
      v_issue := 'deja_ouvert';
    ELSIF p_montant IS DISTINCT FROM v_c.prix_mineur
          OR pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise THEN
      UPDATE private.supports_commandes SET etat = 'echouee', motif = 'montant_incoherent',
             paiement_prestataire = p_paiement WHERE id = v_c.id;
      v_issue := 'montant_incoherent';
    ELSE
      UPDATE private.supports_commandes
         SET etat = 'payee', motif = NULL, paiement_prestataire = p_paiement, payee_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;
      INSERT INTO private.supports_droits (commande_id, resource_id, household_id)
      SELECT v_c.id, x.id, v_c.household_id FROM pg_catalog.unnest(v_c.contenu) x(id);
      PERFORM public.log_sensitive_access('support_achete', 'supports_commandes', v_c.id::text,
        pg_catalog.jsonb_build_object('prix_mineur', v_c.prix_mineur, 'devise', v_c.devise, 'paiement', p_paiement));
      v_issue := 'ouvert';
    END IF;
  ELSIF p_type = 'checkout.session.async_payment_failed' THEN
    UPDATE private.supports_commandes SET etat = 'echouee', motif = 'paiement_refuse'
     WHERE id = v_c.id AND etat IN ('preparation', 'attente');
    v_issue := CASE WHEN FOUND THEN 'echec' ELSE 'etat_' || v_c.etat END;
  ELSIF p_type = 'checkout.session.expired' THEN
    UPDATE private.supports_commandes SET etat = 'perimee', motif = 'session_expiree'
     WHERE id = v_c.id AND etat IN ('preparation', 'attente');
    v_issue := CASE WHEN FOUND THEN 'perime' ELSE 'etat_' || v_c.etat END;
  ELSIF v_c.etat NOT IN ('payee', 'remboursee') THEN
    v_issue := 'etat_' || v_c.etat;
  ELSIF p_type = 'charge.refunded' THEN
    -- Stripe donne le CUMUL remboursé : le droit ne se ferme que si tout est rendu.
    UPDATE private.supports_commandes
       SET rembourse_mineur = LEAST(GREATEST(rembourse_mineur, coalesce(p_montant, 0)), prix_mineur),
           etat = CASE WHEN coalesce(p_montant, 0) >= prix_mineur THEN 'remboursee' ELSE etat END
     WHERE id = v_c.id RETURNING * INTO v_c;
    IF v_c.etat = 'remboursee' THEN
      UPDATE private.supports_droits SET ferme_le = pg_catalog.clock_timestamp(), ferme_motif = 'remboursement'
       WHERE commande_id = v_c.id AND ferme_le IS NULL;
      v_issue := 'rembourse';
    ELSE
      v_issue := 'rembourse_en_partie';
    END IF;
    PERFORM public.log_sensitive_access('support_rembourse', 'supports_commandes', v_c.id::text,
      pg_catalog.jsonb_build_object('cumul_mineur', p_montant, 'issue', v_issue));
  ELSIF p_type = 'charge.dispute.created' THEN
    IF coalesce(p_statut, '') LIKE 'warning%' THEN
      v_issue := 'enquete';
    ELSE
      UPDATE private.supports_commandes SET conteste_le = pg_catalog.clock_timestamp() WHERE id = v_c.id;
      UPDATE private.supports_droits SET ferme_le = pg_catalog.clock_timestamp(), ferme_motif = 'contestation'
       WHERE commande_id = v_c.id AND ferme_le IS NULL;
      v_issue := 'conteste';
    END IF;
  ELSIF p_type = 'charge.dispute.closed' THEN
    IF p_statut = 'won' THEN
      UPDATE private.supports_commandes SET conteste_le = NULL WHERE id = v_c.id;
      UPDATE private.supports_droits SET ferme_le = NULL, ferme_motif = NULL
       WHERE commande_id = v_c.id AND ferme_motif = 'contestation';
      v_issue := 'contestation_gagnee';
    ELSIF p_statut = 'lost' THEN
      UPDATE private.supports_commandes
         SET etat = 'remboursee', motif = 'contestation_perdue', rembourse_mineur = prix_mineur WHERE id = v_c.id;
      v_issue := 'contestation_perdue';
    END IF;
  END IF;

  UPDATE private.supports_evenements SET issue = v_issue, commande_id = v_c.id
   WHERE environnement = p_environnement AND evenement_id = p_evenement;
  RETURN v_issue;
END;
$function$;

-- 5. La direction -------------------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.supports_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'partenaires', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', p.id, 'nom', p.nom, 'partPct', p.part_pct)
                                  ORDER BY p.nom, p.id) FROM private.supports_partenaires p), '[]'::jsonb),
    'offres', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'id', o.id, 'titre', o.titre, 'description', o.description, 'prixMineur', o.prix_mineur,
               'devise', o.devise, 'partenaireId', o.partenaire_id, 'etat', o.etat, 'ordre', o.ordre,
               'ventes', (SELECT pg_catalog.count(*) FROM private.supports_commandes c
                           WHERE c.offre_id = o.id AND c.environnement = 'live' AND c.etat = 'payee'),
               'contenu', coalesce((
                 SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                          'id', r.id, 'titre', r.title, 'publie', r.current_version_id IS NOT NULL,
                          'extraitId', c.extrait_id) ORDER BY c.rang, r.title)
                   FROM private.supports_offres_contenu c JOIN public.library_resource r ON r.id = c.resource_id
                  WHERE c.offre_id = o.id AND c.retire_le IS NULL), '[]'::jsonb)) ORDER BY o.ordre, o.titre, o.id)
        FROM private.supports_offres o), '[]'::jsonb));
END;
$function$;

CREATE OR REPLACE FUNCTION public.support_partenaire_enregistrer(p_id uuid, p_nom text, p_part_pct numeric)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_id IS NULL THEN
    INSERT INTO private.supports_partenaires (nom, part_pct, cree_par)
    VALUES (pg_catalog.btrim(p_nom), p_part_pct, auth.uid()) RETURNING id INTO v_id;
  ELSE
    -- Une part changée ne vaut que pour les achats à venir : elle est figée sur chaque achat passé.
    UPDATE private.supports_partenaires SET nom = pg_catalog.btrim(p_nom), part_pct = p_part_pct,
           maj_le = pg_catalog.clock_timestamp() WHERE id = p_id RETURNING id INTO v_id;
    IF v_id IS NULL THEN
      RAISE EXCEPTION 'partenaire introuvable' USING ERRCODE = 'P0002';
    END IF;
  END IF;
  PERFORM public.log_sensitive_access('support_partenaire', 'supports_partenaires', v_id::text,
    pg_catalog.jsonb_build_object('part_pct', p_part_pct));
  RETURN v_id;
END;
$function$;

-- Créer ou modifier une offre : titre, description, prix, partenaire, ordre, contenu [{id, extraitId}].
CREATE OR REPLACE FUNCTION public.support_offre_enregistrer(p_id uuid, p_saisie jsonb)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
  v_etat text;
  v_anciens uuid[];
  v_nouveaux uuid[];
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_saisie IS NULL OR pg_catalog.jsonb_typeof(p_saisie) <> 'object'
     OR (p_saisie - ARRAY['titre', 'description', 'prixMineur', 'partenaireId', 'ordre', 'contenu']) <> '{}'::jsonb
     OR pg_catalog.jsonb_typeof(p_saisie -> 'contenu') IS DISTINCT FROM 'array'
     OR pg_catalog.jsonb_array_length(p_saisie -> 'contenu') NOT BETWEEN 1 AND 50
     OR coalesce(p_saisie ->> 'prixMineur', '') !~ '^[0-9]{3,6}$' THEN
    RAISE EXCEPTION 'saisie invalide' USING ERRCODE = '22023';
  END IF;
  SELECT pg_catalog.array_agg(DISTINCT (x ->> 'id')::uuid) INTO v_nouveaux
    FROM pg_catalog.jsonb_array_elements(p_saisie -> 'contenu') x;
  IF EXISTS (SELECT 1 FROM pg_catalog.unnest(v_nouveaux) n(id)
              WHERE n.id = private.coran_id()
                 OR NOT EXISTS (SELECT 1 FROM public.library_resource r WHERE r.id = n.id AND r.archived_at IS NULL)) THEN
    RAISE EXCEPTION 'support introuvable, retire ou jamais payant' USING ERRCODE = '22023';
  END IF;

  IF p_id IS NULL THEN
    INSERT INTO private.supports_offres (titre, description, prix_mineur, partenaire_id, ordre, cree_par)
    VALUES (pg_catalog.btrim(coalesce(p_saisie ->> 'titre', '')),
            nullif(pg_catalog.btrim(coalesce(p_saisie ->> 'description', '')), ''),
            (p_saisie ->> 'prixMineur')::bigint, nullif(p_saisie ->> 'partenaireId', '')::uuid,
            coalesce((p_saisie ->> 'ordre')::integer, 0), auth.uid())
    RETURNING id INTO v_id;
  ELSE
    SELECT o.etat INTO v_etat FROM private.supports_offres o WHERE o.id = p_id FOR UPDATE;
    IF v_etat IS NULL THEN
      RAISE EXCEPTION 'offre introuvable' USING ERRCODE = 'P0002';
    END IF;
    SELECT pg_catalog.array_agg(c.resource_id) INTO v_anciens FROM private.supports_offres_contenu c
     WHERE c.offre_id = p_id AND c.retire_le IS NULL;
    -- Le contenu d'une offre en vente ne change pas sous les yeux d'une famille : on la retire, puis on la modifie.
    IF v_etat = 'en_vente' AND NOT (v_anciens <@ v_nouveaux AND v_nouveaux <@ v_anciens) THEN
      RAISE EXCEPTION 'offre en vente : retirez-la pour changer son contenu' USING ERRCODE = '55000';
    END IF;
    UPDATE private.supports_offres SET
           titre = pg_catalog.btrim(coalesce(p_saisie ->> 'titre', '')),
           description = nullif(pg_catalog.btrim(coalesce(p_saisie ->> 'description', '')), ''),
           prix_mineur = (p_saisie ->> 'prixMineur')::bigint,
           partenaire_id = nullif(p_saisie ->> 'partenaireId', '')::uuid,
           ordre = coalesce((p_saisie ->> 'ordre')::integer, 0), maj_le = pg_catalog.clock_timestamp()
     WHERE id = p_id;
    v_id := p_id;
    UPDATE private.supports_offres_contenu c SET retire_le = pg_catalog.clock_timestamp()
     WHERE c.offre_id = v_id AND c.resource_id <> ALL (v_nouveaux) AND c.retire_le IS NULL;
  END IF;
  INSERT INTO private.supports_offres_contenu (offre_id, resource_id, extrait_id, rang)
  SELECT DISTINCT ON ((x.v ->> 'id')::uuid) v_id, (x.v ->> 'id')::uuid, nullif(x.v ->> 'extraitId', '')::uuid, x.rang::integer
    FROM pg_catalog.jsonb_array_elements(p_saisie -> 'contenu') WITH ORDINALITY x(v, rang)
   ORDER BY (x.v ->> 'id')::uuid, x.rang
  ON CONFLICT (offre_id, resource_id) DO UPDATE SET extrait_id = EXCLUDED.extrait_id, rang = EXCLUDED.rang,
                                                      retire_le = NULL;
  PERFORM public.log_sensitive_access('support_offre_enregistree', 'supports_offres', v_id::text,
    pg_catalog.jsonb_build_object('prix_mineur', (p_saisie ->> 'prixMineur')::bigint));
  RETURN v_id;
END;
$function$;

-- Mettre en vente (les supports de l'offre deviennent payants) ou retirer de la vente. Un support retiré de la vente
-- reste ouvert aux familles qui l'ont payé, et ne redevient pas public tout seul.
CREATE OR REPLACE FUNCTION public.support_offre_etat(p_id uuid, p_en_vente boolean)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_etat text;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  PERFORM 1 FROM private.supports_offres o WHERE o.id = p_id FOR UPDATE;
  IF NOT FOUND OR p_en_vente IS NULL THEN
    RAISE EXCEPTION 'offre introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF p_en_vente THEN
    IF EXISTS (SELECT 1 FROM private.supports_offres_contenu c JOIN public.library_resource r ON r.id = c.resource_id
                WHERE c.offre_id = p_id AND c.retire_le IS NULL AND (r.archived_at IS NOT NULL OR r.current_version_id IS NULL)) THEN
      RAISE EXCEPTION 'un support de l''offre n''est pas publié' USING ERRCODE = '55000';
    END IF;
    UPDATE public.library_resource r SET access_policy = 'achat'
      FROM private.supports_offres_contenu c
     WHERE c.offre_id = p_id AND c.retire_le IS NULL AND r.id = c.resource_id AND r.access_policy <> 'achat';
  END IF;
  v_etat := CASE WHEN p_en_vente THEN 'en_vente' ELSE 'retiree' END;
  UPDATE private.supports_offres SET etat = v_etat, maj_le = pg_catalog.clock_timestamp() WHERE id = p_id;
  PERFORM public.log_sensitive_access('support_offre_etat', 'supports_offres', p_id::text,
    pg_catalog.jsonb_build_object('etat', v_etat));
  RETURN v_etat;
END;
$function$;

-- Les ventes d'une période, un total par partenaire : ce qui revient à chacun. Les frais de Stripe se lisent chez Stripe.
CREATE OR REPLACE FUNCTION public.supports_ventes(p_du date, p_au date)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_role() IN ('admin', 'accountant') AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  IF p_du IS NULL OR p_au IS NULL OR p_au < p_du THEN
    RAISE EXCEPTION 'periode invalide' USING ERRCODE = '22023';
  END IF;
  RETURN (
    WITH v AS (
      SELECT c.partenaire_id, c.devise, c.prix_mineur, c.rembourse_mineur,
             pg_catalog.round((c.prix_mineur - c.rembourse_mineur) * c.part_pct / 100)::bigint AS part
        FROM private.supports_commandes c
       WHERE c.environnement = 'live' AND c.payee_le >= (p_du::timestamp AT TIME ZONE 'Asia/Riyadh')
         AND c.payee_le < ((p_au + 1)::timestamp AT TIME ZONE 'Asia/Riyadh')
    )
    SELECT coalesce(pg_catalog.jsonb_agg(x.ligne ORDER BY x.nom NULLS LAST), '[]'::jsonb)
      FROM (
        SELECT p.nom, pg_catalog.jsonb_build_object(
                 'partenaireId', v.partenaire_id, 'partenaire', p.nom, 'devise', v.devise,
                 'ventes', pg_catalog.count(*), 'payeMineur', pg_catalog.sum(v.prix_mineur),
                 'rembourseMineur', pg_catalog.sum(v.rembourse_mineur),
                 'partPartenaireMineur', pg_catalog.sum(v.part),
                 'partAcademieMineur', pg_catalog.sum(v.prix_mineur - v.rembourse_mineur - v.part)) AS ligne
          FROM v LEFT JOIN private.supports_partenaires p ON p.id = v.partenaire_id
         GROUP BY v.partenaire_id, p.nom, v.devise) x);
END;
$function$;

-- 6. Droits d'appel -------------------------------------------------------------------------------------------------------

REVOKE ALL ON FUNCTION public.supports_en_vente(), public.support_commander(uuid, uuid, boolean),
  public.supports_mes_achats(), public.supports_direction(), public.support_partenaire_enregistrer(uuid, text, numeric),
  public.support_offre_enregistrer(uuid, jsonb), public.support_offre_etat(uuid, boolean),
  public.supports_ventes(date, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supports_en_vente(), public.support_commander(uuid, uuid, boolean),
  public.supports_mes_achats(), public.supports_direction(), public.support_partenaire_enregistrer(uuid, text, numeric),
  public.support_offre_enregistrer(uuid, jsonb), public.support_offre_etat(uuid, boolean),
  public.supports_ventes(date, date) TO authenticated;
REVOKE ALL ON FUNCTION public.support_commande_service(uuid, uuid),
  public.support_attacher_session(uuid, uuid, text, text, text),
  public.support_evenement_stripe(text, text, text, uuid, text, text, text, bigint, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.support_commande_service(uuid, uuid),
  public.support_attacher_session(uuid, uuid, text, text, text),
  public.support_evenement_stripe(text, text, text, uuid, text, text, text, bigint, text) TO service_role;
