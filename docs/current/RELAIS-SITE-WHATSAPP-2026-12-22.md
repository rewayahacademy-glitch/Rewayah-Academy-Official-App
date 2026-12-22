# Relais : le numéro WhatsApp officiel sur le site public

Directeur, 22/12/2026 : le numéro officiel est le **+44 20 4620 6465** (`https://wa.me/442046206465`). Puis : « une
autre session a eu la même idée, c'est la session de stratégie de promotion. Donne-lui, il va mettre ça sur le site
public, mais j'ai peur des spams interminables, alors il doit trouver une solution. »

**Qui fait quoi.** La session de promotion : tout `site-public/`. La session des livraisons (branche
`claude/livraison-3-1222`) : l'application, les courriels et les papiers. Elle ne touche plus au site.

## Ce que cette branche apporte, prêt, essayé, non fusionné

- Page Contact : une section WhatsApp en tête, dans les cinq langues ; page Aide : le même lien.
- Pied de toutes les pages : « Écrivez-nous sur WhatsApp » et le numéro, avec l'icône Phosphor.
- Une phrase fausse corrigée dans les cinq langues : « Il n'y a pas de numéro de téléphone ni de WhatsApp. » Elle est
  encore en ligne : à corriger dans tous les cas.
- Une adresse qui se coupait en plein mot sur téléphone (page Contact).
- Construction du site et 201 essais verts ; rendu vu à 390 et 1440, en français et en arabe.

## À ne pas fusionner tel quel : la crainte des spams

Le numéro y est écrit en clair sur 115 pages et dans les données destinées à Google (`contactPoint`). C'est ce que les
robots ramassent. À trancher par la session de promotion avant la mise en ligne. Pistes, de la plus simple à la plus
complète :

1. Ne jamais écrire le numéro dans la page : un bouton « Écrire sur WhatsApp », dont l'adresse est recomposée par le
   script au toucher, comme les courriels (`masquer_courriels`, `styles/site.js`). Retirer `contactPoint`.
2. Un seul endroit (la page Contact) au lieu de toutes les pages, après un choix court : « Je suis parent », « Je
   suis un adulte qui veut apprendre », « Je suis candidat ». Le candidat va à l'application, jamais à WhatsApp : 733
   candidats attendent, ce sont eux qui rempliraient la messagerie.
3. Un message déjà écrit selon ce choix : un message qui n'a pas cette forme se repère tout de suite. Ne jamais y
   mettre le nom d'une association (refus du directeur, 08/12/2026).
4. Dans WhatsApp Business : message d'accueil, message d'absence, réponses rapides, étiquettes ; bloquer et signaler.

La mesure existe déjà : un clic vers l'inscription se compte par lien (`lien_promotion_passage`) ; un clic vers
WhatsApp pourrait l'être de la même façon.
