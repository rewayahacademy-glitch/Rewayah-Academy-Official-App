# Une séance annulée est reportée à une autre date ; le cours individuel dans les Conditions

Ordre du pilote, 24/12/2026, 10 h 37 UTC. La règle est celle du directeur, donnée le matin et citée par le pilote : une séance annulée
par l'académie ou par l'enseignant « reste due : elle est reportée à une autre date » ; son prix n'est jamais rendu passé les 14 jours.
Le site disait « est remplacée ». En arabe, il disait « تُعوَّض », qui se lit aussi « est dédommagée ».

## D'abord, ce qui reste à faire ailleurs

1. **L'application dit encore « est remplacée »**, en français, en anglais et en arabe : `assets/i18n/`, `juridique.conditions.s3.blocs`
   et `juridique.annulation.s3.blocs`, le deuxième bloc. Elle doit aussi prendre la version `2026-12-v1` : le pilote l'a demandé à sa
   session, et #1068 s'alignera.
2. **Le contrat des familles, article 10, promet encore de rendre le prix** d'une séance qui ne peut pas être reportée, en trois langues
   (`CONTRATS-1222/CONTRAT-FAMILLE-*.md`, `modeles/contrat-famille.*.txt`, et les migrations des textes du contrat).
3. **La décision n'est pas encore écrite** dans `DECISION-TARIFS-2026-10-18.md`. Je n'écris pas une règle du directeur à sa place.

## Ce qui bouge par rapport au site actuel

| Endroit | Avant | Après |
| :--- | :--- | :--- |
| Accueil, sous les prix | « … est remplacée » | « … est reportée à une autre date » |
| Tarifs, « À savoir avant de commander » | « … est remplacée » | « … est reportée à une autre date » |
| Tarifs, « À savoir avant de commander » | Rien sur le cours individuel | Un point de plus, si la base donne l'offre. Aucun chiffre : la carte de la même page les donne |
| Conditions, 3. Les séances | « … est remplacée » | « … est reportée à une autre date » |
| Conditions, 1. Le service | Deux formules, rien sur le cours individuel | La phrase du contrat des familles, avec « sur demande » comme sur la carte |
| Annulation, 3. Absences et séances annulées | « … est remplacée » | « … est reportée à une autre date » |
| Conditions et Annulation, en haut de page | Version 2026-11-v2, texte du 6 novembre 2026 | Version 2026-12-v1, texte du 24 décembre 2026 (pilote, 24/12, 10 h 50 UTC). Confidentialité garde la sienne : un candidat l'accepte, et le serveur la contrôle |
| `tarifs.json` et son original | « … est remplacée », et la valeur `remplacee` | « … est reportée à une autre date », et `reportee`. Cette phrase ne s'affiche nulle part sur le site |

La phrase des Conditions ne porte aucun chiffre et ne dépend pas de la base : un texte juridique ne change pas quand un réglage change.

## Les phrases, avant et après

| Où | Langue | Avant | Après |
| :--- | :--- | :--- | :--- |
| Accueil, Tarifs | Français | Une séance annulée par l’académie est remplacée | Une séance annulée par l’académie est reportée à une autre date |
| Accueil, Tarifs | English | A session cancelled by the academy is replaced | A session cancelled by the academy is moved to another date |
| Accueil | العربية | كل حصة تلغيها الأكاديمية تُعوَّض | كل حصة تلغيها الأكاديمية تُنقل إلى موعد آخر |
| Tarifs | العربية | وإذا ألغت الأكاديمية حصةً عوّضتها بأخرى. | وإذا ألغت الأكاديمية حصةً نُقلت إلى موعد آخر. |
| Accueil, Tarifs | Español | Una sesión cancelada por la academia se sustituye | Una sesión cancelada por la academia se aplaza a otra fecha |
| Accueil, Tarifs | Português | Uma sessão cancelada pela academia é substituída | Uma sessão cancelada pela academia é remarcada para outra data |
| Conditions, Annulation | Français | … par l'académie ou par l'enseignant est remplacée. | … par l'académie ou par l'enseignant est reportée à une autre date. |
| Conditions, Annulation | English | … by the academy or by the teacher is replaced. | … by the academy or by the teacher is moved to another date. |
| Conditions, Annulation | العربية | الحصة التي تلغيها الأكاديمية أو يلغيها المعلّم تُعوَّض. | الحصة التي تلغيها الأكاديمية أو يلغيها المعلّم تُنقل إلى موعد آخر. |
| Conditions, Annulation | Español | … por la academia o por el profesor se sustituye. | … por la academia o por el profesor se aplaza a otra fecha. |
| Conditions, Annulation | Português | … pela academia ou pelo professor é substituída. | … pela academia ou pelo professor é remarcada para outra data. |

L'anglais et l'arabe reprennent les mots du contrat des familles : « we move it to another date », « نُقلت إلى موعد آخر ».

**Ajouté dans les Conditions, 1. Le service**

- Français : Un cours individuel se donne à un seul élève, sur demande. Sa durée, son rythme et son prix sont écrits avant que vous payiez.
- English : One-to-one lessons are for one student only, on request. Their length, frequency and price are confirmed in writing before you pay.
- العربية : أما الدرس الفردي فلطالب واحد، ويُقدَّم عند الطلب، وتُبيَّن مدته وعدد حصصه وسعره كتابةً قبل الدفع.
- Español : La clase individual es para un solo alumno y se da a petición. Su duración, su frecuencia y su precio se indican por escrito antes de que usted pague.
- Português : A aula individual é para um só aluno e é dada a pedido. A duração, a frequência e o preço são indicados por escrito antes de pagar.

**Ajouté dans Tarifs, « À savoir avant de commander »**

- Français : Le cours individuel se donne à un seul élève, sur demande. Son prix, le nombre de séances et leur durée sont écrits plus haut sur cette page.
- English : One-to-one lessons are for one student only, on request. Their price, the number of sessions and how long they last are set out higher up on this page.
- العربية : والدرس الفردي لطالب واحد، ويُقدَّم عند الطلب. وتجدون سعره وعدد حصصه ومدتها في أعلى هذه الصفحة.
- Español : La clase individual es para un solo alumno y se da a petición. Su precio, el número de sesiones y su duración figuran más arriba en esta página.
- Português : A aula individual é para um só aluno e é dada a pedido. O preço, o número de sessões e a duração estão indicados mais acima nesta página.

## Aucune page ne promet de rendre le prix d'une séance

Toutes les phrases visibles qui parlent de rendre de l'argent ont été relevées, dans les cinq langues. Il n'y en a que quatre sortes : les
14 jours, moins les séances suivies ; le premier mois, si la classe n'ouvre pas ou si la demande est retirée avant ; les mois payés d'avance
et pas commencés ; un paiement contesté auprès de la banque. Un test refuse le retour de « remplacée », et toute phrase qui dirait qu'une
séance annulée est rendue ou remboursée.

## Preuves

- 230 tests, verts avec la vraie base et sans. Trois sont nouveaux : deux échouent sur les anciennes phrases, le troisième dès qu'une
  langue porte une autre version ou une autre date que les autres.
- Comparé page par page avec le site en ligne : l'accueil, Tarifs, Conditions et Annulation changent, dans les cinq langues. Rien d'autre.
- 120 vues de ces quatre pages (cinq langues, six largeurs) : aucun débordement ajouté.
- Captures : `captures/seance-reportee/`.

## Ce qui n'est pas prouvé

- L'arabe, l'anglais, l'espagnol et le portugais n'ont pas été relus par une personne dont c'est la langue.
