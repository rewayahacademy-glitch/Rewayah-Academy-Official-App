// Les captures de la version des magasins (MAGASINS-1223), avec les vraies
// polices : ce que lit une famille dont le mois manque, et la connexion.
// Personnes inventees. Rien ne s'ecrit sans `CAPTURE_DIR`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/auth/retour_application.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';

import '../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import 'situations_magasin.dart';

void main() {
  group('captures', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(() => VersionMagasin.poserPourEssai(active: true));
    tearDown(() {
      VersionMagasin.poserPourEssai();
      LocaleSettings.setLocaleSync(AppLocale.fr);
    });

    final Map<String, String> pages = <String, String>{
      'accueil': Routes.tuteurAccueil,
      'foyer': Routes.tuteurFoyer,
      'fiche': Routes.ficheElevePour(FoyersFictifs.foyerA.first.id),
      'acces': Routes.ficheEleveSousPage(
        FoyersFictifs.foyerA.first.id,
        'acces',
      ),
      'compte': Routes.tuteurCompte,
    };
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final MapEntry<String, String> p in pages.entries) {
        testWidgets('${p.key} ${langue.name}', (WidgetTester tester) async {
          masquerRubanDebug();
          LocaleSettings.setLocaleSync(langue);
          await monterRouteur(
            tester,
            p.value,
            source: FausseSourceSession(sessionActive(AppRole.guardian)),
            taille: const Size(390, 1100),
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            surcharges: surchargesFamilleEnRetard(),
          );
          await stabiliser(tester);
          await capturerVue(tester, '${p.key}_${langue.name}_390');
        });
      }
      // Le retour de Google dans l'application installee : l'attente, puis
      // l'echec dit sur la page.
      for (final bool ouverte in <bool>[true, false]) {
        final String nom = ouverte ? 'retour_attente' : 'retour_echec';
        testWidgets('$nom ${langue.name}', (WidgetTester tester) async {
          masquerRubanDebug();
          LocaleSettings.setLocaleSync(langue);
          await monterRouteur(
            tester,
            '${Routes.connexion}?mode=connexion',
            source: FausseSourceSession(const SessionState.deconnecte()),
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          detecterRetourConnexion(
            Uri.parse('$schemeApplication://retour?code=X'),
          );
          if (!ouverte) terminerRetourConnexion(ouverte: false);
          await stabiliser(tester);
          await capturerVue(tester, '${nom}_${langue.name}_390');
          terminerRetourConnexion(ouverte: true);
        });
      }
    }
  }, skip: sautSansCapture);
}
