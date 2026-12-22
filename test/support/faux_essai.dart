// SALLE-1C : l'attente de l'entree ouvre l'essai de la camera et du micro des
// l'arrivee. Les tests de la salle qui n'en parlent pas lui donnent cet essai
// en memoire : il rend ses pistes tout de suite, et rien ne touche le SDK.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

/// Des pistes d'essai en memoire.
class FaussesPistesEssai implements PistesEssai, PistesReglables {
  /// Cree des pistes ; [avecCamera] faux : aucune image.
  FaussesPistesEssai({
    this.avecCamera = true,
    this.cameraRefusee = false,
    this.imageDemo,
    this.cameraOuverte,
    this.microOuvert,
  });

  /// L'identifiant de la camera ouverte, ou `null` (le defaut du navigateur).
  final String? cameraOuverte;

  /// L'identifiant du micro ouvert, ou `null`.
  final String? microOuvert;

  /// L'image rendue a la place du cadre vide (les captures : une personne de
  /// demonstration, jamais une vraie camera).
  final Widget? imageDemo;

  /// Vrai quand une image est rendue (tant que la camera n'est pas fermee ici).
  final bool avecCamera;

  bool _cameraCoupee = false;
  bool _microCoupe = false;

  @override
  bool get cameraCoupee => _cameraCoupee;

  @override
  bool get microCoupe => _microCoupe;

  @override
  Future<void> reglerCamera({required bool actif}) async {
    _cameraCoupee = !actif;
  }

  @override
  Future<void> reglerMicro({required bool actif}) async {
    _microCoupe = !actif;
    if (!actif) _niveau.value = 0;
  }

  @override
  final bool cameraRefusee;

  /// Le nombre de fermetures demandees.
  int fermetures = 0;

  /// Vrai apres [fermer].
  bool get fermee => fermetures > 0;

  final ValueNotifier<double> _niveau = ValueNotifier<double>(0);

  /// Le micro « entend » ce niveau, de 0 a 1.
  set entendre(double v) => _niveau.value = v;

  @override
  String? get cameraId => cameraOuverte;

  @override
  String? get microId => microOuvert;

  @override
  Widget? apercu() => avecCamera && !_cameraCoupee
      ? SizedBox.expand(
          key: const ValueKey<String>('faux-apercu'),
          child: imageDemo,
        )
      : null;

  @override
  ValueListenable<double> get niveau => _niveau;

  /// SALLE-UX-1216 : levee par [fermer] (piste que le navigateur refuse de
  /// rendre), apres le compte de la fermeture.
  Error? erreurFermeture;

  /// Vrai : le navigateur ne repond jamais a la fermeture.
  bool fermetureSansReponse = false;

  @override
  Future<void> fermer() async {
    fermetures++;
    if (fermetureSansReponse) await Completer<void>().future;
    final Error? erreur = erreurFermeture;
    if (erreur != null) throw erreur;
  }
}

/// Un essai en memoire qui rend ses pistes tout de suite.
class FauxEssaiMateriel implements EssaiMateriel {
  /// Cree l'essai ; [liste] : les appareils lus apres l'accord.
  FauxEssaiMateriel({
    this.liste = const <AppareilEssai>[],
    this.imageDemo,
    this.premiersParDefaut = false,
  });

  /// Vrai : sans appareil demande, les pistes ouvrent le premier de chaque
  /// sorte, comme le navigateur (pour que l'appareil choisi se lise).
  final bool premiersParDefaut;

  /// Voir [FaussesPistesEssai.imageDemo].
  final Widget? imageDemo;

  /// Les appareils.
  final List<AppareilEssai> liste;

  /// Les pistes ouvertes, dans l'ordre.
  final List<FaussesPistesEssai> ouvertes = <FaussesPistesEssai>[];

  /// SALLE-UX-1216 : donnee a chaque piste ouverte ([FaussesPistesEssai.erreurFermeture]).
  Error? erreurFermeture;

  /// Donne a chaque piste ouverte ([FaussesPistesEssai.fermetureSansReponse]).
  bool fermetureSansReponse = false;

  @override
  Future<List<AppareilEssai>> appareils() async => liste;

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    String? premier({required bool camera}) {
      for (final AppareilEssai a in liste) {
        if (a.camera == camera) return a.id;
      }
      return null;
    }

    final FaussesPistesEssai p = FaussesPistesEssai(
      imageDemo: imageDemo,
      cameraOuverte:
          cameraId ?? (premiersParDefaut ? premier(camera: true) : null),
      microOuvert:
          microId ?? (premiersParDefaut ? premier(camera: false) : null),
    );
    p.erreurFermeture = erreurFermeture;
    p.fermetureSansReponse = fermetureSansReponse;
    ouvertes.add(p);
    return p;
  }
}
