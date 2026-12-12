-- Retirer le mot de passe du compte de la direction (directeur, 12/12/2026 :
-- « je n'ai pas mis de mot de passe, alors supprime-le vite »).
--
-- Le compte de la direction se connecte avec Google. Un mot de passe y etait
-- enregistre depuis le 06/09 (identite « email », jamais reutilisee depuis) :
-- une porte d'entree de trop. On efface seulement l'empreinte du mot de passe.
-- L'identite Google et le lien de connexion par courriel restent. Aucune
-- ligne n'est supprimee.
-- Le schema `auth` de la CI (supabase/tests/stub_auth.sql) n'a pas cette
-- colonne : la migration ne fait alors rien.
do $$
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users'
      and column_name = 'encrypted_password'
  ) then
    execute $q$
      update auth.users u
      set encrypted_password = ''
      where exists (
        select 1 from public.profiles p where p.id = u.id and p.role = 'admin'
      )
        and coalesce(u.encrypted_password, '') <> ''
    $q$;
  end if;
end
$$;
