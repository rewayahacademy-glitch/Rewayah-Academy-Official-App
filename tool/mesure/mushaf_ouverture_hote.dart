// L'ecran mesure par `tool/mesure/mushaf_ouverture.dart` (lot LIVRES-2),
// charge en import differe : le vrai `MushafPage` a la page 544, sur les
// vrais providers du texte et de la mise en page. Seule la navigation, qui
// lit la position d'une personne, est remplacee par une navigation sans
// position. Note `window.mushafPret` a la premiere image ou la page de Medine
// est composee, police comprise.
//
// Pour la mesure « avant » (sur `main`, avant LIVRES-2), le seul changement
// est le service du Coran : `ServiceCoranSupabase` sur un PostgREST local qui
// rend les lignes de la migration 0013 (copie dans
// `docs/current/captures/E2E/LIVRES-2/avant_mushaf_ouverture_hote.dart.txt`).
// ignore_for_file: avoid_print

import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

/// La page mesuree : Al-Mujadila (la page de l'image du directeur), ou
/// `?page=N`.
final int _page = int.tryParse(Uri.base.queryParameters['page'] ?? '') ?? 544;

@JS('performance.now')
external double _maintenant();

@JS('mushafPret')
external set _pret(double valeur);

class _Page extends ControleurLectureCoran {
  @override
  EtatLectureCoran build() => EtatLectureCoran.ouverture(page: _page, zoom: 1);
}

class _SansPosition implements PortNavigationCoran {
  @override
  Future<int?> pageDe(CibleCoran cible) async => null;

  @override
  LectureCoran ouvrir({
    void Function(PositionLecture place)? asseoir,
    void Function(PositionLecture place)? proposer,
  }) => _LectureVide();

  @override
  Future<PositionLecture?> positionDeGroupe(String sessionId) async => null;

  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String r) async =>
      const <ResultatRechercheCoran>[];
}

/// Rien de commence, et rien ne se garde.
class _LectureVide implements LectureCoran {
  @override
  String? get enfant => null;

  @override
  Future<PositionLecture?> get place async => null;

  @override
  void tourner() {}

  @override
  bool garder(PageArretee page) => false;

  @override
  void envoyer() {}

  @override
  void rouvrir() {}

  @override
  void fermer([PageArretee? derniere]) {}
}

/// Le service du Coran de la mesure : celui de l'application.
List<Override> _service() => <Override>[];

/// Le Coran mesure.
class CoranMesure extends StatelessWidget {
  /// Cree l'ecran.
  const CoranMesure({super.key});

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: <Override>[
      lectureCoranProvider.overrideWith(_Page.new),
      portNavigationCoranProvider.overrideWithValue(_SansPosition()),
      ..._service(),
    ],
    child: const _Guetteur(),
  );
}

class _Guetteur extends ConsumerStatefulWidget {
  const _Guetteur();

  @override
  ConsumerState<_Guetteur> createState() => _EtatGuetteur();
}

class _EtatGuetteur extends ConsumerState<_Guetteur> {
  bool _note = false;

  @override
  Widget build(BuildContext context) {
    if (!_note) {
      final PageMushafVM? vue = ref.watch(pageMushafProvider(_page)).value;
      final bool police =
          ref.watch(policeMushafDisponibleProvider).value ?? false;
      if (vue != null && vue.estMadina15 && police) {
        _note = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _pret = _maintenant();
          print('mushaf pret');
        });
      }
    }
    return const MushafPage();
  }
}
