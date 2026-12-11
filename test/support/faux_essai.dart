// SALLE-1C : l'attente de l'entree ouvre l'essai de la camera et du micro des
// l'arrivee. Les tests de la salle qui n'en parlent pas lui donnent cet essai
// en memoire : il rend ses pistes tout de suite, et rien ne touche le SDK.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

/// Des pistes d'essai en memoire.
class FaussesPistesEssai implements PistesEssai {
  /// Cree des pistes ; [avecCamera] faux : aucune image.
  FaussesPistesEssai({
    this.avecCamera = true,
    this.cameraRefusee = false,
    this.imageDemo,
  });

  /// L'image rendue a la place du cadre vide (les captures : une personne de
  /// demonstration, jamais une vraie camera).
  final Widget? imageDemo;

  /// Vrai quand une image est rendue.
  final bool avecCamera;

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
  String? get cameraId => null;

  @override
  String? get microId => null;

  @override
  Widget? apercu() => avecCamera
      ? SizedBox.expand(
          key: const ValueKey<String>('faux-apercu'),
          child: imageDemo,
        )
      : null;

  @override
  ValueListenable<double> get niveau => _niveau;

  @override
  Future<void> fermer() async {
    fermetures++;
  }
}

/// Un essai en memoire qui rend ses pistes tout de suite.
class FauxEssaiMateriel implements EssaiMateriel {
  /// Cree l'essai ; [liste] : les appareils lus apres l'accord.
  FauxEssaiMateriel({this.liste = const <AppareilEssai>[], this.imageDemo});

  /// Voir [FaussesPistesEssai.imageDemo].
  final Widget? imageDemo;

  /// Les appareils.
  final List<AppareilEssai> liste;

  /// Les pistes ouvertes, dans l'ordre.
  final List<FaussesPistesEssai> ouvertes = <FaussesPistesEssai>[];

  @override
  Future<List<AppareilEssai>> appareils() async => liste;

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    final FaussesPistesEssai p = FaussesPistesEssai(imageDemo: imageDemo);
    ouvertes.add(p);
    return p;
  }
}
