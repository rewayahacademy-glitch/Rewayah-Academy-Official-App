// NUMERO-LONGUEUR-PAYS (directeur, 15/12/2026) : un numero WhatsApp a ete
// accepte avec une longueur qu'aucun numero du pays n'a ; WhatsApp ne le
// trouve pas. Exemple pris ici : le Senegal (« +221 »), dont les numeros ont
// 9 chiffres.
//
// Ce que le test prouve, un critere par test :
// - le champ WhatsApp (inscription, accueil de la famille, feuille de la
//   direction) refuse un numero dont la longueur ne correspond pas au pays,
//   et la phrase dit combien de chiffres il a et combien il en faut ;
// - un numero de la bonne longueur part, international ;
// - la feuille « Corriger le numero » de la direction dit la meme phrase,
//   et rien ne part ;
// - dans le dossier, un numero ENREGISTRE trop long pour son pays porte une
//   phrase sous le numero ; « Ouvrir WhatsApp » et « Corriger le numero »
//   restent a leur place ; un numero conforme n'a aucune phrase.
// Numeros fictifs seulement : le depot est public.
// Captures (CAPTURE_DIR) : 390 et 1440, francais et arabe.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/carte_lignes.dart';
import 'package:rewayah_academy/features/admin_admissions/ligne_whatsapp_direction.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/feuille_confirmation.dart';
import 'package:rewayah_academy/features/inscription/etapes/champ_whatsapp.dart';
import 'package:rewayah_academy/features/inscription/etapes/telephone_etape.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart' show FauxServiceReseau;
import '../support/hote_theme.dart';

class _Port implements PortWhatsappDirection {
  _Port(this.fiche);

  final FicheWhatsapp fiche;
  final List<String> ajouts = <String>[];

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async => fiche;

