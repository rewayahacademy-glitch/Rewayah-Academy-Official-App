# 05. Comparaison avec les pratiques du marché (mission §9)

## Limites de cette comparaison

Recherche faite sur le web le 03/12/2026. Les sources de premier rang (Supabase, Google, NIST,
MDN, RFC) sont citées telles quelles. Les articles d'éditeurs (Corbado, MojoAuth, TrueLink)
vendent des produits d'authentification : je n'en retiens que ce qu'ils citent eux-mêmes de
sources de premier rang, ou ce que nos propres journaux confirment. **Je n'ai créé aucun compte
chez Duolingo, Khan Academy, Notion, Slack ou Canva pour cet audit** : aucune affirmation sur
leurs écrans actuels ne figure ici, faute de l'avoir vérifiée.

## Tableau

| N° | Pratique | Source | Bénéfice | Applicable ici ? | Recommandation | Priorité |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | Le code d'abord, le lien ensuite, quand la personne peut lire son courriel dans une autre application que celle où elle s'inscrit | Supabase, « Passwordless email sign-in » (le modèle décide lien ou code) ; Corbado, « Magic Link vs Email OTP » (le code ramène la personne sur la page de départ ; une connexion commencée dans le navigateur d'Instagram ou de TikTok laisse l'onglet de départ sur « Vérifiez votre courriel ») | La personne reste dans le navigateur où sont son vérificateur et ses réponses | Oui, c'est exactement P0-B | Inverser l'ordre à l'écran et dans le courriel | P0 |
| 2 | Lien du courriel par `token_hash`, vérifié par l'application (`verifyOtp`) au lieu de `{{ .ConfirmationURL }}` | Supabase, « Email templates », section « Email prefetching » : un lecteur automatique consomme `ConfirmationURL` et la personne obtient « Token has expired or is invalid » ; Supabase, « Passwordless email sign-in », « Use the PKCE flow » | Le lien marche dans n'importe quel navigateur et ne peut plus être consommé par un robot de messagerie ; il ne dépend plus du vérificateur | Oui : modèle à changer dans le tableau de bord, et l'application doit lire `token_hash` | Lot L3 | P0 |
| 3 | Le code dans le sujet ou la première ligne du courriel | Corbado (même article) : visible dans la notification sans ouvrir la messagerie ; à peser contre l'affichage sur écran verrouillé | Moins d'allers-retours ; un sujet distinct par message, donc pas d'empilement dans un fil | Oui | Sujet « 482 913 est votre code Rewayah Academy » | P1 |
| 4 | Un seul champ pour le code, `autocomplete="one-time-code"`, clavier numérique | MDN, guide « OTP » ; spécification HTML, autofill | Collage et remplissage automatique en un geste ; depuis iOS 17, Safari propose le code reçu dans Apple Mail | Déjà fait (`AutofillHints.oneTimeCode`, clavier numérique) ; reste à accepter les chiffres arabo-indiens | Garder ; corriger P2-A | P2 |
| 5 | Code d'au moins 6 chiffres, valable peu de temps, à usage unique | NIST SP 800-63B-4 (secrets hors bande : 6 chiffres au moins, 10 minutes) | Sécurité | 6 chiffres : oui. Durée : une heure dans le dépôt | Ramener à 10 ou 15 minutes **seulement après** le lot L1 (sinon plus d'échecs) ; réglage du directeur | P2 |
| 6 | Ne pas montrer un bouton Google qui va échouer dans un navigateur intégré ; proposer « ouvrir dans le navigateur » et le code par courriel | Google, « OAuth 2.0 Policies » et annonce du 29/06/2021 : les vues web intégrées sont refusées depuis le 30/09/2021 (`disallowed_useragent`), et un site est touché quand une **autre** application ouvre ses liens dans une vue web ; RFC 8252 §8.12 | Évite un mur incompréhensible | Oui. Nos journaux montrent une réussite Google dans le navigateur de Meta (U11) : ce n'est pas garanti dans la durée | Détecter prudemment (Facebook, Instagram, TikTok, jeton `; wv)` d'Android), afficher un bandeau, garder le code par courriel entièrement utilisable ; ne jamais bloquer à tort Chrome ou Safari | P1 |
| 7 | Une détection prudente : aucun faux positif | TrueLink, « Why Sign in with Google fails inside LINE, Facebook, and Instagram » (18/06/2026) : un faux positif est pire que le défaut ; sur iOS, ne reconnaître que les applications nommées | Ne casse pas un chemin qui marche | Oui | Liste courte de signatures nommées ; dans le doute, ne rien afficher | P1 |
| 8 | Délai visible avant un nouvel envoi, et un seul message valable à la fois dit clairement | Supabase (limites d'envoi configurables) ; constat interne R41 (9 liens en 80 minutes) et U03 (16 demandes) | Moins de liens et de codes périmés | Oui | 60 secondes côté écran ; limite côté tableau de bord à relever par le directeur | P1 |
| 9 | Authentification du domaine : SPF et DKIM, DMARC au moins `p=none`, alignement, désinscription en un clic sur les messages d'abonnement, taux de plainte sous 0,3 % | Google, « Email sender guidelines » (support.google.com/mail/answer/81126) | Les codes arrivent | Déjà conforme (`04` §6) | Surveiller Postmaster Tools ; durcir DMARC plus tard | P2 |
| 10 | Garder les réponses déjà données quand la personne change de navigateur ou d'appareil | Pratique générale des parcours « valeur avant compte » ; constat interne U09 | Ne pas faire refaire | Oui, mais demande le serveur | Lot S2, séparé et justifié (`08`) | P2 |
| 11 | Clé d'accès (passkey) après la première connexion | Corbado, guptadeepak.com (guide 2026) ; plateformes | Plus de courriel du tout aux connexions suivantes | Non pour l'instant : hors Boucle 1, et les vues web intégrées ne les prennent pas en charge sans accord de l'application hôte | Ne rien faire | P3 |
| 12 | Avis et preuve sociale près de la décision, pas sur l'écran d'effort | Voir `06-TEMOIGNAGES.md` ; sources secondaires seulement | Confiance | Avec réserve | Voir `06` | P3 |

## Ce que le marché ne résout pas à notre place

- Le P0-A (flux de session fermé par une erreur) est un défaut propre à notre code, sur une
  particularité de `supabase_flutter` (flux qui rejoue les erreurs). Aucune source ne le
  traite ; la preuve est notre essai local.
- La collision du paramètre `code` de nos liens d'invitation avec le `code` de PKCE est aussi
  propre à nous.

## Adresses des sources

- Supabase, Email templates : `https://supabase.com/docs/guides/auth/auth-email-templates`
- Supabase, Passwordless email sign-in : `https://supabase.com/docs/guides/auth/auth-email-passwordless`
- Google, Email sender guidelines : `https://support.google.com/mail/answer/81126`
- Google, OAuth 2.0 Policies : `https://developers.google.com/identity/protocols/oauth2/policies`
- Google Developers Blog, 29/06/2021, changements de sécurité dans les vues web intégrées :
  `https://developers.googleblog.com/2021/06/upcoming-security-changes-to-googles-oauth-2.0-authorization-endpoint.html`
- RFC 8252, OAuth 2.0 for Native Apps : `https://www.rfc-editor.org/rfc/rfc8252.html`
- NIST SP 800-63B-4 : `https://pages.nist.gov/800-63-4/sp800-63b.html`
- MDN, One-time passwords : `https://developer.mozilla.org/en-US/docs/Web/Security/Authentication/OTP`
- Corbado, Magic Link vs Email OTP : `https://www.corbado.com/blog/magic-link-vs-email-otp`
- MojoAuth, connexion dans les navigateurs intégrés :
  `https://mojoauth.com/blog/in-app-browser-login-passkeys-oauth-magic-links`
- TrueLink, 18/06/2026 :
  `https://truelink-group.com/en/blog/why-google-login-fails-in-line-facebook-in-app-browsers-2026/`
- Google Cloud Translation, tarifs : `https://cloud.google.com/products/translate/pricing`

Les pages de Google sur OAuth, la RFC, NIST et MDN sont citées d'après les extraits rendus par
la recherche et par les articles qui les citent ; je ne les ai pas relues en entier.
