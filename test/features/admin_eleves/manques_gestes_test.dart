// MANQUES-GESTES (14/12/2026) : chaque manque du volet d'un eleve a son geste
// reel. Plainte du directeur (14/12) : « Changer la photo et le bouton est
// apparu, mais quand tu le cliques, ça ouvre juste le dossier. Ça fait rien du
// tout. » Chaque test verifie qu'un toucher ouvre la bonne feuille ou fait le
// bon geste, et que l'adresse du dossier (`temoin:/admin/eleves/:eleveId`)
// n'est PAS atteinte : sur l'ancien code (`versDossier`), ces tests echouent
// (contre-epreuve ecrite dans docs/current/captures/E2E/MANQUES-GESTES/LIRE.md).
//
// Captures R3 (CAPTURE_DIR) : le volet a 390 et 1280, en francais et en
// arabe, vraies polices, donnees fictives.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_programme.dart'
    show NiveauProgramme;
import 'package:rewayah_academy/core/appairage/service_avatar.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/corrections_dossier.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_eleves/volet_eleve.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/corrections_eleve_dossier.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/feuille_confirmation.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_placement_dossier.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart'
    show texteFamilleManques;

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/faux_relance_famille.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/harnais.dart' show FauxSelecteurPhoto, FauxServiceAvatar;
import '../../support/monter_recrutement.dart';

/// L'adresse du dossier : aucun geste du volet ne doit y mener.
const String _dossier = 'temoin:/admin/eleves/:eleveId';

/// Un eleve a placer, sans photo, fiche d'inscription non terminee.
LigneEleve _eleve({bool photo = false, bool aPlacer = true}) => LigneEleve(
  id: 'e0',
  matricule: 'RA-26-4000',
  prenom: 'Nour',
  nom: 'Exemple',
  genre: 'female',
  mineur: true,
  photo: photo,
  phase: aPlacer ? PhaseEleve.accepteSansClasse : PhaseEleve.enClasse,
  signaux: <SignalEleve>[
    if (!photo) SignalEleve.photoManquante,
    SignalEleve.dossierIncomplet,
  ],
  famille: const MarqueFamille(
    id: 'f0',
    nom: 'Exemple',
    membres: 3,
    couleur: 1,
  ),
  entreLe: DateTime(2026, 9, 1),
);

class _Corrections implements PortCorrectionsDossier {
  final List<String> gestes = <String>[];

  @override
  Future<FaitsCorrections> faits(String eleveId) async =>
      const FaitsCorrections();

  @override
  Future<List<NiveauProgramme>> etapesPubliees() async =>
      const <NiveauProgramme>[];

  @override
  Future<void> preparerPhoto(String eleveId) async =>
      gestes.add('preparer:$eleveId');

  @override
  Future<ReponseGeste> poserPhoto(
    String eleveId,
    String clePhoto, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('photo:$eleveId');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> corrigerLangue(
    String eleveId,
    String langue, {
    required String motif,
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');

  @override
  Future<ReponseGeste> definirEtape(
    String eleveId,
    String niveauId, {
    required String motif,
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');
}

Future<void> _monterVolet(
  WidgetTester tester, {
  LigneEleve? eleve,
  FauxCapacites? capacites,
  FauxRelanceFamille? relance,
  _Corrections? corrections,
  double largeur = 1280,
  double hauteur = 1400,
  TextDirection? direction,
  bool horsLigne = false,
}) => monterRecrutement(
  tester,
  chemin: '/admin/eleves',
  ecran: (_) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: 420,
          child: VoletEleve(eleve: eleve ?? _eleve()),
        ),
      ),
    ),
  ),
  autres: <String>['/admin/eleves/:eleveId', '/admin/familles/:foyerId'],
  surcharges: <Override>[
    capacitesDirectionProvider.overrideWith(
      (Ref _) => (capacites ?? FauxCapacites.toutes()).lire(),
    ),
    portElevesProvider.overrideWithValue(FauxEleves()),
    portRelanceFamilleProvider.overrideWithValue(
      relance ?? FauxRelanceFamille(),
    ),
    portCorrectionsDossierProvider.overrideWithValue(
      corrections ?? _Corrections(),
    ),
    serviceAvatarProvider.overrideWithValue(FauxServiceAvatar()),
    selecteurPhotoProvider.overrideWithValue(
      FauxSelecteurPhoto(
        PhotoEnfant(octets: Uint8List(16), nomFichier: 'photo.jpg'),
      ),
    ),
  ],
  largeur: largeur,
  hauteur: hauteur,
  direction: direction,
  horsLigne: horsLigne,
  avis: true,
);

/// FINITIONS-MANQUES : une relance dont la lecture attend [attente], ou
/// echoue tant que [echecs] n'est pas epuise.
class _RelanceLente extends FauxRelanceFamille {
  _RelanceLente({this.attente, this.echecs = 0});

