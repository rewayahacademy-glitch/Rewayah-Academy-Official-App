// LOT 5A (14/12/2026), lignes 41 et 42 de l'inventaire : le composant
// WhatsApp unique de la direction et ses deux gestes.
//
// Ce que le test prouve, un critere par test :
// - le numero, « Ouvrir WhatsApp », et la phrase ecrite sur l'objet (qui l'a
//   ajoute ou donne, et quand) ;
// - sans numero, « Demander le numero » et « Ajouter le numero » quand le
//   serveur dit qu'ils peuvent aboutir ; la demande part avec sa cle, l'avis
//   en haut le dit, la fiche est relue ;
// - un refus du serveur se dit dans l'avis (echec), jamais dans le contenu ;
// - sans demande d'admission, ou sans compte famille : aucun bouton, une
//   phrase vraie dit pourquoi ;
// - une demande deja faite aujourd'hui : la phrase le dit, pas de bouton ;
// - « Ajouter le numero » : le champ de l'inscription, un motif, le numero
//   international part ;
// - hors ligne : aucun geste ; masque : rien ; lecture impossible : la phrase
//   et « Reessayer » ;
// - la ligne de l'accueil de la famille dit le jour de la demande, et la
//   notification `whatsapp_demande` a son texte.
// Captures (CAPTURE_DIR) : 390, 1280, 1440 en francais, anglais, arabe.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/dossier/whatsapp_famille.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/carte_lignes.dart';
import 'package:rewayah_academy/features/accueil_famille/ligne_whatsapp_famille.dart';
import 'package:rewayah_academy/features/admin_admissions/ligne_whatsapp_direction.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/feuille_confirmation.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart' show FauxServiceReseau;
import '../support/hote_theme.dart';

class _Port implements PortWhatsappDirection {
  _Port(this.fiche, {this.refus, this.notifies = 1});

  FicheWhatsapp fiche;
  final String? refus;

  /// Le nombre de tuteurs prevenus que rend le serveur.
  final int notifies;
  int lectures = 0;
  final List<String> demandes = <String>[];
  final List<Map<String, String>> ajouts = <Map<String, String>>[];
  bool lectureEchoue = false;

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async {
    lectures++;
    if (lectureEchoue) throw StateError('serveur');
    return fiche;
  }

