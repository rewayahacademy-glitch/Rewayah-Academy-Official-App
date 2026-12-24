import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../livres/chargeur_livres.dart';
import '../livres/moteur_livres.dart';
import '../livres/ressource_livre.dart';
import 'catalogue_classe.g.dart';
import 'feuille_enseignant.dart';
import 'feuille_enseignant_donnees.g.dart';
import 'livre_lu.dart';

/// Le fichier [nom] d'un livre de classe (`ReglageLivre.fichier`), lu une fois
/// par visite. Il vient de l'appareil quand il y est deja, sinon du site ; un
/// fichier qui n'est pas celui du catalogue est refuse ([EchecLivre]) : un
/// texte du Coran ne s'affiche jamais sans etre verifie.
final FutureProviderFamily<LivreLu, String> livreLuProvider =
    FutureProvider.family<LivreLu, String>(
      (Ref ref, String nom) async {
        final RessourceLivre r = fichiersLivresClasse[nom]!.ressource!;
        final Uint8List octets = await ref
            .watch(chargeurLivresProvider)
            .obtenir(r);
        try {
          return LivreLu.depuisJson(
            jsonDecode(utf8.decode(octets)) as Map<String, Object?>,
          );
        } on Object catch (erreur) {
          throw EchecLivre(
            MotifEchecLivre.integrite,
            '${r.id} illisible : $erreur',
          );
        }
      },
      // Un echec se dit a l'ecran, avec « Reessayer » ; il ne se relance pas
      // seul en boucle.
      retry: (int _, Object _) => null,
    );

/// La feuille « A dire » de l'enseignant, lue une fois par visite.
final FutureProvider<FeuilleEnseignant> feuilleEnseignantProvider =
    FutureProvider<FeuilleEnseignant>((Ref ref) async {
      final Uint8List octets = await ref
          .watch(chargeurLivresProvider)
          .obtenir(feuilleEnseignantClasse);
      return FeuilleEnseignant.depuisJson(
        jsonDecode(utf8.decode(octets)) as Map<String, Object?>,
      );
    }, retry: (int _, Object _) => null);
