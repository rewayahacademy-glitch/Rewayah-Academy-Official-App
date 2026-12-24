import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/livres_classe/livre_classe.dart';
import '../../core/tc_bibliotheque/donnees_catalogue.dart'
    show portCatalogueProvider;

/// Vrai quand le serveur montre ce livre a la personne connectee : sa ligne
/// dans la Bibliotheque (`library_resource`), sous les memes regles que tout
/// document. La direction ouvre ou retient chaque livre a part ; un livre
/// retenu reste visible d'elle seule.
///
/// Un echec (reseau) lance : l'ecran distingue « pas ouvert » de « pas
/// joignable ».
final FutureProviderFamily<bool, LivreClasse> accesLivreClasseProvider =
    FutureProvider.family<bool, LivreClasse>(
      (Ref ref, LivreClasse livre) async =>
          await ref.watch(portCatalogueProvider).parId(livre.ressourceId) !=
          null,
    );