  @override
  Future<ReponseGeste> demander(
    String candidatureId, {
    required String cle,
  }) async {
    demandes.add(cle);
    if (refus case final String code) {
      throw GesteRefuse(code, const <String, Object?>{'par': 'Amina K.'});
    }
    return ReponseGeste(
      ok: true,
      code: 'fait',
      donnees: <String, Object?>{'notifies': notifies},
    );
  }

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) async {
    ajouts.add(<String, String>{
      'candidature': candidatureId,
      'numero': numero,
      'motif': motif,
      'cle': cle,
    });
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

const CibleWhatsapp _cible = (candidatureId: null, profilId: 'p1');

final DateTime _le = DateTime.utc(2026, 12, 14, 9, 30);

FicheWhatsapp _sansNumero({
  bool demander = true,
  bool ajouter = true,
  FaitWhatsapp? demande,
  bool aujourdhui = false,
  RaisonWhatsapp? raison,
}) => FicheWhatsapp(
  candidatureId: raison == RaisonWhatsapp.sansDemandeAdmission ? null : 'c1',
  raison: raison,
  demande: demande,
  demandeAujourdhui: aujourdhui,
  peutDemander: raison == null && demander,
  peutAjouter: raison == null && ajouter,
);

FicheWhatsapp _avecNumero({bool famille = false}) => FicheWhatsapp(
  candidatureId: 'c1',
  numero: '+33612345678',
  ajout: (par: 'Amina K.', le: _le),
  ajoutParLaFamille: famille,
  peutAjouter: true,
);

Future<void> _monter(
  WidgetTester tester,
  _Port port, {
  Size vue = vueBureau,
  bool horsLigne = false,
}) async {
  fixerVue(tester, vue);
  await tester.pumpWidget(
    hoteTheme(
      const LigneWhatsappDirection(cible: _cible),
      surcharges: <Override>[
        portWhatsappDirectionProvider.overrideWithValue(port),
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

String? _avis(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byKey(LigneWhatsappDirection.cleLigne)),
).read(avisEphemereProvider);

void main() {
  final r = t.whatsapp;

  group('le composant WhatsApp unique', () {
    testWidgets('numero, lien, et qui l a ajoute, quand', (tester) async {
      await _monter(tester, _Port(_avecNumero()));
      expect(find.textContaining('33612345678'), findsOneWidget);
      expect(find.byKey(LigneWhatsappDirection.cleOuvrir), findsOneWidget);
      final String phrase = tester
          .widget<Text>(find.byKey(LigneWhatsappDirection.clePhrase))
          .data!;
      expect(phrase, startsWith('Numéro ajouté par'));
      expect(phrase, contains('Amina K.'));
      expect(phrase, contains('2026'));
      // Avec un numero, plus de demande : on peut seulement le corriger.
      expect(find.byKey(LigneWhatsappDirection.cleDemander), findsNothing);
      expect(find.text(r.corriger), findsOneWidget);
    });

    testWidgets('donne par la famille : la phrase le dit', (tester) async {
      await _monter(tester, _Port(_avecNumero(famille: true)));
      expect(
        tester.widget<Text>(find.byKey(LigneWhatsappDirection.clePhrase)).data,
        startsWith('Numéro donné par la famille'),
      );
    });

    testWidgets('sans numero : les deux gestes, la demande part et se dit', (
      tester,
    ) async {
      final _Port port = _Port(_sansNumero());
      await _monter(tester, port);
      expect(find.text(r.absent), findsOneWidget);
      expect(find.text(r.demander), findsOneWidget);
      expect(find.text(r.ajouter), findsOneWidget);
      final int avant = port.lectures;
      await tester.tap(find.byKey(LigneWhatsappDirection.cleDemander));
      await tester.pumpAndSettle();
      expect(port.demandes.single, isNotEmpty);
      expect(_avis(tester), r.demandeFaite);
      // La fiche est relue : la phrase sur l'objet vient du serveur.
      expect(port.lectures, greaterThan(avant));
    });

    testWidgets('un refus se dit dans l avis, jamais dans le contenu', (
      tester,
    ) async {
      final _Port port = _Port(_sansNumero(), refus: 'deja_demande_aujourdhui');
      await _monter(tester, port);
      await tester.tap(find.byKey(LigneWhatsappDirection.cleDemander));
      await tester.pumpAndSettle();
      expect(_avis(tester), contains('demain'));
      expect(_avis(tester), contains('Amina K.'));
      // Revue du 14/12 : deja demande aujourd'hui est une information.
      expect(
        ProviderScope.containerOf(
          tester.element(find.byKey(LigneWhatsappDirection.cleLigne)),
        ).read(avisEphemereProvider.notifier).nature,
        NatureAvis.information,
      );
    });

    testWidgets('aucun tuteur prevenu : l avis ne pretend pas l envoi', (
      tester,
    ) async {
      await _monter(tester, _Port(_sansNumero(), notifies: 0));
      await tester.tap(find.byKey(LigneWhatsappDirection.cleDemander));
      await tester.pumpAndSettle();
      expect(_avis(tester), r.demandeSansNotification);
      expect(_avis(tester), isNot(r.demandeFaite));
    });

    testWidgets('sans demande d admission : aucun bouton, la phrase vraie', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(_sansNumero(raison: RaisonWhatsapp.sansDemandeAdmission)),
      );
      expect(find.byKey(LigneWhatsappDirection.cleDemander), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleAjouter), findsNothing);
      expect(find.text(r.raisonSansDemande), findsOneWidget);
    });

    testWidgets('sans compte famille : aucun bouton, la phrase vraie', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(_sansNumero(raison: RaisonWhatsapp.sansFamille)),
      );
      expect(find.byKey(LigneWhatsappDirection.cleDemander), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleAjouter), findsNothing);
      expect(find.text(r.raisonSansFamille), findsOneWidget);
    });

    testWidgets('deja demande aujourd hui : qui, quand, et pas de bouton', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(
          _sansNumero(
            demander: false,
            demande: (par: 'Amina K.', le: _le),
            aujourdhui: true,
          ),
        ),
      );
      final String phrase = tester
          .widget<Text>(find.byKey(LigneWhatsappDirection.clePhrase))
          .data!;
      expect(phrase, startsWith('Numéro demandé par'));
      expect(phrase, contains(r.redemanderDemain));
      expect(find.byKey(LigneWhatsappDirection.cleDemander), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleAjouter), findsOneWidget);
    });

    testWidgets('ajouter : le champ de l inscription, un motif, le numero', (
      tester,
    ) async {
      final _Port port = _Port(_sansNumero());
      await _monter(tester, port);
      await tester.tap(find.byKey(LigneWhatsappDirection.cleAjouter));
      await tester.pumpAndSettle();
      expect(find.text(r.ajoutTitre), findsOneWidget);
      // Sans numero lisible, rien ne part : la phrase dit quoi faire.
      // Le motif : le dernier champ de la feuille (le numero vient avant).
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
      expect(find.byKey(FeuilleConfirmation.cleErreur), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey<String>('whatsapp-numero')),
        '2025550123',
      );
      await tester.tap(find.byKey(FeuilleConfirmation.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.ajouts.single['numero'], '+12025550123');
      expect(port.ajouts.single['motif'], 'Donne au telephone');
      expect(port.ajouts.single['candidature'], 'c1');
    });

    testWidgets('hors ligne : aucun geste propose', (tester) async {
      await _monter(tester, _Port(_sansNumero()), horsLigne: true);
      expect(find.byKey(LigneWhatsappDirection.cleDemander), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleAjouter), findsNothing);
    });

    testWidgets('masque : rien n est montre', (tester) async {
      await _monter(tester, _Port(const FicheWhatsapp(masque: true)));
      expect(find.text(r.direction), findsNothing);
    });

    testWidgets('lecture impossible : la phrase et Reessayer', (tester) async {
      final _Port port = _Port(_sansNumero())..lectureEchoue = true;
      await _monter(tester, port);
      expect(find.text(r.illisible), findsOneWidget);
      port.lectureEchoue = false;
      await tester.tap(find.byKey(LigneWhatsappDirection.cleReessayer));
      await tester.pumpAndSettle();
      expect(find.text(r.absent), findsOneWidget);
    });

    testWidgets('390 px, texte x2 : rien ne deborde', (tester) async {
      fixerVue(tester, const Size(390, 900));
      await tester.pumpWidget(
        hoteTheme(
          const LigneWhatsappDirection(cible: _cible),
          echelleTexte: 2,
          surcharges: <Override>[
            portWhatsappDirectionProvider.overrideWithValue(
              _Port(_sansNumero(raison: RaisonWhatsapp.sansFamille)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test('la fiche du serveur se lit, champ par champ', () {
      final FicheWhatsapp f = FicheWhatsapp.depuisJson(<String, Object?>{
        'masque': false,
        'candidature': 'c1',
        'numero': null,
        'raison': 'sans_famille',
        'demande': <String, Object?>{
          'geste': 'demander_whatsapp_famille',
          'par': 'Amina K.',
          'le': '2026-12-14T09:30:00Z',
        },
        'demandeAujourdhui': true,
        'ajout': null,
        'peutDemander': false,
        'peutAjouter': false,
      });
      expect(f.raison, RaisonWhatsapp.sansFamille);
      expect(f.demande?.par, 'Amina K.');
      expect(f.demande?.le, DateTime.utc(2026, 12, 14, 9, 30));
      expect(f.demandeAujourdhui, isTrue);
      expect(f.peutDemander, isFalse);
    });
  });

  group('la famille', () {
    testWidgets('la ligne de l accueil dit le jour de la demande', (
      tester,
    ) async {
      fixerVue(tester, const Size(390, 800));
      await tester.pumpWidget(
        hoteTheme(
          const LigneWhatsappFamille(),
          surcharges: <Override>[
            portWhatsappFamilleProvider.overrideWithValue(
              _PortFamille((possible: true, numero: null, demandeLe: _le)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(LigneWhatsappFamille.cleRaison)).data,
        startsWith('La direction vous a demandé votre numéro le'),
      );
    });

    test('la notification informe, avec son texte', () {
      expect(
        contenuNotificationPour(
          'whatsapp_demande',
          const <String, dynamic>{},
        ).titre,
        t.notifications.evenements.whatsappDemande,
      );
    });
  });

  group('Capture : LOT 5A WhatsApp', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.en);
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    final List<(String, FicheWhatsapp)> cas = <(String, FicheWhatsapp)>[
      ('sans_numero', _sansNumero()),
      (
        'sans_demande_admission',
        _sansNumero(raison: RaisonWhatsapp.sansDemandeAdmission),
      ),
      ('avec_numero', _avecNumero()),
      (
        'demande_aujourdhui',
        _sansNumero(
          demander: false,
          demande: (par: 'Amina K.', le: _le),
          aujourdhui: true,
        ),
      ),
    ];
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      for (final double largeur in <double>[390, 1280, 1440]) {
        for (final (String nom, FicheWhatsapp fiche) in cas) {
          final String fichier =
              'whatsapp_${nom}_${langue.languageCode}_${largeur.toInt()}';
          testWidgets(fichier, (WidgetTester tester) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            fixerVueCapture(tester, Size(largeur, 360), 1);
            await tester.pumpWidget(
              hoteCapture(
                Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: const CarteLignes(
                          lignes: <Widget>[
                            LigneWhatsappDirection(cible: _cible),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                surcharges: <Override>[
                  portWhatsappDirectionProvider.overrideWithValue(_Port(fiche)),
                  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
                ],
              ),
            );
            await stabiliser(tester);
            debugPrint('PNG ${await capturer(tester, fichier)}');
          });
        }
      }
    }
  });
}

class _PortFamille implements PortWhatsappFamille {
  _PortFamille(this.etat);

  final EtatWhatsapp etat;

  @override
  Future<EtatWhatsapp> lire() async => etat;

  @override
  Future<void> definir(String numero) async {}
}
