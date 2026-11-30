// Mesure de l'ouverture du Mushaf (lot LIVRES-2, 30/11/2026), dans un build
// web release, sans compte ni dorsale :
//
//   flutter build web --release -t tool/mesure/mushaf_ouverture.dart \
//     --dart-define=SUPABASE_URL=https://exemple.invalid ...
//
// Un hote minimal note dans la page `window.mushafDebut` (le moment ou
// l'ouverture commence : chargement du morceau differe, comme quand le
// routeur ouvre le Coran), puis charge en import differe
// `mushaf_ouverture_hote.dart` : le vrai ecran `MushafPage` a la page 544,
// sur les vrais providers du texte et de la mise en page. Tout le code du
// Coran est dans ce morceau differe, comme dans l'application. L'hote note
// `window.mushafPret` a la premiere image ou la page de Medine est composee,
// police comprise. `tool/mesure/mushaf_ouverture.mjs` lit les deux. Avec
// `?precharger=1`, le prechargement du reste du livre est permis (verifie par
// `mushaf_ouverture.mjs --precharger`) ; `?page=N` ouvre une autre page.

import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/prechargement_livres.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import 'mushaf_ouverture_hote.dart' deferred as hote;

@JS('performance.now')
external double _maintenant();

@JS('mushafDebut')
external set _debut(double valeur);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TranslationProvider(child: const _Hote()));
  // `?precharger=1` : comme l'application apres sa premiere image, le
  // prechargement du Coran devient possible (8 s apres, appareil libre).
  if (Uri.base.queryParameters.containsKey('precharger')) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => signalerPremierEcran(),
    );
  }
}

class _Hote extends StatefulWidget {
  const _Hote();

  @override
  State<_Hote> createState() => _EtatHote();
}

class _EtatHote extends State<_Hote> {
  bool _charge = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _debut = _maintenant();
      await hote.loadLibrary();
      if (mounted) setState(() => _charge = true);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
    locale: TranslationProvider.of(context).flutterLocale,
    supportedLocales: AppLocaleUtils.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _charge ? hote.CoranMesure() : const SizedBox.shrink(),
  );
}
