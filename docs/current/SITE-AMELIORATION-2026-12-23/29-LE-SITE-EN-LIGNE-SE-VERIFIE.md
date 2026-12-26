# Le site en ligne se vérifie tout seul, à chaque mise en ligne

25/12/2026, avec l'accord du pilote (10 h 25 UTC) : « il AVERTIT sans faire échouer la mise en ligne, une seule lecture par page, un refus 403 se note « non vérifié » et jamais « bon » ».

## Ce qui n'est pas prouvé, d'abord

- **Rien ne se passe encore** : l'outil est prêt, mais il ne sert que le jour où sa ligne est posée dans `.github/workflows/flutter-deploy.yml` (zone du pilote).
- L'outil n'a jamais lu le vrai site : l'hébergeur refuse nos lectures automatiques depuis 10 h 05. Tout a été essayé sur le site construit, servi par le poste d'un agent.
- Si l'hébergeur refuse un jour aussi les lectures de GitHub, ce contrôle dira « non vérifié ». L'étape d'avant (« Controle du bundle SERVI »), elle, passera au rouge alors que la mise en ligne est faite : elle ne
  distingue pas un refus d'une panne.
- Il compare des pages, il ne les regarde pas : une personne sur un vrai téléphone reste la preuve.

## Pourquoi

Après chaque mise en ligne, un agent relisait tout le site, 446 fichiers, pour dire si le site montre bien ce qui a été construit. Le 25/12, l'hébergeur a fermé la porte à tout ce qui n'est pas un navigateur, sans doute à cause de ces
lectures. La machine qui met en ligne a déjà le site construit sous la main : six petites lectures lui suffisent.

## Ce qu'il fait

| Lecture | Ce qu'elle prouve |
| :--- | :--- |
| Le numéro de la mise en ligne (un petit fichier de l'application, qui change à chaque fois) | Le site montre la nouvelle version, pas l'ancienne. Sans lui, une page que personne n'a retouchée aurait l'air bonne dans les deux cas |
| Cinq pages, une par langue ; elles changent avec ce numéro | La page montrée est celle qui vient d'être construite, à l'octet près. En trente numéros de suite, les 121 pages sont toutes passées |

Trois réponses possibles, écrites sur la mise en ligne, à lire sans ouvrir le site :

- **« Site en ligne : bon »** : six lectures identiques sur six, rien de moins.
- **« Site en ligne : NON VÉRIFIÉ »** : l'hébergeur a refusé, ou rien n'a répondu. Après un refus, il s'arrête : aucun second essai, et il ne se fait pas passer pour un navigateur.
- **« Site en ligne : À REGARDER »** : une page est différente, absente, renvoie ailleurs, ou le site montre encore l'ancienne version. L'adresse est écrite.

Dans tous les cas, la mise en ligne reste verte. Un contrôle qui se casse avertit, lui aussi.

## La ligne à poser

Dans `.github/workflows/flutter-deploy.yml`, juste après l'étape « Controle du bundle SERVI » :

```yaml
      # GARDE DU SITE. L'etape d'avant mesure l'application ; celle-ci compare le site servi a ce qui vient d'etre construit :
      # le numero de la mise en ligne, puis cinq pages, une par langue, lues une seule fois. Le site est deja en ligne : elle
      # avertit, elle ne fait jamais echouer. Un refus (403) se dit « non verifie », jamais « bon ».
      - name: Controle du site SERVI
        if: steps.cible.outputs.production == 'true'
        continue-on-error: true
        timeout-minutes: 3
        run: python3 site-public/controle_servi.py build/web
```

Pour lire le résultat ensuite, sans toucher au site (le numéro est celui du travail « Build Flutter Web & Deploy to Vercel ») :

```
gh api repos/<propriétaire>/<dépôt>/check-runs/<numéro>/annotations --jq '.[] | "\(.title) \(.message)"'
```

## Ce qui bouge par rapport au site actuel

Rien : aucune page, aucune image, aucun texte ne change.

## Ce qui a été vérifié

- Onze essais (`site-public/tests/test_controle_servi.py`), sans aucune lecture du vrai site : tout bon, un refus (six sortes), une page différente, absente, en panne ou qui renvoie ailleurs, l'ancienne version, un site muet, un contrôle cassé.
- Quatorze défauts posés exprès dans l'outil, un à la fois (« un refus compte comme bon », « on insiste après un refus », « un doute fait échouer »…) : les essais tombent à chaque fois.
- Le vrai site construit, 121 pages, servi par le poste : trente mises en ligne de suite, toutes « bon » ; puis une page refusée : « non vérifié », et la lecture s'arrête.
