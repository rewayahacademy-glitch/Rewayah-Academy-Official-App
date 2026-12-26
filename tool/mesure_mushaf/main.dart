// MUSHAF-FLUIDE (10/12/2026) : banc de mesure du feuilletage du mushaf dans
// un vrai navigateur, sans compte ni Supabase. Il monte le vrai lecteur
// (`MushafPage`) sur les vrais livres du site (`web/livres/`) et la vraie
// police ; seule la position de lecture est en memoire. Outil de mesure :
// jamais construit pour la production (`flutter build web -t
// tool/mesure_mushaf/main.dart`).
//
// Playwright mesure les images du navigateur (requestAnimationFrame) autour
// du glisser ; chaque position ecrite est notee par `window.__noterPage`.

import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart'
    show ResultatRechercheCoran;
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

@JS('__noterPage')
external void _noterPage(JSNumber page);

class _NavigationMemoire implements PortNavigationCoran {
  @override
  Future<int?> pageDe(CibleCoran cible) async => switch (cible) {
    CiblePage(page: final int page) => page,
    CibleSourate(sourate: final int sourate) => sourate,
    CibleJuz(juz: final int juz) => juz,
    CibleAyah(sourate: final int sourate) => sourate,
  };

  @override
  LectureCoran ouvrir({
    void Function(PositionLecture place)? asseoir,
    void Function(PositionLecture place)? proposer,
  }) => _LectureMemoire();

  @override
  Future<PositionLecture?> positionDeGroupe(String sessionId) async => null;

  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) async =>
      const <ResultatRechercheCoran>[];
}

/// Rien de commence ; chaque page gardee est notee.
class _LectureMemoire implements LectureCoran {
  @override
  String? get enfant => null;

  @override
  Future<PositionLecture?> get place async => null;

  @override
  void tourner() {}

  @override
  bool garder(PageArretee page) {
    if (page.origine != OrigineNavigation.personnelle) return false;
    _noterPage(page.position.page.toJS);
    return true;
  }

  @override
  void envoyer() {}

  @override
  void rouvrir() {}

  @override
  void fermer([PageArretee? derniere]) {
    if (derniere != null) garder(derniere);
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      overrides: <Override>[
        portNavigationCoranProvider.overrideWithValue(_NavigationMemoire()),
      ],
      child: TranslationProvider(
        child: Builder(
          builder: (BuildContext context) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: TranslationProvider.of(context).flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const MushafPage(),
          ),
        ),
      ),
    ),
  );
}
