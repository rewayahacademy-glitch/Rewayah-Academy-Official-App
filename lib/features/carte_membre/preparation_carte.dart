// Ce qu'il faut avoir sous la main avant de peindre une carte : ses mots dans sa
// langue, la police arabe si elle sert, et la photo deja decodee. Une image
// peinte hors de l'ecran ne se corrige pas quand sa police arrive.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `FutureProviderFamily` n'est pas exporte par l'entree principale.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/documents/carte_membre.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/livres/polices_livres.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;

/// Les mots et la photo d'une carte.
@immutable
class PreparationCarte {
  /// Cree la preparation.
  const PreparationCarte({required this.textes, this.photo});

  /// Les mots, dans la langue de la carte.
  final Traductions textes;

  /// La photo decodee ; `null` : la porte de l'academie.
  final ui.Image? photo;
}

/// La langue d'une carte, et si elle a besoin de la police arabe (sa langue, ou
/// un nom ecrit en arabe).
typedef LangueDemandee = ({LangueCarte langue, bool arabe});

/// Vrai si le nom s'ecrit en arabe.
bool nomEnArabe(FaitsCarte f) => contientArabe(f.nomComplet);

/// Lit et decode la photo d'une personne ; `null` sans photo, sans droit, ou si
/// elle ne se lit pas.
typedef LirePhotoCarte = Future<ui.Image?> Function(Ref ref, String personneId);

/// La lecture de la photo employee par l'application.
final Provider<LirePhotoCarte> lirePhotoCarteProvider =
    Provider<LirePhotoCarte>((Ref _) => _lirePhoto);

Future<ui.Image?> _lirePhoto(Ref ref, String personneId) async {
  try {
    final String? url = await ref.read(
      photoPersonneProvider(personneId).future,
    );
    return url == null ? null : await _decoder(NetworkImage(url));
  } on Object {
    return null;
  }
}

Future<ui.Image?> _decoder(ImageProvider fournisseur) {
  final Completer<ui.Image?> fini = Completer<ui.Image?>();
  final ImageStream flux = fournisseur.resolve(ImageConfiguration.empty);
  late final ImageStreamListener ecoute;
  void clore(ui.Image? image) {
    flux.removeListener(ecoute);
    if (fini.isCompleted) {
      image?.dispose();
    } else {
      fini.complete(image);
    }
  }

  ecoute = ImageStreamListener((ImageInfo info, bool _) {
    final ui.Image copie = info.image.clone();
    info.dispose();
    clore(copie);
  }, onError: (Object _, StackTrace? _) => clore(null));
  flux.addListener(ecoute);
  return fini.future;
}

/// Les mots d'une carte, sa police prete. Gardes : changer de langue puis revenir
/// ne fait plus attendre.
final FutureProviderFamily<Traductions, LangueDemandee> motsCarteProvider =
    FutureProvider.autoDispose.family<Traductions, LangueDemandee>((
      Ref ref,
      LangueDemandee d,
    ) async {
      final AppLocale locale = switch (d.langue) {
        LangueCarte.fr => AppLocale.fr,
        LangueCarte.en => AppLocale.en,
        LangueCarte.ar => AppLocale.ar,
        LangueCarte.es => AppLocale.es,
        LangueCarte.pt => AppLocale.pt,
      };
      final (Traductions mots, bool _) = await (
        locale.build(),
        d.arabe ? attendrePolicesLivres() : Future<bool>.value(true),
      ).wait;
      if (ref.mounted) ref.keepAlive();
      return mots;
    }, retry: (int _, Object _) => null);

/// La photo d'une personne, decodee ; rendue quand plus rien ne la lit.
final FutureProviderFamily<ui.Image?, String> photoCarteProvider =
    FutureProvider.autoDispose.family<ui.Image?, String>((
      Ref ref,
      String personneId,
    ) async {
      final ui.Image? photo = await ref.read(lirePhotoCarteProvider)(
        ref,
        personneId,
      );
      if (photo == null) return null;
      if (!ref.mounted) {
        photo.dispose();
        return null;
      }
      ref.onDispose(photo.dispose);
      return photo;
    }, retry: (int _, Object _) => null);