  final Completer<FicheRelance>? attente;
  int echecs;
  int lectures = 0;

  @override
  Future<FicheRelance> lire(String eleveId) {
    lectures++;
    if (echecs > 0) {
      echecs--;
      return Future<FicheRelance>.error(Exception('lecture'));
    }
    return attente?.future ?? super.lire(eleveId);
  }
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  final v = t.ge.eleves.volet;
  final r = t.ge.eleves.relanceFamille;
  final p = t.ge.eleves.dossier.corrections.photo;

  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('volet : chaque manque fait son geste, jamais le dossier', () {
    testWidgets('« Ajouter la photo » ouvre la feuille de la photo et pose '
        'la photo', (tester) async {
      final _Corrections c = _Corrections();
      await _monterVolet(tester, corrections: c);
      final Finder geste = find.byKey(VoletEleve.cleGeste('photo'));
      expect(
        find.descendant(of: geste, matching: find.text(v.gestePhoto)),
        findsOneWidget,
      );
      await _toucher(tester, geste);
      expect(find.text(_dossier), findsNothing);
      expect(find.byType(FeuilleConfirmation), findsOneWidget);
      expect(find.text(p.ajouterTitre), findsOneWidget);
      // Le geste va au bout : choisir, motif, confirmer.
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('dossier-photo-choisir')),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(FeuilleConfirmation),
          matching: find.byType(TextField),
        ),
        'Photo envoyee par la famille',
      );
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(c.gestes, <String>['preparer:e0', 'photo:e0']);
      expect(find.text(_dossier), findsNothing);
    });

    testWidgets('une photo deja la : le bouton dit « Changer la photo »', (
      tester,
    ) async {
      await _monterVolet(
        tester,
        eleve: const LigneEleve(
          id: 'e0',
          matricule: 'RA-26-4000',
          prenom: 'Nour',
          nom: 'Exemple',
          genre: 'female',
          mineur: true,
          photo: true,
          phase: PhaseEleve.enClasse,
          signaux: <SignalEleve>[SignalEleve.photoManquante],
        ),
      );
      final Finder geste = find.byKey(VoletEleve.cleGeste('photo'));
      expect(
        find.descendant(of: geste, matching: find.text(p.changer)),
        findsOneWidget,
      );
      await _toucher(tester, geste);
      expect(find.text(p.titre), findsWidgets);
      expect(find.text(_dossier), findsNothing);
    });

