# Une adresse sans la langue mène à la page du site

Ordre du pilote, 25/12/2026, 00 h 26 UTC : « oui, dans une demande à part, vers la page dans la langue du navigateur, avec la liste exacte des adresses menées (pas de règle large qui
avalerait une adresse de l'application) ».

## D'abord, ce qui n'est pas prouvé

- **Vercel n'a pas encore joué ces règles** : elles l'ont été par l'outil qu'il publie pour les lire (`@vercel/routing-utils` 6.6.6). À vérifier sur le vrai site après la mise en ligne.
- Combien de personnes tapent ces adresses n'est pas mesuré.

## Ce qui change

Une personne à qui l'on dit « rewayahacademy.com, tarifs » tape `rewayahacademy.com/tarifs`. Aujourd'hui l'application s'ouvre et répond « page introuvable ». Demain, la page des tarifs s'ouvre
dans sa langue.

**La liste exacte, dix adresses**, avec ou sans barre à la fin :
`/academie`, `/aide`, `/articles`, `/comment-ca-marche`, `/contact`, `/cours`, `/familles`, `/recrutement`, `/tarifs`, `/verifier`.

Pas dans la liste : `/avis`, parce que l'application a une page à cette adresse ; les pages juridiques, « Autres chemins », « Accessibilité » et « Protection des enfants », que personne ne dicte.
Toute autre adresse sans langue part vers l'application, comme avant.

| Le navigateur demande | La page s'ouvre en |
| :--- | :--- |
| Le français, l'arabe, l'anglais, l'espagnol ou le portugais en premier | Cette langue |
| Une autre langue, puis une des cinq (« néerlandais, français, anglais ») | Celle des cinq qu'il accepte ; l'anglais en dernier, parce que beaucoup de navigateurs l'ajoutent d'eux-mêmes |
| Aucune des cinq, ou rien (un robot) | Le français |

La redirection n'est jamais définitive : un appareil peut changer de langue. La liste est dans `site-public/build_site.py`, `PAGES_SANS_LANGUE`.

## Ce qui a été vérifié

- Vingt-sept cas de langue et d'adresse, dont le turc, le wolof suivi du français, le catalan, l'absence de langue, `www` et les liens de promotion.
- Les 25 débuts d'adresse de l'application (75 adresses, sur ses trois formes) : exactement la même réponse avant et après.
- Un essai garde tout cela, liste comprise. Il échoue sans les règles.
