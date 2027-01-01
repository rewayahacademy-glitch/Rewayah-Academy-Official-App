// Entree en cours fermee, livres ouverts (directeur, 01/01/2027) : l'appareil de
// l'enfant, a l'accueil, dans « Ma classe » et dans « Apprendre ». Par le VRAI
// routeur ; le compte est invente. Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/livres_ouverts_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';

import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart';
import '../support/harnais.dart';
import '../teaching_core/b/faux/faux_ports_b.dart';
import 'outil_capture.dart';

class _Ferme implements PortMonAcces {
  @override
  Future<AccesBeneficiaire?> monAcces() async => const AccesBeneficiaire(
    eleveId: 'p-student',
    prenom: 'Yusuf',
    etatAffiche: EtatAccesAffiche.sansEcheance,
    seancesPayantesOuvertes: false,
    gereSonAcces: false,
  );
}

final List<LibraryResource> _rayon = <LibraryResource>[
  ressource(id: ressourceCoran, titre: 'Coran', type: TypeRessource.quran),
  for (final (LivreClasse l, String titre) in const <(LivreClasse, String)>[
    (LivreClasse.coran, "Juz 'Amma en grands mots"),
    (LivreClasse.apprendre, 'Apprendre à lire'),
    (LivreClasse.ablutions, 'Les ablutions'),
    (LivreClasse.priere, 'La prière'),
    (LivreClasse.invocations, 'Les invocations quotidiennes'),
  ])
    ressource(id: l.ressourceId, titre: titre),
];

void main() {
  group('Capture : entree fermee, livres ouverts', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      vraiesCouverturesPourCapturer();
    });
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final (String ou, String adresse) in const <(String, String)>[
          ('accueil', Routes.eleve),
          ('ma-classe', Routes.eleveSuivi),
          ('apprendre', Routes.eleveApprendre),
        ]) {
          final String nom = '$ou-390-${langue.languageCode}-${theme.name}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            final SessionState session = sessionActive(AppRole.student);
            await monterRouteur(
              tester,
              adresse,
              source: FausseSourceSession(session),
              taille: Size(390, ou == 'apprendre' ? 1700 : 844),
              themeMode: theme,
              direction: langue == AppLocale.ar ? TextDirection.rtl : null,
              planFil: planFilPour(session),
              surcharges: <Override>[
                portMonAccesProvider.overrideWithValue(_Ferme()),
                portCatalogueProvider.overrideWithValue(
                  CatalogueLocal(ressources: _rayon),
                ),
                depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(false),
                ),
                portCapaciteEleveProvider.overrideWithValue(
                  const PortCapaciteEleveFactice(autonomes: <String>{}),
                ),
              ],
            );
            await stabiliser(tester);
            await capturerLivre(tester, nom);
          });
        }
      }
    }
  });
}