    testWidgets('sans le droit de corriger : aucun bouton photo, la ligne '
        'le dit', (tester) async {
      await _monterVolet(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.classesPlacer,
          CapaciteDirection.messagesEcrireFamilles,
        ]),
      );
      expect(find.byKey(VoletEleve.cleGeste('photo')), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('volet-eleve-sans-geste-photo')),
        findsOneWidget,
      );
    });

    testWidgets('« Placer dans une classe » ouvre le placement, pas le '
        'dossier', (tester) async {
      await _monterVolet(tester);
      await _toucher(tester, find.byKey(VoletEleve.cleGeste('classe')));
      expect(find.byKey(PanneauPlacement.cle), findsOneWidget);
      expect(find.text(_dossier), findsNothing);
    });

    testWidgets('sans le droit de placer : aucun bouton, la ligne le dit', (
      tester,
    ) async {
      await _monterVolet(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.comptesCorriger,
        ]),
      );
      expect(find.byKey(VoletEleve.cleGeste('classe')), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('volet-eleve-sans-geste-classe')),
        findsOneWidget,
      );
    });

    testWidgets('« Relancer la famille » previent la famille ; l’objet dit '
        '« Famille relancee par X, le ... »', (tester) async {
      final FauxRelanceFamille relance = FauxRelanceFamille();
      await _monterVolet(tester, relance: relance);
      expect(find.text('Compléter le dossier'), findsNothing);
      final Finder bouton = find.byKey(RelancerFamille.cle);
      expect(
        find.descendant(of: bouton, matching: find.text(r.relancer)),
        findsOneWidget,
      );
      await _toucher(tester, bouton);
      expect(relance.relances, <String>['e0']);
      expect(find.text(_dossier), findsNothing);
      // L'avis en haut redit le nombre de personnes prevenues.
      expect(find.text(r.fait(n: 1)), findsOneWidget);
      // La verite ecrite sur l'objet, et plus de bouton aujourd'hui.
      expect(find.byKey(RelancerFamille.clePhrase), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(RelancerFamille.clePhrase)).data,
        allOf(startsWith('Famille relancée par'), contains('Amina K.')),
      );
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(find.text(r.demain), findsOneWidget);
    });

    testWidgets('personne a prevenir : aucun bouton, la phrase vraie', (
      tester,
    ) async {
      await _monterVolet(
        tester,
        relance: FauxRelanceFamille(
          fiche: const FicheRelance(
            manques: <ManqueFamille>[ManqueFamille.dossier],
            raison: RaisonRelance.familleInjoignable,
          ),
        ),
      );
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(find.text(r.injoignable), findsOneWidget);
    });

    testWidgets('un refus du serveur est dit dans l’avis, rien n’est '
        'pretendu', (tester) async {
      final FauxRelanceFamille relance = FauxRelanceFamille(
        refus: 'famille_injoignable',
      );
      await _monterVolet(tester, relance: relance);
      await _toucher(tester, find.byKey(RelancerFamille.cle));
      expect(relance.relances, <String>['e0']);
      expect(find.text(r.fait(n: 1)), findsNothing);
      expect(
        find.text(
          r.echec(
            cause: phraseDuCode(
              t,
              'famille_injoignable',
              const <String, Object?>{},
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(find.byKey(RelancerFamille.clePhrase), findsNothing);
    });
  });

  // FINITIONS-MANQUES (14/12/2026) : une ligne sans geste possible le dit,
  // en lecture, apres un echec de lecture et hors connexion.
  group('« Relancer la famille » : chaque etat a sa phrase', () {
    String? etat(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(RelancerFamille.cleEtat)).data;

    testWidgets('en lecture : aucun bouton, la phrase le dit', (tester) async {
      final _RelanceLente relance = _RelanceLente(
        attente: Completer<FicheRelance>(),
      );
      await _monterVolet(tester, relance: relance);
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(etat(tester), r.lecture);
      relance.attente!.complete(
        const FicheRelance(
          manques: <ManqueFamille>[ManqueFamille.dossier],
          peutRelancer: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(RelancerFamille.cle), findsOneWidget);
      expect(find.byKey(RelancerFamille.cleEtat), findsNothing);
    });

    testWidgets('lecture en echec : la phrase, puis « Reessayer » relit sans '
        'rien ecrire', (tester) async {
      final _RelanceLente relance = _RelanceLente(echecs: 1);
      await _monterVolet(tester, relance: relance);
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(etat(tester), r.lectureEchec);
      final Finder reessayer = find.byKey(RelancerFamille.cleReessayer);
      expect(
        find.descendant(of: reessayer, matching: find.text(t.commun.reessayer)),
        findsOneWidget,
      );
      final int avant = relance.lectures;
      await _toucher(tester, reessayer);
      expect(relance.lectures, greaterThan(avant));
      expect(relance.relances, isEmpty);
      expect(find.text(_dossier), findsNothing);
      expect(find.byKey(RelancerFamille.cle), findsOneWidget);
      expect(find.byKey(RelancerFamille.cleEtat), findsNothing);
    });

    testWidgets('hors connexion, rien de lu : la phrase du reseau, ni '
        'bouton ni « Reessayer »', (tester) async {
      await _monterVolet(
        tester,
        relance: _RelanceLente(echecs: 1),
        horsLigne: true,
      );
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(find.byKey(RelancerFamille.cleReessayer), findsNothing);
      expect(etat(tester), r.horsLigne);
    });

    testWidgets('hors connexion, fiche lue : la derniere relance reste, le '
        'bouton cede a la phrase', (tester) async {
      await _monterVolet(
        tester,
        horsLigne: true,
        relance: FauxRelanceFamille(
          fiche: FicheRelance(
            manques: const <ManqueFamille>[ManqueFamille.dossier],
            derniere: (par: 'Amina K.', le: DateTime.utc(2026, 12, 12, 9, 30)),
            peutRelancer: true,
          ),
        ),
      );
      expect(find.byKey(RelancerFamille.cle), findsNothing);
      expect(find.byKey(RelancerFamille.clePhrase), findsOneWidget);
      expect(etat(tester), r.horsLigne);
    });

    testWidgets('hors connexion : la photo et la classe disent la '
        'connexion, jamais « pas ouvert a votre compte »', (tester) async {
      await _monterVolet(tester, horsLigne: true);
      for (final String code in <String>['photo', 'classe']) {
        expect(find.byKey(VoletEleve.cleGeste(code)), findsNothing);
        expect(
          tester
              .widget<Text>(
                find.byKey(ValueKey<String>('volet-eleve-sans-geste-$code')),
              )
              .data,
          r.sansReseau,
          reason: code,
        );
      }
      expect(find.text(r.sansGeste), findsNothing);
    });

    // FINITIONS2 (reste de la PR #963) : hors connexion, la phrase du
    // reseau seulement pour un compte qui a le droit du geste ; sans ce
    // droit, le retour du reseau n'y changerait rien.
    testWidgets('hors connexion, sans aucun droit : la photo et la classe '
        'disent le refus de droit, jamais la connexion', (tester) async {
      await _monterVolet(
        tester,
        horsLigne: true,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.messagesEcrireFamilles,
        ]),
      );
      for (final String code in <String>['photo', 'classe']) {
        expect(find.byKey(VoletEleve.cleGeste(code)), findsNothing);
        expect(
          tester
              .widget<Text>(
                find.byKey(ValueKey<String>('volet-eleve-sans-geste-$code')),
              )
              .data,
          r.sansGeste,
          reason: code,
        );
      }
      expect(find.text(r.sansReseau), findsNothing);
    });

    testWidgets('hors connexion, un seul des deux droits : chaque ligne dit '
        'sa vraie raison', (tester) async {
      String phrase(String code) =>
          tester
              .widget<Text>(
                find.byKey(ValueKey<String>('volet-eleve-sans-geste-$code')),
              )
              .data ??
          '';
      await _monterVolet(
        tester,
        horsLigne: true,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.classesPlacer,
        ]),
      );
      expect(phrase('classe'), r.sansReseau);
      expect(phrase('photo'), r.sansGeste);
      await tester.pumpWidget(const SizedBox());
      await _monterVolet(
        tester,
        horsLigne: true,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.comptesCorriger,
        ]),
      );
      expect(phrase('classe'), r.sansGeste);
      expect(phrase('photo'), r.sansReseau);
    });

    testWidgets('hors connexion, geste deja impossible : la raison seule, '
        'pas deux phrases', (tester) async {
      await _monterVolet(
        tester,
        horsLigne: true,
        relance: FauxRelanceFamille(
          fiche: const FicheRelance(
            manques: <ManqueFamille>[ManqueFamille.dossier],
            raison: RaisonRelance.familleInjoignable,
          ),
        ),
      );
      expect(find.text(r.injoignable), findsOneWidget);
      expect(find.byKey(RelancerFamille.cleEtat), findsNothing);
    });
  });

  group('la notification nomme ce qui manque', () {
    test('photo, fiche, les deux, rien de connu', () {
      final e = t.notifications.evenements;
      expect(
        texteFamilleManques(<String, dynamic>{
          'prenom': 'Nour',
          'manques': <String>['photo', 'dossier'],
        }),
        e.famillePhotoDossier(dePrenom: deDevant('Nour')),
      );
      expect(
        texteFamilleManques(<String, dynamic>{
          'prenom': 'Nour',
          'manques': <String>['photo'],
        }),
        e.famillePhoto(dePrenom: deDevant('Nour')),
      );
      expect(
        texteFamilleManques(<String, dynamic>{
          'prenom': 'Nour',
          'manques': <String>['dossier'],
        }),
        e.familleDossier(dePrenom: deDevant('Nour')),
      );
      expect(
        texteFamilleManques(<String, dynamic>{
          'manques': <String>['autre'],
        }),
        e.inconnu,
      );
    });

    // FINITIONS2 : l'eleve adulte prevenu lui-meme (portee « soi ») lit une
    // phrase a la deuxieme personne, sans son prenom ; le foyer garde la
    // sienne.
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      test('portee soi : la deuxieme personne (${langue.name})', () async {
        await LocaleSettings.setLocale(langue);
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        final e = t.notifications.evenements;
        Map<String, dynamic> params(List<String> manques, String portee) =>
            <String, dynamic>{
              'prenom': 'Nour',
              'manques': manques,
              'portee': portee,
            };
        expect(
          texteFamilleManques(params(<String>['photo', 'dossier'], 'soi')),
          e.famillePhotoDossierSoi,
        );
        expect(
          texteFamilleManques(params(<String>['photo'], 'soi')),
          e.famillePhotoSoi,
        );
        expect(
          texteFamilleManques(params(<String>['dossier'], 'soi')),
          e.familleDossierSoi,
        );
        for (final String m in <String>['photo', 'dossier']) {
          expect(
            texteFamilleManques(params(<String>[m], 'soi')),
            isNot(contains('Nour')),
          );
        }
        expect(
          texteFamilleManques(params(<String>['autre'], 'soi')),
          e.inconnu,
        );
        expect(
          texteFamilleManques(params(<String>['dossier'], 'foyer')),
          e.familleDossier(dePrenom: deDevant('Nour')),
        );
      });
    }
  });

  // Captures R3 de FINITIONS-MANQUES : les trois etats de la ligne
  // « Relancer la famille » (docs/current/captures/E2E/FINITIONS-MANQUES/,
  // CAPTURE_DIR).
  group('captures finitions', skip: sautSansCapture, () {
    for (final (String l, AppLocale langue) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      for (final double largeur in <double>[390, 1280]) {
        for (final (String nom, FauxRelanceFamille Function() faux, bool hl)
            in <(String, FauxRelanceFamille Function(), bool)>[
              (
                'lecture',
                () => _RelanceLente(attente: Completer<FicheRelance>()),
                false,
              ),
              ('echec', () => _RelanceLente(echecs: 1), false),
              ('hors_ligne', () => _RelanceLente(echecs: 1), true),
            ]) {
          testWidgets('relance $nom $l ${largeur.toInt()}', (tester) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await _monterVolet(
              tester,
              largeur: largeur,
              hauteur: 1000,
              direction: l == 'ar' ? TextDirection.rtl : null,
              relance: faux(),
              horsLigne: hl,
            );
            debugPrint(
              'PNG ${await capturerVue(tester, 'finitions_relance_${nom}_${l}_${largeur.toInt()}')}',
            );
          });
        }
      }
    }
  });

  // Captures FINITIONS2 (CAPTURE_DIR=docs/current/captures/E2E/FINITIONS2) :
  // hors connexion, rien de lu, la phrase conditionnelle de la relance ; avec
  // tous les droits (la photo et la classe disent la connexion) et sans
  // aucun droit (elles disent le refus de droit).
  group('captures FINITIONS2', skip: sautSansCapture, () {
    for (final (String l, AppLocale langue) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      for (final double largeur in <double>[390, 1280]) {
        for (final (String nom, FauxCapacites Function() droits)
            in <(String, FauxCapacites Function())>[
              ('droits', FauxCapacites.toutes),
              (
                'sans_droit',
                () => FauxCapacites.liste(<CapaciteDirection>[
                  CapaciteDirection.messagesEcrireFamilles,
                ]),
              ),
            ]) {
          testWidgets('hors ligne $nom $l ${largeur.toInt()}', (tester) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await _monterVolet(
              tester,
              largeur: largeur,
              hauteur: 1000,
              direction: l == 'ar' ? TextDirection.rtl : null,
              relance: _RelanceLente(echecs: 1),
              capacites: droits(),
              horsLigne: true,
            );
            debugPrint(
              'PNG ${await capturerVue(tester, 'finitions2_hors_ligne_${nom}_${l}_${largeur.toInt()}')}',
            );
          });
        }
      }
    }
  });

  // Captures R3 : docs/current/captures/E2E/MANQUES-GESTES/ (CAPTURE_DIR).
  group('captures', skip: sautSansCapture, () {
    for (final (String l, AppLocale langue) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      for (final double largeur in <double>[390, 1280]) {
        testWidgets('volet $l ${largeur.toInt()}', (tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monterVolet(
            tester,
            largeur: largeur,
            hauteur: 1000,
            direction: l == 'ar' ? TextDirection.rtl : null,
            relance: FauxRelanceFamille(
              fiche: FicheRelance(
                manques: const <ManqueFamille>[
                  ManqueFamille.photo,
                  ManqueFamille.dossier,
                ],
                derniere: (
                  par: 'Amina K.',
                  le: DateTime.utc(2026, 12, 12, 9, 30),
                ),
                peutRelancer: true,
              ),
            ),
          );
          debugPrint(
            'PNG ${await capturerVue(tester, 'manques_volet_${l}_${largeur.toInt()}')}',
          );
        });
      }
    }
  });
}
