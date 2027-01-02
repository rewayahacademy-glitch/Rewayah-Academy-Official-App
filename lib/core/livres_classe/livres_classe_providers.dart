import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../i18n/strings.g.dart';
import '../livres/chargeur_livres.dart';
import '../livres/moteur_livres.dart';
import '../livres/ressource_livre.dart';
import '../theme/polices_differees.dart';
import 'catalogue_classe.g.dart';
import 'feuille_enseignant.dart';
import 'feuille_enseignant_donnees.g.dart';
import 'livre_lu.dart';
import 'mots_des_livres.dart';

/// La langue dans laquelle les supports s'affichent : celle de l'application.
/// Elle change en meme temps qu'elle ; les pages ouvertes se relisent alors.
final Provider<String> langueDesSupportsProvider = Provider<String>((Ref ref) {
  final String langue = LocaleSettings.currentLocale.languageCode;
  final StreamSubscription<AppLocale> ecoute = LocaleSettings.getLocaleStream()
      .listen((AppLocale l) {
        if (l.languageCode != langue) ref.invalidateSelf();
      });
  ref.onDispose(ecoute.cancel);
  return langue;
});

/// Le fichier [nom] dans [langue]. Le francais garde son nom : c'est celui
/// qu'une place gardee et la page d'une classe retiennent, pour tout le monde.
/// C'est aussi le francais tant que la langue n'est pas chargee
/// ([chargerMotsDesLivres]).
RessourceLivre ressourceDuLivre(String nom, String langue) {
  final RessourceLivre francais = fichiersLivresClasse[nom]!.ressource!;
  return switch (motsDesLivres(langue)?.fichiers[nom]) {
    null => francais,
    (final String empreinte, final int taille) => RessourceLivre(
      id: '${francais.id}-$langue',
      nature: francais.nature,
      source: SourceWeb(
        'livres/classe-$nom-$langue-${empreinte.substring(0, 8)}.json',
      ),
      empreinte: empreinte,
      taille: taille,
    ),
  };
}

/// Le fichier [nom] d'un livre de classe (`ReglageLivre.fichier`), dans la
/// langue de l'application, lu une fois par visite. Une page porte le meme
/// numero, les memes dessins et les memes lignes dans toutes les langues : en
/// salle, chacun lit la sienne et le pointeur montre le meme endroit.
///
/// Il vient de l'appareil quand il y est deja, sinon du site ; un fichier qui
/// n'est pas celui du catalogue est refuse ([EchecLivre]) : un texte du Coran ne
/// s'affiche jamais sans etre verifie.
final FutureProviderFamily<LivreLu, String>
livreLuProvider = FutureProvider.family<LivreLu, String>(
  (Ref ref, String nom) async {
    final String langue = ref.watch(langueDesSupportsProvider);
    if (langue != 'fr' && motsDesLivres(langue) == null) {
      await chargerMotsDesLivres(langue);
    }
    final RessourceLivre r = ressourceDuLivre(nom, langue);
    final ChargeurLivres chargeur = ref.watch(chargeurLivresProvider);
    Uint8List octets;
    try {
      octets = await chargeur.obtenir(r);
    } on EchecLivre {
      // Le reseau manque, et la meme page est deja sur l'appareil en
      // francais : elle vaut mieux qu'une page absente.
      final RessourceLivre francais = ressourceDuLivre(nom, 'fr');
      if (identical(r, francais) || !await chargeur.estGardee(francais)) {
        rethrow;
      }
      octets = await chargeur.obtenir(francais);
    }
    // Les phrases d'une page en arabe ont la police arabe de l'application ;
    // la page n'attend pas, elle se repeint quand elle arrive.
    if (langue == 'ar') unawaited(chargerPoliceArabe());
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

/// La feuille « A dire » de l'enseignant, dans la langue de l'application, lue
/// une fois par visite.
final FutureProvider<FeuilleEnseignant> feuilleEnseignantProvider =
    FutureProvider<FeuilleEnseignant>((Ref ref) async {
      final Uint8List octets = await ref
          .watch(chargeurLivresProvider)
          .obtenir(
            feuilleEnseignantAutresLangues[ref.watch(
                  langueDesSupportsProvider,
                )] ??
                feuilleEnseignantClasse,
          );
      return FeuilleEnseignant.depuisJson(
        jsonDecode(utf8.decode(octets)) as Map<String, Object?>,
      );
    }, retry: (int _, Object _) => null);
