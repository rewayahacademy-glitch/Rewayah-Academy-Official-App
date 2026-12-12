// DEFAUTS-1212-A (12/12/2026) : le retour depuis un fil ouvert sur la page
// d'une Classe (famille), sur le VRAI routeur, en captures (390 et 1280, clair
// et sombre), avec des donnees de demonstration.
//
// Saute sans CAPTURE_DIR (mode d'emploi : `test/capture/LISEZ-MOI.md`).
// Chaque parcours verifie aussi ou mene le retour.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/classe_tuteur/classe_tuteur_page.dart';
import 'package:rewayah_academy/features/com_messages/entree_messages_contexte.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../features/classe_tuteur/support_classe.dart';
import '../features/com_messages/support_messages.dart';
import '../router/support_routeur.dart' show stabiliser;
import '../support/cloche.dart';
import 'outil_capture.dart' as cap;

const String _dossier = 'DEFAUTS-1212-A';

const Participant _enseignante = Participant(
  id: 'p-enseignante',
  nomAffiche: 'Sayyida Demo',
  fonction: 'Enseignante de la Classe',
);

FauxMessagesMetier _port() => FauxMessagesMetier(
  fils: <FilMetier>[
    filAvec(
      id: 'fil-demo',
      autre: _enseignante,
      objets: <ObjetLie>[
        ObjetLie(type: TypeObjetLie.classe, id: classeA, libelle: 'Classe A'),
      ],
    ),
  ],
  conversations: <String, List<ConversationPossible>>{
    cleObjet(TypeObjetLie.classe, classeA): <ConversationPossible>[
      ConversationPossible(
        interlocuteur: _enseignante,
        objet: ObjetLie(
          type: TypeObjetLie.eleve,
          id: eleveA1,
          libelle: 'Élève A1',
        ),
        filId: 'fil-demo',
      ),
    ],
  },
);

void main() {
  group('Capture : DEFAUTS-1212-A', skip: cap.sautSansCapture, () {
    setUpAll(() async {
      await cap.chargerPolicesDuDepot();
    });

    for (final int largeur in <int>[390, 1280]) {
      for (final Brightness lum in Brightness.values) {
        final String sombre = lum == Brightness.dark ? 'sombre' : 'clair';
        testWidgets('$largeur $sombre : Classe, fil, retour a la Classe', (
          WidgetTester tester,
        ) async {
          cap.fixerVueCapture(
            tester,
            largeur == 390 ? const Size(390, 844) : const Size(1280, 800),
            1,
          );
          late GoRouter routeur;
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                ...surchargesClasse(),
                portMessagesMetierProvider.overrideWithValue(_port()),
                capaciteEcrireOuverteTest,
              ],
              child: TranslationProvider(
                child: RepaintBoundary(
                  key: cap.cadreCapture,
                  child: Consumer(
                    builder: (BuildContext context, WidgetRef ref, Widget? _) {
                      routeur = ref.read(routeurProvider);
                      return MaterialApp.router(
                        debugShowCheckedModeBanner: false,
                        theme: AppTheme.pour(
                          InterfaceMode.standard,
                          Brightness.light,
                        ),
                        darkTheme: AppTheme.pour(
                          InterfaceMode.standard,
                          Brightness.dark,
                        ),
                        themeMode: lum == Brightness.dark
                            ? ThemeMode.dark
                            : ThemeMode.light,
                        locale: TranslationProvider.of(context).flutterLocale,
                        supportedLocales: AppLocaleUtils.supportedLocales,
                        localizationsDelegates:
                            GlobalMaterialLocalizations.delegates,
                        routerConfig: routeur,
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await stabiliser(tester);
          routeur.go(Routes.tuteurAccueil);
          await stabiliser(tester);
          Future<void> toucher(Finder cible) async {
            await tester.ensureVisible(cible);
            await stabiliser(tester);
            await tester.tap(cible);
            await stabiliser(tester);
          }

          await toucher(find.text(t.tuteur.accueil.voirLaClasse));
          expect(find.byType(ClasseTuteurPage), findsOneWidget);
          await cap.capturer(tester, '$_dossier/${largeur}_${sombre}_1_classe');
          await toucher(
            find.descendant(
              of: find.byKey(EntreeMessagesContexte.cleObjet),
              matching: find.text(
                t.com.messages.entree.ecrireA(nom: 'Sayyida Demo'),
              ),
            ),
          );
          expect(find.byType(FilDiscussion), findsOneWidget);
          await cap.capturer(tester, '$_dossier/${largeur}_${sombre}_2_fil');
          final Finder tel = find.byKey(EspaceTravailAdaptatif.cleRetourListe);
          await toucher(
            tel.evaluate().isNotEmpty
                ? tel.first
                : find.byType(DisqueRetour).first,
          );
          expect(find.byType(FilDiscussion), findsNothing);
          expect(find.byType(ClasseTuteurPage), findsOneWidget);
          await cap.capturer(
            tester,
            '$_dossier/${largeur}_${sombre}_3_retour_classe',
          );
        });
      }
    }
  });
}
