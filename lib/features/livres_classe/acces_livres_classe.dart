import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/livres_classe/livre_classe.dart';
import '../../core/tc_bibliotheque/donnees_catalogue.dart'
    show portCatalogueProvider;
import '../../core/tc_bibliotheque/library_resource.dart' show PolitiqueAcces;
import 'memoire_livres_classe.dart' show profilDesLivresProvider;

/// Vrai quand le serveur montre ce livre a la personne connectee : sa ligne
/// dans la Bibliotheque (`library_resource`), sous les memes regles que tout
/// document. La direction ouvre ou retient chaque livre a part ; un livre
/// retenu reste visible d'elle seule.
///
/// La reponse vaut pour **un compte** ([profilDesLivresProvider]) et tant qu'un
/// ecran la regarde : un autre compte sur le meme appareil, ou une seconde
/// ouverture, la redemande au serveur.
///
/// Un echec (reseau) lance : l'ecran distingue « pas ouvert » de « pas
/// joignable ».
final FutureProviderFamily<bool, LivreClasse>
accesLivreClasseProvider = FutureProvider.autoDispose.family<bool, LivreClasse>(
  (Ref ref, LivreClasse livre) async {
    ref.watch(profilDesLivresProvider);
    return await ref.watch(portCatalogueProvider).parId(livre.ressourceId) !=
        null;
  },
  // Un echec se dit tout de suite, avec « Reessayer » : les relances
  // automatiques tenaient l'ecran sur son attente pres de quarante secondes.
  retry: (int _, Object _) => null,
);

/// Qui retrouve un livre que la direction rouvre : ceux qui le voyaient avant
/// qu'elle le ferme ([avant], retenu sur cet appareil tant que le livre n'a pas
/// change). Sans ce souvenir, un livre donne a des classes ([classes]) ne
/// revient qu'a elles : jamais a plus de monde que ce que l'on sait.
PolitiqueAcces accesALaReouverture(
  PolitiqueAcces? avant, {
  required int classes,
}) =>
    avant ??
    (classes > 0 ? PolitiqueAcces.groupeAssigne : PolitiqueAcces.inscrits);