  @override
  Future<ReponseGeste> demander(
    String candidatureId, {
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) async {
    ajouts.add(numero);
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

const CibleWhatsapp _cible = (candidatureId: null, profilId: 'p1');

FicheWhatsapp _fiche(String numero) => FicheWhatsapp(
  candidatureId: 'c1',
  numero: numero,
  ajout: (par: 'Amina K.', le: DateTime.utc(2026, 12, 14, 9, 30)),
  ajoutParLaFamille: true,
  peutAjouter: true,
);

/// Un numero du Senegal fictif, trop long d'un chiffre.
const String _senegalTropLong = '+2217000000000';

/// Le meme, a la bonne longueur.
const String _senegal = '+221700000000';

Widget _carte() => Padding(
  padding: const EdgeInsets.all(AppSpacing.lg),
  child: Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: const CarteLignes(
        lignes: <Widget>[LigneWhatsappDirection(cible: _cible)],
      ),
    ),
  ),
);

void main() {
  group('le champ WhatsApp refuse une longueur hors du pays', () {
    Future<List<String?>> monter(WidgetTester tester) async {
      final List<String?> rendus = <String?>[];
      fixerVue(tester, vueMobile);
      await tester.pumpWidget(
        hoteTheme(
          ChampWhatsapp(paysInitial: 'SN', tente: true, onChanged: rendus.add),
        ),
      );
      await tester.pumpAndSettle();
      return rendus;
    }

    testWidgets('Senegal, 10 chiffres : refuse, la phrase compte', (
      tester,
    ) async {
      final List<String?> rendus = await monter(tester);
      await tester.enterText(find.byKey(ChampWhatsapp.numeroKey), '7000000000');
      await tester.pumpAndSettle();
      expect(rendus.last, isNull);
      expect(
        find.text(
          'Ce numéro a 10 chiffres ; un numéro de ce pays (Sénégal) en '
          'a 9.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Senegal, 9 chiffres : le numero part', (tester) async {
      final List<String?> rendus = await monter(tester);
      await tester.enterText(find.byKey(ChampWhatsapp.numeroKey), '700000000');
      await tester.pumpAndSettle();
      expect(rendus.last, _senegal);
      expect(find.textContaining('chiffres'), findsNothing);
    });
  });

  group('la feuille « Corriger le numero » de la direction', () {
    testWidgets('un numero trop long : la phrase vraie, rien ne part', (
      tester,
    ) async {
      final _Port port = _Port(_fiche(_senegalTropLong));
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(
        hoteTheme(
          const LigneWhatsappDirection(cible: _cible),
          surcharges: <Override>[
            portWhatsappDirectionProvider.overrideWithValue(port),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LigneWhatsappDirection.cleAjouter));
      await tester.pumpAndSettle();
      // Le pays se choisit dans la liste, comme la direction le ferait.
      await tester.tap(find.byKey(TelephoneEtape.paysChoisiKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(TelephoneEtape.rechercheKey),
        'Sénégal',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(TelephoneEtape.paysKey('SN')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(ChampWhatsapp.numeroKey), '7000000000');
      await tester.enterText(
        find
            .descendant(
              of: find.byType(FeuilleConfirmation),
              matching: find.byType(TextField),
            )
            .last,
        'Donne au telephone',
      );
      await tester.tap(find.byKey(FeuilleConfirmation.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.ajouts, isEmpty);
      expect(
        tester.widget<Text>(find.byKey(FeuilleConfirmation.cleErreur)).data,
        'Ce numéro a 10 chiffres ; un numéro de ce pays (Sénégal) en a 9.',
      );
    });
  });

  group('le dossier : un numero enregistre hors de la longueur du pays', () {
    Future<void> monter(WidgetTester tester, String numero) async {
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(
        hoteTheme(
          const LigneWhatsappDirection(cible: _cible),
          surcharges: <Override>[
            portWhatsappDirectionProvider.overrideWithValue(
              _Port(_fiche(numero)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('trop long : la phrase, et les gestes restent', (tester) async {
      await monter(tester, _senegalTropLong);
      final String phrase = tester
          .widget<Text>(find.byKey(LigneWhatsappDirection.cleLongueur))
          .data!;
      expect(phrase, startsWith('Ce numéro ne correspond pas à la longueur'));
      expect(phrase, contains('Sénégal'));
      expect(phrase, contains('9 chiffres'));
      expect(phrase, endsWith(' : à corriger.'));
      expect(find.byKey(LigneWhatsappDirection.cleOuvrir), findsOneWidget);
      expect(find.byKey(LigneWhatsappDirection.cleAjouter), findsOneWidget);
      expect(find.text(t.whatsapp.corriger), findsOneWidget);
    });

    testWidgets('conforme : aucune phrase', (tester) async {
      await monter(tester, _senegal);
      expect(find.byKey(LigneWhatsappDirection.cleLongueur), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleOuvrir), findsOneWidget);
    });

    testWidgets('un indicatif partage : l indicatif tient lieu de pays', (
      tester,
    ) async {
      await monter(tester, '+120255500001');
      expect(
        tester
            .widget<Text>(find.byKey(LigneWhatsappDirection.cleLongueur))
            .data,
        contains('+1'),
      );
    });
  });

  group('Capture : NUMERO-LONGUEUR-PAYS', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1440]) {
        final String suffixe = '${langue.languageCode}_${largeur.toInt()}';
        testWidgets('dossier_longueur_$suffixe', (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, Size(largeur, 360), 1);
          await tester.pumpWidget(
            hoteCapture(
              Scaffold(body: _carte()),
              surcharges: <Override>[
                portWhatsappDirectionProvider.overrideWithValue(
                  _Port(_fiche(_senegalTropLong)),
                ),
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
              ],
            ),
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'dossier_longueur_$suffixe')}',
          );
        });

        testWidgets('champ_longueur_$suffixe', (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, Size(largeur, 320), 1);
          await tester.pumpWidget(
            hoteCapture(
              Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ChampWhatsapp(
                        paysInitial: 'SN',
                        tente: true,
                        onChanged: (String? _) {},
                      ),
                    ),
                  ),
                ),
              ),
              surcharges: <Override>[
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
              ],
            ),
          );
          await tester.enterText(
            find.byKey(ChampWhatsapp.numeroKey),
            '7000000000',
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'champ_longueur_$suffixe')}',
          );
        });
      }
    }
  });
}
